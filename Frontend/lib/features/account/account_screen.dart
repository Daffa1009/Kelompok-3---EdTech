import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
import 'avatar_crop_screen.dart';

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
  late bool _isTutor;
  bool _toggling = false;
  bool _avatarBusy = false;

  bool get _isMobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  void initState() {
    super.initState();
    _isTutor = widget.profile['is_tutor'] as bool? ?? false;
  }

  Future<void> _toggleTutor() async {
    setState(() => _toggling = true);
    try {
      final newVal = !_isTutor;
      await ref.read(authStateProvider.notifier).updateTutor(newVal);
      setState(() => _isTutor = newVal);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal mengubah mode tutor.')),
        );
      }
    } finally {
      if (mounted) setState(() => _toggling = false);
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
    final ratingAvg = (widget.profile['rating_avg'] as num?)?.toDouble() ?? 0;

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
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _isTutor ? AppColors.primary : AppColors.secondary,
                      border: Border.all(color: AppColors.black, width: 2),
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: Text(
                      _isTutor ? 'TUTOR' : 'SISWA',
                      style: AppText.labelMd.copyWith(color: AppColors.black),
                    ),
                  ),
                  const SizedBox(height: 16),
                  NeoBox(
                    color: AppColors.secondary,
                    shadowOffset: 4,
                    onTap: _toggling ? null : _toggleTutor,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.sync_alt, color: AppColors.black),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            _toggling
                                ? 'Mengubah...'
                                : _isTutor
                                ? 'GANTI KE MODE SISWA'
                                : 'GANTI KE MODE TUTOR',
                            style: AppText.labelLg,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: NeoBox(
                    shadowOffset: 4,
                    child: Column(
                      children: [
                        Text(
                          ratingAvg.toStringAsFixed(1),
                          style: AppText.headlineLg.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.star,
                              color: AppColors.primary,
                              size: 16,
                            ),
                            const SizedBox(width: 4),
                            Text('RATING', style: AppText.labelSm),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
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
