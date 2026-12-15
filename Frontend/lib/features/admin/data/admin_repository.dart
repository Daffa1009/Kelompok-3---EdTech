import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';

final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => AdminRepository(ref.watch(apiClientProvider)),
);

/// Rentang waktu dashboard: `7d`, `30d`, atau `all`.
class AdminRangeNotifier extends Notifier<String> {
  @override
  String build() => '7d';

  void select(String range) => state = range;
}

final adminRangeProvider = NotifierProvider<AdminRangeNotifier, String>(
  AdminRangeNotifier.new,
);

final adminSummaryProvider = FutureProvider.autoDispose<AdminSummary>((ref) {
  return ref
      .watch(adminRepositoryProvider)
      .summary(ref.watch(adminRangeProvider));
});

final adminSeriesProvider = FutureProvider.autoDispose<List<AdminSeriesPoint>>((
  ref,
) {
  return ref
      .watch(adminRepositoryProvider)
      .series(ref.watch(adminRangeProvider));
});

final adminTopProvider = FutureProvider.autoDispose<AdminTop>((ref) {
  return ref.watch(adminRepositoryProvider).top(ref.watch(adminRangeProvider));
});

typedef AdminTutorQuery = ({String status, int page});

final adminTutorsProvider = FutureProvider.autoDispose
    .family<AdminPage<TutorApplication>, AdminTutorQuery>((ref, query) {
      return ref
          .watch(adminRepositoryProvider)
          .tutors(query.status, page: query.page);
    });

typedef AdminUserQuery = ({String? role, String q, int page});

final adminUsersProvider = FutureProvider.autoDispose
    .family<AdminPage<AdminUser>, AdminUserQuery>((ref, query) {
      return ref
          .watch(adminRepositoryProvider)
          .users(role: query.role, q: query.q, page: query.page);
    });

typedef AdminSessionQuery = ({String? status, int page});

final adminSessionsProvider = FutureProvider.autoDispose
    .family<AdminPage<AdminSession>, AdminSessionQuery>((ref, query) {
      return ref
          .watch(adminRepositoryProvider)
          .sessions(status: query.status, page: query.page);
    });

typedef AdminTransactionQuery = ({String? status, int page});

final adminTransactionsProvider = FutureProvider.autoDispose
    .family<AdminPage<AdminTransaction>, AdminTransactionQuery>((ref, query) {
      return ref
          .watch(adminRepositoryProvider)
          .transactions(status: query.status, page: query.page);
    });

class AdminSummary {
  final int students;
  final int approvedTutors;
  final int pendingTutors;
  final int rejectedTutors;
  final int totalUsers;
  final int scheduledSessions;
  final int liveSessions;
  final int doneSessions;
  final int cancelledSessions;
  final int sessionsDone;
  final int confirmedEnrollments;
  final double seatOccupancy;
  final double averageRating;
  final int paidTransactions;
  final int grossRevenue;
  final int platformFee;
  final int tutorShare;
  final int pendingRefundCount;
  final int pendingRefundValue;
  final int waitingVerification;

  const AdminSummary({
    required this.students,
    required this.approvedTutors,
    required this.pendingTutors,
    required this.rejectedTutors,
    required this.totalUsers,
    required this.scheduledSessions,
    required this.liveSessions,
    required this.doneSessions,
    required this.cancelledSessions,
    required this.sessionsDone,
    required this.confirmedEnrollments,
    required this.seatOccupancy,
    required this.averageRating,
    required this.paidTransactions,
    required this.grossRevenue,
    required this.platformFee,
    required this.tutorShare,
    required this.pendingRefundCount,
    required this.pendingRefundValue,
    required this.waitingVerification,
  });
}

class AdminSeriesPoint {
  final DateTime date;
  final int revenue;
  final int sessions;

  const AdminSeriesPoint({
    required this.date,
    required this.revenue,
    required this.sessions,
  });
}

class AdminTopTutor {
  final int id;
  final String name;
  final String? institution;
  final int sessionsCompleted;
  final double ratingAvg;
  final int ratingCount;

  const AdminTopTutor({
    required this.id,
    required this.name,
    required this.sessionsCompleted,
    required this.ratingAvg,
    required this.ratingCount,
    this.institution,
  });
}

class AdminTopSubject {
  final String subject;
  final int enrollments;

  const AdminTopSubject({required this.subject, required this.enrollments});
}

class AdminTop {
  final List<AdminTopTutor> tutors;
  final List<AdminTopSubject> subjects;

  const AdminTop({required this.tutors, required this.subjects});
}

class TutorApplication {
  final int id;
  final String name;
  final String email;
  final String? avatarUrl;
  final String? institution;
  final String? education;
  final String? bio;
  final List<String> expertiseSubjects;
  final String status;
  final String? rejectionReason;
  final DateTime? registeredAt;

  const TutorApplication({
    required this.id,
    required this.name,
    required this.email,
    required this.expertiseSubjects,
    required this.status,
    this.avatarUrl,
    this.institution,
    this.education,
    this.bio,
    this.rejectionReason,
    this.registeredAt,
  });
}

