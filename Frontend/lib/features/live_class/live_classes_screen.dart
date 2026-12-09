import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';
import '../../core/widgets/desktop_layout.dart';
import '../../core/widgets/responsive_content.dart';
import '../../core/widgets/user_avatar.dart';
import '../auth/auth_provider.dart';
import '../sessions/sessions_provider.dart';

/// Tab Kelas Live: menampilkan sesi yang sedang berada di jendela live
/// (H-10 menit sampai 15 menit setelah sesi berakhir).
class LiveClassesScreen extends ConsumerStatefulWidget {
  const LiveClassesScreen({super.key});

  @override
  ConsumerState<LiveClassesScreen> createState() => _LiveClassesScreenState();
}

class _LiveClassesScreenState extends ConsumerState<LiveClassesScreen> {
  Timer? _ticker;
  Duration _serverOffset = Duration.zero;
  DateTime? _lastServerTime;

  @override
  void initState() {
    super.initState();

    // Perbarui hitungan waktu dan tombol masuk tanpa perlu refresh manual.
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheduleAsync = ref.watch(mySchedulesProvider);
    final profile = ref.watch(profileProvider).value;
    final user = ref.watch(currentUserProvider);
    final isTutor = profile?['is_tutor'] == true;
    final isDesktop = MediaQuery.sizeOf(context).width >= 700;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: isDesktop
          ? null
          : AppBar(
              backgroundColor: AppColors.background,
              elevation: 0,
              title: Text('KELAS LIVE', style: AppText.headlineMd),
              centerTitle: true,
            ),
      body: CenteredMaxWidth(
        child: scheduleAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          ),
          error: (error, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: NeoBox(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.wifi_off, size: 48),
                    const SizedBox(height: 16),
                    Text('Gagal memuat kelas live', style: AppText.headlineMd),
                    const SizedBox(height: 8),
                    Text(
                      error is ApiException
                          ? error.message
                          : 'Terjadi kesalahan. Silakan coba lagi.',
                      style: AppText.bodyMd,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    NeoBox(
                      color: AppColors.primary,
                      shadowOffset: 4,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      onTap: () => ref.invalidate(mySchedulesProvider),
                      child: Text(
                        'COBA LAGI',
                        style: AppText.labelLg.copyWith(color: AppColors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          data: (data) {
            if (_lastServerTime != data.serverTime) {
              _lastServerTime = data.serverTime;
              _serverOffset = data.serverTime.difference(DateTime.now());
            }

            final now = DateTime.now().add(_serverOffset);
            final entries =
                <ScheduleEntry>[...data.upcoming, ...data.done]
                    .where((entry) => _isLiveNow(entry, data.isTutor, now))
                    .toList()
                  ..sort((a, b) => _startOf(a).compareTo(_startOf(b)));

            if (isDesktop) {
              return _buildDesktopLobby(
                entries: entries,
                now: now,
                isTutor: isTutor,
                user: user,
              );
            }

            return RefreshIndicator(
              onRefresh: () async => ref.invalidate(mySchedulesProvider),
              child: entries.isEmpty
                  ? _buildEmptyState()
                  : ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      itemCount: entries.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 16),
                      itemBuilder: (context, index) =>
                          _LiveSessionCard(entry: entries[index], now: now),
                    ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildDesktopLobby({
    required List<ScheduleEntry> entries,
    required DateTime now,
    required bool isTutor,
    required Map<String, dynamic>? user,
  }) {
    final contentWidth = appContentWidth(context);
    final tipsWidth = contentWidth >= 1000 ? 320.0 : 280.0;
    const pagePadding = 32.0;
    const gap = 24.0;
    final mainWidth = contentWidth - pagePadding - gap - tipsWidth;
    const cardSpacing = 16.0;
    final columns = mainWidth >= 640 ? 2 : 1;
    final cardWidth = columns == 1
        ? mainWidth
        : (mainWidth - cardSpacing * (columns - 1)) / columns;

    final live = entries
        .where((entry) => !now.isBefore(_startOf(entry)))
        .toList();
    final upcoming = entries
        .where((entry) => now.isBefore(_startOf(entry)))
        .toList();

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(mySchedulesProvider),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DesktopPageHeader(
              title: 'KELAS LIVE',
              user: user,
              isTutor: isTutor,
            ),
            const SizedBox(height: 24),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: entries.isEmpty
                      ? const _DesktopLiveEmpty()
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (live.isNotEmpty) ...[
                              DesktopSectionHeader(
                                title: 'SEDANG BERLANGSUNG',
                                count: live.length,
                              ),
                              const SizedBox(height: 16),
                              _grid(
                                entries: live,
                                now: now,
                                isTutor: isTutor,
                                user: user,
                                cardWidth: cardWidth,
                                spacing: cardSpacing,
                              ),
                              const SizedBox(height: 32),
                            ],
                            if (upcoming.isNotEmpty) ...[
                              DesktopSectionHeader(
                                title: 'SEGERA DIMULAI',
                                count: upcoming.length,
                              ),
                              const SizedBox(height: 16),
                              _grid(
                                entries: upcoming,
                                now: now,
                                isTutor: isTutor,
                                user: user,
                                cardWidth: cardWidth,
                                spacing: cardSpacing,
                              ),
                            ],
                          ],
                        ),
                ),
                const SizedBox(width: gap),
                SizedBox(width: tipsWidth, child: const _BeforeJoinTipsCard()),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _grid({
    required List<ScheduleEntry> entries,
    required DateTime now,
    required bool isTutor,
    required Map<String, dynamic>? user,
    required double cardWidth,
    required double spacing,
  }) {
    return Wrap(
      spacing: spacing,
      runSpacing: 24,
      children: entries
          .map(
            (entry) => SizedBox(
              width: cardWidth,
              child: _DesktopLiveCard(
                entry: entry,
                now: now,
                isTutor: isTutor,
                user: user,
              ),
            ),
          )
          .toList(growable: false),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: NeoBox(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.secondary,
                  border: Border.all(color: AppColors.black, width: 3),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.videocam_off, size: 40),
              ),
              const SizedBox(height: 16),
              Text('Tidak ada kelas live', style: AppText.headlineMd),
              const SizedBox(height: 8),
              Text(
                'Kelas live terbuka mulai 10 menit sebelum jadwal sampai '
                '15 menit setelah sesi berakhir.',
                style: AppText.bodyMd,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              NeoBox(
                color: AppColors.primary,
                shadowOffset: 4,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                onTap: () => context.go('/jadwal'),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.calendar_today,
                      size: 18,
                      color: AppColors.white,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'LIHAT JADWAL',
                      style: AppText.labelLg.copyWith(color: AppColors.white),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LiveSessionCard extends StatelessWidget {
  final ScheduleEntry entry;
  final DateTime now;

  const _LiveSessionCard({required this.entry, required this.now});

  @override
  Widget build(BuildContext context) {
    final session = entry.session;
    final start = _startOf(entry);
    final duration = session['duration_minutes'] as int? ?? 60;
    final end = start.add(Duration(minutes: duration));

    final title = session['title']?.toString() ?? 'Kelas Live';
    final subject = (session['subject']?.toString() ?? '').toUpperCase();
    final tutor = session['tutor'];
    final tutorName = tutor is Map ? tutor['name']?.toString() ?? '' : '';

    final String statusLabel;
    final Color statusColor;

    if (now.isBefore(start)) {
      final minutes = start.difference(now).inMinutes + 1;
      statusLabel = 'DIMULAI DALAM $minutes MENIT';
      statusColor = AppColors.secondary;
    } else if (now.isAfter(end)) {
      final minutes =
          end.add(const Duration(minutes: 15)).difference(now).inMinutes + 1;
      statusLabel = 'SISA $minutes MENIT';
      statusColor = AppColors.alert;
    } else {
      statusLabel = 'SEDANG BERLANGSUNG';
      statusColor = AppColors.success;
    }

    return NeoBox(
      shadowOffset: 4,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor,
                  border: Border.all(color: AppColors.black, width: 2),
                ),
                child: Text(statusLabel, style: AppText.labelSm),
              ),
              const Spacer(),
              const Icon(Icons.videocam, size: 20),
            ],
          ),
          const SizedBox(height: 12),
          Text(title, style: AppText.headlineMd),
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.secondary,
                  border: Border.all(color: AppColors.black, width: 2),
                ),
                child: Text(subject, style: AppText.labelMd),
              ),
              if (tutorName.isNotEmpty) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    tutorName,
                    style: AppText.bodySm,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.schedule, size: 16),
              const SizedBox(width: 4),
              Text(_timeRange(start, end), style: AppText.bodyMd),
            ],
          ),
          const SizedBox(height: 16),
          NeoBox(
            color: AppColors.primary,
            shadowOffset: 4,
            padding: const EdgeInsets.symmetric(vertical: 12),
            onTap: () => context.push('/live/${entry.sessionId}'),
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.video_call, color: AppColors.white),
                  const SizedBox(width: 8),
                  Text(
                    'MASUK KELAS',
                    style: AppText.labelLg.copyWith(color: AppColors.white),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

bool _isLiveNow(ScheduleEntry entry, bool isTutor, DateTime now) {
  final status = entry.session['status'] as String? ?? 'scheduled';
  if (status == 'cancelled') return false;

  // Siswa hanya boleh melihat sesi yang pembayarannya sudah confirmed.
  if (!isTutor && entry.enrollmentStatus != 'confirmed') return false;

  final start = _startOf(entry);
  if (start.millisecondsSinceEpoch == 0) return false;

  final duration = entry.session['duration_minutes'] as int? ?? 60;
  final windowStart = start.subtract(const Duration(minutes: 10));
  final windowEnd = start.add(Duration(minutes: duration + 15));

  return !now.isBefore(windowStart) && !now.isAfter(windowEnd);
}

DateTime _startOf(ScheduleEntry entry) {
  return DateTime.tryParse(entry.session['start_time'] as String? ?? '') ??
      DateTime.fromMillisecondsSinceEpoch(0);
}

String _timeRange(DateTime start, DateTime end) {
  final localStart = start.toLocal();
  final localEnd = end.toLocal();

  String two(int value) => value.toString().padLeft(2, '0');

  return '${two(localStart.hour)}:${two(localStart.minute)} - '
      '${two(localEnd.hour)}:${two(localEnd.minute)}';
}

String _countdownLabel(Duration remaining) {
  if (remaining.inMinutes <= 0) {
    return 'kurang dari 1 menit';
  }
  if (remaining.inHours >= 1) {
    final minutes = remaining.inMinutes % 60;
    return '${remaining.inHours} jam $minutes menit';
  }
  return '${remaining.inMinutes} menit';
}

class _DesktopLiveCard extends StatelessWidget {
  final ScheduleEntry entry;
  final DateTime now;
  final bool isTutor;
  final Map<String, dynamic>? user;

  const _DesktopLiveCard({
    required this.entry,
    required this.now,
    required this.isTutor,
    required this.user,
  });

  @override
  Widget build(BuildContext context) {
    final session = entry.session;
    final start = _startOf(entry);
    final duration = (session['duration_minutes'] as num?)?.toInt() ?? 60;
    final end = start.add(Duration(minutes: duration));
    final started = !now.isBefore(start);
    final finished = now.isAfter(end);

    final title = session['title']?.toString() ?? 'Kelas Live';
    final subject = (session['subject']?.toString() ?? '').toUpperCase();

    final tutorRaw = session['tutor'];
    final tutorMap = tutorRaw is Map
        ? Map<String, dynamic>.from(tutorRaw)
        : const <String, dynamic>{};
    final userMap = user ?? const <String, dynamic>{};
    final tutorName = isTutor
        ? (userMap['name']?.toString() ?? 'Tutor')
        : (tutorMap['name']?.toString() ?? 'Tutor');
    final tutorAvatar = isTutor
        ? userMap['avatar_url']?.toString()
        : tutorMap['avatar_url']?.toString();

    final quota = (session['quota'] as num?)?.toInt() ?? 0;
    final enrolled = (session['enrolled_count'] as num?)?.toInt() ?? 0;

    final String statusLabel;
    final Color statusColor;
    final Color statusForeground;

    if (!started) {
      final minutes = start.difference(now).inMinutes + 1;
      statusLabel = 'DIMULAI DALAM $minutes MENIT';
      statusColor = AppColors.secondary;
      statusForeground = AppColors.black;
    } else if (finished) {
      final minutes =
          end.add(const Duration(minutes: 15)).difference(now).inMinutes + 1;
      statusLabel = 'SISA $minutes MENIT';
      statusColor = AppColors.alert;
      statusForeground = AppColors.black;
    } else {
      statusLabel = 'SEDANG BERLANGSUNG';
      statusColor = AppColors.success;
      statusForeground = AppColors.black;
    }

    return NeoBox(
      shadowOffset: 4,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: statusColor,
              border: Border.all(color: AppColors.black, width: 2),
              boxShadow: const [
                BoxShadow(color: AppColors.black, offset: Offset(2, 2)),
              ],
            ),
            child: Text(
              statusLabel,
              style: AppText.labelSm.copyWith(color: statusForeground),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: AppText.headlineMd,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.secondary,
              border: Border.all(color: AppColors.black, width: 2),
            ),
            child: Text(subject, style: AppText.labelMd),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.schedule, size: 16),
              const SizedBox(width: 6),
              Text(_timeRange(start, end), style: AppText.bodyMd),
            ],
          ),
          if (!started) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.timer_outlined, size: 16),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Mulai dalam ${_countdownLabel(start.difference(now))}',
                    style: AppText.bodyMd,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              UserAvatar(name: tutorName, avatarUrl: tutorAvatar, size: 32),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tutorName,
                  style: AppText.labelMd,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.groups_outlined, size: 18),
              const SizedBox(width: 6),
              Text('$enrolled/$quota peserta', style: AppText.bodyMd),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: NeoBox(
              color: started ? AppColors.success : AppColors.primary,
              shadowOffset: 4,
              padding: const EdgeInsets.symmetric(vertical: 12),
              onTap: () => context.push('/live/${entry.sessionId}'),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.video_call,
                    color: started ? AppColors.black : AppColors.white,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'MASUK KELAS',
                    style: AppText.labelLg.copyWith(
                      color: started ? AppColors.black : AppColors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DesktopLiveEmpty extends StatelessWidget {
  const _DesktopLiveEmpty();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: NeoBox(
              shadowOffset: 6,
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.secondary,
                      border: Border.all(color: AppColors.black, width: 3),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.videocam_off, size: 40),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Belum ada kelas yang berlangsung',
                    style: AppText.headlineMd,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Kelas live terbuka mulai 10 menit sebelum jadwal sampai '
                    '15 menit setelah sesi berakhir.',
                    style: AppText.bodyMd,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  NeoBox(
                    color: AppColors.primary,
                    shadowOffset: 4,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 10,
                    ),
                    onTap: () => context.go('/jadwal'),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.calendar_today,
                          size: 18,
                          color: AppColors.white,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'LIHAT JADWAL',
                          style: AppText.labelLg.copyWith(
                            color: AppColors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BeforeJoinTipsCard extends StatelessWidget {
  const _BeforeJoinTipsCard();

  @override
  Widget build(BuildContext context) {
    return NeoBox(
      shadowOffset: 6,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.secondary,
                  border: Border.all(color: AppColors.black, width: 3),
                ),
                child: const Icon(Icons.bolt, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text('SEBELUM MASUK', style: AppText.headlineMd)),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Siapkan perangkat agar kelas pertama Anda lancar.',
            style: AppText.bodyMd,
          ),
          const SizedBox(height: 16),
          const _DesktopTipRow(
            icon: Icons.videocam_outlined,
            title: 'Izinkan kamera & mikrofon',
            description: 'Setujui izin browser saat diminta.',
          ),
          const SizedBox(height: 12),
          const _DesktopTipRow(
            icon: Icons.headphones,
            title: 'Pakai headset',
            description: 'Suara lebih jernih dan tidak berbalik.',
          ),
          const SizedBox(height: 12),
          const _DesktopTipRow(
            icon: Icons.schedule,
            title: 'Masuk 10 menit lebih awal',
            description: 'Uji koneksi sebelum kelas mulai.',
          ),
        ],
      ),
    );
  }
}

class _DesktopTipRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;

  const _DesktopTipRow({
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: AppColors.background,
            border: Border.all(color: AppColors.black, width: 2),
          ),
          child: Icon(icon, size: 16),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppText.labelMd),
              const SizedBox(height: 2),
              Text(description, style: AppText.bodySm),
            ],
          ),
        ),
      ],
    );
  }
}
