import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';
import 'admin_widgets.dart';
import 'data/admin_repository.dart';

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  static const _ranges = [
    (value: '7d', label: '7 HARI'),
    (value: '30d', label: '30 HARI'),
    (value: 'all', label: 'SEMUA'),
  ];

  void _refresh(WidgetRef ref) {
    ref.invalidate(adminSummaryProvider);
    ref.invalidate(adminSeriesProvider);
    ref.invalidate(adminTopProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final range = ref.watch(adminRangeProvider);
    final summaryAsync = ref.watch(adminSummaryProvider);
    final seriesAsync = ref.watch(adminSeriesProvider);
    final topAsync = ref.watch(adminTopProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminPageHeader(
            title: 'DASHBOARD',
            subtitle: 'Ringkasan operasional Ajarin.',
            trailing: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final item in _ranges)
                  AdminFilterChip(
                    label: item.label,
                    selected: range == item.value,
                    onTap: () => ref
                        .read(adminRangeProvider.notifier)
                        .select(item.value),
                  ),
                NeoBox(
                  color: AppColors.white,
                  shadowOffset: 2,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  onTap: () => _refresh(ref),
                  child: const Icon(Icons.refresh, size: 18),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          summaryAsync.when(
            loading: () => const AdminLoading(),
            error: (error, _) => AdminErrorBox(
              error: error,
              onRetry: () => ref.invalidate(adminSummaryProvider),
            ),
            data: (summary) => _SummarySection(
              summary: summary,
              onOpenVerification: () => context.go('/admin/verifikasi'),
            ),
          ),
          const SizedBox(height: 24),
          _DashboardSection(
            title: 'TREN PENDAPATAN',
            subtitle: 'Pendapatan dari transaksi berstatus lunas.',
            child: seriesAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 80),
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
              ),
              error: (error, _) => AdminErrorBox(
                error: error,
                onRetry: () => ref.invalidate(adminSeriesProvider),
              ),
              data: (series) => _RevenueChart(series: series),
            ),
          ),
          const SizedBox(height: 20),
          _DashboardSection(
            title: 'SESI SELESAI',
            subtitle: 'Jumlah sesi yang selesai per hari.',
            child: seriesAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 80),
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
              ),
              error: (error, _) => AdminErrorBox(
                error: error,
                onRetry: () => ref.invalidate(adminSeriesProvider),
              ),
              data: (series) => _SessionChart(series: series),
            ),
          ),
          const SizedBox(height: 24),
          topAsync.when(
            loading: () => const AdminLoading(),
            error: (error, _) => AdminErrorBox(
              error: error,
              onRetry: () => ref.invalidate(adminTopProvider),
            ),
            data: (top) => _TopSection(top: top),
          ),
        ],
      ),
    );
  }
}

class _SummarySection extends StatelessWidget {
  final AdminSummary summary;
  final VoidCallback onOpenVerification;

  const _SummarySection({
    required this.summary,
    required this.onOpenVerification,
  });

