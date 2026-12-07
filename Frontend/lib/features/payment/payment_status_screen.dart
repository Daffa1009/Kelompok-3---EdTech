import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';
import '../sessions/session_detail_provider.dart';
import '../sessions/sessions_provider.dart';
import 'data/enrollment_repository.dart';
import 'payment_inapp.dart';
import 'snap_payment.dart';

/// Layar status pembayaran dengan polling tiap 4 detik.
class PaymentStatusScreen extends ConsumerStatefulWidget {
  final String enrollmentId;
  final Map<String, dynamic>? initialData;

  const PaymentStatusScreen({
    super.key,
    required this.enrollmentId,
    this.initialData,
  });

  @override
  ConsumerState<PaymentStatusScreen> createState() =>
      _PaymentStatusScreenState();
}

class _PaymentStatusScreenState extends ConsumerState<PaymentStatusScreen> {
  static const _pollInterval = Duration(seconds: 4);

  Map<String, dynamic>? _enrollment;
  String? _error;
  bool _loading = true;
  bool _inFlight = false;
  bool _refreshQueued = false;
  bool _refreshQueuedSilent = true;
  bool _paymentBusy = false;
  bool _paymentSyncDone = false;
  bool _checking = false;
  DateTime? _expiresAt;
  Timer? _poll;
  Timer? _countdownTicker;

  bool get _isMobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  bool get _isDesktop => !kIsWeb && !_isMobile;

