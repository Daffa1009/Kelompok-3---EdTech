import 'package:flutter_test/flutter_test.dart';

import 'package:ajarin/features/account/data/account_repository.dart';

void main() {
  test('aktivitas tutor memetakan sesi, ulasan, dan meta paginasi', () {
    final data = AccountActivityData.fromResponse({
      'data': {
        'sessions': [
          {'id': 1, 'title': 'Matematika Dasar'},
        ],
        'reviews': [
          {'id': 9, 'rating': 5, 'comment': 'Mantap.'},
        ],
      },
      'meta': {
        'mode': 'tutor',
        'page': 1,
        'sessions_total': 12,
        'reviews_total': 4,
        'sessions_last_page': 2,
        'reviews_last_page': 1,
      },
    }, 'tutor');

    expect(data.isTutor, isTrue);
    expect(data.sessions, hasLength(1));
    expect(data.reviews, hasLength(1));
    expect(data.sessionsTotal, 12);
    expect(data.reviewsTotal, 4);
    expect(data.sessionsLastPage, 2);
    expect(data.reviewsLastPage, 1);
    expect(data.page, 1);
  });

  test('aktivitas siswa memetakan riwayat dan review milik sendiri', () {
    final data = AccountActivityData.fromResponse({
      'data': [
        {
          'class_session_id': 7,
          'title': 'Fisika',
          'my_review': {'id': 3, 'rating': 4, 'comment': 'Bagus.'},
        },
        {'class_session_id': 8, 'title': 'Kimia', 'my_review': null},
      ],
      'meta': {'mode': 'student', 'page': 2, 'total': 11, 'last_page': 2},
    }, 'student');

    expect(data.isTutor, isFalse);
    expect(data.sessions, hasLength(2));
    expect(data.reviews, isEmpty);
    expect(data.sessionsTotal, 11);
    expect(data.total, 11);
    expect(data.page, 2);
    expect(data.lastPage, 2);
    expect(data.sessionsLastPage, 2);
  });

  test('meta yang hilang memakai nilai aman', () {
    final data = AccountActivityData.fromResponse({'data': null}, 'student');

    expect(data.sessions, isEmpty);
    expect(data.reviews, isEmpty);
    expect(data.page, 1);
    expect(data.lastPage, 1);
    expect(data.sessionsTotal, 0);
  });
}
