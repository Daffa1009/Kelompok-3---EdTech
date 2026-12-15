import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_provider.dart';
import '../auth/user_role.dart';
import '../payment/data/enrollment_repository.dart';
import 'data/session_repository.dart';

/// Satu kartu di layar Jadwal.
///
/// Untuk tutor, [enrollmentId]/[enrollmentStatus] null (ini sesi miliknya).
/// Untuk siswa, [session] berasal dari `class_session` pada enrollment.
class ScheduleEntry {
  final Map<String, dynamic> session;
  final bool isTutor;
  final String? enrollmentId;
  final String? enrollmentStatus;
  final DateTime? expiresAt;
  final Map<String, dynamic>? transaction;
  final bool reviewed;
  final int? reviewRating;

  const ScheduleEntry({
    required this.session,
    required this.isTutor,
    this.enrollmentId,
    this.enrollmentStatus,
    this.expiresAt,
    this.transaction,
    this.reviewed = false,
    this.reviewRating,
  });

  String get sessionId => session['id'].toString();
}

class ScheduleData {
  final List<ScheduleEntry> upcoming;
  final List<ScheduleEntry> done;
  final DateTime serverTime;
  final bool isTutor;

  const ScheduleData({
    required this.upcoming,
    required this.done,
    required this.serverTime,
    required this.isTutor,
  });
}

final mySchedulesProvider = FutureProvider.autoDispose<ScheduleData>((
  ref,
) async {
  final loggedIn = ref.watch(authStateProvider).value != null;

  if (!loggedIn) {
    return ScheduleData(
      upcoming: const [],
      done: const [],
      serverTime: DateTime.now(),
      isTutor: false,
    );
  }

  final profile = ref.watch(profileProvider).value;
  final isTutor = userRoleOf(profile).isTutor;

  final sessionRepository = ref.watch(sessionRepositoryProvider);
  final enrollmentRepository = ref.watch(enrollmentRepositoryProvider);

  if (isTutor) {
    final result = await sessionRepository.mine(asTutor: true);
    final entries = result.items
        .map((session) => ScheduleEntry(session: session, isTutor: true))
        .toList();

    final upcoming = <ScheduleEntry>[];
    final done = <ScheduleEntry>[];

    for (final entry in entries) {
      if (_isPast(entry.session, result.serverTime)) {
        done.add(entry);
      } else {
        upcoming.add(entry);
      }
    }

    upcoming.sort((a, b) => _startOf(a).compareTo(_startOf(b)));
    done.sort((a, b) => _startOf(b).compareTo(_startOf(a)));

    return ScheduleData(
      upcoming: upcoming,
      done: done,
      serverTime: result.serverTime,
      isTutor: true,
    );
  }

  final results = await Future.wait([
    enrollmentRepository.mine(tab: 'upcoming'),
    enrollmentRepository.mine(tab: 'done'),
  ]);

  ScheduleEntry mapEnrollment(Map<String, dynamic> raw) {
    final rawSession = raw['class_session'];
    final session = rawSession is Map
        ? Map<String, dynamic>.from(rawSession)
        : <String, dynamic>{};
    final rawTransaction = raw['transaction'];

    return ScheduleEntry(
      session: session,
      isTutor: false,
      enrollmentId: raw['id']?.toString(),
      enrollmentStatus: raw['status'] as String?,
      expiresAt: DateTime.tryParse(raw['expires_at'] as String? ?? ''),
      transaction: rawTransaction is Map
          ? Map<String, dynamic>.from(rawTransaction)
          : null,
      reviewed: raw['reviewed'] == true,
      reviewRating: (raw['review_rating'] as num?)?.toInt(),
    );
  }

  return ScheduleData(
    upcoming: results[0].items.map(mapEnrollment).toList(),
    done: results[1].items.map(mapEnrollment).toList(),
    serverTime: results[0].serverTime,
    isTutor: false,
  );
});

DateTime _startOf(ScheduleEntry entry) {
  return DateTime.tryParse(entry.session['start_time'] as String? ?? '') ??
      DateTime.fromMillisecondsSinceEpoch(0);
}

bool _isPast(Map<String, dynamic> session, DateTime serverTime) {
  final status = session['status'] as String?;

  if (status == 'cancelled' || status == 'done') {
    return true;
  }

  final start = DateTime.tryParse(session['start_time'] as String? ?? '');
  if (start == null) {
    return false;
  }

  final duration = session['duration_minutes'] as int? ?? 60;

  return serverTime.isAfter(start.add(Duration(minutes: duration)));
}
