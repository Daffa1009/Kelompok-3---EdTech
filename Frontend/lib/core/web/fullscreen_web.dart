import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Fullscreen API browser. Dipakai layar Kelas Live agar panggung bisa
/// memenuhi seluruh layar tanpa chrome browser.
bool get isWebFullscreenSupported => true;

bool get isWebFullscreenActive => web.document.fullscreenElement != null;

Future<void> enterWebFullscreen() async {
  if (isWebFullscreenActive) return;

  final element = web.document.documentElement;
  if (element == null) return;

  try {
    await element.requestFullscreen().toDart;
  } catch (_) {
    // Browser bisa menolak permintaan (mis. iframe tanpa izin). Abaikan
    // supaya tombol lain tetap bisa dipakai.
  }
}

Future<void> exitWebFullscreen() async {
  if (!isWebFullscreenActive) return;

  try {
    await web.document.exitFullscreen().toDart;
  } catch (_) {
    // Sudah keluar atau browser menolak; tidak perlu mengganggu pengguna.
  }
}

Future<void> toggleWebFullscreen() {
  return isWebFullscreenActive ? exitWebFullscreen() : enterWebFullscreen();
}
