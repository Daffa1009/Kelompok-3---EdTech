import 'package:crop_your_image/crop_your_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';
import '../auth/auth_error_mapper.dart';

/// Layar crop foto profil 1:1 sebelum diunggah sebagai JPEG 512x512.
class AvatarCropScreen extends StatefulWidget {
  final Uint8List imageBytes;

  const AvatarCropScreen({super.key, required this.imageBytes});

  @override
  State<AvatarCropScreen> createState() => _AvatarCropScreenState();
}

class _AvatarCropScreenState extends State<AvatarCropScreen> {
  final CropController _controller = CropController();
  late Uint8List _currentBytes;
  bool _circlePreview = true;
  bool _ready = false;
  bool _processing = false;

  @override
  void initState() {
    super.initState();
    _currentBytes = widget.imageBytes;
  }

  void _togglePreviewShape(bool circle) {
    if (_processing || _circlePreview == circle) return;
    setState(() => _circlePreview = circle);
    _controller.withCircleUi = circle;
  }

  Future<void> _rotateRight() async {
    if (_processing || !_ready) return;

    setState(() {
      _processing = true;
      _ready = false;
    });

    try {
      final rotated = await compute(_rotateImage90, _currentBytes);
      if (!mounted) return;
      _currentBytes = rotated;
      _controller.image = rotated;
    } catch (error) {
      if (mounted) {
        _showError(mapAvatarError(error));
      }
    } finally {
      if (mounted) {
        setState(() => _processing = false);
      }
    }
  }

  void _save() {
    if (_processing || !_ready) return;
    setState(() => _processing = true);
    _controller.crop();
  }

  Future<void> _handleCropResult(CropResult result) async {
    if (result is CropFailure) {
      if (!mounted) return;
      setState(() => _processing = false);
      _showError(mapAvatarError(result.cause));
      return;
    }

    if (result is! CropSuccess) {
      if (mounted) setState(() => _processing = false);
      return;
    }

    try {
      final resized = await compute(_resizeToAvatarJpeg, result.croppedImage);
      if (!mounted) return;
      Navigator.of(context).pop(resized);
    } catch (error) {
      if (!mounted) return;
      setState(() => _processing = false);
      _showError(mapAvatarError(error));
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('ATUR FOTO PROFIL', style: AppText.headlineMd),
                  ),
                  NeoBox(
                    padding: const EdgeInsets.all(8),
                    onTap: _processing
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: const Icon(Icons.close, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Geser dan perbesar foto di dalam bingkai.',
                style: AppText.bodySm,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _ShapeChip(
                    label: 'BULAT',
                    selected: _circlePreview,
                    onTap: () => _togglePreviewShape(true),
                  ),
                  const SizedBox(width: 8),
                  _ShapeChip(
                    label: 'PERSEGI',
                    selected: !_circlePreview,
                    onTap: () => _togglePreviewShape(false),
                  ),
                  const Spacer(),
                  NeoBox(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    onTap: _processing || !_ready ? null : _rotateRight,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.rotate_right, size: 16),
                        const SizedBox(width: 4),
                        Text('PUTAR', style: AppText.labelMd),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.black,
                    border: Border.all(color: AppColors.black, width: 3),
                    borderRadius: BorderRadius.circular(4),
                    boxShadow: const [
                      BoxShadow(color: AppColors.black, offset: Offset(4, 4)),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Crop(
                          image: _currentBytes,
                          controller: _controller,
                          aspectRatio: 1,
                          withCircleUi: _circlePreview,
                          interactive: true,
                          fixCropRect: true,
                          baseColor: AppColors.black,
                          maskColor: Colors.black.withValues(alpha: 0.55),
                          radius: 4,
                          scrollZoomSensitivity: 0.08,
                          initialRectBuilder:
                              InitialRectBuilder.withSizeAndRatio(
                                size: 0.85,
                                aspectRatio: 1,
                              ),
                          progressIndicator: const Center(
                            child: CircularProgressIndicator(
                              color: AppColors.primary,
                            ),
                          ),
                          onStatusChanged: (status) {
                            if (!mounted) return;
                            final nextReady =
                                status != CropStatus.loading &&
                                status != CropStatus.nothing;
                            if (nextReady != _ready) {
                              setState(() => _ready = nextReady);
                            }
                          },
                          onCropped: _handleCropResult,
                        ),
                        if (_processing)
                          Container(
                            color: Colors.black.withValues(alpha: 0.45),
                            alignment: Alignment.center,
                            child: const CircularProgressIndicator(
                              color: AppColors.primary,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: NeoBox(
                      color: AppColors.white,
                      shadowOffset: 4,
                      onTap: _processing
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: Center(
                        child: Text('BATAL', style: AppText.labelLg),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: NeoBox(
                      color: AppColors.primary,
                      shadowOffset: 4,
                      onTap: _processing || !_ready ? null : _save,
                      child: Center(
                        child: Text(
                          _processing ? 'MEMPROSES...' : 'SIMPAN',
                          style: AppText.labelLg.copyWith(
                            color: AppColors.black,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShapeChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ShapeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.secondary : AppColors.white,
          border: Border.all(color: AppColors.black, width: 2),
          borderRadius: BorderRadius.circular(4),
          boxShadow: const [
            BoxShadow(color: AppColors.black, offset: Offset(2, 2)),
          ],
        ),
        child: Text(label, style: AppText.labelMd),
      ),
    );
  }
}

Uint8List _rotateImage90(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw const ApiException(
      message: 'File harus berupa gambar JPG, PNG, atau WebP.',
      code: 'invalid_image',
    );
  }
  final rotated = img.copyRotate(decoded, angle: 90);
  return Uint8List.fromList(img.encodeJpg(rotated, quality: 95));
}

Uint8List _resizeToAvatarJpeg(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw const ApiException(
      message: 'File harus berupa gambar JPG, PNG, atau WebP.',
      code: 'invalid_image',
    );
  }

  final resized = img.copyResize(
    decoded,
    width: 512,
    height: 512,
    interpolation: img.Interpolation.linear,
  );

  return Uint8List.fromList(img.encodeJpg(resized, quality: 85));
}
