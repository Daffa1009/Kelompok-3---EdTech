import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';
import '../../core/widgets/responsive_content.dart';
import '../../core/widgets/user_avatar.dart';
import '../account/activity_tiles.dart';
import '../auth/auth_provider.dart';
import 'data/tutor_repository.dart';

/// Profil tutor publik: header, statistik, bio, mapel, sesi mendatang, ulasan.
class TutorProfileScreen extends ConsumerStatefulWidget {
  final String tutorId;

  const TutorProfileScreen({super.key, required this.tutorId});

  @override
  ConsumerState<TutorProfileScreen> createState() => _TutorProfileScreenState();
}

class _TutorProfileScreenState extends ConsumerState<TutorProfileScreen> {
  final List<Map<String, dynamic>> _reviews = [];
  int _page = 0;
  bool _loadingReviews = false;
  bool _hasMoreReviews = true;
  bool _loadedReviewsOnce = false;
  Object? _reviewsError;

  @override
  void initState() {
    super.initState();
    _loadMoreReviews();
  }

  Future<void> _loadMoreReviews() async {
    if (_loadingReviews || !_hasMoreReviews) return;

    setState(() {
      _loadingReviews = true;
      _reviewsError = null;
    });

    try {
      final nextPage = _page + 1;
      final result = await ref
          .read(tutorRepositoryProvider)
          .reviews(widget.tutorId, page: nextPage);

      if (!mounted) return;

      setState(() {
        _page = nextPage;
        _reviews.addAll(result.items);
        _hasMoreReviews = nextPage < result.lastPage;
        _loadedReviewsOnce = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _reviewsError = error;
        _loadedReviewsOnce = true;
      });
    } finally {
      if (mounted) {
        setState(() => _loadingReviews = false);
      }
    }
  }

  Future<void> _reloadReviews() async {
    setState(() {
      _reviews.clear();
      _page = 0;
      _hasMoreReviews = true;
      _loadedReviewsOnce = false;
      _reviewsError = null;
    });
    await _loadMoreReviews();
  }

  Future<void> _openEditProfile() async {
    await context.push('/akun/edit');
    ref.invalidate(tutorProfileProvider(widget.tutorId));
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(tutorProfileProvider(widget.tutorId));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.black),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/beranda');
            }
          },
        ),
        title: Text('PROFIL TUTOR', style: AppText.headlineMd),
        centerTitle: true,
      ),
      body: profileAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: _ErrorBox(
              message: _errorMessage(e),
              onRetry: () =>
                  ref.invalidate(tutorProfileProvider(widget.tutorId)),
            ),
          ),
        ),
        data: (tutor) => SafeArea(
          child: CenteredMaxWidth(
            maxWidth: 1100,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: _buildContent(tutor),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(Map<String, dynamic> tutor) {
    final currentUser = ref.watch(currentUserProvider);
    final isOwn =
        currentUser != null &&
        currentUser['id']?.toString() == tutor['id']?.toString();
    final isWide = context.isDesktopLayout;

    final bio = (tutor['bio'] as String? ?? '').trim();
    final expertise = _stringList(tutor['expertise_subjects']);

    final profileColumn = <Widget>[
      _HeaderCard(tutor: tutor, isOwn: isOwn, onEdit: _openEditProfile),
      const SizedBox(height: 24),
      _StatsRow(tutor: tutor),
      if (bio.isNotEmpty) ...[
        const SizedBox(height: 24),
        const _SectionTitle('TENTANG TUTOR'),
        const SizedBox(height: 12),
        NeoBox(shadowOffset: 4, child: Text(bio, style: AppText.bodyMd)),
      ],
      if (expertise.isNotEmpty) ...[
        const SizedBox(height: 24),
        const _SectionTitle('MAPEL KEAHLIAN'),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: expertise
              .map((subject) => _SubjectChip(label: subject))
              .toList(growable: false),
        ),
      ],
    ];

    final activityColumn = <Widget>[
      const _SectionTitle('SESI MENDATANG'),
      const SizedBox(height: 12),
      ..._upcomingWidgets(tutor['upcoming_sessions']),
      const SizedBox(height: 32),
      const _SectionTitle('ULASAN SISWA'),
      const SizedBox(height: 12),
      ..._reviewWidgets(),
    ];

    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: profileColumn,
            ),
          ),
          const SizedBox(width: 24),
          Expanded(
            flex: 5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: activityColumn,
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...profileColumn,
        const SizedBox(height: 32),
        ...activityColumn,
      ],
    );
  }

  List<Widget> _upcomingWidgets(dynamic raw) {
    final sessions = _mapList(raw);

    if (sessions.isEmpty) {
      return [
        NeoBox(
          shadowOffset: 4,
          child: Text(
            'Belum ada sesi mendatang.',
            style: AppText.bodyMd,
            textAlign: TextAlign.center,
          ),
        ),
      ];
    }

    return [
      for (final session in sessions)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _UpcomingSessionCard(session: session),
        ),
    ];
  }

  List<Widget> _reviewWidgets() {
    if (_reviews.isEmpty && _loadingReviews && !_loadedReviewsOnce) {
      return [
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          ),
        ),
      ];
    }

    if (_reviews.isEmpty && _reviewsError != null) {
      return [
        _ErrorBox(
          message: _errorMessage(_reviewsError!),
          onRetry: _reloadReviews,
        ),
      ];
    }

    if (_reviews.isEmpty) {
      return [
        NeoBox(
          shadowOffset: 4,
          child: Text(
            'Belum ada ulasan.',
            style: AppText.bodyMd,
            textAlign: TextAlign.center,
          ),
        ),
      ];
    }

    return [
      for (final review in _reviews)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TutorReviewTile(review: review),
        ),
      if (_reviewsError != null)
        _ErrorBox(
          message: _errorMessage(_reviewsError!),
          onRetry: _loadMoreReviews,
        )
      else if (_loadingReviews)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          ),
        )
      else if (_hasMoreReviews)
        NeoBox(
          color: AppColors.secondary,
          shadowOffset: 4,
          onTap: _loadMoreReviews,
          child: Center(
            child: Text('MUAT LEBIH BANYAK', style: AppText.labelLg),
          ),
        )
      else
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            'Semua ulasan sudah ditampilkan.',
            style: AppText.bodySm,
            textAlign: TextAlign.center,
          ),
        ),
    ];
  }
}

