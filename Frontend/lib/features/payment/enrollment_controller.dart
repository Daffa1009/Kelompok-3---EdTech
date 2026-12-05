import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/api_exception.dart';
import '../sessions/session_detail_provider.dart';
import '../sessions/sessions_provider.dart';
import 'data/enrollment_repository.dart';

final enrollmentControllerProvider =
    NotifierProvider<EnrollmentController, bool>(EnrollmentController.new);

class EnrollmentController extends Notifier<bool> {
  @override
  bool build() => false;

  Future<void> enroll(
    BuildContext context,
    Map<String, dynamic> session,
  ) async {
    if (state) return;
    state = true;

    try {
      final sessionId = session['id'].toString();
      final result = await ref
          .read(enrollmentRepositoryProvider)
          .enroll(sessionId, paymentChannel: _paymentChannel);
      ref.invalidate(sessionDetailProvider(sessionId));
      ref.invalidate(mySchedulesProvider);

      if (!context.mounted) return;

      final enrollment = result['enrollment'];
      final enrollmentId = enrollment is Map
          ? enrollment['id']?.toString()
          : null;
      final status = enrollment is Map ? enrollment['status'] as String? : null;

      if (status != 'pending_payment' || enrollmentId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Berhasil mendaftar sesi.')),
        );

        // Kembali ke Detail Sesi agar status "SUDAH TERDAFTAR" langsung
        // terlihat.
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/sesi/$sessionId');
        }
        return;
      }

      // Pembayaran dibuka dari layar status lewat tombol "Bayar Sekarang".
      // Data enroll dipakai sebagai tampilan awal agar tombol bayar langsung
      // tersedia meski sync pertama belum selesai.
      context.push('/pembayaran/$enrollmentId', extra: result);
    } on ApiException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal mendaftar sesi. Coba lagi.')),
        );
      }
    } finally {
      state = false;
    }
  }

  String get _paymentChannel {
    if (kIsWeb) return 'web';

    if (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS) {
      return 'mobile';
    }

    return 'web';
  }
}
