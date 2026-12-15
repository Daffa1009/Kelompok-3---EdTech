import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';
import '../account/data/subjects_repository.dart';
import 'auth_error_mapper.dart';
import 'auth_provider.dart';
import 'user_role.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _institutionCtrl = TextEditingController();
  final _educationCtrl = TextEditingController();
  final _bioCtrl = TextEditingController();

  final Set<String> _subjects = {};
  bool _isRegister = false;
  UserRole _registerRole = UserRole.student;
  bool _loading = false;
  bool _tutorSubmitted = false;

  String? _error;
  String? _nameError;
  String? _emailError;
  String? _passwordError;
  String? _institutionError;
  String? _educationError;
  String? _bioError;
  String? _subjectsError;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _nameCtrl.dispose();
    _institutionCtrl.dispose();
    _educationCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  static final _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  bool get _isTutorForm => _isRegister && _registerRole.isTutor;

  void _clearErrors() {
    _error = null;
    _nameError = null;
    _emailError = null;
    _passwordError = null;
    _institutionError = null;
    _educationError = null;
    _bioError = null;
    _subjectsError = null;
  }

  bool _validate() {
    _clearErrors();

    if (_isRegister) {
      final name = _nameCtrl.text.trim();
      if (name.isEmpty) {
        _nameError = 'Nama lengkap wajib diisi.';
      } else if (name.length < 2) {
        _nameError = 'Nama lengkap minimal 2 karakter.';
      } else if (name.length > 100) {
        _nameError = 'Nama lengkap maksimal 100 karakter.';
      }
    }

    final email = _emailCtrl.text.trim();
    if (email.isEmpty) {
      _emailError = 'Email wajib diisi.';
    } else if (!_emailRegex.hasMatch(email)) {
      _emailError = 'Format email tidak valid.';
    }

    final password = _passwordCtrl.text;
    if (password.isEmpty) {
      _passwordError = 'Password wajib diisi.';
    } else if (password.length < 6) {
      _passwordError = 'Password minimal 6 karakter.';
    }

    if (_isTutorForm) {
      if (_institutionCtrl.text.trim().isEmpty) {
        _institutionError = 'Kampus atau instansi wajib diisi.';
      }

      if (_educationCtrl.text.trim().isEmpty) {
        _educationError = 'Gelar atau status pendidikan wajib diisi.';
      }

      final bio = _bioCtrl.text.trim();
      if (bio.isEmpty) {
        _bioError = 'Bio wajib diisi.';
      } else if (bio.length < 20) {
        _bioError = 'Bio minimal 20 karakter.';
      } else if (bio.length > 300) {
        _bioError = 'Bio maksimal 300 karakter.';
      }

      if (_subjects.isEmpty) {
        _subjectsError = 'Pilih minimal satu mata pelajaran keahlian.';
      }
    }

    setState(() {});
    return _nameError == null &&
        _emailError == null &&
        _passwordError == null &&
        _institutionError == null &&
        _educationError == null &&
        _bioError == null &&
        _subjectsError == null;
  }

  Future<void> _submit() async {
    if (!_validate()) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final notifier = ref.read(authStateProvider.notifier);

      if (!_isRegister) {
        await notifier.signIn(
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text,
        );
        return;
      }

      if (_isTutorForm) {
        await notifier.signUpTutor(
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text,
          fullName: _nameCtrl.text.trim(),
          institution: _institutionCtrl.text.trim(),
          education: _educationCtrl.text.trim(),
          bio: _bioCtrl.text.trim(),
          expertiseSubjects: _subjects.toList(growable: false),
        );

        if (mounted) {
          setState(() {
            _tutorSubmitted = true;
            _passwordCtrl.clear();
          });
        }
        return;
      }

      await notifier.signUpStudent(
        email: _emailCtrl.text.trim(),
        password: _passwordCtrl.text,
        fullName: _nameCtrl.text.trim(),
      );
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _nameError = e.fieldErrors['name']?.first;
          _emailError = e.fieldErrors['email']?.first;
          _passwordError = e.fieldErrors['password']?.first;
          _institutionError = e.fieldErrors['institution']?.first;
          _educationError = e.fieldErrors['education']?.first;
          _bioError = e.fieldErrors['bio']?.first;
          _subjectsError = e.fieldErrors['expertise_subjects']?.first;

          final hasFieldError =
              _nameError != null ||
              _emailError != null ||
              _passwordError != null ||
              _institutionError != null ||
              _educationError != null ||
              _bioError != null ||
              _subjectsError != null;

          // Error validasi tampil di bawah field; error lain (401/429/jaringan)
          // tampil sebagai alert umum.
          _error = hasFieldError ? null : mapAuthError(e);
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = mapAuthError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _switchMode({required bool register}) {
    setState(() {
      _isRegister = register;
      if (!register) _registerRole = UserRole.student;
      _error = null;
    });
  }

  void _toggleSubject(String subject) {
    setState(() {
      _subjectsError = null;
      if (_subjects.contains(subject)) {
        _subjects.remove(subject);
        return;
      }

      if (_subjects.length >= 5) {
        _subjectsError = 'Pilih maksimal 5 mata pelajaran.';
        return;
      }

      _subjects.add(subject);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: NeoBox(
                shadowOffset: 6,
                child: _tutorSubmitted ? _buildTutorSuccess() : _buildForm(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTutorSuccess() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          width: 72,
          height: 72,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.success,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.black, width: 3),
          ),
          child: const Icon(Icons.mark_email_read_outlined, size: 36),
        ),
        const SizedBox(height: 20),
        Text(
          'PENDAFTARAN TERKIRIM',
          style: AppText.headlineLg,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          'Pendaftaran terkirim, menunggu verifikasi admin. '
          'Kamu tetap bisa masuk, tetapi baru bisa membuat sesi '
          'setelah akun disetujui.',
          style: AppText.bodyMd,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        NeoBox(
          color: AppColors.primary,
          shadowOffset: 4,
          onTap: () => setState(() {
            _tutorSubmitted = false;
            _isRegister = false;
            _registerRole = UserRole.student;
            _emailCtrl.clear();
            _nameCtrl.clear();
            _institutionCtrl.clear();
            _educationCtrl.clear();
            _bioCtrl.clear();
            _subjects.clear();
            _clearErrors();
          }),
          child: Center(
            child: Text(
              'KEMBALI KE MASUK',
              style: AppText.labelLg.copyWith(color: AppColors.white),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildForm() {
    final subjectsAsync = ref.watch(subjectsProvider);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Ajarin', style: AppText.headlineXl, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text(
          _isRegister ? 'Buat Akun Baru' : 'Masuk ke Akun',
          style: AppText.headlineMd,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        if (_isRegister) ...[
          Text('DAFTAR SEBAGAI', style: AppText.labelMd),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _RoleOption(
                  label: 'SISWA',
                  icon: Icons.school_outlined,
                  selected: _registerRole.isStudent,
                  onTap: _loading
                      ? null
                      : () => setState(() {
                          _registerRole = UserRole.student;
                          _clearErrors();
                        }),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _RoleOption(
                  label: 'TUTOR',
                  icon: Icons.co_present_outlined,
                  selected: _registerRole.isTutor,
                  onTap: _loading
                      ? null
                      : () => setState(() {
                          _registerRole = UserRole.tutor;
                          _clearErrors();
                        }),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _NeoInput(
            controller: _nameCtrl,
            label: 'Nama Lengkap',
            icon: Icons.person_outlined,
            errorText: _nameError,
          ),
          const SizedBox(height: 16),
        ],
        _NeoInput(
          controller: _emailCtrl,
          label: 'Email',
          icon: Icons.email_outlined,
          keyboardType: TextInputType.emailAddress,
          errorText: _emailError,
        ),
        const SizedBox(height: 16),
        _NeoInput(
          controller: _passwordCtrl,
          label: 'Password',
          icon: Icons.lock_outlined,
          obscure: true,
          errorText: _passwordError,
        ),
        if (_isTutorForm) ...[
          const SizedBox(height: 16),
          _NeoInput(
            controller: _institutionCtrl,
            label: 'Kampus / Instansi',
            icon: Icons.apartment_outlined,
            errorText: _institutionError,
          ),
          const SizedBox(height: 16),
          _NeoInput(
            controller: _educationCtrl,
            label: 'Gelar / Status Pendidikan',
            icon: Icons.workspace_premium_outlined,
            errorText: _educationError,
          ),
          const SizedBox(height: 16),
          _NeoInput(
            controller: _bioCtrl,
            label: 'Bio (min. 20 karakter)',
            icon: Icons.notes_outlined,
            maxLines: 3,
            errorText: _bioError,
          ),
          const SizedBox(height: 16),
          Text('MAPEL KEAHLIAN', style: AppText.labelMd),
          const SizedBox(height: 4),
          Text('Pilih 1–5 mata pelajaran.', style: AppText.bodySm),
          const SizedBox(height: 8),
          _SubjectPicker(
            subjectsAsync: subjectsAsync,
            selected: _subjects,
            onToggle: _toggleSubject,
            onRetry: () => ref.invalidate(subjectsProvider),
          ),
          if (_subjectsError != null) ...[
            const SizedBox(height: 6),
            Text(
              _subjectsError!,
              style: AppText.bodySm.copyWith(color: AppColors.alert),
            ),
          ],
        ],
        if (_error != null) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.alert,
              border: Border.all(color: AppColors.black, width: 2),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              _error!,
              style: AppText.bodySm.copyWith(color: AppColors.white),
            ),
          ),
        ],
        const SizedBox(height: 24),
        NeoBox(
          color: AppColors.primary,
          shadowOffset: 4,
          onTap: _loading ? null : _submit,
          child: Center(
            child: _loading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.white,
                    ),
                  )
                : Text(
                    _isRegister ? 'DAFTAR' : 'MASUK',
                    style: AppText.labelLg.copyWith(color: AppColors.white),
                  ),
          ),
        ),
        const SizedBox(height: 16),
        GestureDetector(
          onTap: _loading ? null : () => _switchMode(register: !_isRegister),
          child: Text(
            _isRegister
                ? 'Sudah punya akun? Masuk'
                : 'Belum punya akun? Daftar',
            style: AppText.bodyMd.copyWith(
              decoration: TextDecoration.underline,
            ),
            textAlign: TextAlign.center,
          ),
        ),
        if (_isRegister && _registerRole.isTutor) ...[
          const SizedBox(height: 12),
          Text(
            'Akun tutor perlu disetujui admin sebelum bisa membuat sesi.',
            style: AppText.bodySm,
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }
}

class _RoleOption extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;

  const _RoleOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.white,
          border: Border.all(color: AppColors.black, width: 3),
          borderRadius: BorderRadius.circular(4),
          boxShadow: selected
              ? const [BoxShadow(color: AppColors.black, offset: Offset(3, 3))]
              : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: selected ? AppColors.white : AppColors.black),
            const SizedBox(height: 4),
            Text(
              label,
              style: AppText.labelMd.copyWith(
                color: selected ? AppColors.white : AppColors.black,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SubjectPicker extends StatelessWidget {
  final AsyncValue<List<String>> subjectsAsync;
  final Set<String> selected;
  final ValueChanged<String> onToggle;
  final VoidCallback onRetry;

  const _SubjectPicker({
    required this.subjectsAsync,
    required this.selected,
    required this.onToggle,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return subjectsAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.primary,
            ),
          ),
        ),
      ),
      error: (_, _) => Row(
        children: [
          Expanded(
            child: Text(
              'Gagal memuat mata pelajaran.',
              style: AppText.bodySm.copyWith(color: AppColors.alert),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('COBA LAGI')),
        ],
      ),
      data: (subjects) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: subjects
            .map(
              (subject) => GestureDetector(
                onTap: () => onToggle(subject),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: selected.contains(subject)
                        ? AppColors.primary
                        : AppColors.white,
                    border: Border.all(color: AppColors.black, width: 2),
                    borderRadius: BorderRadius.circular(2),
                    boxShadow: const [
                      BoxShadow(color: AppColors.black, offset: Offset(2, 2)),
                    ],
                  ),
                  child: Text(
                    selected.contains(subject) ? '$subject ✓' : subject,
                    style: AppText.labelMd.copyWith(
                      color: selected.contains(subject)
                          ? AppColors.white
                          : AppColors.black,
                    ),
                  ),
                ),
              ),
            )
            .toList(growable: false),
      ),
    );
  }
}

