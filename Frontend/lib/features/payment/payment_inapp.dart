import 'package:flutter/material.dart';

import 'payment_inapp_stub.dart'
    if (dart.library.io) 'payment_inapp_webview.dart'
    as implementation;

/// Membuka halaman pembayaran Midtrans di WebView dalam aplikasi.
///
/// Hanya dipakai di Android/iOS. Mengembalikan `true` bila URL finish/gagal
/// terdeteksi, `false` bila pengguna menutup WebView secara manual.
Future<bool> openPaymentWebView(
  BuildContext context, {
  required String redirectUrl,
  required String finishUrl,
}) {
  return implementation.openPaymentWebView(
    context,
    redirectUrl: redirectUrl,
    finishUrl: finishUrl,
  );
}
