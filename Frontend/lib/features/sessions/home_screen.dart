import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';
import '../../core/widgets/responsive_content.dart';
import '../../core/widgets/user_avatar.dart';
import '../auth/auth_provider.dart';
import '../auth/user_role.dart';
import 'public_sessions_provider.dart';

import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: CenteredMaxWidth(
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _SearchBar(),
                      const SizedBox(height: 16),
                      const _PromoBanner(),
                      const SizedBox(height: 24),
                      const _CategoryFilter(),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Container(
                            width: 12,
                            height: 24,
                            color: AppColors.primary,
                            margin: const EdgeInsets.only(right: 8),
                            foregroundDecoration: BoxDecoration(
                              border: Border.all(
                                color: AppColors.black,
                                width: 2,
                              ),
                            ),
                          ),
                          Text(
                            'SESI LIVE TERPOPULER',
                            style: AppText.headlineMd,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const _SessionList(),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchBar extends ConsumerWidget {
  const _SearchBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: AppColors.white,
              border: Border.all(color: AppColors.black, width: 3),
              boxShadow: const [
                BoxShadow(color: AppColors.black, offset: Offset(4, 4)),
              ],
            ),
            child: Row(
              children: [
                const Icon(Icons.search, color: AppColors.black),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    onChanged: (val) {
                      ref.read(searchQueryProvider.notifier).setQuery(val);
                    },
                    style: AppText.bodyMd.copyWith(fontWeight: FontWeight.bold),
                    decoration: InputDecoration(
                      hintText: 'Cari mata pelajaran atau judul...',
                      hintStyle: AppText.bodyMd.copyWith(
                        color: AppColors.black.withValues(alpha: 0.5),
                        fontWeight: FontWeight.bold,
                      ),
                      border: InputBorder.none,
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: AppColors.secondary,
            border: Border.all(color: AppColors.black, width: 3),
            boxShadow: const [
              BoxShadow(color: AppColors.black, offset: Offset(4, 4)),
            ],
          ),
          child: const Icon(Icons.tune, color: AppColors.black),
        ),
      ],
    );
  }
}

