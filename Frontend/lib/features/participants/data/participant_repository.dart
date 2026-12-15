import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';

final participantRepositoryProvider = Provider<ParticipantRepository>(
  (ref) => ParticipantRepository(ref.watch(apiClientProvider)),
);

final participantsProvider = FutureProvider.autoDispose
    .family<ParticipantData, String>((ref, sessionId) {
      return ref.watch(participantRepositoryProvider).list(sessionId);
    });

class SessionParticipant {
  final int id;
  final String name;
  final String? avatarUrl;
  final String? institution;
  final String? gradeLevel;
  final String status;
  final DateTime? registeredAt;
  final bool paid;

  const SessionParticipant({
    required this.id,
    required this.name,
    required this.status,
    required this.paid,
    this.avatarUrl,
    this.institution,
    this.gradeLevel,
    this.registeredAt,
  });

  bool get isConfirmed => status == 'confirmed';
}

class ParticipantSummary {
  final int registered;
  final int waitingPayment;
  final int quota;
  final int remaining;

  const ParticipantSummary({
    required this.registered,
    required this.waitingPayment,
    required this.quota,
    required this.remaining,
  });
}

class ParticipantData {
  final List<SessionParticipant> participants;
  final ParticipantSummary summary;
  final String sessionStatus;

  const ParticipantData({
    required this.participants,
    required this.summary,
    required this.sessionStatus,
  });

  bool get isCancelled => sessionStatus == 'cancelled';
}

/// Sumber data daftar peserta sesi (khusus tutor pemilik/admin).
class ParticipantRepository {
  ParticipantRepository(this._client);

  final ApiClient _client;

  static const _invalidResponse = ApiException(
    message: 'Data peserta tidak valid.',
    code: 'invalid_response',
  );

  Future<ParticipantData> list(String sessionId) async {
    final data = await _client.get('/class-sessions/$sessionId/participants');

    if (data is! Map || data['data'] is! List) {
      throw _invalidResponse;
    }

    final summary = data['summary'] is Map
        ? Map<String, dynamic>.from(data['summary'] as Map)
        : const <String, dynamic>{};
    final meta = data['meta'] is Map
        ? Map<String, dynamic>.from(data['meta'] as Map)
        : const <String, dynamic>{};

    return ParticipantData(
      participants: (data['data'] as List)
          .whereType<Map>()
          .map((item) => _fromMap(Map<String, dynamic>.from(item)))
          .toList(growable: false),
      summary: ParticipantSummary(
        registered: _int(summary['terdaftar']),
        waitingPayment: _int(summary['menunggu_bayar']),
        quota: _int(summary['kuota']),
        remaining: _int(summary['sisa']),
      ),
      sessionStatus: meta['session_status']?.toString() ?? '',
    );
  }

  SessionParticipant _fromMap(Map<String, dynamic> map) {
    final id = map['id'];
    final name = map['name'];

    if (id is! num || name is! String) {
      throw _invalidResponse;
    }

    return SessionParticipant(
      id: id.toInt(),
      name: name,
      avatarUrl: _string(map['avatar_url']),
      institution: _string(map['institution']),
      gradeLevel: _string(map['grade_level']),
      status: map['status']?.toString() ?? 'pending_payment',
      registeredAt: DateTime.tryParse(map['registered_at']?.toString() ?? ''),
      paid: map['paid'] == true,
    );
  }
}

String? _string(dynamic value) {
  if (value is String && value.trim().isNotEmpty) return value.trim();
  return null;
}

int _int(dynamic value) {
  if (value is num) return value.toInt();
  return 0;
}
