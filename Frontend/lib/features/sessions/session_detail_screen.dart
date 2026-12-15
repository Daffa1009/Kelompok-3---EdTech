import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';
import '../../core/widgets/responsive_content.dart';
import '../../core/widgets/user_avatar.dart';
import '../auth/auth_provider.dart';
import '../auth/user_role.dart';
import 'session_detail_provider.dart';
import '../payment/enrollment_controller.dart';

class SessionDetailScreen extends ConsumerWidget {
  final String sessionId;
  const SessionDetailScreen({super.key, required this.sessionId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionAsync = ref.watch(sessionDetailProvider(sessionId));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.black),
          onPressed: () => context.pop(),
        ),
        title: Text('DETAIL SESI', style: AppText.headlineMd),
        centerTitle: true,
      ),
      body: sessionAsync.when(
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
                    onTap: () =>
                        ref.invalidate(sessionDetailProvider(sessionId)),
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
        data: (session) {
          final tutor = session['tutor'] as Map<String, dynamic>? ?? {};
          final tutorId = tutor['id']?.toString();
          final tutorName = tutor['name'] as String? ?? 'Tutor';
          final tutorBio = tutor['bio'] as String? ?? 'Tutor Ajarin';
          final rating = (tutor['rating_avg'] as num?)?.toDouble() ?? 0.0;

          final quota = session['quota'] as int? ?? 1;
          final terisi = session['enrolled_count'] as int? ?? 0;
          final sisaKuota =
              session['sisa_kuota'] as int? ?? (quota - terisi).clamp(0, quota);

          final enrollment = session['enrollment'] as Map<String, dynamic>?;
          final enrollmentId = enrollment?['id']?.toString();
          final enrollmentStatus = enrollment?['status'] as String?;
          final enrollmentExpiresAt = DateTime.tryParse(
            enrollment?['expires_at'] as String? ?? '',
          )?.toLocal();
          final isAlreadyEnrolled = enrollmentStatus == 'confirmed';
          final isPendingPayment =
              enrollmentStatus == 'pending_payment' &&
              enrollmentExpiresAt != null &&
              enrollmentExpiresAt.isAfter(DateTime.now());
          final isOwner = session['is_owner'] == true;
          final isStudent = userRoleOf(ref.watch(currentUserProvider))
              .isStudent;

          final status = session['status'] as String? ?? 'scheduled';
          final isCancelled = status == 'cancelled';
          final hasStarted = status == 'live' || status == 'done';

          final title = session['title'] as String? ?? '';
          final subject = (session['subject'] as String? ?? '').toUpperCase();
          final desc = session['description'] as String? ?? '';
          final price = (session['price'] as num?)?.toDouble() ?? 0;
          final isFree = price == 0;
          final duration = session['duration_minutes'] as int? ?? 60;

          final stStr = session['start_time'] as String?;
          DateTime? st;
          if (stStr != null) st = DateTime.tryParse(stStr)?.toLocal();
          final dateFormatted = st != null
              ? DateFormat('EEEE, dd MMM', 'id_ID').format(st)
              : 'Waktu belum ditentukan';
          final timeFormatted = st != null
              ? '${DateFormat('HH:mm').format(st)} - ${DateFormat('HH:mm').format(st.add(Duration(minutes: duration)))} WIB'
              : '-';

          final isFull = sisaKuota <= 0;
          final loading = ref.watch(enrollmentControllerProvider);
          final canEnroll =
              isStudent &&
              !isOwner &&
              !isCancelled &&
              !hasStarted &&
              !isAlreadyEnrolled &&
              !isPendingPayment &&
              !isFull;
          final canOpenPayment = isPendingPayment && enrollmentId != null;
          final ctaEnabled = (canEnroll || canOpenPayment) && !loading;

          final String enrollLabel;
          final Color enrollColor;
          if (isOwner) {
            enrollLabel = 'SESI ANDA';
            enrollColor = AppColors.background;
          } else if (!isStudent) {
            enrollLabel = 'KHUSUS SISWA';
            enrollColor = AppColors.background;
          } else if (isCancelled) {
            enrollLabel = 'SESI DIBATALKAN';
            enrollColor = AppColors.background;
          } else if (hasStarted) {
            enrollLabel = status == 'done'
                ? 'SESI SELESAI'
                : 'SESI BERLANGSUNG';
            enrollColor = AppColors.background;
          } else if (isAlreadyEnrolled) {
            enrollLabel = 'SUDAH TERDAFTAR';
            enrollColor = AppColors.background;
          } else if (isPendingPayment) {
            enrollLabel = 'LANJUTKAN PEMBAYARAN';
            enrollColor = AppColors.primary;
          } else if (isFull) {
            enrollLabel = 'KUOTA PENUH';
            enrollColor = AppColors.background;
          } else if (isFree) {
            enrollLabel = 'GABUNG GRATIS';
            enrollColor = AppColors.secondary;
          } else {
            enrollLabel = 'DAFTAR SEKARANG';
            enrollColor = AppColors.primary;
          }

          return Stack(
            children: [
              CenteredMaxWidth(
                maxWidth: 900,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(
                    left: 16,
                    right: 16,
                    top: 24,
                    bottom: 100,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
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
                            child: Text(subject, style: AppText.labelSm),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary,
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
                              'LIVE INTERAKTIF',
                              style: AppText.labelSm.copyWith(
                                color: AppColors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(title, style: AppText.headlineXl),
                      const SizedBox(height: 24),
                      NeoBox(
                        shadowOffset: 4,
                        onTap: tutorId == null
                            ? null
                            : () => context.push('/tutor/$tutorId'),
                        child: Row(
                          children: [
                            UserAvatar(
                              name: tutorName,
                              avatarUrl: tutor['avatar_url'] as String?,
                              size: 60,
                              circle: false,
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(tutorName, style: AppText.headlineMd),
                                  Text(
                                    tutorBio,
                                    style: AppText.bodySm.copyWith(
                                      color: AppColors.black,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.star,
                                        size: 16,
                                        color: Colors.amber,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        rating.toStringAsFixed(1),
                                        style: AppText.labelSm,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('LIHAT PROFIL', style: AppText.labelSm),
                                const SizedBox(height: 4),
                                const Icon(Icons.arrow_forward, size: 18),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (desc.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.white,
                            border: Border.all(
                              color: AppColors.black,
                              width: 2,
                            ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            desc,
                            style: AppText.bodyMd.copyWith(
                              fontStyle: FontStyle.italic,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Expanded(
                            child: _InfoCard(
                              icon: Icons.calendar_today,
                              label: 'TANGGAL',
                              value: dateFormatted,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _InfoCard(
                              icon: Icons.schedule,
                              label: 'JAM TAYANG',
                              value: timeFormatted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _InfoCard(
                              icon: Icons.hourglass_bottom,
                              label: 'DURASI',
                              value: '$duration Menit',
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _InfoCard(
                              icon: Icons.group,
                              label: 'SISA KUOTA',
                              value: '$sisaKuota dari $quota Kursi',
                              bgColor: isFull
                                  ? AppColors.alert
                                  : AppColors.secondary,
                              valueColor: AppColors.black,
                            ),
                          ),
                        ],
                      ),
                      if (isOwner) ...[
                        const SizedBox(height: 16),
                        NeoBox(
                          color: AppColors.secondary,
                          shadowOffset: 4,
                          onTap: () => context.push('/peserta/$sessionId'),
                          child: Row(
                            children: [
                              const Icon(Icons.groups_outlined),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('PESERTA', style: AppText.labelLg),
                                    Text(
                                      '$terisi dari $quota kursi terisi',
                                      style: AppText.bodySm,
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                'LIHAT PESERTA →',
                                style: AppText.labelMd.copyWith(
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.only(
                    left: 16,
                    right: 16,
                    top: 12,
                    bottom: 24,
                  ),
                  decoration: const BoxDecoration(
                    color: AppColors.white,
                    border: Border(
                      top: BorderSide(color: AppColors.black, width: 3),
                    ),
                  ),
                  child: CenteredMaxWidth(
                    maxWidth: 868,
                    child: Row(
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'HARGA TIKET',
                              style: AppText.labelSm.copyWith(
                                color: AppColors.black,
                              ),
                            ),
                            Text(
                              isFree
                                  ? 'GRATIS'
                                  : 'Rp ${price.toStringAsFixed(0)}',
                              style: AppText.headlineLg.copyWith(
                                color: isFree
                                    ? AppColors.secondary
                                    : AppColors.black,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 24),
                        Expanded(
                          child: NeoBox(
                            color: enrollColor,
                            shadowOffset: ctaEnabled ? 4 : 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            onTap: ctaEnabled
                                ? () {
                                    if (canEnroll) {
                                      context.push('/checkout/$sessionId');
                                    } else {
                                      context.push('/pembayaran/$enrollmentId');
                                    }
                                  }
                                : null,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (loading)
                                  const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      color: AppColors.black,
                                      strokeWidth: 2,
                                    ),
                                  )
                                else ...[
                                  Text(
                                    enrollLabel,
                                    style: AppText.labelLg.copyWith(
                                      color: enrollColor == AppColors.primary
                                          ? AppColors.white
                                          : AppColors.black,
                                    ),
                                  ),
                                  if (canEnroll || canOpenPayment) ...[
                                    const SizedBox(width: 8),
                                    Icon(
                                      isFree ? Icons.bolt : Icons.arrow_forward,
                                      color: enrollColor == AppColors.primary
                                          ? AppColors.white
                                          : AppColors.black,
                                      size: 18,
                                    ),
                                  ],
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color bgColor;
  final Color valueColor;

  const _InfoCard({
    required this.icon,
    required this.label,
    required this.value,
    this.bgColor = AppColors.white,
    this.valueColor = AppColors.black,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
        border: Border.all(color: AppColors.black, width: 3),
        boxShadow: const [
          BoxShadow(color: AppColors.black, offset: Offset(4, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: valueColor),
              const SizedBox(width: 4),
              Text(label, style: AppText.labelSm.copyWith(color: valueColor)),
            ],
          ),
          const SizedBox(height: 4),
          Text(value, style: AppText.headlineMd.copyWith(color: valueColor)),
        ],
      ),
    );
  }
}