  @override
  void initState() {
    super.initState();
    _enrollment = widget.initialData;
    _expiresAt = _parseExpiresAt(widget.initialData);
    _loading = widget.initialData == null;
    _refresh();
    _poll = Timer.periodic(_pollInterval, (_) => _refresh(silent: true));
    _countdownTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _expiresAt == null) return;
      if ((_enrollment?['status'] as String?) != 'pending_payment') return;
      // Setelah kedaluwarsa tidak perlu rebuild tiap detik.
      if (_expiresAt!.difference(DateTime.now()).isNegative) return;
      setState(() {});
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    _countdownTicker?.cancel();
    super.dispose();
  }

  DateTime? _parseExpiresAt(Map<String, dynamic>? data) {
    return DateTime.tryParse(data?['expires_at'] as String? ?? '')?.toLocal();
  }

  void _ensurePolling() {
    if (_poll != null && _poll!.isActive) return;

    _poll = Timer.periodic(_pollInterval, (_) => _refresh(silent: true));
  }

  Future<void> _refresh({bool silent = false}) async {
    if (_inFlight) {
      _refreshQueued = true;
      // Permintaan manual (silent=false) menang agar error nyata tetap
      // terlihat meskipun saat itu sedang ada polling otomatis.
      _refreshQueuedSilent = _refreshQueuedSilent && silent;
      return;
    }

    _inFlight = true;

    try {
      final data = await ref
          .read(enrollmentRepositoryProvider)
          .syncPayment(widget.enrollmentId);

      if (!mounted) return;

      setState(() {
        _enrollment = data;
        _expiresAt = _parseExpiresAt(data);
        _error = null;
        _loading = false;
      });

      final status = data['status'] as String?;
      if (status == 'confirmed' || status == 'cancelled') {
        _poll?.cancel();
        _countdownTicker?.cancel();

        if (status == 'confirmed') {
          ref.invalidate(mySchedulesProvider);
          final sessionId = data['class_session_id'];
          if (sessionId != null) {
            ref.invalidate(sessionDetailProvider(sessionId.toString()));
          }
        }
      } else {
        // Pulihkan polling otomatis setelah pengecekan manual berhasil,
        // misalnya setelah sempat gagal karena jaringan.
        _ensurePolling();
      }
    } on ApiException catch (error) {
      if (!mounted) return;

      // 404 dari Midtrans berarti transaksi belum dibuat/diproses. Itu
      // kondisi normal untuk pembayaran yang belum selesai, bukan error
      // yang perlu ditampilkan merah.
      final treatAsPending =
          error.code == 'not_found' ||
          error.code == 'payment_not_found' ||
          error.code == 'transaction_not_found';

      if (treatAsPending) {
        if (_enrollment != null) {
          if (_error != null) {
            setState(() => _error = null);
          }
          if (!silent) {
            _showMessage('Pembayaran belum diproses. Coba lagi sebentar lagi.');
          }
          return;
        }

        // Data awal tidak tersedia (mis. halaman di-refresh di web). Ambil
        // enrollment tanpa memanggil Midtrans agar status pending tetap
        // tampil sebagai halaman normal, bukan error merah.
        try {
          final data = await ref
              .read(enrollmentRepositoryProvider)
              .show(widget.enrollmentId);

          if (!mounted) return;

          setState(() {
            _enrollment = data;
            _expiresAt = _parseExpiresAt(data);
            _error = null;
            _loading = false;
          });

          if (!silent) {
            _showMessage('Pembayaran belum diproses. Coba lagi sebentar lagi.');
          }
          return;
        } catch (fallbackError) {
          debugPrint('[PaymentStatus] gagal memuat enrollment: $fallbackError');
        }
      }

      debugPrint('[PaymentStatus] sync gagal (silent=$silent): $error');

      // Polling otomatis tidak boleh mengganggu tampilan ketika data
      // enrollment sudah ada. Error hanya muncul saat pengecekan manual.
      if (silent && _enrollment != null) return;

      setState(() {
        _error = error.message;
        _loading = false;
      });

      if (error.code == 'payment_unavailable' ||
          error.code == 'payment_status_unavailable' ||
          error.code == 'invalid_response' ||
          error.code == 'forbidden') {
        _poll?.cancel();
      }
    } finally {
      _inFlight = false;

      if (_refreshQueued && mounted) {
        _refreshQueued = false;
        final queuedSilent = _refreshQueuedSilent;
        _refreshQueuedSilent = true;
        unawaited(_refresh(silent: queuedSilent));
      }
    }
  }

  Future<void> _checkNow() async {
    if (_checking) return;

    setState(() => _checking = true);
    await _refresh();

    if (!mounted) return;
    setState(() => _checking = false);
  }

  /// Dipanggil sekali per percobaan pembayaran. Callback sukses dan
  /// penutupan popup/WebView tidak boleh memicu sync ganda.
  void _handlePaymentEvent() {
    if (!mounted || _paymentSyncDone) return;

    _paymentSyncDone = true;
    unawaited(_refresh());
  }

  Future<void> _startPayment(PaymentDetails payment) async {
    if (_paymentBusy) return;

    setState(() {
      _paymentBusy = true;
      _paymentSyncDone = false;
    });

    try {
      if (kIsWeb) {
        if (!payment.canOpenWeb) {
          _showMessage(
            'Info pembayaran belum lengkap. Coba cek status sekarang.',
          );
          return;
        }

        await startSnapPayment(
          snapToken: payment.snapToken!,
          clientKey: payment.clientKey,
          environment: payment.environment,
          onPaymentEvent: _handlePaymentEvent,
          onError: _showMessage,
        );
        return;
      }

      if (_isMobile) {
        if (!payment.canOpenMobile) {
          _showMessage(
            'Halaman pembayaran belum tersedia. Coba cek status sekarang.',
          );
          return;
        }

        await openPaymentWebView(
          context,
          redirectUrl: payment.redirectUrl!,
          finishUrl: payment.finishRedirectUrl,
        );

        _handlePaymentEvent();
        return;
      }

      _showMessage(
        'Pembayaran in-app tidak tersedia di desktop. '
        'Gunakan web atau aplikasi Android/iOS.',
      );
    } finally {
      if (mounted) {
        setState(() => _paymentBusy = false);
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final enrollment = _enrollment;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.black),
          onPressed: () => context.pop(),
        ),
        title: Text('STATUS PEMBAYARAN', style: AppText.headlineMd),
        centerTitle: true,
      ),
      body: enrollment == null
          ? (_loading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  )
                : _ErrorView(message: _error, onRetry: _refresh))
          : _buildContent(enrollment),
    );
  }

  Widget _buildContent(Map<String, dynamic> enrollment) {
    final status = enrollment['status'] as String? ?? 'pending_payment';
    final pending = status == 'pending_payment';
    final session = enrollment['class_session'] is Map
        ? Map<String, dynamic>.from(enrollment['class_session'] as Map)
        : null;
    final transaction = enrollment['transaction'] is Map
        ? Map<String, dynamic>.from(enrollment['transaction'] as Map)
        : null;
    final payment = PaymentDetails.fromData(enrollment);
    final sessionId = enrollment['class_session_id']?.toString();

    final tutor = session?['tutor'] is Map
        ? Map<String, dynamic>.from(session!['tutor'] as Map)
        : const <String, dynamic>{};
    final startTime = DateTime.tryParse(session?['start_time'] as String? ?? '')
        ?.toLocal();
    final schedule = startTime != null
        ? '${DateFormat('EEEE, dd MMM yyyy').format(startTime)} • '
              '${DateFormat('HH:mm').format(startTime)} WIB'
        : null;
    final total =
        (transaction?['amount'] as num?)?.toDouble() ??
        (session?['price'] as num?)?.toDouble() ??
        0;
    final durationMinutes = session?['duration_minutes'] as int?;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _StatusHeader(
                status: status,
                countdown: pending
                    ? _countdown(enrollment['expires_at'] as String?)
                    : null,
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.alert.withValues(alpha: 0.12),
                    border: Border.all(color: AppColors.alert, width: 2),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.error_outline, size: 18),
                      const SizedBox(width: 8),
                      Expanded(child: Text(_error!, style: AppText.bodySm)),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
              _OrderDetailsCard(
                subject: session?['subject'] as String?,
                title: session?['title'] as String?,
                tutorName: tutor['name'] as String?,
                schedule: schedule,
                durationMinutes: durationMinutes,
                orderId: transaction?['order_id'] as String?,
                total: total,
              ),
              if (pending) ...[
                const SizedBox(height: 12),
                if (_poll != null && _poll!.isActive)
                  Center(
                    child: Text(
                      'Status diperiksa otomatis setiap 4 detik.',
                      style: AppText.bodySm,
                      textAlign: TextAlign.center,
                    ),
                  ),
              ],
              const SizedBox(height: 24),
              if (pending) ...[
                if (_isDesktop)
                  const _DesktopPaymentNotice()
                else if (_canOpenPayment(payment))
                  NeoBox(
                    color: AppColors.primary,
                    shadowOffset: _paymentBusy ? 0 : 6,
                    onTap: _paymentBusy ? null : () => _startPayment(payment!),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (_paymentBusy)
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              color: AppColors.white,
                              strokeWidth: 2,
                            ),
                          )
                        else
                          const Icon(
                            Icons.payment,
                            color: AppColors.white,
                            size: 18,
                          ),
                        const SizedBox(width: 8),
                        Text(
                          _paymentBusy
                              ? 'MEMBUKA PEMBAYARAN...'
                              : 'BAYAR SEKARANG',
                          style: AppText.labelLg.copyWith(
                            color: AppColors.white,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      border: Border.all(color: AppColors.black, width: 2),
                    ),
                    child: Text(
                      'Info pembayaran belum tersedia. '
                      'Gunakan tombol cek status di bawah.',
                      style: AppText.bodySm,
                      textAlign: TextAlign.center,
                    ),
                  ),
                const SizedBox(height: 12),
                NeoBox(
                  color: AppColors.white,
                  shadowOffset: _checking ? 0 : 4,
                  onTap: _checking ? null : _checkNow,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (_checking)
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      else
                        const Icon(Icons.refresh, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        _checking
                            ? 'MEMERIKSA STATUS...'
                            : 'CEK STATUS SEKARANG',
                        style: AppText.labelLg,
                      ),
                    ],
                  ),
                ),
              ],
              if (status == 'confirmed')
                NeoBox(
                  color: AppColors.primary,
                  shadowOffset: 4,
                  onTap: () => context.go('/jadwal'),
                  child: Center(
                    child: Text(
                      'LIHAT JADWAL',
                      style: AppText.labelLg.copyWith(color: AppColors.white),
                    ),
                  ),
                ),
              if (status == 'cancelled')
                NeoBox(
                  color: AppColors.alert,
                  shadowOffset: 4,
                  onTap: sessionId == null
                      ? null
                      : () => context.go('/sesi/$sessionId'),
                  child: Center(
                    child: Text(
                      'KEMBALI KE DETAIL',
                      style: AppText.labelLg.copyWith(color: AppColors.black),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  bool _canOpenPayment(PaymentDetails? payment) {
    if (payment == null) return false;

    if (kIsWeb) return payment.canOpenWeb;

    return payment.canOpenMobile;
  }

  String? _countdown(String? expiresAt) {
    final expires = DateTime.tryParse(expiresAt ?? '')?.toLocal();
    if (expires == null) return null;

    final remaining = expires.difference(DateTime.now());
    if (remaining.inSeconds <= 0) return 'Kedaluwarsa';

    final hours = remaining.inHours;
    final minutes = remaining.inMinutes % 60;
    final seconds = remaining.inSeconds % 60;
    final clock = hours > 0
        ? '$hours:${minutes.toString().padLeft(2, '0')}:'
              '${seconds.toString().padLeft(2, '0')}'
        : '$minutes:${seconds.toString().padLeft(2, '0')}';

    return 'Sisa waktu $clock';
  }
}

class _DesktopPaymentNotice extends StatelessWidget {
  const _DesktopPaymentNotice();

  @override
  Widget build(BuildContext context) {
    return NeoBox(
      shadowOffset: 4,
      child: Column(
        children: [
          const Icon(Icons.desktop_access_disabled, size: 32),
          const SizedBox(height: 8),
          Text(
            'Pembayaran in-app tidak tersedia di desktop.',
            style: AppText.bodyMd,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            'Gunakan aplikasi web atau Android/iOS untuk membayar.',
            style: AppText.bodySm,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _StatusHeader extends StatelessWidget {
  final String status;
  final String? countdown;

  const _StatusHeader({required this.status, this.countdown});

  @override
  Widget build(BuildContext context) {
    final (
      Color color,
      IconData icon,
      String title,
      String subtitle,
    ) = switch (status) {
      'confirmed' => (
        AppColors.success,
        Icons.check_circle,
        'PEMBAYARAN BERHASIL',
        'Kamu sudah terdaftar. Sampai jumpa di kelas!',
      ),
      'cancelled' => (
        AppColors.alert,
        Icons.cancel,
        'PEMBAYARAN GAGAL',
        'Kursi sudah dilepas. Silakan daftar ulang jika masih tersedia.',
      ),
      _ => (
        AppColors.secondary,
        Icons.hourglass_top,
        'MENUNGGU PEMBAYARAN',
        'Selesaikan pembayaran sebelum batas waktu berakhir.',
      ),
    };

    return NeoBox(
      color: color,
      shadowOffset: 6,
      child: Column(
        children: [
          Icon(icon, size: 48, color: AppColors.black),
          const SizedBox(height: 12),
          Text(title, style: AppText.headlineMd, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(subtitle, style: AppText.bodyMd, textAlign: TextAlign.center),
          if (countdown != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.white,
                border: Border.all(color: AppColors.black, width: 2),
              ),
              child: Text(countdown!, style: AppText.labelLg),
            ),
          ],
        ],
      ),
    );
  }
}

class _OrderDetailsCard extends StatelessWidget {
  final String? subject;
  final String? title;
  final String? tutorName;
  final String? schedule;
  final int? durationMinutes;
  final String? orderId;
  final double total;

  const _OrderDetailsCard({
    required this.subject,
    required this.title,
    required this.tutorName,
    required this.schedule,
    required this.durationMinutes,
    required this.orderId,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    final subjectText = (subject ?? '').toUpperCase();

    return NeoBox(
      shadowOffset: 4,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('DETAIL PESANAN', style: AppText.labelLg),
          const SizedBox(height: 12),
          if (subjectText.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.secondary,
                border: Border.all(color: AppColors.black, width: 2),
              ),
              child: Text(subjectText, style: AppText.labelMd),
            ),
            const SizedBox(height: 8),
          ],
          Text(
            (title ?? '').isNotEmpty ? title! : 'Sesi Kelas',
            style: AppText.headlineMd,
          ),
          const SizedBox(height: 12),
          _DetailRow(label: 'Order ID', value: orderId ?? '-'),
          _DetailRow(label: 'Tutor', value: tutorName ?? '-'),
          _DetailRow(
            label: 'Jadwal',
            value: schedule ?? 'Jadwal belum tersedia',
          ),
          if (durationMinutes != null)
            _DetailRow(label: 'Durasi', value: '$durationMinutes menit'),
          const SizedBox(height: 4),
          Container(height: 2, color: AppColors.black),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('TOTAL', style: AppText.labelLg),
              Text(
                total == 0 ? 'GRATIS' : 'Rp ${total.toStringAsFixed(0)}',
                style: AppText.headlineMd.copyWith(
                  color: total == 0 ? AppColors.secondary : AppColors.black,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 76, child: Text(label, style: AppText.bodySm)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: AppText.bodyMd,
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String? message;
  final Future<void> Function() onRetry;

  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: NeoBox(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48),
              const SizedBox(height: 12),
              Text(
                message ?? 'Gagal memuat status pembayaran.',
                style: AppText.bodyMd,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              NeoBox(
                color: AppColors.secondary,
                shadowOffset: 4,
                onTap: onRetry,
                child: Center(child: Text('COBA LAGI', style: AppText.labelLg)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
