import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';
import '../../core/widgets/responsive_content.dart';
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

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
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
