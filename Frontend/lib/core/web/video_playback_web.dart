import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Memastikan semua elemen `<video>` milik Agora Web SDK siap diputar.
///
/// Browser modern (terutama Safari/Firefox) bisa memblokir autoplay video
/// remote yang membawa audio. Kita set atribut yang dibutuhkan lalu panggil
/// `play()` secara eksplisit. Jika promise ditolak karena kebijakan autoplay,
/// error diabaikan dan fungsi ini dipanggil ulang setelah interaksi pengguna.
void ensureWebVideoPlayback() {
  final videos = web.document.querySelectorAll('video');

  for (var index = 0; index < videos.length; index++) {
    final element = videos.item(index);
    if (element == null) continue;
    // querySelectorAll('video') hanya mengembalikan elemen video, jadi cast
    // ini aman dan menghindari runtime check antar tipe JS interop.
    final video = element as web.HTMLVideoElement;

    video.autoplay = true;
    video.playsInline = true;
    video.setAttribute('playsinline', 'true');
    video.setAttribute('webkit-playsinline', 'true');
    video.style.objectFit = 'cover';

    try {
      final playback = video.play();
      unawaited(
        playback.toDart.then<void>(
          (_) {},
          onError: (Object _) {
            // Autoplay diblokir browser. Akan dicoba lagi saat pengguna
            // menyentuh layar atau menekan tombol kontrol.
          },
        ),
      );
    } catch (_) {
      // Elemen belum siap (mis. belum ada source). Aman untuk dilewati.
    }
  }
}