class AdminPage<T> {
  final List<T> items;
  final int page;
  final int total;
  final int lastPage;

  const AdminPage({
    required this.items,
    required this.page,
    required this.total,
    required this.lastPage,
  });
}

class AdminUser {
  final int id;
  final String name;
  final String email;
  final String role;
  final String? tutorStatus;
  final String? institution;
  final String? gradeLevel;
  final DateTime? createdAt;

  const AdminUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.tutorStatus,
    this.institution,
    this.gradeLevel,
    this.createdAt,
  });
}

class AdminSession {
  final int id;
  final String title;
  final String subject;
  final String tutorName;
  final DateTime? startTime;
  final int durationMinutes;
  final String status;
  final int quota;
  final int enrolledCount;
  final int price;

  const AdminSession({
    required this.id,
    required this.title,
    required this.subject,
    required this.tutorName,
    required this.durationMinutes,
    required this.status,
    required this.quota,
    required this.enrolledCount,
    required this.price,
    this.startTime,
  });
}

class AdminTransaction {
  final int id;
  final String orderId;
  final int amount;
  final int platformFee;
  final String status;
  final String? studentName;
  final String? sessionTitle;
  final DateTime? paidAt;
  final DateTime? createdAt;

  const AdminTransaction({
    required this.id,
    required this.orderId,
    required this.amount,
    required this.platformFee,
    required this.status,
    this.studentName,
    this.sessionTitle,
    this.paidAt,
    this.createdAt,
  });
}

/// Sumber data seluruh area admin (`/api/admin/*`).
class AdminRepository {
  AdminRepository(this._client);

  final ApiClient _client;

  static const _invalidResponse = ApiException(
    message: 'Data admin tidak valid.',
    code: 'invalid_response',
  );

  Future<AdminSummary> summary(String range) async {
    final body = await _client.get('/admin/summary', query: {'range': range});
    final data = _dataMap(body);

    final users = _map(data['pengguna']);
    final sessions = _map(data['sesi']);
    final refund = _map(data['refund_pending']);

    return AdminSummary(
      students: _int(users['siswa']),
      approvedTutors: _int(users['tutor_approved']),
      pendingTutors: _int(users['tutor_pending']),
      rejectedTutors: _int(users['tutor_rejected']),
      totalUsers: _int(users['total']),
      scheduledSessions: _int(sessions['terjadwal']),
      liveSessions: _int(sessions['berlangsung']),
      doneSessions: _int(sessions['selesai']),
      cancelledSessions: _int(sessions['dibatalkan']),
      sessionsDone: _int(data['sesi_terlaksana']),
      confirmedEnrollments: _int(data['pendaftaran_confirmed']),
      seatOccupancy: _double(data['rata_rata_isi_kursi']),
      averageRating: _double(data['rating_rata_rata']),
      paidTransactions: _int(data['transaksi_paid']),
      grossRevenue: _int(data['pendapatan_kotor']),
      platformFee: _int(data['komisi_platform']),
      tutorShare: _int(data['bagian_tutor']),
      pendingRefundCount: _int(refund['jumlah']),
      pendingRefundValue: _int(refund['nilai']),
      waitingVerification: _int(data['tutor_menunggu_verifikasi']),
    );
  }

  Future<List<AdminSeriesPoint>> series(String range) async {
    final body = await _client.get('/admin/series', query: {'range': range});

    if (body is! Map || body['data'] is! List) {
      throw _invalidResponse;
    }

    return (body['data'] as List)
        .whereType<Map>()
        .map((item) {
          final map = Map<String, dynamic>.from(item);
          return AdminSeriesPoint(
            date:
                DateTime.tryParse(map['date']?.toString() ?? '') ??
                DateTime.now(),
            revenue: _int(map['pendapatan']),
            sessions: _int(map['sesi_selesai']),
          );
        })
        .toList(growable: false);
  }

  Future<AdminTop> top(String range) async {
    final body = await _client.get('/admin/top', query: {'range': range});
    final data = _dataMap(body);

    final tutors = data['tutors'] is List
        ? (data['tutors'] as List)
              .whereType<Map>()
              .map((item) {
                final map = Map<String, dynamic>.from(item);
                return AdminTopTutor(
                  id: _int(map['id']),
                  name: map['name']?.toString() ?? '',
                  institution: _string(map['institution']),
                  sessionsCompleted: _int(map['sessions_completed']),
                  ratingAvg: _double(map['rating_avg']),
                  ratingCount: _int(map['rating_count']),
                );
              })
              .toList(growable: false)
        : const <AdminTopTutor>[];

    final subjects = data['subjects'] is List
        ? (data['subjects'] as List)
              .whereType<Map>()
              .map((item) {
                final map = Map<String, dynamic>.from(item);
                return AdminTopSubject(
                  subject: map['subject']?.toString() ?? '',
                  enrollments: _int(map['enrollments']),
                );
              })
              .toList(growable: false)
        : const <AdminTopSubject>[];

    return AdminTop(tutors: tutors, subjects: subjects);
  }

