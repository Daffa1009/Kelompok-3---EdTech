import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';
import '../../core/widgets/responsive_content.dart';
import '../../core/widgets/user_avatar.dart';
import '../auth/auth_error_mapper.dart';
import '../auth/auth_provider.dart';
import '../auth/user_role.dart';
import '../reviews/rating_dialog.dart';
import 'account_providers.dart';
import 'activity_tiles.dart';
import 'avatar_crop_screen.dart';
import 'data/account_repository.dart';

class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(profileProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: profileAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          ),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: NeoBox(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.wifi_off, size: 48),
                    const SizedBox(height: 16),
                    Text('Gagal memuat akun', style: AppText.headlineMd),
                    const SizedBox(height: 8),
                    Text(
                      e is ApiException
                          ? e.message
                          : 'Terjadi kesalahan. Silakan coba lagi.',
                      style: AppText.bodyMd,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    NeoBox(
                      color: AppColors.primary,
                      onTap: () =>
                          ref.read(authStateProvider.notifier).refresh(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Text(
                        'COBA LAGI',
                        style: AppText.labelLg.copyWith(color: AppColors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          data: (profile) {
            if (profile == null) return const SizedBox.shrink();
            return _AccountContent(profile: profile);
          },
        ),
      ),
    );
  }
}

class _AccountContent extends ConsumerStatefulWidget {
  final Map<String, dynamic> profile;
  const _AccountContent({required this.profile});

  @override
  ConsumerState<_AccountContent> createState() => _AccountContentState();
}

class _AccountContentState extends ConsumerState<_AccountContent> {
  final ImagePicker _picker = ImagePicker();
  bool _avatarBusy = false;
  bool _resubmitting = false;

  bool get _isMobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  UserRole get _role => userRoleOf(widget.profile);

  Future<void> _resubmit() async {
    if (_resubmitting) return;

    setState(() => _resubmitting = true);
    try {
      await ref.read(authStateProvider.notifier).resubmitTutor();
      if (mounted) {
        _showSnack('Pengajuan verifikasi dikirim ulang.');
      }
    } on ApiException catch (e) {
      if (mounted) _showSnack(e.message);
    } catch (_) {
      if (mounted) _showSnack('Gagal mengirim ulang pengajuan.');
    } finally {
      if (mounted) setState(() => _resubmitting = false);
    }
  }

