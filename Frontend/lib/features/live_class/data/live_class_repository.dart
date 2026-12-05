import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';

final liveClassRepositoryProvider = Provider<LiveClassRepository>(
  (ref) => LiveClassRepository(ref.watch(apiClientProvider)),
);

/// Peserta kelas live. `id` adalah `users.id` dan juga uid Agora.
class LiveParticipant {
  final int id;
  final String name;

  const LiveParticipant({required this.id, required this.name});
}

/// Kredensial Agora dari `POST /class-sessions/{id}/video-token`.
///
/// `uid` dan `token` HARUS dipakai apa adanya saat join channel.
class VideoTokenCredentials {
  final String appId;
  final String token;
  final String channelName;
  final int uid;
  final DateTime? expiresAt;
  final LiveParticipant tutor;
  final List<LiveParticipant> students;

  const VideoTokenCredentials({
    required this.appId,
    required this.token,
    required this.channelName,
    required this.uid,
    required this.tutor,
    required this.students,
    this.expiresAt,
  });

  /// Semua peserta yang berhak masuk, tutor lebih dulu.
  List<LiveParticipant> get participants => [tutor, ...students];
}

/// Sumber data kelas live.
class LiveClassRepository {
  LiveClassRepository(this._client);

  final ApiClient _client;

  static const _invalidResponse = ApiException(
    message: 'Respons token video tidak valid.',
    code: 'invalid_response',
  );

  /// Minta token RTC. Backend menolak non-peserta (403) dan permintaan di
  /// luar jendela waktu (422 `video_window_closed`).
  Future<VideoTokenCredentials> videoToken(String sessionId) async {
    final data = await _client.post('/class-sessions/$sessionId/video-token');

    if (data is Map && data['data'] is Map) {
      final map = Map<String, dynamic>.from(data['data'] as Map);
      final appId = map['app_id'];
      final token = map['token'];
      final channelName = map['channel_name'];
      final uid = map['uid'];

      if (appId is String &&
          appId.trim().isNotEmpty &&
          token is String &&
          token.isNotEmpty &&
          channelName is String &&
          channelName.isNotEmpty &&
          uid is num) {
        final participants = map['participants'];

        if (participants is! Map) {
          throw _invalidResponse;
        }

        final tutor = _participantFrom(participants['tutor']);
        final rawStudents = participants['students'];

        if (rawStudents is! List) {
          throw _invalidResponse;
        }

        final students = rawStudents
            .map(_participantFrom)
            .toList(growable: false);
        final uidInt = uid.toInt();

        if (uidInt != tutor.id && !students.any((s) => s.id == uidInt)) {
          throw _invalidResponse;
        }

        final rawExpiresAt = map['expires_at'];

        return VideoTokenCredentials(
          appId: appId,
          token: token,
          channelName: channelName,
          uid: uidInt,
          tutor: tutor,
          students: students,
          expiresAt: rawExpiresAt is String
              ? DateTime.tryParse(rawExpiresAt)
              : null,
        );
      }
    }

    throw _invalidResponse;
  }

  static LiveParticipant _participantFrom(Object? value) {
    if (value is Map) {
      final map = Map<String, dynamic>.from(value);
      final id = map['id'];
      final name = map['name'];

      if (id is num && name is String && name.trim().isNotEmpty) {
        return LiveParticipant(id: id.toInt(), name: name.trim());
      }
    }

    throw _invalidResponse;
  }
}
