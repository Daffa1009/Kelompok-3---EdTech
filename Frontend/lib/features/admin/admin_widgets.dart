import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';

/// Format rupiah tanpa desimal untuk seluruh angka uang di area admin.
String rupiah(int value) => NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp ',
  decimalDigits: 0,
).format(value);

String shortDate(DateTime? value) {
  if (value == null) return '-';
  return DateFormat('dd MMM yyyy', 'id_ID').format(value.toLocal());
}

String shortDateTime(DateTime? value) {
  if (value == null) return '-';
  return DateFormat('dd MMM yyyy • HH:mm', 'id_ID').format(value.toLocal());
}

String percentage(double value) =>
    '${value.toStringAsFixed(value % 1 == 0 ? 0 : 1)}%';

class AdminPageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const AdminPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked = constraints.maxWidth < 720;

        final heading = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: AppText.headlineXl),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(subtitle!, style: AppText.bodyMd),
            ],
          ],
        );

        if (trailing == null) return heading;

        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [heading, const SizedBox(height: 12), trailing!],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: heading),
            const SizedBox(width: 16),
            trailing!,
          ],
        );
      },
    );
  }
}

class AdminStatCard extends StatelessWidget {
  final String label;
  final String value;
  final String? caption;
  final Color color;
  final IconData? icon;

  const AdminStatCard({
    super.key,
    required this.label,
    required this.value,
    this.caption,
    this.color = AppColors.white,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final foreground = color == AppColors.primary ? AppColors.white : null;

    return NeoBox(
      color: color,
      shadowOffset: 4,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: foreground),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  label,
                  style: AppText.labelMd.copyWith(color: foreground),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: AppText.headlineLg.copyWith(color: foreground),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (caption != null) ...[
            const SizedBox(height: 4),
            Text(
              caption!,
              style: AppText.bodySm.copyWith(
                color: foreground ?? Colors.black54,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }
}

class AdminFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const AdminFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.white,
          border: Border.all(color: AppColors.black, width: 2),
          boxShadow: selected
              ? const [BoxShadow(color: AppColors.black, offset: Offset(2, 2))]
              : null,
        ),
        child: Text(
          label,
          style: AppText.labelMd.copyWith(
            color: selected ? AppColors.white : AppColors.black,
          ),
        ),
      ),
    );
  }
}

class AdminStatusPill extends StatelessWidget {
  final String status;

  const AdminStatusPill({super.key, required this.status});

  static const _labels = <String, String>{
    'scheduled': 'TERJADWAL',
    'live': 'BERLANGSUNG',
    'done': 'SELESAI',
    'cancelled': 'DIBATALKAN',
    'pending': 'MENUNGGU',
    'paid': 'LUNAS',
    'refund_pending': 'REFUND MENUNGGU',
    'refunded': 'DIREFUND',
    'expired': 'KEDALUWARSA',
    'approved': 'DISETUJUI',
    'rejected': 'DITOLAK',
    'student': 'SISWA',
    'tutor': 'TUTOR',
    'admin': 'ADMIN',
  };

  static Color _color(String status) => switch (status) {
    'done' || 'paid' || 'approved' => AppColors.success,
    'live' || 'pending' || 'refund_pending' => AppColors.secondary,
    'cancelled' || 'rejected' || 'expired' => AppColors.alert,
    'scheduled' => AppColors.white,
    'tutor' => AppColors.primary,
    'admin' => AppColors.alert,
    _ => AppColors.white,
  };

  @override
  Widget build(BuildContext context) {
    final color = _color(status);
    final foreground = color == AppColors.primary || color == AppColors.alert
        ? AppColors.white
        : AppColors.black;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        border: Border.all(color: AppColors.black, width: 2),
      ),
      child: Text(
        _labels[status] ?? status.toUpperCase(),
        style: AppText.labelSm.copyWith(color: foreground),
      ),
    );
  }
}

class AdminLoading extends StatelessWidget {
  const AdminLoading({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 48),
      child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
    );
  }
}

class AdminStateBox extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const AdminStateBox({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return NeoBox(
      shadowOffset: 4,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 44),
          const SizedBox(height: 12),
          Text(title, style: AppText.headlineMd, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(message, style: AppText.bodyMd, textAlign: TextAlign.center),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 16),
            NeoBox(
              color: AppColors.primary,
              shadowOffset: 3,
              onTap: onAction,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                actionLabel!,
                style: AppText.labelLg.copyWith(color: AppColors.white),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class AdminErrorBox extends StatelessWidget {
  final Object error;
  final VoidCallback onRetry;

  const AdminErrorBox({super.key, required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return AdminStateBox(
      icon: Icons.wifi_off,
      title: 'Gagal memuat data',
      message: error is ApiException
          ? (error as ApiException).message
          : 'Terjadi kesalahan. Silakan coba lagi.',
      actionLabel: 'COBA LAGI',
      onAction: onRetry,
    );
  }
}

class AdminPagination extends StatelessWidget {
  final int page;
  final int lastPage;
  final int total;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  const AdminPagination({
    super.key,
    required this.page,
    required this.lastPage,
    required this.total,
    this.onPrevious,
    this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text('$total data', style: AppText.bodySm),
        NeoBox(
          color: AppColors.white,
          shadowOffset: 2,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          onTap: onPrevious,
          child: Text('← SEBELUMNYA', style: AppText.labelSm),
        ),
        Text('Halaman $page dari $lastPage', style: AppText.bodySm),
        NeoBox(
          color: AppColors.white,
          shadowOffset: 2,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          onTap: onNext,
          child: Text('BERIKUTNYA →', style: AppText.labelSm),
        ),
      ],
    );
  }
}

/// Kartu peringatan "Mode uji (sandbox)" untuk semua angka uang.
class AdminSandboxNote extends StatelessWidget {
  final String message;

  const AdminSandboxNote({
    super.key,
    this.message =
        'Mode uji (sandbox) — angka pendapatan berasal dari transaksi '
        'pembayaran Midtrans sandbox, bukan uang sungguhan.',
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.secondary,
        border: Border.all(color: AppColors.black, width: 2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.science_outlined, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(message, style: AppText.bodySm)),
        ],
      ),
    );
  }
}

/// Tabel dengan border tebal; bungkus dengan scroll horizontal di layar sempit.
class AdminTable extends StatelessWidget {
  final List<DataColumn> columns;
  final List<DataRow> rows;

  const AdminTable({super.key, required this.columns, required this.rows});

  @override
  Widget build(BuildContext context) {
    return NeoBox(
      padding: EdgeInsets.zero,
      shadowOffset: 4,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: WidgetStatePropertyAll(AppColors.secondary),
          headingTextStyle: AppText.labelMd,
          dataTextStyle: AppText.bodyMd,
          horizontalMargin: 16,
          columnSpacing: 24,
          dividerThickness: 1.5,
          border: const TableBorder(
            horizontalInside: BorderSide(color: AppColors.black, width: 1),
          ),
          columns: columns,
          rows: rows,
        ),
      ),
    );
  }
}
