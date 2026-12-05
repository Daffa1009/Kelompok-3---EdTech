import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

@JS('snap')
external JSObject? get _snap;

Future<void>? _snapJsLoading;

const _sandboxSnapUrl = 'https://app.sandbox.midtrans.com/snap/snap.js';
const _productionSnapUrl = 'https://app.midtrans.com/snap/snap.js';

/// Memuat `snap.js` sesuai environment, lalu membuka popup Snap.
Future<void> startSnapPayment({
  required String snapToken,
  required String clientKey,
  required String environment,
  required void Function() onPaymentEvent,
  required void Function(String message) onError,
}) async {
  if (snapToken.isEmpty) {
    onError(
      'Token pembayaran tidak tersedia. Coba cek status atau daftar ulang.',
    );
    return;
  }

  if (clientKey.isEmpty) {
    onError('Client Key Midtrans belum dikonfigurasi di server.');
    return;
  }

  try {
    await _ensureSnapLoaded(clientKey, environment);
  } catch (_) {
    onError(
      'Gagal memuat halaman pembayaran Midtrans. '
      'Periksa koneksi lalu coba lagi.',
    );
    return;
  }

  final snap = _snap;
  if (snap == null) {
    onError('Halaman pembayaran Midtrans tidak tersedia. Coba lagi.');
    return;
  }

  final completer = Completer<void>();

  void settle() {
    onPaymentEvent();
    if (!completer.isCompleted) {
      completer.complete();
    }
  }

  final options = JSObject();
  options.setProperty('onSuccess'.toJS, (() => settle()).toJS);
  options.setProperty('onPending'.toJS, (() => onPaymentEvent()).toJS);
  options.setProperty('onClose'.toJS, (() => settle()).toJS);
  options.setProperty(
    'onError'.toJS,
    (() {
      onError('Pembayaran gagal. Silakan coba lagi atau pilih metode lain.');
      settle();
    }).toJS,
  );

  try {
    snap.callMethod('pay'.toJS, snapToken.toJS, options);
  } catch (_) {
    onError('Pembayaran tidak bisa dibuka. Coba lagi.');
    settle();
    return;
  }

  // Tunggu sampai popup ditutup agar tombol tidak membuka popup kedua.
  await completer.future;
}

Future<void> _ensureSnapLoaded(String clientKey, String environment) {
  if (_snap != null) {
    return Future<void>.value();
  }

  final inFlight = _snapJsLoading;
  if (inFlight != null) {
    return inFlight;
  }

  final completer = Completer<void>();
  final script = web.document.createElement('script') as web.HTMLScriptElement;
  final url = environment == 'production'
      ? _productionSnapUrl
      : _sandboxSnapUrl;

  script.src = url;
  script.setAttribute('data-client-key', clientKey);
  script.setAttribute('data-ajarin-snap', 'true');

  script.addEventListener(
    'load',
    ((web.Event _) {
      if (!completer.isCompleted) {
        completer.complete();
      }
    }).toJS,
  );

  script.addEventListener(
    'error',
    ((web.Event _) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('snap.js gagal dimuat'));
      }
    }).toJS,
  );

  final parent = web.document.head ?? web.document.body;
  if (parent == null) {
    completer.completeError(StateError('Dokumen belum siap'));
  } else {
    parent.append(script);
  }

  _snapJsLoading = completer.future
      .timeout(const Duration(seconds: 15))
      .catchError((Object error) {
        _snapJsLoading = null;
        script.remove();
        throw error;
      });

  return _snapJsLoading!;
}
