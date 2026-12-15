import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';
import '../../core/web/fullscreen.dart';
import '../../core/web/video_playback.dart';
import '../../core/widgets/user_avatar.dart';
import 'data/live_class_repository.dart';

const int _maxChatLength = 200;
const Duration _chatPollInterval = Duration(seconds: 3);
const Duration _controlsAutoHideDelay = Duration(seconds: 4);
const Duration _sessionWarningThreshold = Duration(minutes: 5);
const int _maxRejoinAttempts = 8;

enum _ChatStatus { sent, pending, failed }

class LiveClassScreen extends ConsumerStatefulWidget {
  final String sessionId;
  const LiveClassScreen({super.key, required this.sessionId});

  @override
  ConsumerState<LiveClassScreen> createState() => _LiveClassScreenState();
}

class _LiveClassScreenState extends ConsumerState<LiveClassScreen> {
  bool _localUserJoined = false;
  bool _muted = false;
  bool _camOff = false;
  bool _initializing = true;
  bool _engineReady = false;
  bool _disposed = false;
  late RtcEngine _engine;
  String? _channelName;
  String? _errorMessage;
  String? _agoraError;

  LiveParticipant? _tutor;
  List<LiveParticipant> _students = const [];
  final Map<int, _RemoteUserState> _remoteUsers = {};
  int? _localUid;
  bool _isTutor = false;
  bool _localSpeaking = false;

  bool _sidebarOpen = true;
  int _sidebarTab = 0; // 0 = peserta, 1 = chat
  final Map<String, VideoViewController> _videoControllers = {};
  final List<Timer> _videoSyncTimers = [];

  bool _handRaised = false;
  bool _handBusy = false;
  final ValueNotifier<Set<int>> _raisedHands = ValueNotifier<Set<int>>(
    const {},
  );
  final ValueNotifier<List<_ChatMessage>> _chatMessages =
      ValueNotifier<List<_ChatMessage>>(const []);

  Timer? _chatPollTimer;
  int _chatPollFailures = 0;
  int _lastEventId = 0;
  int _nextLocalChatId = -1;
  bool _chatOpen = false;
  int _unreadChat = 0;

  // Kontrol yang bisa disembunyikan otomatis.
  bool _controlsVisible = true;
  // Auto-hide hanya dipicu ulang oleh interaksi pengguna. Dua flag ini
  // membedakan sembunyi manual (handle) dari sembunyi karena timer.
  bool _controlsPinned = false;
  bool _controlsManuallyHidden = false;
  Timer? _controlsHideTimer;
  bool _participantsSheetOpen = false;

  // Mode fokus + pin peserta ke panggung.
  bool _focusMode = false;
  int? _pinnedUid;

  // Perangkat & kualitas koneksi.
  bool _speakerOn = true;
  QualityType? _networkQuality;
  ConnectionStateType? _connectionState;
  Timer? _rejoinTimer;
  bool _rejoinInFlight = false;
  int _rejoinAttempts = 0;
  bool _reconnecting = false;
  bool _leaving = false;
  bool _confirmExitOpen = false;

  // Sisa waktu sesi dari server.
  DateTime? _sessionEndsAt;
  Timer? _sessionTimer;
  bool _sessionWarningShown = false;
  bool _sessionEndedShown = false;

