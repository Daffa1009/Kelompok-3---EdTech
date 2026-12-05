/// Stub untuk platform non-web. Snap popup tidak tersedia di sini.
Future<void> startSnapPayment({
  required String snapToken,
  required String clientKey,
  required String environment,
  required void Function() onPaymentEvent,
  required void Function(String message) onError,
}) async {
  onError('Pembayaran Snap hanya tersedia di web.');
}
