import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';
import 'auth_error_mapper.dart';
import 'auth_provider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  bool _isRegister = false;
  bool _loading = false;
  String? _error;
  String? _nameError;
  String? _emailError;
  String? _passwordError;
  String? _successMessage;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  static final _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  bool _validate() {
    _nameError = null;
    _emailError = null;
    _passwordError = null;

    if (_isRegister) {
      final name = _nameCtrl.text.trim();
      if (name.isEmpty) {
        _nameError = 'Nama lengkap wajib diisi.';
      } else if (name.length < 2) {
        _nameError = 'Nama lengkap minimal 2 karakter.';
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

    setState(() {});
    return _nameError == null && _emailError == null && _passwordError == null;
  }

  Future<void> _submit() async {
    if (!_validate()) return;

    setState(() {
      _loading = true;
      _error = null;
      _successMessage = null;
    });
    try {
      final notifier = ref.read(authStateProvider.notifier);
      if (_isRegister) {
        await notifier.signUp(
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text,
          fullName: _nameCtrl.text.trim(),
        );
      } else {
        await notifier.signIn(
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text,
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _nameError = e.fieldErrors['name']?.first;
          _emailError = e.fieldErrors['email']?.first;
          _passwordError = e.fieldErrors['password']?.first;
          final hasFieldError =
              _nameError != null ||
              _emailError != null ||
              _passwordError != null;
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: NeoBox(
              shadowOffset: 6,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Ajarin',
                    style: AppText.headlineXl,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _isRegister ? 'Buat Akun Baru' : 'Masuk ke Akun',
                    style: AppText.headlineMd,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  if (_isRegister) ...[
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
                  if (_successMessage != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.success,
                        border: Border.all(color: AppColors.black, width: 2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(_successMessage!, style: AppText.bodySm),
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
                              style: AppText.labelLg.copyWith(
                                color: AppColors.white,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  GestureDetector(
                    onTap: () => setState(() {
                      _isRegister = !_isRegister;
                      _error = null;
                      _successMessage = null;
                      _nameError = null;
                      _emailError = null;
                      _passwordError = null;
                    }),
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
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NeoInput extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final bool obscure;
  final TextInputType? keyboardType;
  final String? errorText;

  const _NeoInput({
    required this.controller,
    required this.label,
    required this.icon,
    this.obscure = false,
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
