import 'snap_payment_stub.dart'
    if (dart.library.js_interop) 'snap_payment_web.dart'
    as implementation;

/// Membuka Snap popup di web.
///
/// Implementasi web memuat `snap.js` dinamis sesuai environment, memanggil
/// `snap.pay`, lalu meneruskan semua callback ke [onPaymentEvent]. Di platform
/// non-web, stub akan memanggil [onError] karena popup Snap hanya untuk web.
Future<void> startSnapPayment({
  required String snapToken,
  required String clientKey,
  required String environment,
  required void Function() onPaymentEvent,
  required void Function(String message) onError,
}) {
  return implementation.startSnapPayment(
    snapToken: snapToken,
    clientKey: clientKey,
    environment: environment,
    onPaymentEvent: onPaymentEvent,
    onError: onError,
  );
}
