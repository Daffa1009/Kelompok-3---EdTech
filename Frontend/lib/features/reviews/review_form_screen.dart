import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';
import '../sessions/sessions_provider.dart';
import 'data/review_repository.dart';

class ReviewFormScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> session;
  const ReviewFormScreen({super.key, required this.session});

  @override
  ConsumerState<ReviewFormScreen> createState() => _ReviewFormScreenState();
}

class _ReviewFormScreenState extends ConsumerState<ReviewFormScreen> {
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
    setState(() => _isSubmitting = true);

    try {
      await ref
          .read(reviewRepositoryProvider)
          .submit(
            sessionId: widget.session['id'].toString(),
            rating: _rating,
            comment: _commentController.text.trim().isEmpty
                ? null
                : _commentController.text.trim(),
          );

      if (mounted) {
        ref.invalidate(mySchedulesProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Review berhasil dikirim!')),
        );
        context.pop();
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Gagal mengirim review.')));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.black),
          onPressed: () => context.pop(),
        ),
        title: Text('BERI RATING', style: AppText.headlineMd),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NeoBox(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Sesi:', style: AppText.labelSm),
                  const SizedBox(height: 4),
                  Text(
                    widget.session['title'] ?? '',
                    style: AppText.headlineMd,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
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
                      color: starValue <= _rating
                          ? Colors.amber
                          : AppColors.black,
                      size: 48,
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 8),
            Text(
              _rating == 5
                  ? 'Luar Biasa!'
                  : _rating == 4
                  ? 'Bagus'
                  : _rating == 3
                  ? 'Cukup'
                  : _rating == 2
                  ? 'Kurang'
                  : 'Buruk',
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
                style: AppText.bodyMd,
                decoration: InputDecoration(
                  hintText: 'Tulis komentar kamu...',
                  hintStyle: AppText.bodyMd.copyWith(color: AppColors.black),
                  border: InputBorder.none,
                ),
              ),
            ),
            const SizedBox(height: 32),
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
        ),
      ),
    );
  }
}