  Future<void> _showAvatarOptions(String? avatarUrl) async {
    if (_avatarBusy) return;
    final hasAvatar = avatarUrl != null && avatarUrl.trim().isNotEmpty;

    final action = await showModalBottomSheet<_AvatarAction>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return SafeArea(
          child: Container(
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
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text('FOTO PROFIL', style: AppText.headlineMd),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => Navigator.of(sheetContext).pop(),
                      child: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                NeoBox(
                  color: AppColors.secondary,
                  onTap: () =>
                      Navigator.of(sheetContext).pop(_AvatarAction.gallery),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.photo_library_outlined),
                      const SizedBox(width: 8),
                      Text('PILIH DARI GALERI', style: AppText.labelLg),
                    ],
                  ),
                ),
                if (_isMobile) ...[
                  const SizedBox(height: 8),
                  NeoBox(
                    color: AppColors.white,
                    onTap: () =>
                        Navigator.of(sheetContext).pop(_AvatarAction.camera),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.camera_alt_outlined),
                        const SizedBox(width: 8),
                        Text('AMBIL FOTO', style: AppText.labelLg),
                      ],
                    ),
                  ),
                ],
                if (hasAvatar) ...[
                  const SizedBox(height: 8),
                  NeoBox(
                    color: AppColors.alert,
                    onTap: () =>
                        Navigator.of(sheetContext).pop(_AvatarAction.delete),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.delete_outline),
                        const SizedBox(width: 8),
                        Text('HAPUS FOTO', style: AppText.labelLg),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || action == null) return;

    switch (action) {
      case _AvatarAction.gallery:
        await _pickAndUpload(ImageSource.gallery);
      case _AvatarAction.camera:
        await _pickAndUpload(ImageSource.camera);
      case _AvatarAction.delete:
        await _deleteAvatar();
    }
  }

  Future<void> _pickAndUpload(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
      );
      if (picked == null || !mounted) return;

      final rawBytes = await picked.readAsBytes();
      if (!mounted) return;

      setState(() => _avatarBusy = true);
      final preparedBytes = await compute(_preparePickedImage, rawBytes);
      if (!mounted) return;
      setState(() => _avatarBusy = false);

      final croppedJpeg = await Navigator.of(context).push<Uint8List>(
        MaterialPageRoute(
          builder: (_) => AvatarCropScreen(imageBytes: preparedBytes),
        ),
      );

      if (croppedJpeg == null || !mounted) return;

      setState(() => _avatarBusy = true);
      await ref.read(authStateProvider.notifier).uploadAvatar(croppedJpeg);

      if (mounted) {
        _showSnack('Foto profil berhasil diperbarui.');
      }
    } catch (error) {
      if (mounted) {
        _showSnack(mapAvatarError(error));
      }
    } finally {
      if (mounted) setState(() => _avatarBusy = false);
    }
  }

  Future<void> _deleteAvatar() async {
    setState(() => _avatarBusy = true);
    try {
      await ref.read(authStateProvider.notifier).deleteAvatar();
      if (mounted) {
        _showSnack('Foto profil dihapus.');
      }
    } catch (error) {
      if (mounted) {
        _showSnack(mapAvatarError(error));
      }
    } finally {
      if (mounted) setState(() => _avatarBusy = false);
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _logout() async {
    await ref.read(authStateProvider.notifier).signOut();
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.profile['name'] as String? ?? '';
    final avatarUrl = widget.profile['avatar_url'] as String?;
    final email = (ref.watch(currentUserProvider)?['email'] as String?) ?? '';

    return CenteredMaxWidth(
      maxWidth: 720,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            NeoBox(
              shadowOffset: 4,
              child: Column(
                children: [
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      UserAvatar(
                        name: name,
                        avatarUrl: avatarUrl,
                        size: 80,
                        shadowOffset: 4,
                        onTap: _avatarBusy
                            ? null
                            : () => _showAvatarOptions(avatarUrl),
                      ),
                      if (_avatarBusy)
                        Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.45),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 3,
                              color: AppColors.white,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  NeoBox(
                    color: AppColors.white,
                    shadowOffset: 4,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    onTap: _avatarBusy
                        ? null
                        : () => _showAvatarOptions(avatarUrl),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.photo_camera_outlined, size: 16),
                        const SizedBox(width: 8),
                        Text(
                          _avatarBusy ? 'MEMPROSES...' : 'UBAH FOTO',
                          style: AppText.labelMd,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    name.isNotEmpty ? name.toUpperCase() : 'TANPA NAMA',
                    style: AppText.headlineLg,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  Text(email, style: AppText.bodyMd),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _role.isTutor
                              ? AppColors.primary
                              : AppColors.secondary,
                          border: Border.all(color: AppColors.black, width: 2),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: Text(
                          _role.label,
                          style: AppText.labelMd.copyWith(
                            color: _role.isTutor
                                ? AppColors.white
                                : AppColors.black,
                          ),
                        ),
                      ),
                      if (_role.isTutor) ...[
                        const SizedBox(width: 8),
                        _TutorVerificationChip(
                          status: tutorStatusOf(widget.profile),
                        ),
                      ],
                    ],
                  ),
                  if (_role.isTutor) ...[
                    const SizedBox(height: 16),
                    _TutorVerificationBanner(
                      status: tutorStatusOf(widget.profile),
                      reason: widget.profile['rejection_reason'] as String?,
                      resubmitting: _resubmitting,
                      onResubmit: _resubmit,
                    ),
                  ],
                  const SizedBox(height: 16),
                  NeoBox(
                    color: AppColors.white,
                    shadowOffset: 4,
                    onTap: () => context.push('/akun/edit'),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.edit_outlined, color: AppColors.black),
                        const SizedBox(width: 8),
                        Text('EDIT PROFIL', style: AppText.labelLg),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _AccountStats(isTutor: _role.isTutor),
            const SizedBox(height: 24),
            _AccountActivity(isTutor: _role.isTutor),
            const SizedBox(height: 32),
            NeoBox(
              color: AppColors.white,
              shadowOffset: 4,
              onTap: _logout,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.logout, color: AppColors.alert),
                  const SizedBox(width: 8),
                  Text(
                    'KELUAR DARI AKUN',
                    style: AppText.labelLg.copyWith(color: AppColors.alert),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TutorVerificationChip extends StatelessWidget {
  final String? status;

  const _TutorVerificationChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final (Color color, String label) = switch (status) {
      'approved' => (AppColors.success, 'TERVERIFIKASI'),
      'rejected' => (AppColors.alert, 'DITOLAK'),
      _ => (AppColors.secondary, 'MENUNGGU VERIFIKASI'),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        border: Border.all(color: AppColors.black, width: 2),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Text(label, style: AppText.labelSm),
    );
  }
}

class _TutorVerificationBanner extends StatelessWidget {
  final String? status;
  final String? reason;
  final bool resubmitting;
  final VoidCallback onResubmit;

  const _TutorVerificationBanner({
    required this.status,
    required this.reason,
    required this.resubmitting,
    required this.onResubmit,
  });

  @override
  Widget build(BuildContext context) {
    if (status == 'approved') {
      return NeoBox(
        color: AppColors.success,
        shadowOffset: 4,
        child: Row(
          children: [
            const Icon(Icons.verified_outlined),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Akun tutormu sudah terverifikasi. Kamu bisa membuat sesi.',
                style: AppText.bodySm,
              ),
            ),
          ],
        ),
      );
    }

    if (status == 'rejected') {
      return NeoBox(
        color: AppColors.alert,
        shadowOffset: 4,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.report_gmailerrorred_outlined,
                  color: AppColors.white,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Pengajuan tutor ditolak',
                    style: AppText.labelLg.copyWith(color: AppColors.white),
                  ),
                ),
              ],
            ),
            if (reason != null && reason!.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                reason!,
                style: AppText.bodySm.copyWith(color: AppColors.white),
              ),
            ],
            const SizedBox(height: 12),
            NeoBox(
              color: AppColors.secondary,
              shadowOffset: 3,
              onTap: resubmitting ? null : onResubmit,
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Center(
                child: Text(
                  resubmitting
                      ? 'MENGIRIM...'
                      : 'PERBAIKI PROFIL LALU AJUKAN ULANG',
                  style: AppText.labelSm,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return NeoBox(
      color: AppColors.secondary,
      shadowOffset: 4,
      child: Row(
        children: [
          const Icon(Icons.hourglass_top_outlined),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Akun tutor sedang menunggu verifikasi admin. '
              'Kamu belum bisa membuat sesi.',
              style: AppText.bodySm,
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountStats extends ConsumerWidget {
  final bool isTutor;

  const _AccountStats({required this.isTutor});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(accountStatsProvider);

    return statsAsync.when(
      loading: () => NeoBox(
        shadowOffset: 4,
        child: const SizedBox(
          height: 72,
          child: Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          ),
        ),
      ),
      error: (error, _) => _SectionError(
        message: _errorMessage(error, fallback: 'Gagal memuat statistik.'),
        onRetry: () => ref.invalidate(accountStatsProvider),
      ),
      data: (stats) {
        final group = stats[isTutor ? 'tutor' : 'student'];
        final data = group is Map
            ? Map<String, dynamic>.from(group)
            : const <String, dynamic>{};
        final columns = isTutor ? _tutorColumns(data) : _studentColumns(data);

        return NeoBox(
          shadowOffset: 4,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
          child: Row(
            children: [
              for (var index = 0; index < columns.length; index++) ...[
                if (index > 0)
                  Container(width: 2, height: 56, color: AppColors.black),
                Expanded(
                  child: _StatColumn(
                    value: columns[index].value,
                    label: columns[index].label,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  List<({String value, String label})> _tutorColumns(
    Map<String, dynamic> data,
  ) {
    final ratingAvg = data['rating_avg'];
    final ratingCount = (data['rating_count'] as num?)?.toInt() ?? 0;
    final ratingValue = ratingAvg is num && ratingCount > 0
        ? '${ratingAvg.toDouble().toStringAsFixed(1)} ★ ($ratingCount)'
        : '-';

    return [
      (value: ratingValue, label: 'RATING & ULASAN'),
      (value: _dashValue(data['sessions_completed']), label: 'SESI TERLAKSANA'),
      (value: _dashValue(data['total_students']), label: 'TOTAL SISWA'),
    ];
  }

  List<({String value, String label})> _studentColumns(
    Map<String, dynamic> data,
  ) {
    return [
      (value: _dashValue(data['classes_completed']), label: 'KELAS SELESAI'),
      (
        value: _formatHours(data['total_learning_hours']),
        label: 'TOTAL JAM BELAJAR',
      ),
      (value: _dashValue(data['top_subject']), label: 'TOPIK TERBANYAK'),
    ];
  }
}

class _StatColumn extends StatelessWidget {
  final String value;
  final String label;

  const _StatColumn({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: AppText.headlineLg.copyWith(color: AppColors.primary),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: AppText.labelSm,
          ),
        ],
      ),
    );
  }
}

class _AccountActivity extends ConsumerWidget {
  final bool isTutor;

  const _AccountActivity({required this.isTutor});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activityAsync = ref.watch(accountActivityProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 12,
              height: 24,
              color: AppColors.primary,
              margin: const EdgeInsets.only(right: 8),
              foregroundDecoration: BoxDecoration(
                border: Border.all(color: AppColors.black, width: 2),
              ),
            ),
            Text('AKTIVITAS', style: AppText.headlineMd),
          ],
        ),
        const SizedBox(height: 12),
        activityAsync.when(
          loading: () => NeoBox(
            shadowOffset: 4,
            child: const SizedBox(
              height: 72,
              child: Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
            ),
          ),
          error: (error, _) => _SectionError(
            message: _errorMessage(error, fallback: 'Gagal memuat aktivitas.'),
            onRetry: () => ref.invalidate(accountActivityProvider),
          ),
          data: (data) => isTutor
              ? _TutorActivity(data: data)
              : _StudentActivity(data: data),
        ),
      ],
    );
  }
}

class _TutorActivity extends StatelessWidget {
  final AccountActivityData data;

  const _TutorActivity({required this.data});

  @override
  Widget build(BuildContext context) {
    final sessions = data.sessions.take(3).toList(growable: false);
    final reviews = data.reviews.take(3).toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ActivityHeading(
          title: 'SESI TERBARU',
          onSeeAll: sessions.isEmpty
              ? null
              : () => context.push(
                  '/akun/aktivitas',
                  extra: {'kind': 'sessions'},
                ),
        ),
        const SizedBox(height: 8),
        if (sessions.isEmpty)
          const _EmptyActivity(message: 'Belum ada sesi.')
        else
          ...sessions.map(
            (session) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TutorSessionTile(session: session),
            ),
          ),
        const SizedBox(height: 8),
        _ActivityHeading(
          title: 'ULASAN SISWA',
          onSeeAll: reviews.isEmpty
              ? null
              : () =>
                    context.push('/akun/aktivitas', extra: {'kind': 'reviews'}),
        ),
        const SizedBox(height: 8),
        if (reviews.isEmpty)
          const _EmptyActivity(message: 'Belum ada ulasan.')
        else
          ...reviews.map(
            (review) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TutorReviewTile(review: review),
            ),
          ),
      ],
    );
  }
}

class _StudentActivity extends ConsumerWidget {
  final AccountActivityData data;

  const _StudentActivity({required this.data});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = data.sessions.take(3).toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ActivityHeading(
          title: 'RIWAYAT KELAS',
          onSeeAll: sessions.isEmpty
              ? null
              : () => context.push(
                  '/akun/aktivitas',
                  extra: {'kind': 'sessions'},
                ),
        ),
        const SizedBox(height: 8),
        if (sessions.isEmpty)
          const _EmptyActivity(message: 'Belum ada kelas yang selesai.')
        else
          ...sessions.map(
            (session) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: StudentSessionTile(
                session: session,
                onRate: () => _rate(context, ref, session),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _rate(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> session,
  ) async {
    final sessionId = session['class_session_id']?.toString();
    if (sessionId == null || sessionId.isEmpty) return;

    final submitted = await showReviewRatingDialog(
      context,
      sessionId: sessionId,
      sessionTitle: session['title'] as String? ?? 'Kelas',
    );

    if (!submitted) return;

    ref.invalidate(accountStatsProvider);
    ref.invalidate(accountActivityProvider);
  }
}

class _ActivityHeading extends StatelessWidget {
  final String title;
  final VoidCallback? onSeeAll;

  const _ActivityHeading({required this.title, this.onSeeAll});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(title, style: AppText.labelLg)),
        if (onSeeAll != null)
          GestureDetector(
            onTap: onSeeAll,
            behavior: HitTestBehavior.opaque,
            child: Text(
              'LIHAT SEMUA →',
              style: AppText.labelMd.copyWith(color: AppColors.primary),
            ),
          ),
      ],
    );
  }
}

