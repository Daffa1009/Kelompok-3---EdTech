import 'package:flutter/material.dart';

/// WebView pembayaran tidak tersedia di platform ini.
Future<bool> openPaymentWebView(
  BuildContext context, {
  required String redirectUrl,
  required String finishUrl,
}) async {
  return false;
}
