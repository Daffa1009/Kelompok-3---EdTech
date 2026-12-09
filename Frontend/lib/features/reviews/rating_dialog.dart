import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import 'review_rating_form.dart';

/// Dialog rating dari riwayat aktivitas. Mengembalikan `true` bila rating
/// berhasil disimpan.
Future<bool> showReviewRatingDialog(
  BuildContext context, {
  required String sessionId,
  required String sessionTitle,
}) async {
  final submitted = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.white,
              border: Border.all(color: AppColors.black, width: 4),
              borderRadius: BorderRadius.circular(4),
              boxShadow: const [
                BoxShadow(color: AppColors.black, offset: Offset(6, 6)),
              ],
            ),
            padding: const EdgeInsets.all(16),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('BERI RATING', style: AppText.headlineMd),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.of(dialogContext).pop(false),
                        child: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    sessionTitle,
                    style: AppText.bodyMd,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 24),
                  ReviewRatingForm(
                    sessionId: sessionId,
                    successMessage: 'Rating berhasil disimpan!',
                    onSubmitted: () => Navigator.of(dialogContext).pop(true),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  return submitted ?? false;
}
