import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ajarin/features/auth/auth_provider.dart';
import 'package:ajarin/features/auth/data/auth_repository.dart';

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository({this.user});

  Map<String, dynamic>? user;
  int meCalls = 0;
  bool loggedOut = false;

  @override
  Future<Map<String, dynamic>?> me() async {
    meCalls++;
    return user;
  }

  @override
  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    return user!;
  }

  @override
  Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String password,
  }) async {
    return user!;
  }

  @override
  Future<void> logout() async {
    loggedOut = true;
  }

  @override
  Future<Map<String, dynamic>> updateProfile({
    String? name,
    String? bio,
    bool? isTutor,
    String? institution,
    String? education,
    String? gradeLevel,
    bool clearGradeLevel = false,
    List<String>? expertiseSubjects,
    List<String>? interestSubjects,
  }) async {
    user = {
      ...user!,
      'name': ?name,
      'bio': ?bio,
      'is_tutor': ?isTutor,
      'institution': ?institution,
      'education': ?education,
      'grade_level': ?gradeLevel,
      'expertise_subjects': ?expertiseSubjects,
      'interest_subjects': ?interestSubjects,
    };
    if (clearGradeLevel) {
      user!['grade_level'] = null;
    }
    return user!;
  }

  @override
  Future<Map<String, dynamic>> uploadAvatar(Uint8List jpegBytes) async {
    user = {
      ...user!,
      'avatar_url': 'http://localhost:8000/api/avatars/1?v=123',
    };
    return user!;
  }

  @override
  Future<Map<String, dynamic>> deleteAvatar() async {
    user = {...user!, 'avatar_url': null};
    return user!;
  }
}

const _user = {
  'id': 1,
  'name': 'Siti Rahma',
  'email': 'siti@example.com',
  'is_tutor': false,
};

void main() {
  ProviderContainer containerWith(AuthRepository repository) {
    final container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('memulihkan sesi dari GET /me saat app dibuka', () async {
    final repository = _FakeAuthRepository(user: {..._user});
    final container = containerWith(repository);

    container.read(authStateProvider.notifier);
    expect(container.read(authStateProvider), isA<AsyncLoading>());

    await Future<void>.delayed(Duration.zero);

    expect(repository.meCalls, 1);
    expect(
      container.read(authStateProvider).value?['email'],
      'siti@example.com',
    );
  });

  test('tanpa sesi tersimpan state menjadi null', () async {
    final container = containerWith(_FakeAuthRepository());

    container.read(authStateProvider.notifier);
    await Future<void>.delayed(Duration.zero);

    expect(container.read(authStateProvider).value, isNull);
  });

  test('login menyimpan user dan updateTutor memperbarui profil', () async {
    final repository = _FakeAuthRepository(user: {..._user});
    final container = containerWith(repository);

    container.read(authStateProvider.notifier);
    await Future<void>.delayed(Duration.zero);

    await container
        .read(authStateProvider.notifier)
        .signIn(email: 'siti@example.com', password: 'rahasia123');
    expect(container.read(authStateProvider).value?['name'], 'Siti Rahma');

    await container.read(authStateProvider.notifier).updateTutor(true);
    expect(container.read(authStateProvider).value?['is_tutor'], isTrue);
    expect(container.read(currentUserProvider)?['is_tutor'], isTrue);
    expect(container.read(profileProvider).value?['is_tutor'], isTrue);
  });

  test('logout membersihkan state', () async {
    final repository = _FakeAuthRepository(user: {..._user});
    final container = containerWith(repository);

    container.read(authStateProvider.notifier);
    await Future<void>.delayed(Duration.zero);

    await container.read(authStateProvider.notifier).signOut();

    expect(repository.loggedOut, isTrue);
    expect(container.read(authStateProvider).value, isNull);
  });

  test('updateProfile menyimpan identitas, mode, dan mapel baru', () async {
    final repository = _FakeAuthRepository(user: {..._user});
    final container = containerWith(repository);

    container.read(authStateProvider.notifier);
    await Future<void>.delayed(Duration.zero);

    await container
        .read(authStateProvider.notifier)
        .updateProfile(
          name: 'Siti Baru',
          bio: 'Suka belajar.',
          institution: 'SMA Negeri 1',
          education: 'S1 Pendidikan',
          gradeLevel: 'sma',
          expertiseSubjects: const ['MATEMATIKA', 'FISIKA'],
          interestSubjects: const ['CODING'],
        );

    final user = container.read(authStateProvider).value!;

    expect(user['name'], 'Siti Baru');
    expect(user['bio'], 'Suka belajar.');
    expect(user['institution'], 'SMA Negeri 1');
    expect(user['education'], 'S1 Pendidikan');
    expect(user['grade_level'], 'sma');
    expect(user['expertise_subjects'], ['MATEMATIKA', 'FISIKA']);
    expect(user['interest_subjects'], ['CODING']);
  });

  test('uploadAvatar dan deleteAvatar memperbarui avatar_url state', () async {
    final repository = _FakeAuthRepository(user: {..._user});
    final container = containerWith(repository);

    container.read(authStateProvider.notifier);
    await Future<void>.delayed(Duration.zero);

    await container
        .read(authStateProvider.notifier)
        .uploadAvatar(Uint8List.fromList([1, 2, 3]));
    final avatarUrl =
        container.read(authStateProvider).value?['avatar_url'] as String?;

    expect(avatarUrl, startsWith('http://localhost:8000/api/avatars/1?'));
    expect(Uri.parse(avatarUrl!).queryParameters['v'], isNotNull);
    expect(Uri.parse(avatarUrl).queryParameters['v'], isNot('123'));

    await container.read(authStateProvider.notifier).deleteAvatar();
    expect(container.read(authStateProvider).value?['avatar_url'], isNull);
  });
}
