import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';
import '../../core/widgets/responsive_content.dart';
import '../auth/auth_provider.dart';
import '../auth/user_role.dart';
import '../reviews/rating_dialog.dart';
import 'account_providers.dart';
import 'activity_tiles.dart';
import 'data/account_repository.dart';

enum AccountActivityKind { sessions, reviews }

/// Daftar lengkap aktivitas (paginasi "muat lebih banyak").
class AccountActivityScreen extends ConsumerStatefulWidget {
  final AccountActivityKind kind;

  const AccountActivityScreen({super.key, required this.kind});

  @override
  ConsumerState<AccountActivityScreen> createState() =>
      _AccountActivityScreenState();
}

class _AccountActivityScreenState extends ConsumerState<AccountActivityScreen> {
  final List<Map<String, dynamic>> _items = [];
  int _page = 0;
  bool _loading = false;
  bool _hasMore = true;
  bool _loadedOnce = false;
  Object? _error;

  bool get _isTutor => userRoleOf(ref.read(profileProvider).value).isTutor;

  String get _mode => _isTutor ? 'tutor' : 'student';

  int get _lastPage => _isTutor && widget.kind == AccountActivityKind.reviews
      ? _reviewsLastPage
      : _sessionsLastPage;

  int _sessionsLastPage = 1;
  int _reviewsLastPage = 1;

  @override
  void initState() {
    super.initState();
    _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final nextPage = _page + 1;
      final response = await ref
          .read(accountRepositoryProvider)
          .activity(page: nextPage);
      final data = AccountActivityData.fromResponse(response, _mode);

      final newItems = widget.kind == AccountActivityKind.reviews
          ? data.reviews
          : data.sessions;

      _sessionsLastPage = _isTutor ? data.sessionsLastPage : data.lastPage;
      _reviewsLastPage = data.reviewsLastPage;

      if (!mounted) return;

      setState(() {
        _page = nextPage;
        _items.addAll(newItems);
        _hasMore = nextPage < _lastPage;
        _loadedOnce = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loadedOnce = true;
      });
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _reload() async {
    setState(() {
      _items.clear();
      _page = 0;
      _hasMore = true;
      _loadedOnce = false;
      _error = null;
    });
    await _loadMore();
  }

  Future<void> _rate(Map<String, dynamic> item) async {
    final sessionId = item['class_session_id']?.toString();
    if (sessionId == null || sessionId.isEmpty) return;

    final submitted = await showReviewRatingDialog(
      context,
      sessionId: sessionId,
      sessionTitle: item['title'] as String? ?? 'Kelas',
    );

    if (!submitted || !mounted) return;

    ref.invalidate(accountStatsProvider);
    ref.invalidate(accountActivityProvider);
    await _reload();
  }

  String get _title {
    if (!_isTutor) return 'RIWAYAT KELAS';
    return widget.kind == AccountActivityKind.reviews
        ? 'SEMUA ULASAN'
        : 'SEMUA SESI';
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
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(_title, style: AppText.headlineMd),
        centerTitle: true,
      ),
      body: SafeArea(
        child: CenteredMaxWidth(
          maxWidth: 720,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (_items.isEmpty && !_loadedOnce && _loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 64),
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  ),
                )
              else if (_items.isEmpty && _error != null)
                _ErrorBox(message: _errorMessage(_error!), onRetry: _reload)
              else if (_items.isEmpty)
                NeoBox(
                  child: Text(
                    'Belum ada aktivitas.',
                    style: AppText.bodyMd,
                    textAlign: TextAlign.center,
                  ),
                )
              else
                ..._items.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _tileFor(item),
                  ),
                ),
              if (_items.isNotEmpty) ...[
                if (_error != null)
                  _ErrorBox(
                    message: _errorMessage(_error!),
                    onRetry: _loadMore,
                  ),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                      ),
                    ),
                  )
                else if (_hasMore)
                  NeoBox(
                    color: AppColors.secondary,
                    onTap: _loadMore,
                    child: Center(
                      child: Text('MUAT LEBIH BANYAK', style: AppText.labelLg),
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Semua aktivitas sudah ditampilkan.',
                      style: AppText.bodySm,
                      textAlign: TextAlign.center,
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _tileFor(Map<String, dynamic> item) {
    if (widget.kind == AccountActivityKind.reviews) {
      return TutorReviewTile(review: item);
    }

    if (_isTutor) {
      return TutorSessionTile(session: item);
    }

    return StudentSessionTile(session: item, onRate: () => _rate(item));
  }
}

class _ErrorBox extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorBox({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return NeoBox(
      child: Column(
        children: [
          const Icon(Icons.wifi_off, size: 32),
          const SizedBox(height: 8),
          Text(message, style: AppText.bodyMd, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          NeoBox(
            color: AppColors.primary,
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