class _NeoInput extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final bool obscure;
  final int maxLines;
  final TextInputType? keyboardType;
  final String? errorText;

  const _NeoInput({
    required this.controller,
    required this.label,
    required this.icon,
    this.obscure = false,
    this.maxLines = 1,
    this.keyboardType,
    this.errorText,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppText.labelMd),
        const SizedBox(height: 4),
        Container(
          decoration: BoxDecoration(
            color: AppColors.white,
            border: Border.all(
              color: errorText != null ? AppColors.alert : AppColors.black,
              width: 3,
            ),
            borderRadius: BorderRadius.circular(4),
            boxShadow: [
              BoxShadow(
                color: errorText != null ? AppColors.alert : AppColors.black,
                offset: const Offset(4, 4),
              ),
            ],
          ),
          child: TextField(
            controller: controller,
            obscureText: obscure,
            maxLines: maxLines,
            keyboardType: keyboardType,
            style: AppText.bodyLg,
            decoration: InputDecoration(
              prefixIcon: Icon(icon, color: AppColors.black),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
            ),
          ),
        ),
        if (errorText != null) ...[
          const SizedBox(height: 4),
          Text(
            errorText!,
            style: AppText.bodySm.copyWith(color: AppColors.alert),
          ),
        ],
      ],
    );
  }
}
