import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';
import '../../core/widgets/responsive_content.dart';
import '../sessions/session_detail_provider.dart';
import 'enrollment_controller.dart';

/// Ringkasan sebelum mendaftar / membayar.
class CheckoutScreen extends ConsumerWidget {
  final String sessionId;
  const CheckoutScreen({super.key, required this.sessionId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionAsync = ref.watch(sessionDetailProvider(sessionId));
    final loading = ref.watch(enrollmentControllerProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.black),
          onPressed: () => context.pop(),
        ),
        title: Text('CHECKOUT', style: AppText.headlineMd),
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
          final tutorName = tutor['name'] as String? ?? 'Tutor';
          final rating = (tutor['rating_avg'] as num?)?.toDouble() ?? 0.0;

          final title = session['title'] as String? ?? '';
          final subject = (session['subject'] as String? ?? '').toUpperCase();
          final price = (session['price'] as num?)?.toDouble() ?? 0;
          final isFree = price == 0;
          final duration = session['duration_minutes'] as int? ?? 60;
          final sisaKuota = session['sisa_kuota'] as int? ?? 0;

          final startTime = session['start_time'] as String?;
          DateTime? st;
          if (startTime != null) {
            st = DateTime.tryParse(startTime)?.toLocal();
          }
          final schedule = st != null
              ? '${DateFormat('EEEE, dd MMM yyyy').format(st)} • '
                    '${DateFormat('HH:mm').format(st)} WIB'
              : 'Jadwal belum tersedia';

          return CenteredMaxWidth(
            maxWidth: 640,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('RINGKASAN PENDAFTARAN', style: AppText.labelLg),
                  const SizedBox(height: 16),
                  NeoBox(
                    shadowOffset: 4,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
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
                          ),
                          child: Text(subject, style: AppText.labelMd),
                        ),
                        const SizedBox(height: 12),
                        Text(title, style: AppText.headlineLg),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: AppColors.secondary,
                                border: Border.all(
                                  color: AppColors.black,
                                  width: 3,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  tutorName.isNotEmpty ? tutorName[0] : '?',
                                  style: AppText.headlineMd.copyWith(
                                    color: AppColors.white,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(tutorName, style: AppText.headlineMd),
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
                          ],
                        ),
                        const Divider(
                          height: 24,
                          thickness: 2,
                          color: AppColors.black,
                        ),
                        _SummaryRow(
                          icon: Icons.calendar_today,
                          label: 'JADWAL',
                          value: schedule,
                        ),
                        const SizedBox(height: 12),
                        _SummaryRow(
                          icon: Icons.hourglass_bottom,
                          label: 'DURASI',
                          value: '$duration menit',
                        ),
                        const SizedBox(height: 12),
                        _SummaryRow(
                          icon: Icons.group,
                          label: 'SISA KUOTA',
                          value: '$sisaKuota kursi',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  NeoBox(
                    color: AppColors.white,
                    shadowOffset: 4,
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('TOTAL BAYAR', style: AppText.labelSm),
                              const SizedBox(height: 4),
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
                        ),
                        if (isFree)
                          const Icon(
                            Icons.bolt,
                            size: 32,
                            color: AppColors.secondary,
                          )
                        else
                          const Icon(Icons.payments_outlined, size: 32),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isFree
                          ? AppColors.secondary.withValues(alpha: 0.25)
                          : AppColors.white,
                      border: Border.all(color: AppColors.black, width: 2),
                    ),
                    child: Text(
                      isFree
                          ? 'Sesi ini gratis. Setelah konfirmasi, kamu langsung '
                                'terdaftar tanpa proses pembayaran.'
                          : 'Kamu akan diarahkan ke halaman pembayaran Midtrans. '
                                'Selesaikan pembayaran dalam 15 menit agar kursi '
                                'tidak dilepas.',
                      style: AppText.bodySm,
                    ),
                  ),
                  const SizedBox(height: 24),
                  NeoBox(
                    color: isFree ? AppColors.secondary : AppColors.primary,
                    shadowOffset: loading ? 0 : 4,
                    onTap: loading
                        ? null
                        : () {
                            ref
                                .read(enrollmentControllerProvider.notifier)
                                .enroll(context, session);
                          },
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
                            isFree ? 'GABUNG GRATIS' : 'BAYAR SEKARANG',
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
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: Text(
                      'Harga dan ketersediaan kursi dihitung di server.',
                      style: AppText.bodySm,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _SummaryRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.black),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppText.labelSm),
              const SizedBox(height: 2),
              Text(value, style: AppText.bodyMd),
            ],
          ),
        ),
      ],
    );
  }
}
