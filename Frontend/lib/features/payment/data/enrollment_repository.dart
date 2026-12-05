import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';

final enrollmentRepositoryProvider = Provider<EnrollmentRepository>(
  (ref) => EnrollmentRepository(ref.watch(apiClientProvider)),
);

/// Info pembayaran Midtrans yang aman dipakai client.
///
/// Server Key tidak pernah ada di sini; backend hanya mengirim token,
/// redirect URL, Client Key, dan nama environment.
class PaymentDetails {
  final String? snapToken;
  final String? redirectUrl;
  final String clientKey;
  final String environment;
  final String finishRedirectUrl;

  const PaymentDetails({
    this.snapToken,
    this.redirectUrl,
    required this.clientKey,
    required this.environment,
    this.finishRedirectUrl = '',
  });

  bool get canOpenWeb =>
      snapToken != null && snapToken!.isNotEmpty && clientKey.isNotEmpty;

  bool get canOpenMobile => redirectUrl != null && redirectUrl!.isNotEmpty;

  bool get isProduction => environment == 'production';

  static PaymentDetails? fromData(Map<String, dynamic> data) {
    final raw = data['payment'];
    if (raw is! Map) return null;

    final snapToken = raw['snap_token']?.toString();
    final redirectUrl = raw['redirect_url']?.toString();
    final clientKey = raw['client_key']?.toString() ?? '';
    final environment = raw['environment']?.toString() ?? 'sandbox';
    final finishRedirectUrl = raw['finish_redirect_url']?.toString() ?? '';

    if ((snapToken == null || snapToken.isEmpty) &&
        (redirectUrl == null || redirectUrl.isEmpty)) {
      return null;
    }

    return PaymentDetails(
      snapToken: snapToken,
      redirectUrl: redirectUrl,
      clientKey: clientKey,
      environment: environment,
      finishRedirectUrl: finishRedirectUrl,
    );
  }
}

/// Daftar enrollment + waktu server saat respons dibuat.
class EnrollmentListResult {
  final List<Map<String, dynamic>> items;
  final DateTime serverTime;
  final String tab;

  const EnrollmentListResult({
    required this.items,
    required this.serverTime,
    required this.tab,
  });
}

/// Sumber data pendaftaran & pembayaran.
///
/// Semua keputusan harga, kuota, dan status pembayaran dihitung di backend.
class EnrollmentRepository {
  EnrollmentRepository(this._client);

  final ApiClient _client;

  static const _invalidResponse = ApiException(
    message: 'Respons server tidak valid.',
    code: 'invalid_response',
  );

  /// Daftar sesi. Gratis → langsung `confirmed`; berbayar → `pending_payment`
  /// beserta info pembayaran Midtrans.
  ///
  /// [paymentChannel] (`web`/`mobile`) menentukan apakah backend perlu
  /// menambahkan finish callback untuk WebView mobile.
  Future<Map<String, dynamic>> enroll(
    String sessionId, {
    String? paymentChannel,
  }) async {
    final data = await _client.post(
      '/class-sessions/$sessionId/enroll',
      data: paymentChannel == null ? null : {'payment_channel': paymentChannel},
    );
    return _dataFrom(data);
  }

  /// Status enrollment terkini (tanpa memanggil Midtrans).
  Future<Map<String, dynamic>> show(String enrollmentId) async {
    final data = await _client.get('/enrollments/$enrollmentId');
    return _dataFrom(data);
  }

  /// Jadwal siswa. `tab` = `upcoming` atau `done`.
  Future<EnrollmentListResult> mine({String? tab}) async {
    final data = await _client.get('/me/enrollments', query: {'tab': ?tab});

    if (data is Map && data['data'] is List) {
      final items = (data['data'] as List)
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

      DateTime serverTime = DateTime.now();
      var resolvedTab = tab ?? 'upcoming';

      if (data['meta'] is Map) {
        final meta = data['meta'] as Map;
        final rawTime = meta['server_time'];
        if (rawTime is String) {
          serverTime = DateTime.tryParse(rawTime) ?? serverTime;
        }
        final rawTab = meta['tab'];
        if (rawTab is String) resolvedTab = rawTab;
      }

      return EnrollmentListResult(
        items: items,
        serverTime: serverTime,
        tab: resolvedTab,
      );
    }

    throw _invalidResponse;
  }

  /// Tanya status ke Midtrans lalu simpan hasilnya (untuk lokal tanpa webhook).
  Future<Map<String, dynamic>> syncPayment(String enrollmentId) async {
    final data = await _client.post('/enrollments/$enrollmentId/sync-payment');
    return _dataFrom(data);
  }

  /// Menerima envelope `{data: {...}}`.
  Map<String, dynamic> _dataFrom(dynamic data) {
    if (data is Map && data['data'] is Map) {
      return Map<String, dynamic>.from(data['data'] as Map);
    }
    throw _invalidResponse;
  }
}