class _PromoBanner extends StatelessWidget {
  const _PromoBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.secondary,
        border: Border.all(color: AppColors.black, width: 4),
        boxShadow: const [
          BoxShadow(color: AppColors.black, offset: Offset(6, 6)),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: -6,
            right: 8,
            child: Transform.rotate(
              angle: -0.04,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  border: Border.all(color: AppColors.black, width: 2),
                  boxShadow: const [
                    BoxShadow(color: AppColors.black, offset: Offset(2, 2)),
                  ],
                ),
                child: Text(
                  'DISKON 30% SISWA BARU',
                  style: AppText.labelSm.copyWith(color: AppColors.white),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.bolt, size: 20),
                    const SizedBox(width: 4),
                    Text('LIVE INTERAKTIF', style: AppText.labelSm),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'BELAJAR LIVE 1-ON-1 & KELAS KECIL',
                  style: AppText.headlineMd,
                ),
                const SizedBox(height: 8),
                Text(
                  'Tutor terverifikasi dari kampus top. Tanya materi sulit sampai paham tanpa canggung!',
                  style: AppText.bodyMd.copyWith(fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryFilter extends ConsumerWidget {
  const _CategoryFilter();

  static const _categories = [
    'SEMUA',
    'MATEMATIKA',
    'B. INGGRIS',
    'FISIKA',
    'KIMIA',
    'CODING',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(selectedCategoryProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('KATEGORI PELAJARAN', style: AppText.labelMd),
            Text(
              'GESER →',
              style: AppText.labelSm.copyWith(color: AppColors.primary),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            children: _categories.map((cat) {
              final isSelected = cat == selected;
              return Padding(
                padding: const EdgeInsets.only(right: 8, bottom: 4),
                child: GestureDetector(
                  onTap: () => ref
                      .read(selectedCategoryProvider.notifier)
                      .setCategory(cat),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.primary : AppColors.white,
                      border: Border.all(color: AppColors.black, width: 3),
                      boxShadow: const [
                        BoxShadow(color: AppColors.black, offset: Offset(4, 4)),
                      ],
                    ),
                    child: Text(
                      cat,
                      style: AppText.labelMd.copyWith(
                        color: isSelected ? AppColors.white : AppColors.black,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

class _SessionList extends ConsumerWidget {
  const _SessionList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionsAsync = ref.watch(publicSessionsProvider);

    return sessionsAsync.when(
      loading: () => const SliverFillRemaining(
        child: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      ),
      error: (e, _) => SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: NeoBox(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.wifi_off, size: 48),
                  const SizedBox(height: 16),
                  Text('Gagal memuat sesi', style: AppText.headlineMd),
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
                    onTap: () => ref.invalidate(publicSessionsProvider),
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
      ),
      data: (sessions) {
        if (sessions.isEmpty) {
          final hasFilter =
              ref.watch(searchQueryProvider).isNotEmpty ||
              ref.watch(selectedCategoryProvider) != 'SEMUA';

          return SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: NeoBox(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.search_off, size: 48),
                      const SizedBox(height: 16),
                      Text(
                        hasFilter ? 'Sesi tidak ditemukan' : 'Belum ada sesi',
                        style: AppText.headlineMd,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        hasFilter
                            ? 'Coba kata kunci atau kategori lain.'
                            : 'Sesi baru akan muncul di sini. Cek lagi nanti.',
                        style: AppText.bodyMd,
                        textAlign: TextAlign.center,
                      ),
                      if (hasFilter) ...[
                        const SizedBox(height: 16),
                        NeoBox(
                          color: AppColors.secondary,
                          onTap: () {
                            ref.read(searchQueryProvider.notifier).setQuery('');
                            ref
                                .read(selectedCategoryProvider.notifier)
                                .setCategory('SEMUA');
                          },
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: Text('RESET FILTER', style: AppText.labelLg),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        final columns = appGridColumns(context);
        final contentWidth = appContentWidth(context);
        const horizontalPadding = 32.0;
        const spacing = 16.0;
        final cardWidth = columns == 1
            ? contentWidth - horizontalPadding
            : (contentWidth - horizontalPadding - spacing * (columns - 1)) /
                  columns;
        final showRecommendation = !userRoleOf(ref.watch(currentUserProvider))
            .isTutor;

        return SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          sliver: SliverToBoxAdapter(
            child: Wrap(
              spacing: spacing,
              runSpacing: 24,
              children: sessions
                  .map(
                    (session) => SizedBox(
                      width: cardWidth,
                      child: _PublicSessionCard(
                        session: session,
                        showRecommendation: showRecommendation,
                      ),
                    ),
                  )
                  .toList(growable: false),
            ),
          ),
        );
      },
    );
  }
}

class _PublicSessionCard extends StatelessWidget {
  final Map<String, dynamic> session;
  final bool showRecommendation;

  const _PublicSessionCard({
    required this.session,
    required this.showRecommendation,
  });

  @override
  Widget build(BuildContext context) {
    final tutor = session['tutor'] as Map<String, dynamic>? ?? {};
    final tutorId = tutor['id']?.toString();
    final tutorName = tutor['name'] as String? ?? 'Tutor';
    final tutorBio = tutor['bio'] as String? ?? 'Tutor Ajarin';
    final rating = (tutor['rating_avg'] as num?)?.toDouble() ?? 0.0;

    final price = (session['price'] as num?)?.toDouble() ?? 0;
    final isFree = price == 0;
    final recommended = showRecommendation && session['recommended'] == true;
    final subject = (session['subject'] as String? ?? '').toUpperCase();
    final title = session['title'] as String? ?? '';
    final quota = session['quota'] as int? ?? 1;
    final enrolledCount = session['enrolled_count'] as int? ?? 0;

    final startTimeStr = session['start_time'] as String?;
    DateTime? st;
    if (startTimeStr != null) {
      st = DateTime.tryParse(startTimeStr)?.toLocal();
    }
    final timeFormatted = st != null
        ? '${DateFormat('dd MMM, HH:mm', 'id_ID').format(st)} WIB'
        : 'Waktu belum ditentukan';

    return GestureDetector(
      onTap: () => context.push('/sesi/${session['id']}'),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.white,
          border: Border.all(color: AppColors.black, width: 3),
          boxShadow: const [
            BoxShadow(color: AppColors.black, offset: Offset(4, 4)),
          ],
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (recommended) ...[
              Transform.rotate(
                angle: -0.03,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.success,
                    border: Border.all(color: AppColors.black, width: 2),
                    boxShadow: const [
                      BoxShadow(color: AppColors.black, offset: Offset(2, 2)),
                    ],
                  ),
                  child: Text('UNTUKMU', style: AppText.labelSm),
                ),
              ),
              const SizedBox(height: 12),
            ],
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.secondary,
                    border: Border.all(color: AppColors.black, width: 2),
                  ),
                  child: Text(subject, style: AppText.labelSm),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    border: Border.all(color: AppColors.black, width: 2),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.group, size: 14),
                      const SizedBox(width: 4),
                      Text(
                        '$enrolledCount/$quota Peserta',
                        style: AppText.labelSm,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(title, style: AppText.headlineMd),
            const SizedBox(height: 12),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: tutorId == null
                  ? null
                  : () => context.push('/tutor/$tutorId'),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  border: Border.all(color: AppColors.black, width: 2),
                ),
                child: Row(
                  children: [
                    UserAvatar(
                      name: tutorName,
                      avatarUrl: tutor['avatar_url'] as String?,
                      size: 44,
                      circle: false,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tutorName,
                            style: AppText.labelLg,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            tutorBio,
                            style: AppText.bodySm.copyWith(
                              color: AppColors.black,
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        border: Border.all(color: AppColors.black, width: 2),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.star, size: 16, color: Colors.amber),
                          const SizedBox(width: 4),
                          Text(
                            rating.toStringAsFixed(1),
                            style: AppText.labelSm,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.calendar_today, size: 18),
                const SizedBox(width: 8),
                Text(
                  '$timeFormatted (${session['duration_minutes']} Menit)',
                  style: AppText.bodySm.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(height: 2, color: AppColors.black),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'INVESTASI SESI',
                      style: AppText.labelSm.copyWith(color: AppColors.black),
                    ),
                    Text(
                      isFree ? 'GRATIS' : 'Rp ${price.toStringAsFixed(0)}',
                      style: AppText.headlineMd.copyWith(
                        color: isFree ? AppColors.secondary : AppColors.black,
                      ),
                    ),
                  ],
                ),
                NeoBox(
                  color: isFree ? AppColors.secondary : AppColors.primary,
                  shadowOffset: 4,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  onTap: () {
                    context.push('/sesi/${session['id']}');
                  },
                  child: Row(
                    children: [
                      Text(
                        isFree ? 'GABUNG GRATIS' : 'DAFTAR SESI',
                        style: AppText.labelLg.copyWith(
                          color: isFree ? AppColors.black : AppColors.white,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        isFree ? Icons.bolt : Icons.arrow_forward,
                        color: isFree ? AppColors.black : AppColors.white,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
