import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';
import '../../core/widgets/responsive_content.dart';
import 'data/session_repository.dart';
import 'sessions_provider.dart';
import '../auth/auth_provider.dart';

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
    final isTutor = profile?['is_tutor'] == true;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Text(
          isTutor ? 'AGENDA MENGAJAR' : 'JADWAL SAYA',
          style: AppText.headlineMd,
        ),
        centerTitle: true,
      ),
      floatingActionButton: isTutor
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
            final displaySessions = _selectedTab == 0
                ? data.upcoming
                : data.done;

            return Column(
              children: [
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
                  '${startTime.day}/${startTime.month}/${startTime.year}  '
                  '${startTime.hour.toString().padLeft(2, '0')}:'
                  '${startTime.minute.toString().padLeft(2, '0')}',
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