  @override
  Widget build(BuildContext context) {
    final cards = <Widget>[
      AdminStatCard(
        label: 'PENDAPATAN KOTOR',
        value: rupiah(summary.grossRevenue),
        caption: 'Setelah refund • ${summary.paidTransactions} transaksi lunas',
        color: AppColors.primary,
        icon: Icons.payments_outlined,
      ),
      AdminStatCard(
        label: 'KOMISI PLATFORM',
        value: rupiah(summary.platformFee),
        caption: 'Bagian tutor ${rupiah(summary.tutorShare)}',
        color: AppColors.success,
        icon: Icons.account_balance_wallet_outlined,
      ),
      AdminStatCard(
        label: 'SISWA',
        value: summary.students.toString(),
        caption: '${summary.totalUsers} total pengguna',
        icon: Icons.school_outlined,
      ),
      AdminStatCard(
        label: 'TUTOR TERVERIFIKASI',
        value: summary.approvedTutors.toString(),
        caption:
            '${summary.pendingTutors} menunggu • '
            '${summary.rejectedTutors} ditolak',
        icon: Icons.verified_outlined,
      ),
      AdminStatCard(
        label: 'SESI SELESAI',
        value: summary.sessionsDone.toString(),
        caption:
            '${summary.scheduledSessions} terjadwal • '
            '${summary.liveSessions} berlangsung',
        icon: Icons.event_available_outlined,
      ),
      AdminStatCard(
        label: 'PENDAFTARAN AKTIF',
        value: summary.confirmedEnrollments.toString(),
        caption: 'Rata-rata isi kursi ${percentage(summary.seatOccupancy)}',
        icon: Icons.groups_outlined,
      ),
      AdminStatCard(
        label: 'RATING RATA-RATA',
        value: summary.averageRating.toStringAsFixed(2),
        caption: 'Dari seluruh ulasan siswa',
        icon: Icons.star_outline,
      ),
      AdminStatCard(
        label: 'REFUND MENUNGGU',
        value: summary.pendingRefundCount.toString(),
        caption: rupiah(summary.pendingRefundValue),
        icon: Icons.assignment_return_outlined,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AdminSandboxNote(),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 1200
                ? 4
                : constraints.maxWidth >= 780
                ? 2
                : 1;
            final gap = 12.0 * (columns - 1);
            final itemWidth = (constraints.maxWidth - gap) / columns;

            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final card in cards)
                  SizedBox(width: itemWidth, child: card),
              ],
            );
          },
        ),
        if (summary.waitingVerification > 0) ...[
          const SizedBox(height: 12),
          NeoBox(
            color: AppColors.secondary,
            shadowOffset: 4,
            onTap: onOpenVerification,
            child: Row(
              children: [
                const Icon(Icons.notification_important_outlined, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${summary.waitingVerification} TUTOR MENUNGGU VERIFIKASI',
                        style: AppText.labelLg,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Tinjau pengajuan tutor supaya mereka bisa membuat sesi.',
                        style: AppText.bodySm,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text('TINJAU →', style: AppText.labelMd),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _DashboardSection extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;

  const _DashboardSection({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return NeoBox(
      shadowOffset: 4,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: AppText.headlineMd),
          const SizedBox(height: 2),
          Text(subtitle, style: AppText.bodySm),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _RevenueChart extends StatelessWidget {
  final List<AdminSeriesPoint> series;

  const _RevenueChart({required this.series});

  @override
  Widget build(BuildContext context) {
    if (series.isEmpty) {
      return const AdminStateBox(
        icon: Icons.show_chart,
        title: 'Belum ada data',
        message: 'Belum ada pendapatan pada rentang ini.',
      );
    }

    final maxRevenue = series.fold<int>(
      0,
      (max, point) => point.revenue > max ? point.revenue : max,
    );
    final spots = [
      for (var i = 0; i < series.length; i++)
        FlSpot(i.toDouble(), series[i].revenue.toDouble()),
    ];

    return SizedBox(
      height: 260,
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: (series.length - 1).toDouble(),
          minY: 0,
          maxY: maxRevenue == 0 ? 1 : maxRevenue * 1.2,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (value) => FlLine(
              color: Colors.black.withValues(alpha: 0.12),
              strokeWidth: 1,
            ),
          ),
          borderData: FlBorderData(
            show: true,
            border: Border.all(color: AppColors.black, width: 2),
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 54,
                getTitlesWidget: (value, meta) => Text(
                  NumberFormat.compact(locale: 'id_ID').format(value),
                  style: AppText.labelSm,
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                interval: (series.length / 4).ceilToDouble().clamp(1, 999),
                getTitlesWidget: (value, meta) {
                  final index = value.round();
                  if (index < 0 || index >= series.length) {
                    return const SizedBox.shrink();
                  }

                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      DateFormat('dd/MM').format(series[index].date),
                      style: AppText.labelSm,
                    ),
                  );
                },
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => AppColors.black,
              getTooltipItems: (spots) => spots
                  .map(
                    (spot) => LineTooltipItem(
                      rupiah(spot.y.round()),
                      AppText.labelMd.copyWith(color: AppColors.white),
                    ),
                  )
                  .toList(growable: false),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              color: AppColors.primary,
              barWidth: 3,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(
                show: true,
                color: AppColors.primary.withValues(alpha: 0.15),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SessionChart extends StatelessWidget {
  final List<AdminSeriesPoint> series;

  const _SessionChart({required this.series});

  @override
  Widget build(BuildContext context) {
    if (series.isEmpty) {
      return const AdminStateBox(
        icon: Icons.bar_chart,
        title: 'Belum ada data',
        message: 'Belum ada sesi selesai pada rentang ini.',
      );
    }

    final maxSessions = series.fold<int>(
      0,
      (max, point) => point.sessions > max ? point.sessions : max,
    );
    final labelInterval = (series.length / 6).ceilToDouble().clamp(1, 999);

    return SizedBox(
      height: 220,
      child: BarChart(
        BarChartData(
          maxY: (maxSessions == 0 ? 1 : maxSessions * 1.2).toDouble(),
          minY: 0,
          alignment: BarChartAlignment.spaceAround,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (value) => FlLine(
              color: Colors.black.withValues(alpha: 0.12),
              strokeWidth: 1,
            ),
          ),
          borderData: FlBorderData(
            show: true,
            border: Border.all(color: AppColors.black, width: 2),
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 32,
                getTitlesWidget: (value, meta) =>
                    Text(value.round().toString(), style: AppText.labelSm),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                getTitlesWidget: (value, meta) {
                  final index = value.round();
                  if (index < 0 ||
                      index >= series.length ||
                      index % labelInterval != 0) {
                    return const SizedBox.shrink();
                  }

                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      DateFormat('dd/MM').format(series[index].date),
                      style: AppText.labelSm,
                    ),
                  );
                },
              ),
            ),
          ),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => AppColors.black,
              getTooltipItem: (group, groupIndex, rod, rodIndex) =>
                  BarTooltipItem(
                    '${rod.toY.round()} sesi',
                    AppText.labelMd.copyWith(color: AppColors.white),
                  ),
            ),
          ),
          barGroups: [
            for (var i = 0; i < series.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: series[i].sessions.toDouble(),
                    color: AppColors.secondary,
                    width: 10,
                    borderSide: const BorderSide(
                      color: AppColors.black,
                      width: 1.5,
                    ),
                    borderRadius: BorderRadius.zero,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _TopSection extends StatelessWidget {
  final AdminTop top;

  const _TopSection({required this.top});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;

        final tutors = _TopList(
          title: 'TUTOR TERBAIK',
          subtitle: 'Berdasarkan sesi selesai dan rating.',
          icon: Icons.workspace_premium_outlined,
          emptyMessage: 'Belum ada sesi selesai.',
          items: [
            for (final tutor in top.tutors)
              (
                title: tutor.name,
                subtitle: [
                  tutor.institution,
                  '${tutor.sessionsCompleted} sesi',
                  tutor.ratingCount == 0
                      ? 'belum ada rating'
                      : '★ ${tutor.ratingAvg.toStringAsFixed(2)} '
                            '(${tutor.ratingCount})',
                ].whereType<String>().where((v) => v.isNotEmpty).join(' • '),
                value: tutor.sessionsCompleted.toString(),
              ),
          ],
        );

        final subjects = _TopList(
          title: 'MAPEL TERPOPULER',
          subtitle: 'Berdasarkan pendaftaran terkonfirmasi.',
          icon: Icons.menu_book_outlined,
          emptyMessage: 'Belum ada pendaftaran.',
          items: [
            for (final subject in top.subjects)
              (
                title: subject.subject,
                subtitle: '${subject.enrollments} pendaftaran',
                value: subject.enrollments.toString(),
              ),
          ],
        );

        if (!wide) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [tutors, const SizedBox(height: 20), subjects],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: tutors),
            const SizedBox(width: 20),
            Expanded(child: subjects),
          ],
        );
      },
    );
  }
}

class _TopList extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final String emptyMessage;
  final List<({String title, String subtitle, String value})> items;

  const _TopList({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.emptyMessage,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return NeoBox(
      shadowOffset: 4,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: AppText.headlineMd)),
            ],
          ),
          const SizedBox(height: 2),
          Text(subtitle, style: AppText.bodySm),
          const SizedBox(height: 12),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(emptyMessage, style: AppText.bodyMd),
            )
          else
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const Divider(height: 16, color: Colors.black26),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == 0 ? AppColors.primary : AppColors.secondary,
                      border: Border.all(color: AppColors.black, width: 2),
                    ),
                    child: Text(
                      '${i + 1}',
                      style: AppText.labelSm.copyWith(
                        color: i == 0 ? AppColors.white : AppColors.black,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          items[i].title,
                          style: AppText.labelLg,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          items[i].subtitle,
                          style: AppText.bodySm,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(items[i].value, style: AppText.labelLg),
                ],
              ),
            ],
        ],
      ),
    );
  }
}