class _HeaderCard extends StatelessWidget {
  final Map<String, dynamic> tutor;
  final bool isOwn;
  final VoidCallback onEdit;

  const _HeaderCard({
    required this.tutor,
    required this.isOwn,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final name = tutor['name'] as String? ?? 'Tutor';
    final institution = (tutor['institution'] as String? ?? '').trim();
    final education = (tutor['education'] as String? ?? '').trim();
    final rating = (tutor['rating_avg'] as num?)?.toDouble() ?? 0;
    final ratingCount = (tutor['rating_count'] as num?)?.toInt() ?? 0;

    return NeoBox(
      shadowOffset: 6,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              UserAvatar(
                name: name,
                avatarUrl: tutor['avatar_url'] as String?,
                size: 88,
                circle: false,
                shadowOffset: 4,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: AppText.headlineLg),
                    const SizedBox(height: 8),
                    const _TutorBadge(),
                    if (institution.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        institution,
                        style: AppText.bodyMd.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                    if (education.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(education, style: AppText.bodySm),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        ActivityStars(rating: rating.round()),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            ratingCount > 0
                                ? '${rating.toStringAsFixed(1)} • $ratingCount ulasan'
                                : 'Belum ada ulasan',
                            style: AppText.bodySm.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (isOwn) ...[
            const SizedBox(height: 16),
            NeoBox(
              color: AppColors.primary,
              shadowOffset: 4,
              onTap: onEdit,
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Text(
                  'EDIT PROFIL',
                  style: AppText.labelLg.copyWith(color: AppColors.white),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TutorBadge extends StatelessWidget {
  const _TutorBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.secondary,
        border: Border.all(color: AppColors.black, width: 2),
        boxShadow: const [
          BoxShadow(color: AppColors.black, offset: Offset(2, 2)),
        ],
      ),
      child: Text('TUTOR AJARIN', style: AppText.labelSm),
    );
  }
}

class _StatsRow extends StatelessWidget {
  final Map<String, dynamic> tutor;

  const _StatsRow({required this.tutor});

  @override
  Widget build(BuildContext context) {
    final sessions = (tutor['sessions_completed'] as num?)?.toInt() ?? 0;
    final students = (tutor['total_students'] as num?)?.toInt() ?? 0;
    final memberSince = tutor['member_since'];
    final since = memberSince is num
        ? memberSince.toInt().toString()
        : (memberSince?.toString() ?? '-');

    return NeoBox(
      shadowOffset: 4,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _StatItem(value: '$sessions', label: 'SESI TERLAKSANA'),
          ),
          const _StatDivider(),
          Expanded(
            child: _StatItem(value: '$students', label: 'TOTAL SISWA'),
          ),
          const _StatDivider(),
          Expanded(
            child: _StatItem(value: since, label: 'BERGABUNG SEJAK'),
          ),
        ],
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String value;
  final String label;

  const _StatItem({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(value, style: AppText.headlineLg),
        ),
        const SizedBox(height: 4),
        Text(label, style: AppText.labelSm, textAlign: TextAlign.center),
      ],
    );
  }
}

class _StatDivider extends StatelessWidget {
  const _StatDivider();

  @override
  Widget build(BuildContext context) {
    return Container(width: 2, height: 40, color: AppColors.black);
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;

  const _SectionTitle(this.title);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 24,
          color: AppColors.primary,
          margin: const EdgeInsets.only(right: 8),
          foregroundDecoration: BoxDecoration(
            border: Border.all(color: AppColors.black, width: 2),
          ),
        ),
        Expanded(child: Text(title, style: AppText.headlineMd)),
      ],
    );
  }
}

class _SubjectChip extends StatelessWidget {
  final String label;

