import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';
import '../../core/widgets/responsive_content.dart';
import 'review_rating_form.dart';

class ReviewFormScreen extends ConsumerWidget {
  final Map<String, dynamic> session;
  const ReviewFormScreen({super.key, required this.session});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionId = session['id'].toString();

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
      body: SafeArea(
        child: CenteredMaxWidth(
          maxWidth: 560,
          child: SingleChildScrollView(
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
                      Text(session['title'] ?? '', style: AppText.headlineMd),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                ReviewRatingForm(
                  sessionId: sessionId,
                  onSubmitted: () => context.pop(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
