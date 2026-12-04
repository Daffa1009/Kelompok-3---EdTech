import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/network/api_exception.dart';
import '../sessions/session_detail_provider.dart';
import '../sessions/sessions_provider.dart';
import 'data/enrollment_repository.dart';

final enrollmentControllerProvider =
    NotifierProvider<EnrollmentController, bool>(EnrollmentController.new);

class EnrollmentController extends Notifier<bool> {
  @override
  bool build() => false;

  Future<void> enroll(BuildContext context, Map<String, dynamic> session) async {
    if (state) return;
    state = true;

    try {
      final sessionId = session['id'].toString();
      final result =
          await ref.read(enrollmentRepositoryProvider).enroll(sessionId);
      ref.invalidate(sessionDetailProvider(sessionId));
      ref.invalidate(mySchedulesProvider);

      if (!context.mounted) return;

      final enrollment = result['enrollment'];
      final enrollmentId =
          enrollment is Map ? enrollment['id']?.toString() : null;
      final redirectUrl = result['redirect_url'] as String?;

      if (redirectUrl == null || redirectUrl.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Berhasil mendaftar sesi.')),
        );

        // Kembali ke Detail Sesi agar status "SUDAH TERDAFTAR" langsung
        // terlihat (layar Jadwal siswa dilengkapi di Milestone 6).
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/sesi/$sessionId');
        }
        return;
      }

      final opened = await _openPaymentPage(context, redirectUrl);
      if (!context.mounted) return;

      if (!opened) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Halaman pembayaran tidak bisa dibuka otomatis. '
              'Gunakan tombol Buka Pembayaran di layar status.',
            ),
          ),
        );
      }

      if (enrollmentId != null) {
        context.push('/pembayaran/$enrollmentId');
      }
    } on ApiException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message)),
        );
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

  Future<bool> _openPaymentPage(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) {
      return false;
    }

    try {
      return await launchUrl(uri, mode: LaunchMode.platformDefault);
    } catch (_) {
      return false;
    }
  }
}