  const _SubjectChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.secondary,
        border: Border.all(color: AppColors.black, width: 2),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Text(
        label.toUpperCase(),
        style: AppText.labelMd,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

class _UpcomingSessionCard extends StatelessWidget {
  final Map<String, dynamic> session;

  const _UpcomingSessionCard({required this.session});

  @override
  Widget build(BuildContext context) {
    final title = session['title'] as String? ?? 'Sesi';
    final subject = (session['subject'] as String? ?? '').toUpperCase();
    final start = DateTime.tryParse(session['start_time'] as String? ?? '')
        ?.toLocal();
    final price = (session['price'] as num?)?.toDouble() ?? 0;
    final sisa = (session['sisa_kuota'] as num?)?.toInt() ?? 0;
    final quota = (session['quota'] as num?)?.toInt() ?? 0;
    final date = start != null
        ? DateFormat('EEEE, dd MMM • HH:mm', 'id_ID').format(start)
        : 'Waktu belum ditentukan';

    return NeoBox(
      shadowOffset: 4,
      onTap: () => context.push('/sesi/${session['id']}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _SubjectChip(label: subject),
              const Spacer(),
              const Icon(Icons.arrow_forward, size: 16),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: AppText.headlineMd,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.calendar_today, size: 16),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  date,
                  style: AppText.bodySm.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    const Icon(Icons.group, size: 16),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        'Sisa $sisa dari $quota kursi',
                        style: AppText.bodySm,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                price == 0 ? 'GRATIS' : 'Rp ${price.toStringAsFixed(0)}',
                style: AppText.labelLg.copyWith(
                  color: price == 0 ? AppColors.secondary : AppColors.black,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ErrorBox extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorBox({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return NeoBox(
      shadowOffset: 4,
      child: Column(
        children: [
          const Icon(Icons.wifi_off, size: 32),
          const SizedBox(height: 8),
          Text(message, style: AppText.bodyMd, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          NeoBox(
            color: AppColors.primary,
            shadowOffset: 4,
            onTap: onRetry,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(
              'COBA LAGI',
              style: AppText.labelLg.copyWith(color: AppColors.white),
            ),
          ),
        ],
      ),
    );
  }
}

String _errorMessage(Object error) {
  if (error is ApiException) return error.message;
  return 'Terjadi kesalahan. Silakan coba lagi.';
}

List<String> _stringList(dynamic value) {
  if (value is List) {
    return value
        .map((item) => item.toString())
        .where((item) => item.isNotEmpty)
        .toList(growable: false);
  }
  return const [];
}

List<Map<String, dynamic>> _mapList(dynamic value) {
  if (value is List) {
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
  }
  return const [];
}
