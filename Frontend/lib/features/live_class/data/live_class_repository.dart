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
  final String? avatarUrl;

  const LiveParticipant({required this.id, required this.name, this.avatarUrl});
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

  /// Waktu selesai sesi menurut server, dipakai untuk hitungan sisa waktu.
  final DateTime? sessionEndsAt;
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
    this.sessionEndsAt,
  });

  /// Semua peserta yang berhak masuk, tutor lebih dulu.
  List<LiveParticipant> get participants => [tutor, ...students];
}

/// Pesan chat kelas live dari Laravel.
class LiveChatMessage {
  final int id;
  final int userId;
  final String name;
  final String? avatarUrl;
  final String body;
  final DateTime createdAt;

  const LiveChatMessage({
    required this.id,
    required this.userId,
    required this.name,
    this.avatarUrl,
    required this.body,
    required this.createdAt,
  });
}

/// Snapshot chat + tangan dari `GET /class-sessions/{id}/messages`.
class LiveClassSnapshot {
  final List<LiveChatMessage> messages;
  final Set<int> raisedHands;
  final int latestId;

  const LiveClassSnapshot({
    required this.messages,
    required this.raisedHands,
    required this.latestId,
  });
}

/// Hasil `POST /class-sessions/{id}/hand`.
class HandUpdate {
  final bool raised;
  final Set<int> raisedHands;

  const HandUpdate({required this.raised, required this.raisedHands});
}

/// Sumber data kelas live.
class LiveClassRepository {
  LiveClassRepository(this._client);

  final ApiClient _client;

  static const _invalidResponse = ApiException(
    message: 'Respons token video tidak valid.',
    code: 'invalid_response',
  );

  static const _invalidMessageResponse = ApiException(
    message: 'Respons chat tidak valid.',
    code: 'invalid_response',
  );

  /// Ambil chat baru setelah [afterId] beserta status tangan terkini.
  Future<LiveClassSnapshot> messages(
    String sessionId, {
    int afterId = 0,
  }) async {
    final data = await _client.get(
      '/class-sessions/$sessionId/messages',
      query: {'after_id': afterId},
    );

    final map = _responseMap(data);

    if (map == null) throw _invalidMessageResponse;

    final rawMessages = map['messages'];
    final rawHands = map['raised_hands'];
    final latestId = map['latest_id'];

    if (rawMessages is! List || rawHands is! List || latestId is! num) {
      throw _invalidMessageResponse;
    }

    final messages = rawMessages.map(_messageFrom).toList(growable: false);
    final raisedHands = rawHands
        .whereType<num>()
        .map((id) => id.toInt())
        .toSet();

    return LiveClassSnapshot(
      messages: messages,
      raisedHands: raisedHands,
      latestId: latestId.toInt(),
    );
  }

  /// Kirim chat. Backend memvalidasi panjang dan rate limit.
  Future<LiveChatMessage> sendMessage(String sessionId, String body) async {
    final data = await _client.post(
      '/class-sessions/$sessionId/messages',
      data: {'body': body},
    );

    final map = _responseMap(data);

    if (map == null) throw _invalidMessageResponse;

    return _messageFrom(map);
  }

  /// Set status tangan secara eksplisit (bukan toggle).
  Future<HandUpdate> setHand(String sessionId, bool raised) async {
    final data = await _client.post(
      '/class-sessions/$sessionId/hand',
      data: {'raised': raised},
    );

    final map = _responseMap(data);
    final rawRaised = map?['raised'];
    final rawHands = map?['raised_hands'];

    if (rawRaised is! bool || rawHands is! List) {
      throw _invalidMessageResponse;
    }

    return HandUpdate(
      raised: rawRaised,
      raisedHands: rawHands.whereType<num>().map((id) => id.toInt()).toSet(),
    );
  }

  static Map<String, dynamic>? _responseMap(Object? data) {
    if (data is Map && data['data'] is Map) {
      return Map<String, dynamic>.from(data['data'] as Map);
    }

    return null;
  }

  static LiveChatMessage _messageFrom(Object? value) {
    if (value is Map) {
      final map = Map<String, dynamic>.from(value);
      final id = map['id'];
      final userId = map['user_id'];
      final name = map['name'];
      final avatarUrl = map['avatar_url'];
      final body = map['body'];
      final createdAt = DateTime.tryParse(map['created_at']?.toString() ?? '');

      if (id is num &&
          userId is num &&
          name is String &&
          body is String &&
          createdAt != null) {
        return LiveChatMessage(
          id: id.toInt(),
          userId: userId.toInt(),
          name: name,
          avatarUrl: avatarUrl is String && avatarUrl.trim().isNotEmpty
              ? avatarUrl.trim()
              : null,
          body: body,
          createdAt: createdAt,
        );
      }
    }

    throw _invalidMessageResponse;
  }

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
        final rawSessionEndsAt = map['session_ends_at'];
        final expiresAt = rawExpiresAt is String
            ? DateTime.tryParse(rawExpiresAt)
            : null;

        // Fallback untuk server lama: jendela video ditutup 15 menit setelah
        // sesi selesai, jadi waktu selesai bisa diturunkan dari expires_at.
        final sessionEndsAt =
            (rawSessionEndsAt is String
                ? DateTime.tryParse(rawSessionEndsAt)
                : null) ??
            expiresAt?.subtract(const Duration(minutes: 15));

        return VideoTokenCredentials(
          appId: appId,
          token: token,
          channelName: channelName,
          uid: uidInt,
          tutor: tutor,
          students: students,
          expiresAt: expiresAt,
          sessionEndsAt: sessionEndsAt,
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
      final avatarUrl = map['avatar_url'];

      if (id is num && name is String && name.trim().isNotEmpty) {
        return LiveParticipant(
          id: id.toInt(),
          name: name.trim(),
          avatarUrl: avatarUrl is String && avatarUrl.trim().isNotEmpty
              ? avatarUrl.trim()
              : null,
        );
      }
    }

    throw _invalidResponse;
  }
}
