import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';
import '../../core/widgets/desktop_layout.dart';
import '../../core/widgets/responsive_content.dart';
import '../../core/widgets/user_avatar.dart';
import 'data/session_repository.dart';
import 'sessions_provider.dart';
import '../auth/auth_provider.dart';
import '../auth/user_role.dart';

class MySessionsScreen extends ConsumerStatefulWidget {
  const MySessionsScreen({super.key});

  @override
  ConsumerState<MySessionsScreen> createState() => _MySessionsScreenState();
}

class _MySessionsScreenState extends ConsumerState<MySessionsScreen> {
  int _selectedTab = 0; // 0 = Akan Datang, 1 = Selesai

  Timer? _ticker;
  Duration _serverOffset = Duration.zero;
  DateTime? _lastServerTime;

  @override
  void initState() {
    super.initState();

    // Perbarui status tombol (H-10 menit, live, selesai) tanpa perlu refresh.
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
    final isTutor = userRoleOf(profile).isTutor;
    final tutorStatus = tutorStatusOf(profile);
    final canCreateSession = isTutor && tutorStatus == 'approved';
    final user = ref.watch(currentUserProvider);
    final isDesktop = MediaQuery.sizeOf(context).width >= 700;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: isDesktop
          ? null
          : AppBar(
              backgroundColor: AppColors.background,
              elevation: 0,
              title: Text(
                isTutor ? 'AGENDA MENGAJAR' : 'JADWAL SAYA',
                style: AppText.headlineMd,
              ),
              centerTitle: true,
            ),
      floatingActionButton: !isDesktop && canCreateSession
          ? NeoBox(
              color: AppColors.primary,
              shadowOffset: 4,
              onTap: () => context.push('/buat-sesi'),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.add, color: AppColors.black),
                  const SizedBox(width: 8),
                  Text('BUAT SESI', style: AppText.labelLg),
                ],
              ),
            )
          : null,
      body: CenteredMaxWidth(
        child: scheduleAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          ),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: NeoBox(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.wifi_off, size: 48),
                    const SizedBox(height: 16),
                    Text('Gagal memuat jadwal', style: AppText.headlineMd),
                    const SizedBox(height: 8),
                    Text(
                      e is ApiException
                          ? e.message
                          : 'Terjadi kesalahan. Silakan coba lagi.',
                      style: AppText.bodyMd,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    NeoBox(
                      color: AppColors.primary,
                      onTap: () => ref.invalidate(mySchedulesProvider),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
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

            if (isDesktop) {
              return _buildDesktopSchedule(
                data: data,
                now: now,
                isTutor: isTutor,
                canCreateSession: canCreateSession,
                tutorStatus: tutorStatus,
                user: user,
              );
            }

            final displaySessions = _selectedTab == 0
                ? data.upcoming
                : data.done;

            return Column(
              children: [
                if (isTutor && tutorStatus != 'approved')
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: _TutorStatusNotice(status: tutorStatus),
                  ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _selectedTab = 0),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              color: _selectedTab == 0
                                  ? AppColors.primary
                                  : AppColors.white,
                              border: Border.all(
                                color: AppColors.black,
                                width: 3,
                              ),
                              boxShadow: _selectedTab == 0
                                  ? const [
                                      BoxShadow(
                                        color: AppColors.black,
                                        offset: Offset(4, 4),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Center(
                              child: Text(
                                'AKAN DATANG',
                                style: AppText.labelLg.copyWith(
                                  color: _selectedTab == 0
                                      ? AppColors.white
                                      : AppColors.black,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _selectedTab = 1),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              color: _selectedTab == 1
                                  ? AppColors.primary
                                  : AppColors.white,
                              border: Border.all(
                                color: AppColors.black,
                                width: 3,
                              ),
                              boxShadow: _selectedTab == 1
                                  ? const [
                                      BoxShadow(
                                        color: AppColors.black,
                                        offset: Offset(4, 4),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Center(
                              child: Text(
                                'SELESAI',
                                style: AppText.labelLg.copyWith(
                                  color: _selectedTab == 1
                                      ? AppColors.white
                                      : AppColors.black,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: displaySessions.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: NeoBox(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.event_note_outlined,
                                    size: 48,
                                    color: AppColors.black,
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    _selectedTab == 0
                                        ? 'Belum ada jadwal'
                                        : 'Belum ada riwayat',
                                    style: AppText.headlineMd,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    isTutor
                                        ? 'Ketuk tombol "Buat Sesi" untuk membuat agenda baru.'
                                        : 'Cari dan daftar sesi di tab Beranda.',
                                    style: AppText.bodyMd,
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: () async =>
                              ref.invalidate(mySchedulesProvider),
                          child: ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: displaySessions.length,
                            separatorBuilder: (ctx, idx) =>
                                const SizedBox(height: 16),
                            itemBuilder: (context, index) {
                              final entry = displaySessions[index];

                              return _SessionCard(
                                entry: entry,
                                now: now,
                                isTutor: data.isTutor,
                                onCancel: () =>
                                    _cancelSession(context, ref, entry.session),
                              );
                            },
                          ),
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildDesktopSchedule({
    required ScheduleData data,
    required DateTime now,
    required bool isTutor,
    required bool canCreateSession,
    required String? tutorStatus,
    required Map<String, dynamic>? user,
  }) {
    final contentWidth = appContentWidth(context);
    const horizontalPadding = 32.0;
    const spacing = 16.0;
    final columns = contentWidth >= 1100 ? 3 : 2;
    final cardWidth =
        (contentWidth - horizontalPadding - spacing * (columns - 1)) / columns;

    final displaySessions = _selectedTab == 0 ? data.upcoming : data.done;
    final bannerEntry = _selectedTab == 0
        ? _nextBannerEntry(displaySessions, now, isTutor)
        : null;
    final remaining = bannerEntry == null
        ? displaySessions
        : displaySessions.where((entry) => entry != bannerEntry).toList();

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(mySchedulesProvider),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DesktopPageHeader(
              title: isTutor ? 'AGENDA MENGAJAR' : 'JADWAL SAYA',
              user: user,
              action: canCreateSession
                  ? NeoBox(
                      color: AppColors.primary,
                      shadowOffset: 4,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      onTap: () => context.push('/buat-sesi'),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.add,
                            size: 18,
                            color: AppColors.black,
                          ),
                          const SizedBox(width: 8),
                          Text('BUAT SESI', style: AppText.labelLg),
                        ],
                      ),
                    )
                  : null,
            ),
            const SizedBox(height: 24),
            if (isTutor && tutorStatus != 'approved') ...[
              _TutorStatusNotice(status: tutorStatus),
              const SizedBox(height: 24),
            ],
            DesktopSegmentedControl(
              labels: const ['AKAN DATANG', 'SELESAI'],
              selectedIndex: _selectedTab,
              onChanged: (index) => setState(() => _selectedTab = index),
            ),
            const SizedBox(height: 24),
            if (bannerEntry != null) ...[
              _NextSessionBanner(entry: bannerEntry, now: now),
              const SizedBox(height: 24),
            ],
            if (displaySessions.isEmpty)
              _DesktopEmptySchedule(isTutor: isTutor)
            else if (remaining.isNotEmpty)
              Wrap(
                spacing: spacing,
                runSpacing: 24,
                children: remaining
                    .map(
                      (entry) => SizedBox(
                        width: cardWidth,
                        child: _DesktopSessionCard(
                          entry: entry,
                          now: now,
                          isTutor: data.isTutor,
                          user: user,
                          onCancel: () =>
                              _cancelSession(context, ref, entry.session),
                        ),
                      ),
                    )
                    .toList(growable: false),
              ),
          ],
        ),
      ),
    );
  }

  ScheduleEntry? _nextBannerEntry(
    List<ScheduleEntry> entries,
    DateTime now,
    bool isTutor,
  ) {
    for (final entry in entries) {
      final status = entry.session['status'] as String? ?? 'scheduled';
      if (status == 'cancelled') continue;
      if (!isTutor && entry.enrollmentStatus != 'confirmed') continue;

      final start = _startOfEntry(entry);
      if (start.millisecondsSinceEpoch == 0) continue;

      final duration = entry.session['duration_minutes'] as int? ?? 60;
      final windowStart = start.subtract(const Duration(minutes: 10));
      final windowEnd = start.add(Duration(minutes: duration + 15));

      if (!now.isBefore(windowStart) && !now.isAfter(windowEnd)) {
        return entry;
      }
    }

    return null;
  }

  Future<void> _cancelSession(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> session,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.white,
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: AppColors.black, width: 3),
          borderRadius: BorderRadius.circular(4),
        ),
        title: Text('Batalkan Sesi?', style: AppText.headlineMd),
        content: Text(
          'Sesi "${session['title']}" akan dibatalkan untuk semua peserta.',
          style: AppText.bodyMd,
        ),
        actions: [
          NeoBox(
            shadowOffset: 4,
            onTap: () => Navigator.pop(ctx, false),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text('TIDAK', style: AppText.labelLg),
          ),
          NeoBox(
            color: AppColors.alert,
            shadowOffset: 4,
            onTap: () => Navigator.pop(ctx, true),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(
              'YA, BATALKAN',
              style: AppText.labelLg.copyWith(color: AppColors.white),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await ref
          .read(sessionRepositoryProvider)
          .cancel(session['id'].toString());
      ref.invalidate(mySchedulesProvider);
    } catch (e) {
      debugPrint('Cancel session error: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is ApiException ? e.message : 'Gagal membatalkan sesi.',
            ),
          ),
        );
      }
    }
  }
}

class _TutorStatusNotice extends StatelessWidget {
  final String? status;

  const _TutorStatusNotice({required this.status});

  @override
  Widget build(BuildContext context) {
    final rejected = status == 'rejected';

    return NeoBox(
      color: rejected ? AppColors.alert : AppColors.secondary,
      shadowOffset: 4,
      child: Row(
        children: [
          Icon(
            rejected
                ? Icons.report_gmailerrorred_outlined
                : Icons.hourglass_top,
            color: rejected ? AppColors.white : AppColors.black,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              rejected
                  ? 'Pengajuan tutor ditolak. Perbaiki profil dan ajukan ulang.'
                  : 'Akun tutor menunggu verifikasi admin. '
                        'Kamu belum bisa membuat sesi.',
              style: AppText.bodySm.copyWith(
                color: rejected ? AppColors.white : AppColors.black,
              ),
            ),
          ),
          if (rejected)
            GestureDetector(
              onTap: () => context.push('/akun/edit'),
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Text(
                  'PERBAIKI →',
                  style: AppText.labelSm.copyWith(color: AppColors.white),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SessionCard extends StatelessWidget {
  final ScheduleEntry entry;
  final DateTime now;
  final bool isTutor;
  final VoidCallback onCancel;

  const _SessionCard({
    required this.entry,
    required this.now,
    required this.isTutor,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final session = entry.session;
    final sessionId = entry.sessionId;
    final status = session['status'] as String? ?? 'scheduled';
    final startTime = DateTime.tryParse(session['start_time'] ?? '')?.toLocal();
    final duration = session['duration_minutes'] as int? ?? 60;

    // Tombol Masuk Kelas aktif H-10 menit sampai 15 menit setelah selesai.
    bool isLiveWindow = false;
    bool isPast = false;
    bool isFinished = status == 'done';

    if (startTime != null && status != 'cancelled') {
      final windowStart = startTime.subtract(const Duration(minutes: 10));
      final windowEnd = startTime.add(Duration(minutes: duration + 15));
      isLiveWindow = now.isAfter(windowStart) && now.isBefore(windowEnd);
      isPast = now.isAfter(windowEnd);
      isFinished =
          isFinished || now.isAfter(startTime.add(Duration(minutes: duration)));
    }

    final isCancellable =
        isTutor &&
        status == 'scheduled' &&
        startTime != null &&
        now.isBefore(startTime);

    final enrollmentStatus = entry.enrollmentStatus;
    final isConfirmed = isTutor || enrollmentStatus == 'confirmed';
    final isPending = !isTutor && enrollmentStatus == 'pending_payment';
    final isPendingExpired =
        isPending && entry.expiresAt != null && entry.expiresAt!.isBefore(now);
    final isPendingActive = isPending && !isPendingExpired;

    return NeoBox(
      shadowOffset: 4,
      onTap: () => context.push('/sesi/$sessionId'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  session['title'] ?? '',
                  style: AppText.headlineMd,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              _StatusBadge(
                status: isLiveWindow
                    ? 'live'
                    : (isPast && status == 'scheduled' ? 'done' : status),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.secondary,
                  border: Border.all(color: AppColors.black, width: 2),
                ),
                child: Text(
                  (session['subject'] ?? '').toString().toUpperCase(),
                  style: AppText.labelMd,
                ),
              ),
              if (!isTutor) ...[
                const SizedBox(width: 8),
                _EnrollmentBadge(
                  status: enrollmentStatus,
                  expired: isPendingExpired,
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          if (startTime != null)
            Row(
              children: [
                const Icon(Icons.calendar_today, size: 16),
                const SizedBox(width: 4),
                Text(
                  DateFormat('EEEE, dd MMM • HH:mm', 'id_ID').format(startTime),
                  style: AppText.bodyMd,
                ),
                const SizedBox(width: 16),
                const Icon(Icons.timer_outlined, size: 16),
                const SizedBox(width: 4),
                Text('$duration mnt', style: AppText.bodyMd),
              ],
            ),
          const SizedBox(height: 16),
          if (isPendingActive)
            NeoBox(
              color: AppColors.primary,
              shadowOffset: 4,
              padding: const EdgeInsets.symmetric(vertical: 12),
              onTap: entry.enrollmentId == null
                  ? null
                  : () => context.push('/pembayaran/${entry.enrollmentId}'),
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.payment, color: AppColors.white),
                    const SizedBox(width: 8),
                    Text(
                      'LANJUTKAN PEMBAYARAN',
                      style: AppText.labelLg.copyWith(color: AppColors.white),
                    ),
                  ],
                ),
              ),
            ),
          if (isPendingExpired)
            NeoBox(
              color: AppColors.alert,
              shadowOffset: 4,
              padding: const EdgeInsets.symmetric(vertical: 12),
              onTap: () => context.push('/sesi/$sessionId'),
              child: Center(
                child: Text(
                  'DAFTAR ULANG',
                  style: AppText.labelLg.copyWith(color: AppColors.black),
                ),
              ),
            ),
          if (isConfirmed && status != 'cancelled' && !isPast)
            NeoBox(
              color: isLiveWindow ? AppColors.success : AppColors.background,
              shadowOffset: isLiveWindow ? 4 : 0,
              padding: const EdgeInsets.symmetric(vertical: 12),
              onTap: isLiveWindow
                  ? () {
                      context.push('/live/$sessionId');
                    }
                  : null,
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isLiveWindow ? Icons.videocam : Icons.lock_clock,
                      color: AppColors.black,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'MASUK KELAS',
                      style: AppText.labelLg.copyWith(color: AppColors.black),
                    ),
                  ],
                ),
              ),
            ),
          if (isCancellable) ...[
            const SizedBox(height: 12),
            NeoBox(
              color: AppColors.alert,
              shadowOffset: 4,
              padding: const EdgeInsets.symmetric(vertical: 12),
              onTap: onCancel,
              child: Center(
                child: Text(
                  'BATALKAN SESI',
                  style: AppText.labelLg.copyWith(color: AppColors.white),
                ),
              ),
            ),
          ],
          if (isFinished &&
              !isTutor &&
              isConfirmed &&
              status != 'cancelled') ...[
            const SizedBox(height: 12),
            if (entry.reviewed)
              NeoBox(
                color: AppColors.background,
                shadowOffset: 0,
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Center(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.star, color: Colors.amber),
                      const SizedBox(width: 8),
                      Text(
                        'SUDAH DIRATING (${entry.reviewRating ?? '-'}/5)',
                        style: AppText.labelLg,
                      ),
                    ],
                  ),
                ),
              )
            else
              NeoBox(
                color: AppColors.primary,
                shadowOffset: 4,
                padding: const EdgeInsets.symmetric(vertical: 12),
                onTap: () {
                  context.push('/review', extra: session);
                },
                child: Center(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.star, color: AppColors.white),
                      const SizedBox(width: 8),
                      Text(
                        'BERI RATING',
                        style: AppText.labelLg.copyWith(color: AppColors.white),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _EnrollmentBadge extends StatelessWidget {
  final String? status;
  final bool expired;

  const _EnrollmentBadge({required this.status, required this.expired});

  @override
  Widget build(BuildContext context) {
    final (Color bg, String label) = switch (status) {
      'confirmed' => (AppColors.success, 'TERDAFTAR'),
      'pending_payment' =>
        expired
            ? (AppColors.alert, 'PEMBAYARAN KEDALUWARSA')
            : (AppColors.white, 'MENUNGGU PEMBAYARAN'),
      'cancelled' => (AppColors.alert, 'DIBATALKAN'),
      _ => (AppColors.white, 'BELUM TERDAFTAR'),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: AppColors.black, width: 2),
      ),
      child: Text(label, style: AppText.labelSm),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;
  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final (Color bg, String label) = switch (status) {
      'scheduled' => (AppColors.secondary, 'TERJADWAL'),
      'live' => (AppColors.success, 'LIVE SEKARANG'),
      'done' => (AppColors.black, 'SELESAI'),
      'cancelled' => (AppColors.alert, 'DIBATALKAN'),
      _ => (AppColors.black, status.toUpperCase()),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: AppColors.black, width: 2),
        boxShadow: const [
          BoxShadow(color: AppColors.black, offset: Offset(2, 2)),
        ],
      ),
      child: Text(
        label,
        style: AppText.labelSm.copyWith(
          color: status == 'done' ? AppColors.white : AppColors.black,
        ),
      ),
    );
  }
}

DateTime _startOfEntry(ScheduleEntry entry) {
  return DateTime.tryParse(entry.session['start_time'] as String? ?? '') ??
      DateTime.fromMillisecondsSinceEpoch(0);
}

String _sessionTimeRange(DateTime start, int duration) {
  final end = start.add(Duration(minutes: duration));
  return '${DateFormat('HH:mm').format(start)} - ${DateFormat('HH:mm').format(end)}';
}

class _DesktopSessionCard extends StatelessWidget {
  final ScheduleEntry entry;
  final DateTime now;
  final bool isTutor;
  final Map<String, dynamic>? user;
  final VoidCallback onCancel;

  const _DesktopSessionCard({
    required this.entry,
    required this.now,
    required this.isTutor,
    required this.user,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final session = entry.session;
    final sessionId = entry.sessionId;
    final rawStatus = session['status'] as String? ?? 'scheduled';
    final title = session['title']?.toString() ?? '';
    final subject = (session['subject'] ?? '').toString().toUpperCase();
    final start = _startOfEntry(entry);
    final hasStart = start.millisecondsSinceEpoch != 0;
    final duration = (session['duration_minutes'] as num?)?.toInt() ?? 60;

    final windowStart = start.subtract(const Duration(minutes: 10));
    final windowEnd = start.add(Duration(minutes: duration + 15));
    final inWindow =
        hasStart && !now.isBefore(windowStart) && !now.isAfter(windowEnd);
    final started = hasStart && !now.isBefore(start);
    final past =
        hasStart && now.isAfter(start.add(Duration(minutes: duration)));
    final isCancelled = rawStatus == 'cancelled';
    final isFinished =
        rawStatus == 'done' || (rawStatus == 'scheduled' && past);

    final (Color chipBg, String chipLabel, Color chipFg) = isCancelled
        ? (AppColors.alert, 'DIBATALKAN', AppColors.white)
        : isFinished
        ? (AppColors.black, 'SELESAI', AppColors.white)
        : inWindow && started
        ? (AppColors.success, 'LIVE SEKARANG', AppColors.black)
        : inWindow
        ? (AppColors.primary, 'SEGERA', AppColors.white)
        : (AppColors.secondary, 'TERJADWAL', AppColors.black);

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
    final tutorRating = (tutorMap['rating_avg'] as num?)?.toDouble();

    final quota = (session['quota'] as num?)?.toInt() ?? 0;
    final enrolled = (session['enrolled_count'] as num?)?.toInt() ?? 0;

    final enrollmentStatus = entry.enrollmentStatus;
    final isConfirmed = isTutor || enrollmentStatus == 'confirmed';
    final isPending = !isTutor && enrollmentStatus == 'pending_payment';
    final isPendingExpired =
        isPending && entry.expiresAt != null && entry.expiresAt!.isBefore(now);
    final isPendingActive = isPending && !isPendingExpired;
    final isCancellable =
        isTutor && rawStatus == 'scheduled' && hasStart && now.isBefore(start);

    final actions = <Widget>[];

    if (isTutor) {
      actions.add(
        _DesktopCardButton(
          label: 'LIHAT PESERTA',
          color: AppColors.secondary,
          foreground: AppColors.black,
          icon: Icons.groups_outlined,
          onTap: () => context.push('/peserta/$sessionId'),
        ),
      );
    }

    if (isPendingActive) {
      actions.add(
        _DesktopCardButton(
          label: 'LANJUTKAN PEMBAYARAN',
          color: AppColors.primary,
          foreground: AppColors.white,
          icon: Icons.payment,
          onTap: entry.enrollmentId == null
              ? null
              : () => context.push('/pembayaran/${entry.enrollmentId}'),
        ),
      );
    }

    if (isPendingExpired) {
      actions.add(
        _DesktopCardButton(
          label: 'DAFTAR ULANG',
          color: AppColors.alert,
          foreground: AppColors.black,
          icon: Icons.refresh,
          onTap: () => context.push('/sesi/$sessionId'),
        ),
      );
    }

    if (isConfirmed && !isCancelled && !past && hasStart) {
      final canEnter = inWindow && started;
      actions.add(
        _DesktopCardButton(
          label: 'MASUK KELAS',
          color: canEnter ? AppColors.success : AppColors.background,
          foreground: AppColors.black,
          icon: canEnter ? Icons.videocam : Icons.lock_clock,
          onTap: canEnter ? () => context.push('/live/$sessionId') : null,
        ),
      );
    }

    if (isCancellable) {
      actions.add(
        _DesktopCardButton(
          label: 'BATALKAN SESI',
          color: AppColors.alert,
          foreground: AppColors.white,
          icon: Icons.close,
          onTap: onCancel,
        ),
      );
    }

    if (isFinished && !isTutor && isConfirmed && !isCancelled) {
      actions.add(
        entry.reviewed
            ? _DesktopCardButton(
                label: 'SUDAH DIRATING (${entry.reviewRating ?? '-'}/5)',
                color: AppColors.background,
                foreground: AppColors.black,
                icon: Icons.star,
              )
            : _DesktopCardButton(
                label: 'BERI RATING',
                color: AppColors.primary,
                foreground: AppColors.white,
                icon: Icons.star,
                onTap: () => context.push('/review', extra: session),
              ),
      );
    }

    return NeoBox(
      shadowOffset: 4,
      onTap: () => context.push('/sesi/$sessionId'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: chipBg,
              border: Border.all(color: AppColors.black, width: 2),
              boxShadow: const [
                BoxShadow(color: AppColors.black, offset: Offset(2, 2)),
              ],
            ),
            child: Text(
              chipLabel,
              style: AppText.labelSm.copyWith(color: chipFg),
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
          if (hasStart) ...[
            Row(
              children: [
                const Icon(Icons.calendar_today, size: 16),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    DateFormat('EEEE, dd MMM yyyy', 'id_ID').format(start),
                    style: AppText.bodyMd,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.schedule, size: 16),
                    const SizedBox(width: 6),
                    Text(
                      _sessionTimeRange(start, duration),
                      style: AppText.bodyMd,
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.timer_outlined, size: 16),
                    const SizedBox(width: 4),
                    Text('$duration mnt', style: AppText.bodyMd),
                  ],
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          if (isTutor)
            Row(
              children: [
                const Icon(Icons.groups_outlined, size: 20),
                const SizedBox(width: 8),
                Text(
                  '$enrolled/$quota peserta',
                  style: AppText.labelMd,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const Spacer(),
                GestureDetector(
                  onTap: () => context.push('/peserta/$sessionId'),
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      'LIHAT PESERTA →',
                      style: AppText.labelMd.copyWith(color: AppColors.primary),
                    ),
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                UserAvatar(name: tutorName, avatarUrl: tutorAvatar, size: 32),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tutorName,
                        style: AppText.labelMd,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (tutorRating != null)
                        Row(
                          children: [
                            const Icon(
                              Icons.star,
                              size: 12,
                              color: Colors.amber,
                            ),
                            const SizedBox(width: 2),
                            Text(
                              tutorRating.toStringAsFixed(1),
                              style: AppText.labelSm,
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 16),
            for (var index = 0; index < actions.length; index++) ...[
              if (index > 0) const SizedBox(height: 8),
              actions[index],
            ],
          ],
        ],
      ),
    );
  }
}

class _DesktopCardButton extends StatelessWidget {
  final String label;
  final Color color;
  final Color foreground;
  final IconData? icon;
  final VoidCallback? onTap;

  const _DesktopCardButton({
    required this.label,
    required this.color,
    required this.foreground,
    this.icon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: NeoBox(
        color: color,
        shadowOffset: onTap == null ? 0 : 4,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        onTap: onTap,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: foreground),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                label,
                style: AppText.labelLg.copyWith(color: foreground),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NextSessionBanner extends StatelessWidget {
  final ScheduleEntry entry;
  final DateTime now;

  const _NextSessionBanner({required this.entry, required this.now});

  @override
  Widget build(BuildContext context) {
    final session = entry.session;
    final sessionId = entry.sessionId;
    final title = session['title']?.toString() ?? '';
    final subject = (session['subject'] ?? '').toString().toUpperCase();
    final start = _startOfEntry(entry);
    final hasStart = start.millisecondsSinceEpoch != 0;
    final duration = (session['duration_minutes'] as num?)?.toInt() ?? 60;
    final started = hasStart && !now.isBefore(start);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.white,
        border: Border.all(color: AppColors.black, width: 3),
        borderRadius: BorderRadius.circular(4),
        boxShadow: const [
          BoxShadow(color: AppColors.black, offset: Offset(6, 6)),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: started ? AppColors.success : AppColors.primary,
              border: Border.all(color: AppColors.black, width: 3),
            ),
            child: Icon(
              Icons.videocam,
              color: started ? AppColors.black : AppColors.white,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    _MiniChip(
                      label: 'SESI BERIKUTNYA',
                      color: AppColors.primary,
                    ),
                    _MiniChip(
                      label: started ? 'LIVE SEKARANG' : 'SEGERA',
                      color: started ? AppColors.success : AppColors.secondary,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  title,
                  style: AppText.headlineMd,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  hasStart
                      ? '$subject • ${DateFormat('EEEE, dd MMM', 'id_ID').format(start)} • ${_sessionTimeRange(start, duration)}'
                      : subject,
                  style: AppText.bodyMd,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          SizedBox(
            width: 150,
            child: _DesktopCardButton(
              label: 'MASUK KELAS',
              color: AppColors.success,
              foreground: AppColors.black,
              icon: Icons.videocam,
              onTap: () => context.push('/live/$sessionId'),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniChip extends StatelessWidget {
  final String label;
  final Color color;

  const _MiniChip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    final dark = color == AppColors.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        border: Border.all(color: AppColors.black, width: 2),
      ),
      child: Text(
        label,
        style: AppText.labelSm.copyWith(
          color: dark ? AppColors.white : AppColors.black,
        ),
      ),
    );
  }
}

class _DesktopEmptySchedule extends StatelessWidget {
  final bool isTutor;

  const _DesktopEmptySchedule({required this.isTutor});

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
                  const Icon(Icons.event_note_outlined, size: 48),
                  const SizedBox(height: 16),
                  Text(
                    isTutor ? 'Agenda masih kosong' : 'Belum ada jadwal',
                    style: AppText.headlineMd,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isTutor
                        ? 'Buat sesi pertama Anda dan mulai mengajar.'
                        : 'Cari sesi yang cocok lalu daftar dari Beranda.',
                    style: AppText.bodyMd,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  NeoBox(
                    color: AppColors.primary,
                    shadowOffset: 4,
                    onTap: () =>
                        context.push(isTutor ? '/buat-sesi' : '/beranda'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 10,
                    ),
                    child: Text(
                      isTutor ? 'BUAT SESI' : 'CARI SESI',
                      style: AppText.labelLg.copyWith(color: AppColors.white),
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
