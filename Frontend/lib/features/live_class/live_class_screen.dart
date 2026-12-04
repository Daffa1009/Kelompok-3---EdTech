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
import 'data/live_class_repository.dart';

class LiveClassScreen extends ConsumerStatefulWidget {
  final String sessionId;
  const LiveClassScreen({super.key, required this.sessionId});

  @override
  ConsumerState<LiveClassScreen> createState() => _LiveClassScreenState();
}

class _LiveClassScreenState extends ConsumerState<LiveClassScreen> {
  int? _remoteUid;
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

      // 2. Token, app_id, channel, dan uid HARUS berasal dari backend.
      final credentials = await ref
          .read(liveClassRepositoryProvider)
          .videoToken(widget.sessionId);

      if (_disposed || !mounted) return;

      _channelName = credentials.channelName;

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
            if (!mounted) return;
            setState(() {
              _localUserJoined = true;
              _agoraError = null;
            });
          },
          onError: (ErrorCodeType err, String msg) {
            debugPrint('[Agora][onError] code=$err ($msg)');
            if (!mounted) return;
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
                if (!mounted) return;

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
            if (!mounted) return;
            setState(() {
              _remoteUid = remoteUid;
            });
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
                if (!mounted) return;
                setState(() {
                  _remoteUid = null;
                });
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

      // Render preview lokal (uid 0 = tampilan kamera sendiri).
      try {
        await _engine.setupLocalVideo(const VideoCanvas(uid: 0));
      } catch (error) {
        debugPrint('[Agora] setupLocalVideo dilewati: $error');
      }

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

      if (_disposed || !mounted) return;
      setState(() {
        _initializing = false;
      });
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
    _disposeAgora();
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
    await _disposeAgora();
    if (!mounted) return;

    setState(() {
      _errorMessage = null;
      _remoteUid = null;
      _localUserJoined = false;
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
    if (!_engineReady) return;

    setState(() {
      _muted = !_muted;
    });
    _engine.muteLocalAudioStream(_muted);
  }

  void _onToggleCam() {
    if (!_engineReady) return;

    setState(() {
      _camOff = !_camOff;
    });
    _engine.muteLocalVideoStream(_camOff);
  }

  void _onHangup() {
    context.pop();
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
            : Column(
                children: [
                  // Top Bar
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        border: Border.all(color: AppColors.black, width: 3),
                        borderRadius: BorderRadius.circular(4),
                        boxShadow: const [
                          BoxShadow(
                            color: AppColors.black,
                            offset: Offset(4, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.alert,
                                  border: Border.all(
                                    color: AppColors.black,
                                    width: 2,
                                  ),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  'LIVE',
                                  style: AppText.labelSm.copyWith(
                                    color: AppColors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Expanded(
                            child: Text(
                              'Kelas Interaktif',
                              style: AppText.headlineMd,
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const Icon(Icons.group, color: AppColors.black),
                        ],
                      ),
                    ),
                  ),

                  // Banner error Agora (mis. kamera gagal / koneksi terputus).
                  if (_agoraError != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.alert,
                          border: Border.all(color: AppColors.black, width: 3),
                          borderRadius: BorderRadius.circular(4),
                          boxShadow: const [
                            BoxShadow(
                              color: AppColors.black,
                              offset: Offset(4, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.warning_amber_rounded,
                              color: AppColors.white,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _agoraError!,
                                style: AppText.bodyMd.copyWith(
                                  color: AppColors.white,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: () {
                                setState(() {
                                  _agoraError = null;
                                });
                              },
                              icon: const Icon(
                                Icons.close,
                                color: AppColors.white,
                                size: 18,
                              ),
                              tooltip: 'Tutup pesan',
                            ),
                          ],
                        ),
                      ),
                    ),

                  // Video Arena
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.black,
                          border: Border.all(color: AppColors.black, width: 4),
                          borderRadius: BorderRadius.circular(4),
                          boxShadow: const [
                            BoxShadow(
                              color: AppColors.black,
                              offset: Offset(6, 6),
                            ),
                          ],
                        ),
                        child: Stack(
                          children: [
                            // Remote Video (Tutor)
                            Center(child: _remoteVideo()),

                            // Watermark
                            Positioned(
                              top: 12,
                              left: 12,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.white,
                                  border: Border.all(
                                    color: AppColors.black,
                                    width: 2,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: AppColors.black,
                                      offset: Offset(2, 2),
                                    ),
                                  ],
                                ),
                                child: Text(
                                  'AJARIN.ID',
                                  style: AppText.labelSm,
                                ),
                              ),
                            ),

                            // Local Video (Siswa)
                            Positioned(
                              bottom: 12,
                              right: 12,
                              child: Container(
                                width: 100,
                                height: 140,
                                decoration: BoxDecoration(
                                  color: AppColors.secondary,
                                  border: Border.all(
                                    color: AppColors.black,
                                    width: 3,
                                  ),
                                  borderRadius: BorderRadius.circular(4),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: AppColors.black,
                                      offset: Offset(4, 4),
                                    ),
                                  ],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: _localUserJoined && !_camOff
                                      ? AgoraVideoView(
                                          controller: VideoViewController(
                                            rtcEngine: _engine,
                                            canvas: const VideoCanvas(uid: 0),
                                          ),
                                        )
                                      : const Center(
                                          child: Icon(Icons.videocam_off),
                                        ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Bottom Controls
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        border: Border.all(color: AppColors.black, width: 4),
                        borderRadius: BorderRadius.circular(4),
                        boxShadow: const [
                          BoxShadow(
                            color: AppColors.black,
                            offset: Offset(6, 6),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _ControlButton(
                            icon: _muted ? Icons.mic_off : Icons.mic,
                            label: 'Mic',
                            color: _muted
                                ? AppColors.white
                                : AppColors.secondary,
                            onTap: _onToggleMute,
                          ),
                          _ControlButton(
                            icon: _camOff ? Icons.videocam_off : Icons.videocam,
                            label: 'Cam',
                            color: _camOff
                                ? AppColors.white
                                : AppColors.secondary,
                            onTap: _onToggleCam,
                          ),
                          _ControlButton(
                            icon: Icons.pan_tool,
                            label: 'Tanya',
                            color: AppColors.primary,
                            iconColor: AppColors.white,
                            onTap: () {},
                          ),
                          _ControlButton(
                            icon: Icons.chat,
                            label: 'Chat',
                            color: AppColors.white,
                            onTap: () {},
                          ),
                          _ControlButton(
                            icon: Icons.call_end,
                            label: 'Keluar',
                            color: AppColors.alert,
                            iconColor: AppColors.white,
                            onTap: _onHangup,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      ),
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
        padding: const EdgeInsets.all(24),
        child: NeoBox(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.videocam_off, size: 40),
              const SizedBox(height: 12),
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

  Widget _remoteVideo() {
    if (_remoteUid != null) {
      return AgoraVideoView(
        controller: VideoViewController.remote(
          rtcEngine: _engine,
          canvas: VideoCanvas(uid: _remoteUid),
          connection: RtcConnection(channelId: _channelName),
        ),
      );
    } else {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(color: AppColors.primary),
          const SizedBox(height: 16),
          Text(
            'Menunggu peserta lain...',
            style: AppText.bodyMd.copyWith(color: AppColors.white),
          ),
        ],
      );
    }
  }
}

class _ControlButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final Color iconColor;
  final VoidCallback onTap;

  const _ControlButton({
    required this.icon,
    required this.label,
    required this.color,
    this.iconColor = AppColors.black,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 52,
        height: 52,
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
            Icon(icon, color: iconColor, size: 20),
            Text(
              label,
              style: AppText.labelSm.copyWith(color: iconColor, fontSize: 8),
            ),
          ],
        ),
      ),
    );
  }
}
