/// Versi non-web: layar penuh ditangani oleh sistem operasi/perangkat.
bool get isWebFullscreenSupported => false;

bool get isWebFullscreenActive => false;

Future<void> enterWebFullscreen() async {}

Future<void> exitWebFullscreen() async {}

Future<void> toggleWebFullscreen() async {}
