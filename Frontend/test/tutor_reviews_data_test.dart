import 'package:flutter_test/flutter_test.dart';

import 'package:ajarin/features/tutors/data/tutor_repository.dart';

void main() {
  test('halaman ulasan tutor memetakan data dan meta paginasi', () {
    final page = TutorReviewsPage.fromResponse({
      'data': [
        {
          'id': 3,
          'class_session_id': 7,
          'class_session_title': 'Matematika Dasar',
          'student_first_name': 'Budi',
          'rating': 5,
          'comment': 'Mantap.',
          'created_at': '2026-12-09T10:00:00+07:00',
        },
      ],
      'meta': {'current_page': 2, 'last_page': 3, 'total': 21, 'per_page': 10},
    });

    expect(page.items, hasLength(1));
    expect(page.items.first['student_first_name'], 'Budi');
    expect(page.page, 2);
    expect(page.lastPage, 3);
    expect(page.total, 21);
  });

  test('meta kosong memakai nilai aman', () {
    final page = TutorReviewsPage.fromResponse({'data': null});

    expect(page.items, isEmpty);
    expect(page.page, 1);
    expect(page.lastPage, 1);
    expect(page.total, 0);
  });
}