  bool get _isMobilePlatform =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  bool get _isDesktopPlatform => !_isMobilePlatform;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_handleFocusChange);
    _initAgora();
  }

  Future<void> _initAgora() async {
    setState(() {
      _initializing = true;
      _errorMessage = null;
    });

    try {
      // 1. Izin mic & cam. Di web, izin diminta langsung oleh browser/Agora.
      if (!kIsWeb) {
        final statuses = await [
          Permission.microphone,
          Permission.camera,
        ].request();
        final denied = statuses.values.where((status) => !status.isGranted);

        if (denied.isNotEmpty) {
          throw const ApiException(
            message: 'Izin kamera dan mikrofon diperlukan untuk kelas live.',
            code: 'permission_denied',
          );
        }
      }

      if (_disposed || !mounted) return;

      // 2. Token, app_id, channel, uid, dan data peserta dari backend.
      final credentials = await ref
          .read(liveClassRepositoryProvider)
          .videoToken(widget.sessionId);

      if (_disposed || !mounted) return;

      final isTutor = credentials.uid == credentials.tutor.id;

      _channelName = credentials.channelName;
      _tutor = credentials.tutor;
      _students = credentials.students;
      _localUid = credentials.uid;
      _isTutor = isTutor;
      _sessionEndsAt = credentials.sessionEndsAt;

      // Tutor masuk dengan mic menyala, siswa dengan mic mati.
      // Kamera tetap boleh menyala untuk semua peserta.
      _muted = !isTutor;
      _camOff = false;

      // 3. Inisialisasi engine dengan App ID dari respons backend.
      _engine = createAgoraRtcEngine();
      await _engine.initialize(
        RtcEngineContext(
          appId: credentials.appId,
          channelProfile: ChannelProfileType.channelProfileLiveBroadcasting,
        ),
      );
      _engineReady = true;

      _engine.registerEventHandler(
        RtcEngineEventHandler(
          onJoinChannelSuccess: (RtcConnection connection, int elapsed) {
            debugPrint(
              '[Agora][onJoinChannelSuccess] localUid=${connection.localUid} '
              'channel=${connection.channelId} elapsed=$elapsed',
            );
            if (_disposed || !mounted) return;
            final localUid = connection.localUid;
            _rejoinTimer?.cancel();
            setState(() {
              _localUserJoined = true;
              if (localUid != null && localUid > 0) {
                _localUid = localUid;
              }
              _agoraError = null;
              _connectionState = ConnectionStateType.connectionStateConnected;
              _reconnecting = false;
              _rejoinAttempts = 0;
            });
            // Remote track bisa datang sebelum/bersamaan dengan event join.
            // Pasang ulang listener renderer dan iterasi peserta yang sudah
            // berada di room.
            _scheduleRemoteVideoSync();
          },
          onError: (ErrorCodeType err, String msg) {
            debugPrint('[Agora][onError] code=$err ($msg)');
            if (_disposed || !mounted) return;
            setState(() {
              _agoraError =
                  'Terjadi gangguan video (${err.name}). '
                  'Coba keluar lalu masuk lagi. Detail: $msg';
            });
          },
          onLocalVideoStateChanged:
              (
                VideoSourceType source,
                LocalVideoStreamState state,
                LocalVideoStreamReason reason,
              ) {
                debugPrint(
                  '[Agora][onLocalVideoStateChanged] source=$source '
                  'state=$state reason=$reason',
                );
                if (_disposed || !mounted) return;

                if (state ==
                    LocalVideoStreamState.localVideoStreamStateFailed) {
                  setState(() {
                    _agoraError =
                        'Kamera gagal dinyalakan. Periksa izin kamera atau '
                        'tutup aplikasi lain yang sedang memakai kamera.';
                  });
                }
              },
          onUserJoined: (RtcConnection connection, int remoteUid, int elapsed) {
            debugPrint(
              '[Agora][onUserJoined] remoteUid=$remoteUid elapsed=$elapsed',
            );
            if (_disposed || !mounted) return;
            setState(() {
              _remoteUserFor(remoteUid);
            });
            unawaited(_ensureRemoteSubscribed(remoteUid));
            _scheduleRemoteVideoSync();
          },
          onUserOffline:
              (
                RtcConnection connection,
                int remoteUid,
                UserOfflineReasonType reason,
              ) {
                debugPrint(
                  '[Agora][onUserOffline] remoteUid=$remoteUid reason=$reason',
                );
                if (_disposed || !mounted) return;
                setState(() {
                  _remoteUsers.remove(remoteUid);
                });
                // Renderer sengaja tidak dilepas supaya saat peserta masuk
                // lagi track video langsung menempel ke elemen yang sama.
              },
          onRemoteVideoStateChanged:
              (
                RtcConnection connection,
                int remoteUid,
                RemoteVideoState state,
                RemoteVideoStateReason reason,
                int elapsed,
              ) {
                debugPrint(
                  '[Agora][onRemoteVideoStateChanged] uid=$remoteUid '
                  'state=$state reason=$reason',
                );
                if (_disposed || !mounted) return;

                final videoOn =
                    state == RemoteVideoState.remoteVideoStateStarting ||
                    state == RemoteVideoState.remoteVideoStateDecoding ||
                    state == RemoteVideoState.remoteVideoStateFrozen;

                setState(() {
                  _remoteUserFor(remoteUid).videoOn = videoOn;
                });

                if (videoOn) {
                  unawaited(_ensureRemoteSubscribed(remoteUid));
                  _scheduleRemoteVideoSync();
                }
              },
          onUserMuteVideo:
              (RtcConnection connection, int remoteUid, bool muted) {
                debugPrint(
                  '[Agora][onUserMuteVideo] uid=$remoteUid muted=$muted',
                );
                if (_disposed || !mounted) return;

                setState(() {
                  _remoteUserFor(remoteUid).videoOn = !muted;
                });

                if (!muted) {
                  unawaited(_ensureRemoteSubscribed(remoteUid));
                  _scheduleRemoteVideoSync();
                }
              },
          onUserMuteAudio:
              (RtcConnection connection, int remoteUid, bool muted) {
                debugPrint(
                  '[Agora][onUserMuteAudio] uid=$remoteUid muted=$muted',
                );
                if (_disposed || !mounted) return;

                setState(() {
                  _remoteUserFor(remoteUid).audioOn = !muted;
                });
              },
          onRemoteAudioStateChanged:
              (
                RtcConnection connection,
                int remoteUid,
                RemoteAudioState state,
                RemoteAudioStateReason reason,
                int elapsed,
              ) {
                debugPrint(
                  '[Agora][onRemoteAudioStateChanged] uid=$remoteUid '
                  'state=$state reason=$reason',
                );
                if (_disposed || !mounted) return;

                final audioOn =
                    state == RemoteAudioState.remoteAudioStateStarting ||
                    state == RemoteAudioState.remoteAudioStateDecoding ||
                    state == RemoteAudioState.remoteAudioStateFrozen;

                setState(() {
                  _remoteUserFor(remoteUid).audioOn = audioOn;
                });
              },
          onAudioVolumeIndication:
              (
                RtcConnection connection,
                List<AudioVolumeInfo> speakers,
                int speakerNumber,
                int totalVolume,
              ) {
                if (_disposed || !mounted) return;
                _handleAudioVolume(speakers);
              },
          onNetworkQuality:
              (
                RtcConnection connection,
                int remoteUid,
                QualityType txQuality,
                QualityType rxQuality,
              ) {
                // remoteUid 0 = kualitas perangkat ini.
                if (_disposed || !mounted || remoteUid != 0) return;

                final quality = _worseQuality(txQuality, rxQuality);
                if (quality == _networkQuality) return;

                setState(() {
                  _networkQuality = quality;
                });
              },
          onConnectionStateChanged:
              (
                RtcConnection connection,
                ConnectionStateType state,
                ConnectionChangedReasonType reason,
              ) {
                debugPrint(
                  '[Agora][onConnectionStateChanged] state=$state '
                  'reason=$reason',
                );
                if (_disposed || !mounted) return;

                final wasJoined = _localUserJoined;
                setState(() {
                  _connectionState = state;
                  if (state == ConnectionStateType.connectionStateConnected) {
                    _reconnecting = false;
                    _rejoinAttempts = 0;
                  }
                });

                if (state == ConnectionStateType.connectionStateFailed &&
                    !_leaving) {
                  _rejoinTimer?.cancel();
                  unawaited(_attemptRejoin());
                } else if (state ==
                        ConnectionStateType.connectionStateDisconnected &&
                    wasJoined &&
                    !_leaving) {
                  _rejoinTimer?.cancel();
                  unawaited(_attemptRejoin());
                }
              },
          onTokenPrivilegeWillExpire: (RtcConnection connection, String token) {
            debugPrint(
              '[Agora][onTokenPrivilegeWillExpire] '
              'connection: ${connection.toJson()}',
            );
          },
        ),
      );

      await _engine.setClientRole(role: ClientRoleType.clientRoleBroadcaster);
      await _engine.enableAudio();
      await _engine.enableVideo();
      await _engine.startPreview();

      // Terapkan default mic/cam sebelum join agar peserta lain langsung
      // menerima status yang benar.
      await _engine.muteLocalAudioStream(_muted);
      await _engine.muteLocalVideoStream(_camOff);

      // 4. Join channel memakai uid & token dari backend (harus sama persis).
      await _engine.joinChannel(
        token: credentials.token,
        channelId: credentials.channelName,
        uid: credentials.uid,
        options: const ChannelMediaOptions(
          autoSubscribeAudio: true,
          autoSubscribeVideo: true,
          publishCameraTrack: true,
          publishMicrophoneTrack: true,
        ),
      );

      try {
        await _engine.enableAudioVolumeIndication(
          interval: 200,
          smooth: 3,
          reportVad: true,
        );
      } catch (error) {
        debugPrint('[Agora] enableAudioVolumeIndication dilewati: $error');
      }

      if (_disposed || !mounted) return;
      setState(() {
        _initializing = false;
      });
      _startChatPolling();
      _startSessionTimer();
      _scheduleControlsAutoHide();
    } on ApiException catch (error) {
      debugPrint('[Agora] gagal menyiapkan kelas: $error');
      if (_disposed || !mounted) return;
      setState(() {
        _initializing = false;
        _errorMessage = _errorTextFor(error);
      });
    } catch (error) {
      debugPrint('[Agora] gagal menyiapkan kelas: $error');
      if (_disposed || !mounted) return;
      setState(() {
        _initializing = false;
        _errorMessage =
            'Gagal menyiapkan kelas live. Periksa koneksi lalu coba lagi.';
      });
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _leaving = true;
    FocusManager.instance.removeListener(_handleFocusChange);
    _controlsHideTimer?.cancel();
    _sessionTimer?.cancel();
    _rejoinTimer?.cancel();
    _chatPollTimer?.cancel();
    unawaited(exitWebFullscreen());
    for (final timer in _videoSyncTimers) {
      timer.cancel();
    }
    _videoSyncTimers.clear();
    _disposeVideoControllers();
    _disposeAgora();
    _raisedHands.dispose();
    _chatMessages.dispose();
    super.dispose();
  }

  Future<void> _disposeAgora() async {
    if (!_engineReady) return;
    _engineReady = false;

    try {
      await _engine.leaveChannel();
    } catch (error) {
      debugPrint('[Agora] gagal meninggalkan channel: $error');
    }

    try {
      await _engine.release();
    } catch (error) {
      debugPrint('[Agora] gagal melepas engine: $error');
    }
  }

  Future<void> _retry() async {
    for (final timer in _videoSyncTimers) {
      timer.cancel();
    }
    _videoSyncTimers.clear();
    _disposeVideoControllers();
    await _disposeAgora();
    if (!mounted) return;

    setState(() {
      _errorMessage = null;
      _localUserJoined = false;
      _remoteUsers.clear();
      _tutor = null;
      _students = const [];
      _localUid = null;
      _isTutor = false;
      _localSpeaking = false;
      _muted = false;
      _camOff = false;
      _handRaised = false;
      _handBusy = false;
      _raisedHands.value = const {};
      _chatMessages.value = const [];
      _chatPollTimer?.cancel();
      _chatPollFailures = 0;
      _lastEventId = 0;
      _unreadChat = 0;
      _chatOpen = false;
      _focusMode = false;
      _pinnedUid = null;
      _networkQuality = null;
      _connectionState = null;
      _reconnecting = false;
      _rejoinAttempts = 0;
      _speakerOn = true;
      _sessionEndsAt = null;
      _sessionWarningShown = false;
      _sessionEndedShown = false;
      _controlsVisible = true;
      _controlsPinned = false;
      _controlsManuallyHidden = false;
    });
    _controlsHideTimer?.cancel();
    _sessionTimer?.cancel();
    _rejoinTimer?.cancel();

    await _initAgora();
  }

  /// Pesan yang jelas per kode error backend.
  String _errorTextFor(ApiException error) {
    return switch (error.code) {
      'not_enrolled' => 'Kamu belum terdaftar sebagai peserta sesi ini.',
      'session_cancelled' => 'Sesi ini sudah dibatalkan oleh tutor.',
      'video_window_closed' =>
        'Kelas live hanya bisa dibuka mulai 10 menit sebelum jadwal '
            'sampai 15 menit setelah sesi berakhir.',
      'video_unavailable' =>
        'Layanan video sedang tidak tersedia. Coba lagi beberapa saat lagi.',
      'permission_denied' =>
        'Izinkan akses kamera dan mikrofon untuk mengikuti kelas live.',
      'network_error' =>
        'Tidak ada koneksi internet. Periksa jaringanmu lalu coba lagi.',
      'unauthenticated' => 'Sesi login berakhir. Silakan masuk kembali.',
      'invalid_response' =>
        'Server mengirim data video yang tidak valid. Coba lagi.',
      _ => error.message,
    };
  }

  void _onToggleMute() {
    ensureWebVideoPlayback();
    if (!_engineReady) return;

    _revealControls();
    setState(() {
      _muted = !_muted;
      if (_muted) {
        _localSpeaking = false;
      }
    });
    _engine.muteLocalAudioStream(_muted);
  }

  void _onToggleCam() {
    ensureWebVideoPlayback();
    if (!_engineReady) return;

    _revealControls();
    setState(() {
      _camOff = !_camOff;
    });
    _engine.muteLocalVideoStream(_camOff);
  }

  Future<void> _onSwitchCamera() async {
    if (!_engineReady) return;
    _revealControls();

    try {
      await _engine.switchCamera();
    } catch (error) {
      debugPrint('[Agora] gagal mengganti kamera: $error');
      _showSnack('Tidak bisa mengganti kamera. Coba lagi.');
    }
  }

  Future<void> _onToggleSpeaker() async {
    if (!_engineReady) return;
    _revealControls();

    final next = !_speakerOn;
    setState(() {
      _speakerOn = next;
    });

    try {
      await _engine.setEnableSpeakerphone(next);
    } catch (error) {
      debugPrint('[Agora] gagal mengubah speaker: $error');
      if (!mounted) return;
      setState(() {
        _speakerOn = !next;
      });
      _showSnack('Tidak bisa mengubah speaker. Coba lagi.');
    }
  }

  Future<void> _toggleFullscreen() async {
    _revealControls();

    if (!isWebFullscreenSupported) {
      _showSnack('Layar penuh tersedia di versi web.');
      return;
    }

    await toggleWebFullscreen();
  }

  Future<void> _onHangup() async {
    if (_confirmExitOpen || _leaving) return;

    _confirmExitOpen = true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: NeoBox(
              shadowOffset: 6,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.alert,
                          border: Border.all(color: AppColors.black, width: 2),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.call_end, size: 18),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('KELUAR KELAS?', style: AppText.headlineMd),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Video dan suara kamu akan berhenti. Kamu bisa masuk '
                    'lagi selama waktu sesi masih tersedia.',
                    style: AppText.bodyMd,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: NeoBox(
                          shadowOffset: 4,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          onTap: () => Navigator.of(dialogContext).pop(false),
                          child: Center(
                            child: Text('BATAL', style: AppText.labelLg),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: NeoBox(
                          color: AppColors.alert,
                          shadowOffset: 4,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          onTap: () => Navigator.of(dialogContext).pop(true),
                          child: Center(
                            child: Text(
                              'KELUAR',
                              style: AppText.labelLg.copyWith(
                                color: AppColors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    _confirmExitOpen = false;
    _refreshAutoHide();

    if (confirmed != true || !mounted) return;

    _leaving = true;
    await exitWebFullscreen();
    if (!mounted) return;
    context.pop();
  }

  bool get _wideLayout {
    if (!mounted) return false;
    return MediaQuery.sizeOf(context).width >= 900;
  }

  /// Panel samping desktop sengaja TIDAK masuk ke sini: panel Peserta/Chat
  /// yang selalu terbuka tidak boleh menahan auto-hide. Yang menahan hanya
  /// input chat yang sedang fokus, dialog/bottom sheet, atau mode kunci.
  bool get _autoHideBlocked =>
      _controlsPinned ||
      _isTyping ||
      _confirmExitOpen ||
      _participantsSheetOpen ||
      (!_wideLayout && _chatOpen);

  bool get _showReconnectBanner =>
      _reconnecting ||
      _connectionState == ConnectionStateType.connectionStateReconnecting ||
      _connectionState == ConnectionStateType.connectionStateFailed;

  void _scheduleControlsAutoHide() {
    _controlsHideTimer?.cancel();

    if (_disposed || !mounted || _initializing) return;
    if (_autoHideBlocked || _controlsManuallyHidden) return;

    _controlsHideTimer = Timer(_controlsAutoHideDelay, () {
      if (_disposed || !mounted || _initializing) return;
      if (_autoHideBlocked || _controlsManuallyHidden) return;
      setState(() {
        _controlsVisible = false;
        _controlsManuallyHidden = false;
      });
    });
  }

  /// Dipanggil HANYA dari interaksi pengguna (pointer, hover, tap, keyboard).
  /// Callback Agora/polling/rebuild tidak boleh memanggil ini.
  void _handleUserActivity() {
    if (_disposed || !mounted || _initializing) return;
    if (_controlsManuallyHidden || _controlsPinned) return;

    if (!_controlsVisible) {
      setState(() {
        _controlsVisible = true;
      });
    }
    _scheduleControlsAutoHide();
  }

  void _revealControls() => _handleUserActivity();

  /// Setelah panel/sheet ditutup atau tab diganti: jadwalkan ulang auto-hide
  /// tanpa memaksa bar muncul (kecuali memang sedang dikunci tampil).
  void _refreshAutoHide() {
    if (_disposed || !mounted) return;

    if (_controlsPinned) {
      if (!_controlsVisible) {
        setState(() {
          _controlsVisible = true;
        });
      }
      return;
    }

    if (_controlsManuallyHidden) return;
    _scheduleControlsAutoHide();
  }

  void _handleFocusChange() {
    if (_disposed || !mounted || _initializing) return;

    if (_autoHideBlocked) {
      _controlsHideTimer?.cancel();
    } else if (!_controlsManuallyHidden) {
      _scheduleControlsAutoHide();
    }
  }

  /// Handle manual: sembunyikan/tampilkan tanpa memedulikan timer. Sembunyi
  /// manual hanya bisa dibuka lagi lewat handle ini.
  void _handleControlsHandleTap() {
    if (_disposed || !mounted || _initializing) return;

    if (_controlsPinned) {
      if (!_controlsVisible) {
        setState(() {
          _controlsVisible = true;
        });
      }
      return;
    }

    _controlsHideTimer?.cancel();
    setState(() {
      if (_controlsVisible) {
        _controlsVisible = false;
        _controlsManuallyHidden = true;
      } else {
        _controlsVisible = true;
        _controlsManuallyHidden = false;
      }
    });

    if (_controlsVisible) {
      _scheduleControlsAutoHide();
    }
  }

  /// Toggle dari ketukan area video / shortcut K. Tidak menandai sembunyi
  /// manual, jadi interaksi berikutnya tetap bisa memunculkan bar kembali.
  void _toggleControlsByGesture() {
    if (_disposed || !mounted || _initializing) return;
    if (_controlsManuallyHidden || _controlsPinned) return;

    _controlsHideTimer?.cancel();
    if (_controlsVisible) {
      setState(() {
        _controlsVisible = false;
      });
      return;
    }

    _handleUserActivity();
  }

  void _toggleControlsPinned() {
    if (_disposed || !mounted) return;

    _controlsHideTimer?.cancel();
    setState(() {
      _controlsPinned = !_controlsPinned;
      if (_controlsPinned) {
        _controlsVisible = true;
        _controlsManuallyHidden = false;
      }
    });

    if (!_controlsPinned) {
      _scheduleControlsAutoHide();
    }
  }

  void _toggleFocusMode() {
    _revealControls();
    setState(() {
      _focusMode = !_focusMode;
      if (_focusMode && _wideLayout) {
        _sidebarOpen = false;
        _chatOpen = false;
      }
    });
    _refreshAutoHide();
  }

  void _togglePin(int uid) {
    _revealControls();
    setState(() {
      _pinnedUid = _pinnedUid == uid ? null : uid;
    });
  }

  LiveParticipant? get _stageParticipant {
    final pinned = _pinnedUid;
    if (pinned == null) return _tutor;

    for (final participant in _allParticipants()) {
      if (participant.id == pinned) return participant;
    }

    return _tutor;
  }

  QualityType _worseQuality(QualityType a, QualityType b) {
    if (a == QualityType.qualityUnknown) return b;
    if (b == QualityType.qualityUnknown) return a;
    return a.index >= b.index ? a : b;
  }

  void _startSessionTimer() {
    _sessionTimer?.cancel();
    if (_sessionEndsAt == null) return;

    _sessionTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _handleSessionTick();
    });
    _handleSessionTick();
  }

  void _handleSessionTick() {
    if (_disposed || !mounted) return;

    final endsAt = _sessionEndsAt;
    if (endsAt == null) return;

    final remaining = endsAt.difference(DateTime.now());

    if (remaining <= Duration.zero) {
      _sessionTimer?.cancel();
      if (!_sessionEndedShown) {
        _sessionEndedShown = true;
        _showSnack('Waktu sesi telah berakhir.');
      }
    } else if (remaining <= _sessionWarningThreshold && !_sessionWarningShown) {
      _sessionWarningShown = true;
      _showSnack('Sesi akan berakhir dalam 5 menit.');
    }

    setState(() {});
  }

  String _remainingLabel() {
    final endsAt = _sessionEndsAt;
    if (endsAt == null) return '--:--';

    final remaining = endsAt.difference(DateTime.now());
    if (remaining <= Duration.zero) return '00:00';

    final totalSeconds = remaining.inSeconds;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;

    if (hours > 0) {
      return '${hours}J ${minutes.toString().padLeft(2, '0')}M';
    }

    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  bool get _sessionUrgent {
    final endsAt = _sessionEndsAt;
    if (endsAt == null) return false;
    return endsAt.difference(DateTime.now()) <= _sessionWarningThreshold;
  }

  Future<void> _attemptRejoin() async {
    if (_disposed ||
        !mounted ||
        _leaving ||
        _initializing ||
        !_engineReady ||
        _rejoinInFlight) {
      return;
    }

    _rejoinTimer?.cancel();
    _rejoinInFlight = true;

    if (!_reconnecting && mounted) {
      setState(() {
        _reconnecting = true;
      });
    }

    final attempt = ++_rejoinAttempts;

    try {
      // SDK berhenti mencoba setelah state failed. Bersihkan channel dulu
      // lalu join ulang memakai token baru dari server.
      try {
        await _engine.leaveChannel();
      } catch (error) {
        debugPrint('[Agora] leaveChannel saat rejoin dilewati: $error');
      }

      final credentials = await ref
          .read(liveClassRepositoryProvider)
          .videoToken(widget.sessionId);

      if (_disposed || !mounted || _leaving || !_engineReady) return;

      _channelName = credentials.channelName;
      _tutor = credentials.tutor;
      _students = credentials.students;
      _sessionEndsAt = credentials.sessionEndsAt ?? _sessionEndsAt;
      if (!(_sessionTimer?.isActive ?? false)) {
        _startSessionTimer();
      }

      await _engine.joinChannel(
        token: credentials.token,
        channelId: credentials.channelName,
        uid: credentials.uid,
        options: const ChannelMediaOptions(
          autoSubscribeAudio: true,
          autoSubscribeVideo: true,
          publishCameraTrack: true,
          publishMicrophoneTrack: true,
        ),
      );

      _rejoinInFlight = false;
      _scheduleRemoteVideoSync();
      return;
    } catch (error) {
      debugPrint('[Agora] rejoin otomatis gagal: $error');
      _rejoinInFlight = false;
      if (_disposed || !mounted || _leaving) return;

      if (attempt >= _maxRejoinAttempts) {
        setState(() {
          _reconnecting = false;
        });
        _showSnack('Koneksi terputus. Periksa jaringan lalu coba lagi.');
        return;
      }

      final seconds = (1 << attempt).clamp(2, 30);
      _rejoinTimer = Timer(Duration(seconds: seconds), () {
        unawaited(_attemptRejoin());
      });
    } finally {
      _rejoinInFlight = false;
    }
  }

  Future<void> _retryRejoinNow() async {
    _rejoinAttempts = 0;
    _rejoinTimer?.cancel();
    _rejoinInFlight = false;
    await _attemptRejoin();
  }

  bool get _isTyping {
    final focus = FocusManager.instance.primaryFocus;
    final focusContext = focus?.context;
    if (focusContext == null) return false;
    if (focusContext.widget is EditableText) return true;
    return focusContext.findAncestorStateOfType<EditableTextState>() != null;
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || _confirmExitOpen) {
      return KeyEventResult.ignored;
    }

    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.escape) {
      unawaited(_handleEscape());
      return KeyEventResult.handled;
    }

    if (_isTyping) return KeyEventResult.ignored;

    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isMetaPressed) {
      return KeyEventResult.ignored;
    }

    if (key == LogicalKeyboardKey.keyM) {
      _onToggleMute();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyV) {
      _onToggleCam();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyH) {
      unawaited(_onToggleHand());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyC) {
      unawaited(_openChat());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyF) {
      unawaited(_toggleFullscreen());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyK) {
      _toggleControlsByGesture();
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  Future<void> _handleEscape() async {
    if (isWebFullscreenActive) {
      await exitWebFullscreen();
      return;
    }

    if (_chatOpen) {
      if (_wideLayout) {
        _toggleSidebar();
      } else {
        setState(() {
          _chatOpen = false;
        });
        _refreshAutoHide();
      }
      return;
    }

    if (_pinnedUid != null) {
      setState(() {
        _pinnedUid = null;
      });
      return;
    }

    if (_wideLayout && _sidebarOpen) {
      _toggleSidebar();
    }
  }

  _RemoteUserState _remoteUserFor(int uid) {
    return _remoteUsers.putIfAbsent(
      uid,
      () => _RemoteUserState(
        // Remote yang baru bergabung diasumsikan mengirim kamera. Status
        // sebenarnya akan dikoreksi oleh event mute/state dari SDK.
        videoOn: true,
        // Siswa masuk dengan mic mati, tutor dengan mic menyala.
        audioOn: uid == _tutor?.id,
      ),
    );
  }

  Future<void> _ensureRemoteSubscribed(int uid) async {
    if (!_engineReady || uid <= 0) return;

    try {
      await _engine.muteRemoteVideoStream(uid: uid, mute: false);
      await _engine.muteRemoteAudioStream(uid: uid, mute: false);
    } catch (error) {
      debugPrint('[Agora] gagal subscribe ulang uid=$uid: $error');
    }
  }

  /// Pastikan elemen video web benar-benar diputar dan seluruh peserta yang
  /// sudah ada di room ikut di-subscribe ulang setelah user baru bergabung.
  void _scheduleRemoteVideoSync() {
    _videoSyncTimers
      ..forEach((timer) => timer.cancel())
      ..clear();

    const delays = [
      Duration.zero,
      Duration(milliseconds: 300),
      Duration(milliseconds: 1000),
      Duration(milliseconds: 2500),
    ];

    for (final delay in delays) {
      _videoSyncTimers.add(
        Timer(delay, () {
          if (_disposed || !mounted) return;

          ensureWebVideoPlayback();

          // Iterasi seluruh peserta yang dikenal (bukan hanya yang sudah
          // memicu event) agar track remote yang datang lebih dulu tetap
          // ter-subscribe, termasuk saat renderer dipasang sebelum join.
          final knownUids = <int>{
            ..._remoteUsers.keys,
            if (_tutor != null) _tutor!.id,
            ..._students.map((student) => student.id),
          }..remove(_localUid);

          for (final uid in knownUids) {
            if (uid <= 0) continue;
            unawaited(_ensureRemoteSubscribed(uid));
          }
        }),
      );
    }
  }

  VideoViewController _controllerFor(int uid) {
    final key = uid == 0 ? 'local' : 'remote-$uid';

    return _videoControllers.putIfAbsent(key, () {
      final canvas = VideoCanvas(
        uid: uid,
        // Cover: video memenuhi area panggung tanpa ruang hitam di pinggir.
        renderMode: RenderModeType.renderModeHidden,
      );

      if (uid == 0) {
        return VideoViewController(rtcEngine: _engine, canvas: canvas);
      }

      return VideoViewController.remote(
        rtcEngine: _engine,
        canvas: canvas,
        connection: RtcConnection(channelId: _channelName),
      );
    });
  }

  void _disposeVideoControllers() {
    final controllers = _videoControllers.values.toList(growable: false);
    _videoControllers.clear();
    for (final controller in controllers) {
      unawaited(controller.dispose());
    }
  }

  void _handleAudioVolume(List<AudioVolumeInfo> speakers) {
    final speakingRemote = <int>{};
    var localSpeaking = false;

    for (final info in speakers) {
      final uid = info.uid;
      final volume = info.volume ?? 0;

      if (uid == null || volume <= 5) continue;

      if (uid == 0) {
        localSpeaking = true;
      } else {
        speakingRemote.add(uid);
      }
    }

    if (_muted) {
      localSpeaking = false;
    }

    var changed = localSpeaking != _localSpeaking;
    _localSpeaking = localSpeaking;

    for (final entry in _remoteUsers.entries) {
      final next = speakingRemote.contains(entry.key);
      if (entry.value.speaking != next) {
        entry.value.speaking = next;
        changed = true;
      }
    }

    if (changed && mounted) {
      setState(() {});
    }
  }

  void _startChatPolling() {
    _chatPollTimer?.cancel();
    _chatPollFailures = 0;
    _scheduleChatPoll(Duration.zero);
  }

  void _scheduleChatPoll(Duration delay) {
    _chatPollTimer?.cancel();

    if (_disposed || !mounted) return;

    _chatPollTimer = Timer(delay, _pollChat);
  }

  Future<void> _pollChat() async {
    if (_disposed || !mounted) return;

    try {
      final snapshot = await ref
          .read(liveClassRepositoryProvider)
          .messages(widget.sessionId, afterId: _lastEventId);

      if (_disposed || !mounted) return;

      _applySnapshot(snapshot);
      _chatPollFailures = 0;
      _scheduleChatPoll(_chatPollInterval);
    } catch (error) {
      if (_disposed || !mounted) return;
      debugPrint('[LiveClass] polling chat gagal: $error');

      _chatPollFailures++;
      final step = (_chatPollFailures - 1).clamp(0, 4).toInt();
      final seconds = (3 * (1 << step)).clamp(3, 30).toInt();
      _scheduleChatPoll(Duration(seconds: seconds));
    }
  }

  void _applySnapshot(LiveClassSnapshot snapshot) {
    final current = _chatMessages.value;
    final next = <_ChatMessage>[...current];
    final knownIds = current
        .where((message) => message.id != null)
        .map((message) => message.id!)
        .toSet();

    var added = 0;
    var unreadAdded = 0;

    for (final message in snapshot.messages) {
      if (!knownIds.add(message.id)) continue;

      if (message.userId == _localUid) {
        final pendingIndex = next.indexWhere(
          (local) =>
              local.status == _ChatStatus.pending &&
              local.senderUid == message.userId &&
              local.text == message.body,
        );

        if (pendingIndex != -1) {
          next.removeAt(pendingIndex);
        }
      }

      next.add(
        _ChatMessage(
          id: message.id,
          localId: message.id,
          senderUid: message.userId,
          senderName: message.userId == _localUid ? 'Kamu' : message.name,
          senderAvatarUrl: message.avatarUrl ?? _avatarUrlFor(message.userId),
          text: message.body,
          sentAt: message.createdAt.toLocal(),
        ),
      );

      added++;
      if (!_chatOpen && message.userId != _localUid) {
        unreadAdded++;
      }
    }

    final nextHands = Set<int>.from(snapshot.raisedHands);
    if (_handBusy && _localUid != null) {
      if (_handRaised) {
        nextHands.add(_localUid!);
      } else {
        nextHands.remove(_localUid);
      }
    }

    final handsChanged = !setEquals(_raisedHands.value, nextHands);
    final ownRaised = _handBusy ? _handRaised : nextHands.contains(_localUid);

    if (handsChanged) {
      _raisedHands.value = nextHands;
    }

    if (added > 0) {
      _chatMessages.value = next;
    }

    if (snapshot.latestId > _lastEventId) {
      _lastEventId = snapshot.latestId;
    }

    if (unreadAdded > 0 || ownRaised != _handRaised || handsChanged) {
      setState(() {
        _unreadChat += unreadAdded;
        _handRaised = ownRaised;
      });
    }
  }

  Future<String?> _sendChat(String rawText) async {
    final text = rawText.trim();

    if (text.isEmpty) {
      return 'Pesan tidak boleh kosong.';
    }

    if (text.length > _maxChatLength) {
      return 'Pesan maksimal $_maxChatLength karakter.';
    }

    final localUid = _localUid;

    if (localUid == null) {
      return 'Kamu belum terhubung.';
    }

    final localId = _nextLocalChatId--;

    _chatMessages.value = [
      ..._chatMessages.value,
      _ChatMessage(
        localId: localId,
        senderUid: localUid,
        senderName: 'Kamu',
        senderAvatarUrl: _avatarUrlFor(localUid),
        text: text,
        sentAt: DateTime.now(),
        status: _ChatStatus.pending,
      ),
    ];

    unawaited(_deliverChat(localId, text));

    return null;
  }

  Future<void> _deliverChat(int localId, String text) async {
    try {
      final sent = await ref
          .read(liveClassRepositoryProvider)
          .sendMessage(widget.sessionId, text);

      if (_disposed || !mounted) return;

      _applySent(localId, sent);
    } catch (error) {
      debugPrint('[LiveClass] gagal mengirim chat: $error');

      if (_disposed || !mounted) return;

      _updateChat(
        localId,
        (message) => message.copyWith(status: _ChatStatus.failed),
      );
    }
  }

  void _applySent(int localId, LiveChatMessage sent) {
    final list = <_ChatMessage>[..._chatMessages.value];
    final index = list.indexWhere((message) => message.localId == localId);

    if (index == -1) return;

    if (list.any((message) => message.id == sent.id)) {
      list.removeAt(index);
    } else {
      list[index] = _ChatMessage(
        id: sent.id,
        localId: localId,
        senderUid: sent.userId,
        senderName: 'Kamu',
        senderAvatarUrl: sent.avatarUrl ?? _avatarUrlFor(sent.userId),
        text: sent.body,
        sentAt: sent.createdAt.toLocal(),
      );
    }

    _chatMessages.value = list;
  }

  void _updateChat(
    int localId,
    _ChatMessage Function(_ChatMessage message) update,
  ) {
    final list = <_ChatMessage>[..._chatMessages.value];
    final index = list.indexWhere((message) => message.localId == localId);

    if (index == -1) return;

    list[index] = update(list[index]);
    _chatMessages.value = list;
  }

  void _retryChat(_ChatMessage message) {
    if (message.status != _ChatStatus.failed) return;

    _updateChat(
      message.localId,
      (local) => local.copyWith(status: _ChatStatus.pending),
    );
    unawaited(_deliverChat(message.localId, message.text));
  }

  Future<void> _onToggleHand() async {
    _revealControls();
    final localUid = _localUid;
    if (localUid == null || _handBusy) return;

    final next = !_handRaised;

    setState(() {
      _handBusy = true;
      _handRaised = next;
      _setRaisedHand(localUid, next);
    });

    try {
      final result = await ref
          .read(liveClassRepositoryProvider)
          .setHand(widget.sessionId, next);

      if (_disposed || !mounted) return;

      setState(() {
        _handBusy = false;
        _handRaised = result.raised;
        _raisedHands.value = result.raisedHands;
      });
    } catch (error) {
      debugPrint('[LiveClass] gagal mengubah status tangan: $error');

      if (_disposed || !mounted) return;

      setState(() {
        _handBusy = false;
        _handRaised = !next;
        _setRaisedHand(localUid, !next);
      });
      _showSnack('Gagal mengubah status tangan. Coba lagi.');
    }
  }

  void _setRaisedHand(int uid, bool raised) {
    final current = _raisedHands.value;
    final next = Set<int>.from(current);

    if (raised) {
      next.add(uid);
    } else {
      next.remove(uid);
    }

    if (!setEquals(next, current)) {
      _raisedHands.value = next;
    }
  }

  String? _avatarUrlFor(int uid) {
    final tutor = _tutor;
    if (tutor != null && tutor.id == uid) return tutor.avatarUrl;

    for (final student in _students) {
      if (student.id == uid) return student.avatarUrl;
    }

    return null;
  }

  String _displayNameFor(int uid) {
    if (uid == _localUid) return 'Kamu';

    final tutor = _tutor;
    if (tutor != null && tutor.id == uid) return tutor.name;

    for (final student in _students) {
      if (student.id == uid) return student.name;
    }

    return 'Peserta';
  }

  void _showSnack(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: AppText.bodyMd.copyWith(color: AppColors.white),
          ),
          backgroundColor: AppColors.black,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _openChat() async {
    _revealControls();

    if (_wideLayout) {
      setState(() {
        _sidebarOpen = true;
        _sidebarTab = 1;
        _chatOpen = true;
        _unreadChat = 0;
      });
      _refreshAutoHide();
      return;
    }

    setState(() {
      _chatOpen = true;
      _unreadChat = 0;
    });
    _refreshAutoHide();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return _ChatSheet(
          messages: _chatMessages,
          localUid: _localUid,
          onSend: _sendChat,
          onRetry: _retryChat,
        );
      },
    );

    if (!mounted) return;

    setState(() {
      _chatOpen = false;
    });
    _refreshAutoHide();
    _scheduleChatPoll(Duration.zero);
  }

  void _toggleSidebar() {
    setState(() {
      _sidebarOpen = !_sidebarOpen;
      if (!_sidebarOpen) {
        _chatOpen = false;
      } else if (_sidebarTab == 1) {
        _chatOpen = true;
      }
    });
    _refreshAutoHide();
  }

  void _selectSidebarTab(int tab) {
    setState(() {
      _sidebarTab = tab;
      _chatOpen = tab == 1;
      if (tab == 1) {
        _unreadChat = 0;
      }
    });
    _refreshAutoHide();
    if (tab == 1) {
      _scheduleChatPoll(Duration.zero);
    }
  }

  List<LiveParticipant> _allParticipants() {
    final tutor = _tutor;
    if (tutor == null) return const [];
    return [tutor, ..._students];
  }

  List<LiveParticipant> _tileParticipants({bool includeSelf = true}) {
    final localUid = _localUid;
    if (localUid == null || _tutor == null) return const [];

    final result = <LiveParticipant>[];

    // Tutor selalu tampil di panggung, jadi tidak diulang di daftar tile
    // supaya satu renderer video tidak terpasang dua kali.
    if (includeSelf && !_isTutor) {
      result.add(
        _students.firstWhere(
          (student) => student.id == localUid,
          orElse: () => LiveParticipant(id: localUid, name: 'Kamu'),
        ),
      );
    }

    for (final student in _students) {
      if (student.id == localUid) continue;
      // Tetap tampilkan semua peserta agar renderer remote sudah terpasang
      // sebelum track video mereka datang (menghindari race condition).
      result.add(student);
    }

    return result.take(8).toList(growable: false);
  }

  _ParticipantState _stateFor(int uid) {
    if (uid == _localUid) {
      return _ParticipantState(
        joined: _localUserJoined,
        audioOn: !_muted,
        videoOn: !_camOff,
        speaking: _localSpeaking,
      );
    }

    final remote = _remoteUsers[uid];
    if (remote == null) {
      return const _ParticipantState();
    }

    return _ParticipantState(
      joined: true,
      audioOn: remote.audioOn,
      videoOn: remote.videoOn,
      speaking: remote.speaking,
    );
  }

  @override
  Widget build(BuildContext context) {
    final screen = Scaffold(
      backgroundColor: AppColors.black,
      body: SafeArea(
        child: _errorMessage != null
            ? _buildErrorState()
            : _initializing
            ? _buildLoadingState()
            : LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth >= 900;

                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: _buildStageArea(wide: isWide)),
                      if (isWide && _sidebarOpen) ...[
                        const SizedBox(width: 12),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(0, 12, 12, 12),
                          child: SizedBox(width: 320, child: _buildSidebar()),
                        ),
                      ],
                    ],
                  );
                },
              ),
      ),
    );

    if (!_isDesktopPlatform) return screen;

    return Focus(autofocus: true, onKeyEvent: _handleKeyEvent, child: screen);
  }

  Widget _buildStageArea({required bool wide}) {
    final participant = _stageParticipant;
    final tiles = _tileParticipants();
    final state = participant == null ? null : _stateFor(participant.id);
    final speaking = state?.speaking ?? false;
    final stageIsTutor = participant != null && participant.id == _tutor?.id;
    final stageIsSelf = participant != null && participant.id == _localUid;
    final showSelfPreview =
        wide &&
        !_focusMode &&
        !_isTutor &&
        _localUid != null &&
        _pinnedUid != _localUid;

    return LayoutBuilder(
      builder: (context, constraints) {
        final short = constraints.maxHeight < 520;
        // Badge debug global ada di pojok kiri atas; beri ruang agar tidak
        // menutupi top bar maupun indikator status saat kontrol disembunyikan.
        final debugTopInset = kDebugMode ? 36.0 : 0.0;

        return Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: Listener(
                behavior: HitTestBehavior.translucent,
                onPointerDown: (_) {
                  // Retry autoplay video web setelah interaksi pengguna.
                  ensureWebVideoPlayback();
                  // Di mobile, ketukan video ditangani GestureDetector agar
                  // bisa toggle. Jangan reveal di pointer-down supaya tap
                  // pertama saat bar tersembunyi tidak langsung
                  // menyembunyikannya lagi.
                  if (!_isMobilePlatform) _handleUserActivity();
                },
                child: MouseRegion(
                  onHover: (_) => _handleUserActivity(),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _isMobilePlatform ? _toggleControlsByGesture : null,
                    child: _buildStage(),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 12 + debugTopInset,
              left: 12,
              right: 12,
              child: Column(
                children: [
                  AnimatedSlide(
                    offset: _controlsVisible
                        ? Offset.zero
                        : const Offset(0, -1.2),
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOut,
                    child: AnimatedOpacity(
                      opacity: _controlsVisible ? 1 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: IgnorePointer(
                        ignoring: !_controlsVisible,
                        child: MouseRegion(
                          onHover: (_) => _handleUserActivity(),
                          child: _buildTopBar(wide: wide),
                        ),
                      ),
                    ),
                  ),
                  if (_showReconnectBanner) ...[
                    const SizedBox(height: 8),
                    _buildReconnectBanner(),
                  ],
                  if (_agoraError != null) ...[
                    const SizedBox(height: 8),
                    _buildAgoraErrorBanner(),
                  ],
                ],
              ),
            ),
            AnimatedOpacity(
              opacity: _controlsVisible ? 0 : 1,
              duration: const Duration(milliseconds: 200),
              child: IgnorePointer(
                ignoring: _controlsVisible,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      12,
                      12 + debugTopInset,
                      12,
                      12,
                    ),
                    child: _buildHiddenStatusIndicator(),
                  ),
                ),
              ),
            ),
            if (participant != null)
              Positioned(
                left: 12,
                right: 12,
                bottom: short ? 76 : 96,
                child: Row(
                  children: [
                    Flexible(
                      child: _nameBadge(
                        stageIsSelf ? 'Kamu' : participant.name,
                        audioOn: state?.audioOn ?? false,
                        isTutor: stageIsTutor,
                        isSelf: stageIsSelf,
                      ),
                    ),
                    if (_pinnedUid != null) ...[
                      const SizedBox(width: 8),
                      Tooltip(
                        message: 'Kembali ke tutor',
                        child: GestureDetector(
                          onTap: () => _togglePin(_pinnedUid!),
                          child: _badge('PIN', color: AppColors.primary),
                        ),
                      ),
                    ],
                    if (speaking) ...[
                      const SizedBox(width: 8),
                      _badge('BICARA', color: AppColors.success),
                    ],
                  ],
                ),
              ),
            if (showSelfPreview)
              Positioned(
                top: (short ? 66 : 72) + debugTopInset,
                right: 12,
                width: short ? 104 : 128,
                height: short ? 68 : 84,
                child: _buildSelfPreview(),
              ),
            if (!_focusMode && !wide && tiles.isNotEmpty)
              Positioned(
                left: 12,
                right: 12,
                bottom: short ? 108 : 148,
                child: SizedBox(
                  height: short ? 64 : 76,
                  child: _buildMiniTileStrip(tiles),
                ),
              ),
            Positioned(
              left: 12,
              right: 12,
              bottom: short ? 8 : 12,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: AnimatedSlide(
                    offset: _controlsVisible
                        ? Offset.zero
                        : const Offset(0, 0.6),
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOut,
                    child: AnimatedOpacity(
                      opacity: _controlsVisible ? 1 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: IgnorePointer(
                        ignoring: !_controlsVisible,
                        child: MouseRegion(
                          onHover: (_) => _handleUserActivity(),
                          child: _buildControls(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // Handle manual yang selalu terlihat. Saat bar tampil ia
            // duduk tepat di atas bar; saat tersembunyi menjadi pil
            // kecil di tepi bawah.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: AnimatedPadding(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                padding: EdgeInsets.only(
                  bottom: _controlsVisible
                      ? (short ? 70 : 74)
                      : (short ? 2 : 6),
                ),
                child: Center(child: _buildControlsHandle()),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSelfPreview() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.black,
        border: Border.all(color: AppColors.black, width: 3),
        borderRadius: BorderRadius.circular(4),
        boxShadow: const [
          BoxShadow(color: AppColors.black, offset: Offset(4, 4)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(2),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _buildVideoView(uid: 0),
            if (_camOff)
              Container(
                color: AppColors.black,
                child: const Center(
                  child: Icon(
                    Icons.videocam_off,
                    color: AppColors.white,
                    size: 24,
                  ),
                ),
              ),
            Positioned(
              left: 4,
              bottom: 4,
              child: _statusBadge(
                icon: _muted ? Icons.mic_off : Icons.mic,
                active: !_muted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSidebar() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        border: Border.all(color: AppColors.black, width: 3),
        borderRadius: BorderRadius.circular(4),
        boxShadow: const [
          BoxShadow(color: AppColors.black, offset: Offset(4, 4)),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: AppColors.black, width: 3),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _sidebarTabButton(
                    label: 'PESERTA',
                    icon: Icons.group,
                    index: 0,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _sidebarTabButton(
                    label: 'CHAT',
                    icon: Icons.chat,
                    index: 1,
                    badgeCount: _chatOpen ? 0 : _unreadChat,
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Tutup panel',
                  onPressed: _toggleSidebar,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: _sidebarTab == 0
                  ? _buildParticipantPanelBody(
                      showHeader: false,
                      showVideoTiles: !_focusMode,
                    )
                  : _ChatConversation(
                      messages: _chatMessages,
                      localUid: _localUid,
                      onSend: _sendChat,
                      onRetry: _retryChat,
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sidebarTabButton({
    required String label,
    required IconData icon,
    required int index,
    int badgeCount = 0,
  }) {
    final active = _sidebarTab == index;

    return GestureDetector(
      onTap: () => _selectSidebarTab(index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: active ? AppColors.primary : AppColors.white,
          border: Border.all(color: AppColors.black, width: 2),
          borderRadius: BorderRadius.circular(4),
          boxShadow: active
              ? const [BoxShadow(color: AppColors.black, offset: Offset(2, 2))]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 14,
              color: active ? AppColors.white : AppColors.black,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: AppText.labelSm.copyWith(
                color: active ? AppColors.white : AppColors.black,
              ),
            ),
            if (badgeCount > 0) ...[
              const SizedBox(width: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: AppColors.alert,
                  border: Border.all(color: AppColors.black, width: 1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badgeCount > 99 ? '99+' : '$badgeCount',
                  style: AppText.labelSm.copyWith(
                    color: AppColors.white,
                    fontSize: 8,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar({required bool wide}) {
    final total = (_tutor == null ? 0 : 1) + _students.length;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.white,
        border: Border.all(color: AppColors.black, width: 3),
        borderRadius: BorderRadius.circular(4),
        boxShadow: const [
          BoxShadow(color: AppColors.black, offset: Offset(4, 4)),
        ],
      ),
      child: Row(
        children: [
          _topBarChip(
            text: 'LIVE',
            color: AppColors.alert,
            textColor: AppColors.white,
          ),
          if (wide) ...[
            const SizedBox(width: 6),
            _topBarChip(
              text: 'AJARIN.ID',
              color: AppColors.primary,
              textColor: AppColors.white,
            ),
          ],
          const SizedBox(width: 6),
          _buildSessionChip(),
          const SizedBox(width: 6),
          _buildNetworkQualityChip(),
          if (wide) ...[
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Kelas Interaktif',
                style: AppText.headlineMd,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ] else
            const Spacer(),
          if (_raisedHands.value.isNotEmpty) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.success,
                border: Border.all(color: AppColors.black, width: 2),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.pan_tool, size: 12),
                  const SizedBox(width: 4),
                  Text('${_raisedHands.value.length}', style: AppText.labelSm),
                ],
              ),
            ),
          ],
          const SizedBox(width: 6),
          GestureDetector(
            onTap: () {
              _revealControls();
              if (wide) {
                _selectSidebarTab(0);
                if (!_sidebarOpen) {
                  setState(() => _sidebarOpen = true);
                }
                _refreshAutoHide();
              } else {
                unawaited(_showParticipantsSheet());
              }
            },
            child: Tooltip(
              message: 'Lihat peserta',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.group, color: AppColors.black, size: 20),
                  const SizedBox(width: 4),
                  Text('$total', style: AppText.labelMd),
                ],
              ),
            ),
          ),
          if (wide) ...[
            const SizedBox(width: 2),
            IconButton(
              tooltip: _sidebarOpen ? 'Sembunyikan panel' : 'Tampilkan panel',
              onPressed: _toggleSidebar,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              icon: Icon(
                _sidebarOpen ? Icons.chevron_right : Icons.chevron_left,
                color: AppColors.black,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _topBarChip({
    required String text,
    required Color color,
    required Color textColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        border: Border.all(color: AppColors.black, width: 2),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(text, style: AppText.labelSm.copyWith(color: textColor)),
    );
  }

  Widget _buildSessionChip() {
    final urgent = _sessionUrgent;
    final foreground = urgent ? AppColors.white : AppColors.black;

    return Tooltip(
      message: 'Sisa waktu sesi',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          color: urgent ? AppColors.alert : AppColors.white,
          border: Border.all(color: AppColors.black, width: 2),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              urgent ? Icons.timer : Icons.timer_outlined,
              size: 12,
              color: foreground,
            ),
            const SizedBox(width: 4),
            Text(
              'SISA ${_remainingLabel()}',
              style: AppText.labelSm.copyWith(color: foreground),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNetworkQualityChip() {
    final quality = _networkQuality;

    final (IconData icon, Color color, String label) = switch (quality) {
      QualityType.qualityExcellent || QualityType.qualityGood => (
        Icons.signal_cellular_alt,
        AppColors.success,
        'Bagus',
      ),
      QualityType.qualityPoor => (
        Icons.signal_cellular_alt_2_bar,
        AppColors.secondary,
        'Cukup',
      ),
      QualityType.qualityBad ||
      QualityType.qualityVbad ||
      QualityType.qualityDown => (
        Icons.signal_cellular_alt_1_bar,
        AppColors.alert,
        'Buruk',
      ),
      _ => (Icons.signal_cellular_0_bar, AppColors.black, 'Tidak diketahui'),
    };

    return Tooltip(
      message: 'Kualitas jaringan: $label',
      child: Semantics(
        label: 'Kualitas jaringan $label',
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: AppColors.white,
            border: Border.all(color: AppColors.black, width: 2),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Icon(icon, size: 14, color: color),
        ),
      ),
    );
  }

  Widget _buildHiddenStatusIndicator() {
    final localUid = _localUid;
    final handRaised =
        localUid != null && _raisedHands.value.contains(localUid);

    return GestureDetector(
      onTap: _revealControls,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.white,
          border: Border.all(color: AppColors.black, width: 2),
          borderRadius: BorderRadius.circular(4),
          boxShadow: const [
            BoxShadow(color: AppColors.black, offset: Offset(4, 4)),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _muted ? Icons.mic_off : Icons.mic,
              size: 16,
              color: _muted ? AppColors.alert : AppColors.black,
            ),
            const SizedBox(width: 6),
            Icon(
              _camOff ? Icons.videocam_off : Icons.videocam,
              size: 16,
              color: _camOff ? AppColors.alert : AppColors.black,
            ),
            if (handRaised) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.success,
                  border: Border.all(color: AppColors.black, width: 2),
                  borderRadius: BorderRadius.circular(2),
                ),
                child: const Icon(Icons.pan_tool, size: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildReconnectBanner() {
    final failed =
        _connectionState == ConnectionStateType.connectionStateFailed &&
        !_reconnecting;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: failed ? AppColors.alert : AppColors.secondary,
        border: Border.all(color: AppColors.black, width: 3),
        borderRadius: BorderRadius.circular(4),
        boxShadow: const [
          BoxShadow(color: AppColors.black, offset: Offset(4, 4)),
        ],
      ),
      child: Row(
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: failed ? AppColors.white : AppColors.black,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Menyambung ulang...',
                  style: AppText.bodyMd.copyWith(
                    fontWeight: FontWeight.w700,
                    color: failed ? AppColors.white : AppColors.black,
                  ),
                ),
                Text(
                  failed
                      ? 'Koneksi terputus. Periksa jaringanmu.'
                      : 'Jangan tutup kelas, koneksi sedang dipulihkan.',
                  style: AppText.bodySm.copyWith(
                    color: failed ? AppColors.white : AppColors.black,
                  ),
                ),
              ],
            ),
          ),
          if (failed)
            GestureDetector(
              onTap: _retryRejoinNow,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  border: Border.all(color: AppColors.black, width: 2),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text('COBA', style: AppText.labelSm),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAgoraErrorBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.alert,
        border: Border.all(color: AppColors.black, width: 3),
        borderRadius: BorderRadius.circular(4),
        boxShadow: const [
          BoxShadow(color: AppColors.black, offset: Offset(4, 4)),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: AppColors.white),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _agoraError!,
              style: AppText.bodyMd.copyWith(color: AppColors.white),
            ),
          ),
          IconButton(
            onPressed: () {
              setState(() {
                _agoraError = null;
              });
            },
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            icon: const Icon(Icons.close, color: AppColors.white, size: 18),
            tooltip: 'Tutup pesan',
          ),
        ],
      ),
    );
  }

  Widget _buildStage() {
    final participant = _stageParticipant;
    if (participant == null) {
      return const ColoredBox(color: AppColors.black);
    }

    final isTutor = participant.id == _tutor?.id;
    final isSelf = participant.id == _localUid;
    final uid = isSelf ? 0 : participant.id;
    final state = _stateFor(participant.id);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.black,
        border: Border.all(
          color: state.speaking ? AppColors.success : AppColors.black,
          width: 4,
        ),
      ),
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Renderer video dipasang lebih dulu supaya track remote yang
            // datang belakangan (khususnya di web) langsung menempel ke
            // elemen video tanpa perlu rebuild.
            _buildVideoView(uid: uid),
            if (!state.joined || !state.videoOn)
              _buildStagePlaceholder(
                participant,
                joined: state.joined,
                isTutor: isTutor,
                isSelf: isSelf,
              ),
            // Gradasi tipis agar kontrol dan label tetap terbaca di atas
            // video yang terang.
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 180,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Color(0x99000000)],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStagePlaceholder(
    LiveParticipant participant, {
    required bool joined,
    required bool isTutor,
    required bool isSelf,
  }) {
    final waitingForLocal = isSelf && !_localUserJoined;

    final String text;
    if (waitingForLocal) {
      text = 'Menghubungkan kamera...';
    } else if (joined) {
      text = isTutor
          ? 'Kamera tutor sedang mati'
          : 'Kamera ${isSelf ? 'kamu' : participant.name} sedang mati';
    } else {
      text = isTutor ? 'Menunggu tutor...' : 'Menunggu peserta...';
    }

    return Container(
      color: AppColors.black,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              UserAvatar(
                name: participant.name,
                avatarUrl: participant.avatarUrl,
                size: 72,
                backgroundColor: AppColors.white,
                textColor: AppColors.black,
              ),
              const SizedBox(height: 16),
              Text(
                text,
                style: AppText.bodyMd.copyWith(color: AppColors.white),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                isSelf ? 'Kamu' : participant.name,
                style: AppText.headlineMd.copyWith(color: AppColors.white),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMiniTileStrip(List<LiveParticipant> participants) {
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.only(right: 8, bottom: 4),
      itemCount: participants.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (context, index) {
        return SizedBox(
          width: 104,
          child: _buildParticipantTile(participants[index], compact: true),
        );
      },
    );
  }

  Widget _buildParticipantPanelBody({
    bool showHeader = true,
    bool showVideoTiles = true,
  }) {
    final participants = _allParticipants();
    final tiles = showVideoTiles
        ? _tileParticipants(includeSelf: false)
        : const <LiveParticipant>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showHeader)
          Row(
            children: [
              Text('PESERTA', style: AppText.labelLg),
              const Spacer(),
              _badge('${participants.length}', color: AppColors.secondary),
            ],
          ),
        ValueListenableBuilder<Set<int>>(
          valueListenable: _raisedHands,
          builder: (context, raised, _) {
            if (raised.isEmpty) return const SizedBox.shrink();

            return Padding(
              padding: const EdgeInsets.only(top: 8),
              child: _buildRaisedHandsBox(raised),
            );
          },
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              if (tiles.isNotEmpty) ...[
                LayoutBuilder(
                  builder: (context, constraints) {
                    final width = (constraints.maxWidth - 8) / 2;

                    return Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: tiles
                          .map(
                            (participant) => SizedBox(
                              width: width,
                              height: width * 0.86,
                              child: _buildParticipantTile(participant),
                            ),
                          )
                          .toList(),
                    );
                  },
                ),
                const SizedBox(height: 16),
              ],
              Text('DAFTAR PESERTA', style: AppText.labelMd),
              const SizedBox(height: 4),
              ...participants.map(_buildParticipantRow),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildParticipantTile(
    LiveParticipant participant, {
    bool compact = false,
  }) {
    final state = _stateFor(participant.id);
    final isSelf = participant.id == _localUid;
    final uid = isSelf ? 0 : participant.id;
    final isPinned = _pinnedUid == participant.id;
    // Tile yang sedang di-pin tidak merender video lagi supaya tidak ada dua
    // elemen video untuk uid yang sama; video utamanya ada di panggung.
    final showVideo = state.joined && state.videoOn && !isPinned;
    final handRaised = _raisedHands.value.contains(participant.id);
    final name = isSelf ? 'Kamu' : participant.name;

    return Tooltip(
      message: isPinned ? 'Kembali ke tutor' : 'Pin ke panggung',
      child: GestureDetector(
        onTap: () => _togglePin(participant.id),
        child: Container(
          key: ValueKey('participant-tile-${participant.id}'),
          decoration: BoxDecoration(
            color: AppColors.black,
            border: Border.all(
              color: isPinned
                  ? AppColors.primary
                  : state.speaking
                  ? AppColors.success
                  : AppColors.black,
              width: isPinned || state.speaking ? 3 : 2,
            ),
            borderRadius: BorderRadius.circular(4),
            boxShadow: const [
              BoxShadow(color: AppColors.black, offset: Offset(4, 4)),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Renderer selalu terpasang, avatar hanya menutupi sampai
                // track video benar-benar tersedia.
                if (!isPinned) _buildVideoView(uid: uid),
                if (!showVideo) _buildTileAvatar(participant, compact: compact),
                Positioned(
                  top: 4,
                  right: 4,
                  child: _statusBadge(
                    icon: state.audioOn ? Icons.mic : Icons.mic_off,
                    active: state.audioOn,
                  ),
                ),
                if (handRaised)
                  Positioned(
                    top: 4,
                    left: 4,
                    child: _statusBadge(
                      icon: Icons.pan_tool,
                      active: true,
                      color: AppColors.success,
                    ),
                  )
                else if (isPinned)
                  Positioned(
                    top: 4,
                    left: 4,
                    child: _statusBadge(
                      icon: Icons.push_pin,
                      active: true,
                      color: AppColors.primary,
                    ),
                  ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: compact ? 6 : 8,
                      vertical: compact ? 3 : 4,
                    ),
                    color: AppColors.white,
                    child: Text(
                      name,
                      style: AppText.labelSm.copyWith(
                        fontSize: compact ? 9 : 10,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTileAvatar(LiveParticipant participant, {bool compact = false}) {
    return Container(
      color: AppColors.secondary,
      child: Center(
        child: UserAvatar(
          name: participant.name,
          avatarUrl: participant.avatarUrl,
          size: compact ? 32 : 40,
          backgroundColor: AppColors.white,
          textColor: AppColors.black,
        ),
      ),
    );
  }

  Widget _buildRaisedHandsBox(Set<int> raised) {
    final names = raised.map(_displayNameFor).toList(growable: false);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppColors.success,
        border: Border.all(color: AppColors.black, width: 2),
        borderRadius: BorderRadius.circular(4),
        boxShadow: const [
          BoxShadow(color: AppColors.black, offset: Offset(4, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.pan_tool, size: 14),
              const SizedBox(width: 4),
              Text('TANGAN TERANGKAT', style: AppText.labelSm),
            ],
          ),
          const SizedBox(height: 4),
          Text(names.join(', '), style: AppText.bodySm),
        ],
      ),
    );
  }

  Widget _buildParticipantRow(LiveParticipant participant) {
    final state = _stateFor(participant.id);
    final isSelf = participant.id == _localUid;
    final isTutor = participant.id == _tutor?.id;
    final canOpenProfile = _isTutor && !isSelf && !isTutor;
    final handRaised = _raisedHands.value.contains(participant.id);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          UserAvatar(
            name: participant.name,
            avatarUrl: participant.avatarUrl,
            size: 28,
            backgroundColor: AppColors.white,
            textColor: AppColors.black,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: GestureDetector(
                        onTap: canOpenProfile
                            ? () => context.push('/siswa/${participant.id}')
                            : null,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                isSelf ? 'Kamu' : participant.name,
                                style: AppText.bodyMd.copyWith(
                                  decoration: canOpenProfile
                                      ? TextDecoration.underline
                                      : null,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (canOpenProfile) ...[
                              const SizedBox(width: 2),
                              const Icon(Icons.chevron_right, size: 16),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (isTutor) ...[
                      const SizedBox(width: 4),
                      Text('TUTOR', style: AppText.labelSm),
                    ],
                  ],
                ),
                Text(
                  state.joined
                      ? (state.speaking ? 'Sedang bicara' : 'Bergabung')
                      : 'Belum masuk',
                  style: AppText.bodySm.copyWith(
                    color: state.joined ? AppColors.black : AppColors.alert,
                  ),
                ),
              ],
            ),
          ),
          if (handRaised) ...[
            const Icon(Icons.pan_tool, size: 16, color: AppColors.success),
            const SizedBox(width: 8),
          ],
          Icon(
            state.audioOn ? Icons.mic : Icons.mic_off,
            size: 16,
            color: state.audioOn ? AppColors.black : AppColors.alert,
          ),
          const SizedBox(width: 8),
          Icon(
            state.videoOn ? Icons.videocam : Icons.videocam_off,
            size: 16,
            color: state.videoOn ? AppColors.black : AppColors.alert,
          ),
        ],
      ),
    );
  }

  Widget _buildControlsHandle() {
    final hidden = !_controlsVisible;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _handleControlsHandleTap,
      child: Tooltip(
        message: hidden ? 'Tampilkan kontrol' : 'Sembunyikan kontrol',
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          padding: EdgeInsets.symmetric(
            horizontal: hidden ? 16 : 22,
            vertical: hidden ? 5 : 3,
          ),
          decoration: BoxDecoration(
            color: AppColors.white,
            border: Border.all(color: AppColors.black, width: hidden ? 2 : 3),
            borderRadius: BorderRadius.circular(999),
            boxShadow: hidden
                ? const []
                : const [
                    BoxShadow(color: AppColors.black, offset: Offset(3, 3)),
                  ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                hidden ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                size: 18,
                color: AppColors.black,
              ),
              if (_controlsPinned) ...[
                const SizedBox(width: 4),
                const Icon(Icons.push_pin, size: 12, color: AppColors.black),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildControls() {
    final tooltips = _isDesktopPlatform;
    const size = 44.0;

    final buttons = <Widget>[
      _ControlButton(
        icon: _muted ? Icons.mic_off : Icons.mic,
        label: tooltips ? 'Mikrofon (M)' : 'Mikrofon',
        tooltip: tooltips ? 'Mikrofon (M)' : null,
        color: _muted ? AppColors.white : AppColors.secondary,
        size: size,
        onTap: _onToggleMute,
      ),
      _ControlButton(
        icon: _camOff ? Icons.videocam_off : Icons.videocam,
        label: tooltips ? 'Kamera (V)' : 'Kamera',
        tooltip: tooltips ? 'Kamera (V)' : null,
        color: _camOff ? AppColors.white : AppColors.secondary,
        size: size,
        onTap: _onToggleCam,
      ),
      if (_isMobilePlatform) ...[
        _ControlButton(
          icon: Icons.cameraswitch,
          label: 'Ganti kamera',
          tooltip: tooltips ? 'Ganti kamera' : null,
          color: AppColors.white,
          size: size,
          onTap: _onSwitchCamera,
        ),
        _ControlButton(
          icon: _speakerOn ? Icons.volume_up : Icons.volume_off,
          label: _speakerOn ? 'Matikan speaker' : 'Nyalakan speaker',
          tooltip: tooltips
              ? (_speakerOn ? 'Matikan speaker' : 'Nyalakan speaker')
              : null,
          color: _speakerOn ? AppColors.secondary : AppColors.white,
          size: size,
          onTap: _onToggleSpeaker,
        ),
      ],
      _ControlButton(
        icon: Icons.pan_tool,
        label: tooltips
            ? (_handRaised ? 'Turunkan tangan (H)' : 'Angkat tangan (H)')
            : (_handRaised ? 'Turunkan tangan' : 'Angkat tangan'),
        tooltip: tooltips
            ? (_handRaised ? 'Turunkan tangan (H)' : 'Angkat tangan (H)')
            : null,
        color: _handRaised ? AppColors.success : AppColors.primary,
        iconColor: AppColors.white,
        size: size,
        onTap: _onToggleHand,
      ),
      _ControlButton(
        icon: Icons.chat,
        label: tooltips ? 'Chat (C)' : 'Chat',
        tooltip: tooltips ? 'Chat (C)' : null,
        color: AppColors.white,
        size: size,
        badgeCount: _chatOpen ? 0 : _unreadChat,
        onTap: _openChat,
      ),
      _ControlButton(
        icon: _focusMode ? Icons.people_alt : Icons.people_alt_outlined,
        label: _focusMode ? 'Tampilkan peserta' : 'Sembunyikan peserta',
        tooltip: tooltips
            ? (_focusMode ? 'Tampilkan peserta' : 'Sembunyikan peserta')
            : null,
        color: _focusMode ? AppColors.secondary : AppColors.white,
        size: size,
        onTap: _toggleFocusMode,
      ),
      _ControlButton(
        icon: _controlsPinned ? Icons.push_pin : Icons.push_pin_outlined,
        label: _controlsPinned ? 'Aktifkan auto-hide' : 'Kunci tampil',
        tooltip: tooltips
            ? (_controlsPinned ? 'Aktifkan auto-hide' : 'Kunci tampil')
            : null,
        color: _controlsPinned ? AppColors.secondary : AppColors.white,
        size: size,
        onTap: _toggleControlsPinned,
      ),
      if (isWebFullscreenSupported)
        _ControlButton(
          icon: Icons.fullscreen,
          label: tooltips ? 'Layar penuh (F)' : 'Layar penuh',
          tooltip: tooltips ? 'Layar penuh (F)' : null,
          color: AppColors.white,
          size: size,
          onTap: _toggleFullscreen,
        ),
      _ControlButton(
        icon: Icons.call_end,
        label: 'Keluar',
        tooltip: tooltips ? 'Keluar kelas' : null,
        color: AppColors.alert,
        iconColor: AppColors.white,
        size: size,
        onTap: _onHangup,
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: AppColors.white,
        border: Border.all(color: AppColors.black, width: 4),
        borderRadius: BorderRadius.circular(4),
        boxShadow: const [
          BoxShadow(color: AppColors.black, offset: Offset(6, 6)),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: constraints.maxWidth),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (var index = 0; index < buttons.length; index++) ...[
                    if (index > 0) const SizedBox(width: 8),
                    buttons[index],
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildVideoView({required int uid}) {
    // Elemen <video> baru dibuat setelah frame ini. Pastikan autoplay
    // dipanggil lagi begitu elemennya benar-benar ada di DOM.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ensureWebVideoPlayback();
    });

    return AgoraVideoView(
      // Key stabil per uid + channel supaya Flutter Web tidak membongkar
      // pasang elemen video setiap kali rebuild.
      key: ValueKey(
        'agora-${uid == 0 ? 'local' : 'remote-$uid'}-${_channelName ?? ''}',
      ),
      controller: _controllerFor(uid),
    );
  }

  Widget _badge(
    String text, {
    Color color = AppColors.white,
    Color textColor = AppColors.black,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        border: Border.all(color: AppColors.black, width: 2),
        boxShadow: const [
          BoxShadow(color: AppColors.black, offset: Offset(4, 4)),
        ],
      ),
      child: Text(text, style: AppText.labelSm.copyWith(color: textColor)),
    );
  }

  Widget _nameBadge(
    String name, {
    required bool audioOn,
    required bool isTutor,
    required bool isSelf,
  }) {
    final role = isTutor ? 'TUTOR' : (isSelf ? 'KAMU' : 'PESERTA');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.white,
        border: Border.all(color: AppColors.black, width: 2),
        boxShadow: const [
          BoxShadow(color: AppColors.black, offset: Offset(4, 4)),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(role, style: AppText.labelSm),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              name,
              style: AppText.labelMd,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Icon(audioOn ? Icons.mic : Icons.mic_off, size: 14),
        ],
      ),
    );
  }

  Widget _statusBadge({
    required IconData icon,
    required bool active,
    Color? color,
  }) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: color ?? (active ? AppColors.white : AppColors.alert),
        border: Border.all(color: AppColors.black, width: 2),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Icon(icon, size: 12, color: AppColors.black),
    );
  }

  Future<void> _showParticipantsSheet() async {
    _revealControls();
    _participantsSheetOpen = true;
    _refreshAutoHide();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return SafeArea(
          child: Container(
            height: MediaQuery.of(sheetContext).size.height * 0.72,
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.white,
              border: Border.all(color: AppColors.black, width: 4),
              borderRadius: BorderRadius.circular(4),
              boxShadow: const [
                BoxShadow(color: AppColors.black, offset: Offset(6, 6)),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text('PESERTA', style: AppText.headlineMd),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => Navigator.of(sheetContext).pop(),
                      child: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: _buildParticipantPanelBody(
                    showHeader: false,
                    showVideoTiles: false,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted) return;
    _participantsSheetOpen = false;
    _refreshAutoHide();
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(color: AppColors.primary),
          const SizedBox(height: 16),
          Text(
            'Menyiapkan kelas live...',
            style: AppText.bodyMd.copyWith(color: AppColors.white),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: NeoBox(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.videocam_off, size: 40),
              const SizedBox(height: 16),
              Text('Tidak bisa masuk kelas', style: AppText.headlineMd),
              const SizedBox(height: 8),
              Text(
                _errorMessage!,
                style: AppText.bodyMd,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              NeoBox(
                color: AppColors.primary,
                onTap: _retry,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.refresh, color: AppColors.white, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      'COBA LAGI',
                      style: AppText.labelLg.copyWith(color: AppColors.white),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RemoteUserState {
  bool videoOn;
  bool audioOn;
  bool speaking = false;

  _RemoteUserState({required this.videoOn, required this.audioOn});
}

class _ParticipantState {
  final bool joined;
  final bool audioOn;
  final bool videoOn;
  final bool speaking;

  const _ParticipantState({
    this.joined = false,
    this.audioOn = false,
    this.videoOn = false,
    this.speaking = false,
  });
}

class _ControlButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? tooltip;
  final Color color;
  final Color iconColor;
  final VoidCallback onTap;
  final double size;
  final int badgeCount;

  const _ControlButton({
    required this.icon,
    required this.label,
    required this.color,
    this.tooltip,
    this.iconColor = AppColors.black,
    required this.onTap,
    this.size = 52,
    this.badgeCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    final button = Semantics(
      button: true,
      label: label,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          GestureDetector(
            onTap: onTap,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.black, width: 3),
                boxShadow: const [
                  BoxShadow(color: AppColors.black, offset: Offset(4, 4)),
                ],
              ),
              child: Icon(icon, color: iconColor, size: size * 0.44),
            ),
          ),
          if (badgeCount > 0)
            Positioned(
              top: -6,
              right: -6,
              child: Container(
                constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: AppColors.alert,
                  border: Border.all(color: AppColors.black, width: 2),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Text(
                  badgeCount > 99 ? '99+' : '$badgeCount',
                  style: AppText.labelSm.copyWith(
                    color: AppColors.white,
                    fontSize: 9,
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    final message = tooltip;
    if (message == null) return button;
    return Tooltip(message: message, child: button);
  }
}

class _ChatMessage {
  final int? id;
  final int localId;
  final int senderUid;
  final String senderName;
  final String? senderAvatarUrl;
  final String text;
  final DateTime sentAt;
  final _ChatStatus status;

  const _ChatMessage({
    this.id,
    required this.localId,
    required this.senderUid,
    required this.senderName,
    this.senderAvatarUrl,
    required this.text,
    required this.sentAt,
    this.status = _ChatStatus.sent,
  });

  _ChatMessage copyWith({_ChatStatus? status}) {
    return _ChatMessage(
      id: id,
      localId: localId,
      senderUid: senderUid,
      senderName: senderName,
      senderAvatarUrl: senderAvatarUrl,
      text: text,
      sentAt: sentAt,
      status: status ?? this.status,
    );
  }
}

class _ChatSheet extends StatelessWidget {
  final ValueNotifier<List<_ChatMessage>> messages;
  final int? localUid;
  final Future<String?> Function(String text) onSend;
  final void Function(_ChatMessage message) onRetry;

  const _ChatSheet({
    required this.messages,
    required this.localUid,
    required this.onSend,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);

    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SafeArea(
        child: Container(
          height: (media.size.height - media.viewInsets.bottom) * 0.7,
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.white,
            border: Border.all(color: AppColors.black, width: 4),
            borderRadius: BorderRadius.circular(4),
            boxShadow: const [
              BoxShadow(color: AppColors.black, offset: Offset(6, 6)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text('CHAT KELAS', style: AppText.headlineMd),
                  const Spacer(),
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: _ChatConversation(
                  messages: messages,
                  localUid: localUid,
                  onSend: onSend,
                  onRetry: onRetry,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChatConversation extends StatefulWidget {
  final ValueNotifier<List<_ChatMessage>> messages;
  final int? localUid;
  final Future<String?> Function(String text) onSend;
  final void Function(_ChatMessage message) onRetry;

  const _ChatConversation({
    required this.messages,
    required this.localUid,
    required this.onSend,
    required this.onRetry,
  });

  @override
  State<_ChatConversation> createState() => _ChatConversationState();
}

class _ChatConversationState extends State<_ChatConversation> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.messages.addListener(_onMessagesChanged);
    _scrollToBottom();
  }

  @override
  void dispose() {
    widget.messages.removeListener(_onMessagesChanged);
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onMessagesChanged() {
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
    });
  }

  Future<void> _submit() async {
    if (_sending) return;

    final text = _controller.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _sending = true;
      _error = null;
    });

    final error = await widget.onSend(text);
    if (!mounted) return;

    setState(() {
      _sending = false;
      _error = error;
    });

    if (error == null) {
      _controller.clear();
      _scrollToBottom();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ValueListenableBuilder<List<_ChatMessage>>(
            valueListenable: widget.messages,
            builder: (context, messages, _) {
              if (messages.isEmpty) {
                return Center(
                  child: Text(
                    'Belum ada pesan. Mulai percakapan dengan tutor '
                    'atau peserta lain.',
                    style: AppText.bodySm,
                    textAlign: TextAlign.center,
                  ),
                );
              }

              return ListView.builder(
                controller: _scrollController,
                itemCount: messages.length,
                itemBuilder: (context, index) {
                  return _buildMessage(messages[index]);
                },
              );
            },
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: AppText.bodySm.copyWith(color: AppColors.alert)),
        ],
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  border: Border.all(color: AppColors.black, width: 2),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: TextField(
                  controller: _controller,
                  maxLength: _maxChatLength,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _submit(),
                  style: AppText.bodyMd,
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: 'Tulis pesan...',
                    hintStyle: AppText.bodyMd.copyWith(color: Colors.black54),
                    border: InputBorder.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: _sending ? null : _submit,
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.black, width: 3),
                  boxShadow: const [
                    BoxShadow(color: AppColors.black, offset: Offset(4, 4)),
                  ],
                ),
                child: _sending
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.white,
                        ),
                      )
                    : const Icon(Icons.send, color: AppColors.white, size: 20),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMessage(_ChatMessage message) {
    final isSelf = message.senderUid == widget.localUid;
    final failed = message.status == _ChatStatus.failed;
    final pending = message.status == _ChatStatus.pending;

    final bubble = Flexible(
      child: Opacity(
        opacity: pending ? 0.65 : 1,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          constraints: const BoxConstraints(maxWidth: 240),
          decoration: BoxDecoration(
            color: isSelf ? AppColors.secondary : AppColors.white,
            border: Border.all(
              color: failed ? AppColors.alert : AppColors.black,
              width: 2,
            ),
            borderRadius: BorderRadius.circular(4),
            boxShadow: const [
              BoxShadow(color: AppColors.black, offset: Offset(4, 4)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isSelf ? 'Kamu' : message.senderName,
                style: AppText.labelSm,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Text(message.text, style: AppText.bodyMd),
              const SizedBox(height: 4),
              Text(
                pending
                    ? 'Mengirim...'
                    : failed
                    ? 'Gagal dikirim. Ketuk untuk coba lagi.'
                    : _formatTime(message.sentAt),
                style: AppText.bodySm.copyWith(
                  color: failed ? AppColors.alert : Colors.black54,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final avatar = UserAvatar(
      name: isSelf ? 'Kamu' : message.senderName,
      avatarUrl: message.senderAvatarUrl,
      size: 28,
      borderWidth: 2,
      backgroundColor: isSelf ? AppColors.primary : AppColors.secondary,
    );

    return GestureDetector(
      onTap: failed ? () => widget.onRetry(message) : null,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          mainAxisAlignment: isSelf
              ? MainAxisAlignment.end
              : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: isSelf
              ? [bubble, const SizedBox(width: 8), avatar]
              : [avatar, const SizedBox(width: 8), bubble],
        ),
      ),
    );
  }
}

String _formatTime(DateTime time) {
  final hour = time.hour.toString().padLeft(2, '0');
  final minute = time.minute.toString().padLeft(2, '0');

  return '$hour:$minute';
}
