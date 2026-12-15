import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';
import '../../core/widgets/responsive_content.dart';
import '../../core/widgets/user_avatar.dart';
import 'data/student_repository.dart';

/// Profil siswa yang hanya bisa dibaca (tanpa email/kontak).
class StudentProfileScreen extends ConsumerWidget {
  final String studentId;

  const StudentProfileScreen({super.key, required this.studentId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(studentProfileProvider(studentId));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.black),
          onPressed: () => context.pop(),
        ),
        title: Text('PROFIL SISWA', style: AppText.headlineMd),
        centerTitle: true,
      ),
      body: SafeArea(
        child: CenteredMaxWidth(
          maxWidth: 720,
          child: profileAsync.when(
            loading: () => const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
            error: (error, _) {
              final apiError = error is ApiException ? error : null;
              final forbidden = apiError?.statusCode == 403;

              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: NeoBox(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          forbidden ? Icons.lock_outline : Icons.wifi_off,
                          size: 48,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          forbidden
                              ? 'Tidak bisa melihat profil ini'
                              : 'Gagal memuat profil',
                          style: AppText.headlineMd,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          apiError?.message ??
                              'Terjadi kesalahan. Silakan coba lagi.',
                          style: AppText.bodyMd,
                          textAlign: TextAlign.center,
                        ),
                        if (!forbidden) ...[
                          const SizedBox(height: 16),
                          NeoBox(
                            color: AppColors.primary,
                            onTap: () => ref.invalidate(
                              studentProfileProvider(studentId),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            child: Text(
                              'COBA LAGI',
                              style: AppText.labelLg.copyWith(
                                color: AppColors.white,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            },
            data: (profile) => _ProfileContent(profile: profile),
          ),
        ),
      ),
    );
  }
}

class _ProfileContent extends StatelessWidget {
  final StudentProfile profile;

  const _ProfileContent({required this.profile});

  @override
  Widget build(BuildContext context) {
    final subtitle = [
      profile.institution,
      profile.gradeLevel,
    ].whereType<String>().where((value) => value.trim().isNotEmpty).join(' • ');

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NeoBox(
            shadowOffset: 4,
            child: Column(
              children: [
                UserAvatar(
                  name: profile.name,
                  avatarUrl: profile.avatarUrl,
                  size: 96,
                  shadowOffset: 4,
                ),
                const SizedBox(height: 16),
                Text(
                  profile.name,
                  style: AppText.headlineLg,
                  textAlign: TextAlign.center,
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: AppText.bodyMd,
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.secondary,
                    border: Border.all(color: AppColors.black, width: 2),
                  ),
                  child: Text('SISWA', style: AppText.labelMd),
                ),
                const SizedBox(height: 8),
                Text(
                  'Data profil dibagikan terbatas untuk tutor sesi ini.',
                  style: AppText.bodySm,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _StatCard(
                  label: 'KELAS SELESAI',
                  value: profile.classesCompleted.toString(),
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatCard(
                  label: 'BERGABUNG',
                  value: profile.memberSince?.toString() ?? '-',
                  color: AppColors.white,
                ),
              ),
            ],
          ),
          if ((profile.bio ?? '').isNotEmpty) ...[
            const SizedBox(height: 16),
            NeoBox(
              shadowOffset: 4,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('TENTANG', style: AppText.labelLg),
                  const SizedBox(height: 8),
                  Text(profile.bio!, style: AppText.bodyMd),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          NeoBox(
            shadowOffset: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('MINAT MAPEL', style: AppText.labelLg),
                const SizedBox(height: 8),
                if (profile.interestSubjects.isEmpty)
                  Text('Belum memilih minat mapel.', style: AppText.bodySm)
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: profile.interestSubjects
                        .map(
                          (subject) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.secondary,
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
                            child: Text(subject, style: AppText.labelMd),
                          ),
                        )
                        .toList(growable: false),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatCard({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color,
        border: Border.all(color: AppColors.black, width: 3),
        boxShadow: const [
          BoxShadow(color: AppColors.black, offset: Offset(4, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: AppText.headlineLg.copyWith(
              color: color == AppColors.primary
                  ? AppColors.white
                  : AppColors.black,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppText.labelSm.copyWith(
              color: color == AppColors.primary
                  ? AppColors.white
                  : AppColors.black,
            ),
          ),
        ],
      ),
    );
  }
}
