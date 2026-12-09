import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';
import '../sessions/sessions_provider.dart';
import 'data/review_repository.dart';

/// Form rating 1–5 + komentar. Dipakai bersama oleh layar penuh dan dialog
/// "BERI RATING" di riwayat aktivitas siswa.
class ReviewRatingForm extends ConsumerStatefulWidget {
  final String sessionId;
  final VoidCallback? onSubmitted;
  final String successMessage;

  const ReviewRatingForm({
    super.key,
    required this.sessionId,
    this.onSubmitted,
    this.successMessage = 'Review berhasil dikirim!',
  });

  @override
  ConsumerState<ReviewRatingForm> createState() => _ReviewRatingFormState();
}

class _ReviewRatingFormState extends ConsumerState<ReviewRatingForm> {
  int _rating = 5;
  final _commentController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submitReview() async {
    if (_isSubmitting) return;

    final comment = _commentController.text.trim();

    if (comment.length > 300) {
      _showSnack('Komentar maksimal 300 karakter.');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      await ref
          .read(reviewRepositoryProvider)
          .submit(
            sessionId: widget.sessionId,
            rating: _rating,
            comment: comment.isEmpty ? null : comment,
          );

      ref.invalidate(mySchedulesProvider);

      if (mounted) {
        _showSnack(widget.successMessage);
        widget.onSubmitted?.call();
      }
    } on ApiException catch (e) {
      if (mounted) _showSnack(e.message);
    } catch (_) {
      if (mounted) _showSnack('Gagal mengirim review.');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String get _ratingLabel => switch (_rating) {
    5 => 'Luar Biasa!',
    4 => 'Bagus',
    3 => 'Cukup',
    2 => 'Kurang',
    _ => 'Buruk',
  };

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'RATING KAMU',
          style: AppText.labelLg,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(5, (index) {
            final starValue = index + 1;
            return GestureDetector(
              onTap: () => setState(() => _rating = starValue),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Icon(
                  starValue <= _rating ? Icons.star : Icons.star_border,
                  color: starValue <= _rating ? Colors.amber : AppColors.black,
                  size: 48,
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 8),
        Text(
          _ratingLabel,
          style: AppText.headlineLg,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 32),
        Text('KOMENTAR (OPSIONAL)', style: AppText.labelLg),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.white,
            border: Border.all(color: AppColors.black, width: 3),
            boxShadow: const [
              BoxShadow(color: AppColors.black, offset: Offset(4, 4)),
            ],
          ),
          child: TextField(
            controller: _commentController,
            maxLines: 4,
            maxLength: 300,
            style: AppText.bodyMd,
            decoration: InputDecoration(
              hintText: 'Tulis komentar kamu...',
              hintStyle: AppText.bodyMd.copyWith(color: AppColors.black),
              border: InputBorder.none,
              counterStyle: AppText.labelSm,
            ),
          ),
        ),
        const SizedBox(height: 24),
        NeoBox(
          color: AppColors.primary,
          shadowOffset: 4,
          onTap: _isSubmitting ? null : _submitReview,
          child: Center(
            child: _isSubmitting
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      color: AppColors.white,
                      strokeWidth: 2,
                    ),
                  )
                : Text(
                    'KIRIM REVIEW',
                    style: AppText.labelLg.copyWith(color: AppColors.white),
                  ),
          ),
        ),
      ],
    );
  }
}