  Future<AdminPage<TutorApplication>> tutors(
    String status, {
    int page = 1,
  }) async {
    final body = await _client.get(
      '/admin/tutors',
      query: {'status': status, 'page': page},
    );

    return _page(body, (map) {
      return TutorApplication(
        id: _int(map['id']),
        name: map['name']?.toString() ?? '',
        email: map['email']?.toString() ?? '',
        avatarUrl: _string(map['avatar_url']),
        institution: _string(map['institution']),
        education: _string(map['education']),
        bio: _string(map['bio']),
        expertiseSubjects: _stringList(map['expertise_subjects']),
        status: map['tutor_status']?.toString() ?? 'pending',
        rejectionReason: _string(map['rejection_reason']),
        registeredAt: DateTime.tryParse(map['registered_at']?.toString() ?? ''),
      );
    });
  }

  Future<void> approveTutor(int id) async {
    await _client.post('/admin/tutors/$id/approve');
  }

  Future<void> rejectTutor(int id, String reason) async {
    await _client.post('/admin/tutors/$id/reject', data: {'reason': reason});
  }

  Future<AdminPage<AdminUser>> users({
    String? role,
    String q = '',
    int page = 1,
  }) async {
    final body = await _client.get(
      '/admin/users',
      query: {
        if (role != null && role.isNotEmpty) 'role': role,
        if (q.trim().isNotEmpty) 'q': q.trim(),
        'page': page,
      },
    );

    return _page(body, (map) {
      return AdminUser(
        id: _int(map['id']),
        name: map['name']?.toString() ?? '',
        email: map['email']?.toString() ?? '',
        role: map['role']?.toString() ?? 'student',
        tutorStatus: _string(map['tutor_status']),
        institution: _string(map['institution']),
        gradeLevel: _string(map['grade_level']),
        createdAt: DateTime.tryParse(map['created_at']?.toString() ?? ''),
      );
    });
  }

  Future<AdminPage<AdminSession>> sessions({
    String? status,
    int page = 1,
  }) async {
    final body = await _client.get(
      '/admin/sessions',
      query: {
        if (status != null && status.isNotEmpty) 'status': status,
        'page': page,
      },
    );

    return _page(body, (map) {
      return AdminSession(
        id: _int(map['id']),
        title: map['title']?.toString() ?? '',
        subject: map['subject']?.toString() ?? '',
        tutorName: map['tutor_name']?.toString() ?? '-',
        startTime: DateTime.tryParse(map['start_time']?.toString() ?? ''),
        durationMinutes: _int(map['duration_minutes']),
        status: map['status']?.toString() ?? 'scheduled',
        quota: _int(map['quota']),
        enrolledCount: _int(map['enrolled_count']),
        price: _int(map['price']),
      );
    });
  }

  Future<AdminPage<AdminTransaction>> transactions({
    String? status,
    int page = 1,
  }) async {
    final body = await _client.get(
      '/admin/transactions',
      query: {
        if (status != null && status.isNotEmpty) 'status': status,
        'page': page,
      },
    );

    return _page(body, (map) {
      return AdminTransaction(
        id: _int(map['id']),
        orderId: map['order_id']?.toString() ?? '',
        amount: _int(map['amount']),
        platformFee: _int(map['platform_fee']),
        status: map['status']?.toString() ?? 'pending',
        studentName: _string(map['student_name']),
        sessionTitle: _string(map['session_title']),
        paidAt: DateTime.tryParse(map['paid_at']?.toString() ?? ''),
        createdAt: DateTime.tryParse(map['created_at']?.toString() ?? ''),
      );
    });
  }

  Map<String, dynamic> _dataMap(dynamic body) {
    if (body is Map && body['data'] is Map) {
      return Map<String, dynamic>.from(body['data'] as Map);
    }

    throw _invalidResponse;
  }

  AdminPage<T> _page<T>(
    dynamic body,
    T Function(Map<String, dynamic> map) mapper,
  ) {
    if (body is! Map || body['data'] is! List) {
      throw _invalidResponse;
    }

    final meta = _map(body['meta']);
    final items = (body['data'] as List)
        .whereType<Map>()
        .map((item) => mapper(Map<String, dynamic>.from(item)))
        .toList(growable: false);

    return AdminPage(
      items: items,
      page: _int(meta['current_page'], fallback: 1),
      total: _int(meta['total'], fallback: items.length),
      lastPage: _int(meta['last_page'], fallback: 1),
    );
  }
}

Map<String, dynamic> _map(dynamic value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  return const {};
}

List<String> _stringList(dynamic value) {
  if (value is List) {
    return value.map((item) => item.toString()).toList(growable: false);
  }
  return const [];
}

String? _string(dynamic value) {
  if (value is String && value.trim().isNotEmpty) return value.trim();
  return null;
}

int _int(dynamic value, {int fallback = 0}) {
  if (value is num) return value.toInt();
  return fallback;
}

double _double(dynamic value) {
  if (value is num) return value.toDouble();
  return 0;
}