class _EmptyActivity extends StatelessWidget {
  final String message;

  const _EmptyActivity({required this.message});

  @override
  Widget build(BuildContext context) {
    return NeoBox(
      shadowOffset: 4,
      padding: const EdgeInsets.all(16),
      child: Text(message, style: AppText.bodyMd, textAlign: TextAlign.center),
    );
  }
}

class _SectionError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _SectionError({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return NeoBox(
      shadowOffset: 4,
      child: Column(
        children: [
          const Icon(Icons.wifi_off, size: 32),
          const SizedBox(height: 8),
          Text(message, style: AppText.bodyMd, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          NeoBox(
            color: AppColors.primary,
            onTap: onRetry,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(
              'COBA LAGI',
              style: AppText.labelLg.copyWith(color: AppColors.white),
            ),
          ),
        ],
      ),
    );
  }
}

String _dashValue(dynamic value) {
  if (value == null) return '-';
  if (value is String) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? '-' : trimmed;
  }
  return value.toString();
}

String _formatHours(dynamic value) {
  if (value is num) {
    if (value % 1 == 0) return value.toInt().toString();
    return value.toStringAsFixed(1);
  }
  return '-';
}

String _errorMessage(Object error, {required String fallback}) {
  if (error is ApiException) return error.message;
  return fallback;
}

enum _AvatarAction { gallery, camera, delete }

Uint8List _preparePickedImage(Uint8List rawBytes) {
  final format = img.findFormatForData(rawBytes);
  final supported =
      format == img.ImageFormat.jpg ||
      format == img.ImageFormat.png ||
      format == img.ImageFormat.webp;

  if (!supported) {
    throw const ApiException(
      message: 'File harus berupa gambar JPG, PNG, atau WebP.',
      code: 'invalid_image',
    );
  }

  final decoded = img.decodeImage(rawBytes);
  if (decoded == null) {
    throw const ApiException(
      message: 'File harus berupa gambar JPG, PNG, atau WebP.',
      code: 'invalid_image',
    );
  }

  final hasOrientation =
      decoded.exif.imageIfd.hasOrientation &&
      decoded.exif.imageIfd.orientation != 1;
  final oriented = hasOrientation ? img.bakeOrientation(decoded) : decoded;

  if (oriented.width < 100 || oriented.height < 100) {
    throw const ApiException(
      message: 'Dimensi foto minimal 100x100 piksel.',
      code: 'image_too_small',
    );
  }

  if (!hasOrientation) {
    return rawBytes;
  }

  return Uint8List.fromList(img.encodeJpg(oriented, quality: 92));
}
