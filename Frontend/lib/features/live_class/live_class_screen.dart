import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';
import '../../core/web/video_playback.dart';
import '../../core/widgets/user_avatar.dart';
import 'data/live_class_repository.dart';

const int _maxChatLength = 200;
const Duration _chatPollInterval = Duration(seconds: 3);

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

  @override
  void initState() {
    super.initState();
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
            setState(() {
              _localUserJoined = true;
              if (localUid != null && localUid > 0) {
                _localUid = localUid;
              }
              _agoraError = null;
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
    _chatPollTimer?.cancel();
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
    });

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

    setState(() {
      _camOff = !_camOff;
    });
    _engine.muteLocalVideoStream(_camOff);
  }

  void _onHangup() {
    context.pop();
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
    if (MediaQuery.sizeOf(context).width >= 900) {
      setState(() {
        _sidebarOpen = true;
        _sidebarTab = 1;
        _chatOpen = true;
        _unreadChat = 0;
      });
      return;
    }

    setState(() {
      _chatOpen = true;
      _unreadChat = 0;
    });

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
  }

  void _selectSidebarTab(int tab) {
    setState(() {
      _sidebarTab = tab;
      _chatOpen = tab == 1;
      if (tab == 1) {
        _unreadChat = 0;
      }
    });
    if (tab == 1) {
      _scheduleChatPoll(Duration.zero);
    }
  }

  bool get _tutorJoined {
    final tutor = _tutor;
    if (tutor == null) return false;
    if (_isTutor) return _localUserJoined;
    return _remoteUsers.containsKey(tutor.id);
  }

  bool get _tutorVideoOn {
    final tutor = _tutor;
    if (tutor == null) return false;
    if (_isTutor) return !_camOff;
    return _remoteUsers[tutor.id]?.videoOn ?? false;
  }

  bool get _tutorAudioOn {
    final tutor = _tutor;
    if (tutor == null) return false;
    if (_isTutor) return !_muted;
    return _remoteUsers[tutor.id]?.audioOn ?? false;
  }

  bool get _tutorSpeaking {
    final tutor = _tutor;
    if (tutor == null) return false;
    if (_isTutor) return _localSpeaking;
    return _remoteUsers[tutor.id]?.speaking ?? false;
  }

  List<LiveParticipant> _allParticipants() {
    final tutor = _tutor;
    if (tutor == null) return const [];
    return [tutor, ..._students];
  }

  List<LiveParticipant> _tileParticipants() {
    final localUid = _localUid;
    if (localUid == null || _tutor == null) return const [];

    final result = <LiveParticipant>[];

    // Tutor selalu tampil di panggung, jadi tidak diulang di daftar tile
    // supaya satu renderer video tidak terpasang dua kali.
    if (!_isTutor) {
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
    return Scaffold(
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
  }

  Widget _buildStageArea({required bool wide}) {
    final tutor = _tutor;
    final tiles = _tileParticipants();
    final speaking = _tutorSpeaking;

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) {
        // Retry autoplay video web setelah interaksi pengguna.
        ensureWebVideoPlayback();
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(child: _buildStage()),
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: Column(
              children: [
                _buildTopBar(wide: wide),
                if (_agoraError != null) ...[
                  const SizedBox(height: 8),
                  _buildAgoraErrorBanner(),
                ],
              ],
            ),
          ),
          if (tutor != null)
            Positioned(
              left: 12,
              right: 12,
              bottom: 96,
              child: Row(
                children: [
                  Flexible(
                    child: _nameBadge(tutor.name, audioOn: _tutorAudioOn),
                  ),
                  if (speaking) ...[
                    const SizedBox(width: 8),
                    _badge('BICARA', color: AppColors.success),
                  ],
                ],
              ),
            ),
          if (!wide && tiles.isNotEmpty)
            Positioned(
              left: 12,
              right: 12,
              bottom: 156,
              child: SizedBox(height: 76, child: _buildMiniTileStrip(tiles)),
            ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: _buildControls(),
              ),
            ),
          ),
        ],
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
                  ? _buildParticipantPanelBody(showHeader: false)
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.primary,
              border: Border.all(color: AppColors.black, width: 2),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              'AJARIN.ID',
              style: AppText.labelSm.copyWith(color: AppColors.white),
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.alert,
              border: Border.all(color: AppColors.black, width: 2),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              'LIVE',
              style: AppText.labelSm.copyWith(color: AppColors.white),
            ),
          ),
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
          if (_raisedHands.value.isNotEmpty) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.success,
                border: Border.all(color: AppColors.black, width: 2),
                borderRadius: BorderRadius.circular(4),
                boxShadow: const [
                  BoxShadow(color: AppColors.black, offset: Offset(4, 4)),
                ],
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
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () {
              if (wide) {
                _selectSidebarTab(0);
                if (!_sidebarOpen) {
                  setState(() => _sidebarOpen = true);
                }
              } else {
                _showParticipantsSheet();
              }
            },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.group, color: AppColors.black, size: 20),
                const SizedBox(width: 4),
                Text('$total', style: AppText.labelMd),
              ],
            ),
          ),
          if (wide) ...[
            const SizedBox(width: 4),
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
    final tutor = _tutor;
    if (tutor == null) {
      return const ColoredBox(color: AppColors.black);
    }

    final tutorUid = _isTutor ? 0 : tutor.id;
    final tutorJoined = _tutorJoined;
    final videoOn = _tutorVideoOn;
    final speaking = _tutorSpeaking;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.black,
        border: Border.all(
          color: speaking ? AppColors.success : AppColors.black,
          width: 4,
        ),
      ),
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Renderer video tutor selalu dipasang lebih dulu supaya track
            // remote yang datang belakangan (khususnya di web) langsung
            // menempel ke elemen video tanpa perlu rebuild.
            _buildVideoView(uid: tutorUid),
            if (!tutorJoined || !videoOn)
              _buildStagePlaceholder(tutor, tutorJoined: tutorJoined),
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
    LiveParticipant tutor, {
    required bool tutorJoined,
  }) {
    final waitingForLocal = _isTutor && !_localUserJoined;

    final String text;
    if (waitingForLocal) {
      text = 'Menghubungkan kamera...';
    } else if (tutorJoined) {
      text = 'Kamera tutor sedang mati';
    } else {
      text = 'Menunggu tutor...';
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
                name: tutor.name,
                avatarUrl: tutor.avatarUrl,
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
                tutor.name,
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
        ? _tileParticipants()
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
    final showVideo = state.joined && state.videoOn;
    final handRaised = _raisedHands.value.contains(participant.id);
    final name = isSelf ? 'Kamu' : participant.name;

    return Container(
      key: ValueKey('participant-tile-${participant.id}'),
      decoration: BoxDecoration(
        color: AppColors.black,
        border: Border.all(
          color: state.speaking ? AppColors.success : AppColors.black,
          width: state.speaking ? 3 : 2,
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
            // Renderer selalu terpasang, avatar hanya menutupi sampai track
            // video benar-benar tersedia.
            _buildVideoView(uid: uid),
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
                  style: AppText.labelSm.copyWith(fontSize: compact ? 9 : 10),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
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
                      child: Text(
                        isSelf ? 'Kamu' : participant.name,
                        style: AppText.bodyMd,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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

  Widget _buildControls() {
    return Container(
      padding: const EdgeInsets.all(16),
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
          final size = ((constraints.maxWidth - 16) / 5)
              .clamp(38.0, 52.0)
              .toDouble();

          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _ControlButton(
                icon: _muted ? Icons.mic_off : Icons.mic,
                label: 'Mic',
                color: _muted ? AppColors.white : AppColors.secondary,
                size: size,
                onTap: _onToggleMute,
              ),
              _ControlButton(
                icon: _camOff ? Icons.videocam_off : Icons.videocam,
                label: 'Cam',
                color: _camOff ? AppColors.white : AppColors.secondary,
                size: size,
                onTap: _onToggleCam,
              ),
              _ControlButton(
                icon: Icons.pan_tool,
                label: _handRaised ? 'Turun' : 'Tanya',
                color: _handRaised ? AppColors.success : AppColors.primary,
                iconColor: AppColors.white,
                size: size,
                onTap: _onToggleHand,
              ),
              _ControlButton(
                icon: Icons.chat,
                label: 'Chat',
                color: AppColors.white,
                size: size,
                badgeCount: _chatOpen ? 0 : _unreadChat,
                onTap: _openChat,
              ),
              _ControlButton(
                icon: Icons.call_end,
                label: 'Keluar',
                color: AppColors.alert,
                iconColor: AppColors.white,
                size: size,
                onTap: _onHangup,
              ),
            ],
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

  Widget _nameBadge(String name, {required bool audioOn}) {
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
          Text('TUTOR', style: AppText.labelSm),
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

  void _showParticipantsSheet() {
    showModalBottomSheet<void>(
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
  final Color color;
  final Color iconColor;
  final VoidCallback onTap;
  final double size;
  final int badgeCount;

  const _ControlButton({
    required this.icon,
    required this.label,
    required this.color,
    this.iconColor = AppColors.black,
    required this.onTap,
    this.size = 52,
    this.badgeCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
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
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: iconColor, size: size * 0.38),
                Text(
                  label,
                  style: AppText.labelSm.copyWith(
                    color: iconColor,
                    fontSize: (size * 0.15).clamp(7.0, 8.5).toDouble(),
                  ),
                ),
              ],
            ),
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
    );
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
