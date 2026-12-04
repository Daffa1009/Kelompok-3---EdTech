import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';
import '../auth/auth_provider.dart';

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
  late bool _isTutor;
  bool _toggling = false;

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

  Future<void> _logout() async {
    await ref.read(authStateProvider.notifier).signOut();
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.profile['name'] as String? ?? '';
    final email = (ref.watch(currentUserProvider)?['email'] as String?) ?? '';
    final ratingAvg = (widget.profile['rating_avg'] as num?)?.toDouble() ?? 0;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          NeoBox(
            shadowOffset: 4,
            child: Column(
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: AppColors.secondary,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.black, width: 3),
                    boxShadow: const [
                      BoxShadow(color: AppColors.black, offset: Offset(4, 4)),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      name.isNotEmpty ? name[0].toUpperCase() : '?',
                      style: AppText.headlineXl.copyWith(
                        color: AppColors.white,
                      ),
                    ),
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
    );
  }
}
