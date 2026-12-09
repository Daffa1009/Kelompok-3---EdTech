import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';

/// Bintang rating 1–5 untuk kartu aktivitas.
class ActivityStars extends StatelessWidget {
  final int rating;
  final double size;

  const ActivityStars({super.key, required this.rating, this.size = 16});

  @override
  Widget build(BuildContext context) {
    final safeRating = rating.clamp(0, 5);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        final filled = index < safeRating;
        return Icon(
          filled ? Icons.star : Icons.star_border,
          size: size,
          color: filled ? Colors.amber : AppColors.black,
        );
      }),
    );
  }
}

/// Ringkasan sesi milik tutor di bagian Aktivitas.
class TutorSessionTile extends StatelessWidget {
  final Map<String, dynamic> session;

  const TutorSessionTile({super.key, required this.session});

  @override
  Widget build(BuildContext context) {
    final subject = (session['subject'] as String? ?? '').toUpperCase();
    final status = session['status'] as String? ?? 'scheduled';
    final participants = session['participants_count'] as int? ?? 0;

    return NeoBox(
      shadowOffset: 4,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _SubjectTag(label: subject),
              const Spacer(),
              _StatusTag(status: status),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            session['title'] as String? ?? 'Sesi',
            style: AppText.headlineMd,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.calendar_today, size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  formatActivityDate(
                    session['start_time'] as String?,
                    withTime: true,
                  ),
                  style: AppText.bodySm.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              const Icon(Icons.group, size: 16),
              const SizedBox(width: 4),
              Text('$participants siswa', style: AppText.bodySm),
            ],
          ),
        ],
      ),
    );
  }
}

/// Ulasan siswa yang masuk ke tutor.
class TutorReviewTile extends StatelessWidget {
  final Map<String, dynamic> review;

  const TutorReviewTile({super.key, required this.review});

  @override
  Widget build(BuildContext context) {
    final name = review['student_first_name'] as String? ?? 'Siswa';
    final comment = (review['comment'] as String? ?? '').trim();
    final sessionTitle = review['class_session_title'] as String? ?? '';

    return NeoBox(
      shadowOffset: 4,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ActivityStars(rating: (review['rating'] as num?)?.toInt() ?? 0),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  name,
                  style: AppText.labelLg,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                formatActivityDate(review['created_at'] as String?),
                style: AppText.bodySm,
              ),
            ],
          ),
          if (comment.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(comment, style: AppText.bodyMd),
          ],
          if (sessionTitle.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              sessionTitle,
              style: AppText.bodySm.copyWith(fontWeight: FontWeight.w700),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }
}

/// Riwayat kelas siswa + aksi beri rating bila belum dinilai.
class StudentSessionTile extends StatelessWidget {
  final Map<String, dynamic> session;
  final VoidCallback? onRate;

  const StudentSessionTile({super.key, required this.session, this.onRate});

  @override
  Widget build(BuildContext context) {
    final subject = (session['subject'] as String? ?? '').toUpperCase();
    final tutorName = session['tutor_name'] as String? ?? 'Tutor';
    final review = session['my_review'];
    final myReview = review is Map ? review : null;
    final rating = (myReview?['rating'] as num?)?.toInt();
    final comment = (myReview?['comment'] as String? ?? '').trim();

    return NeoBox(
      shadowOffset: 4,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _SubjectTag(label: subject),
              const Spacer(),
              Text(
                formatActivityDate(session['start_time'] as String?),
                style: AppText.bodySm,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            session['title'] as String? ?? 'Kelas',
            style: AppText.headlineMd,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text('Bersama $tutorName', style: AppText.bodySm),
          const SizedBox(height: 12),
          if (rating != null)
            Row(
              children: [
                ActivityStars(rating: rating),
                if (comment.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      comment,
                      style: AppText.bodySm,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ],
            )
          else
            Align(
              alignment: Alignment.centerLeft,
              child: NeoBox(
                color: AppColors.primary,
                shadowOffset: 4,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                onTap: onRate,
                child: Text(
                  'BERI RATING',
                  style: AppText.labelMd.copyWith(color: AppColors.white),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SubjectTag extends StatelessWidget {
  final String label;

  const _SubjectTag({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.secondary,
        border: Border.all(color: AppColors.black, width: 2),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Text(
        label,
        style: AppText.labelSm,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

class _StatusTag extends StatelessWidget {
  final String status;

  const _StatusTag({required this.status});

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      'done' => ('SELESAI', AppColors.success),
      'cancelled' => ('DIBATALKAN', AppColors.alert),
      'ongoing' => ('BERLANGSUNG', AppColors.secondary),
      _ => ('TERJADWAL', AppColors.white),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        border: Border.all(color: AppColors.black, width: 2),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Text(label, style: AppText.labelSm),
    );
  }
}

String formatActivityDate(String? raw, {bool withTime = false}) {
  final parsed = DateTime.tryParse(raw ?? '');
  if (parsed == null) return '-';

  final local = parsed.toLocal();
  return DateFormat(
    withTime ? 'dd MMM yyyy, HH:mm' : 'dd MMM yyyy',
    'id_ID',
  ).format(local);
}
