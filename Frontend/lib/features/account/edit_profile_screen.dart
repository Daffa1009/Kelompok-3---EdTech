import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';
import '../../core/widgets/responsive_content.dart';
import '../auth/auth_error_mapper.dart';
import '../auth/auth_provider.dart';
import '../auth/user_role.dart';
import 'account_providers.dart';
import 'data/subjects_repository.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _name = TextEditingController();
  final _institution = TextEditingController();
  final _education = TextEditingController();
  final _bio = TextEditingController();

  final Set<String> _expertise = {};
  final Set<String> _interest = {};
  String? _gradeLevel;
  late UserRole _role;
  String? _tutorStatus;
  String? _rejectionReason;
  bool _saving = false;
  String? _nameError;
  String? _bioError;

  static const _gradeOptions = [
    (value: 'smp', label: 'SMP'),
    (value: 'sma', label: 'SMA'),
    (value: 'gap_year', label: 'GAP YEAR'),
    (value: 'mahasiswa', label: 'MAHASISWA'),
  ];

  @override
  void initState() {
    super.initState();
    final profile =
        ref.read(profileProvider).value ?? const <String, dynamic>{};

    _name.text = profile['name'] as String? ?? '';
    _institution.text = profile['institution'] as String? ?? '';
    _education.text = profile['education'] as String? ?? '';
    _bio.text = profile['bio'] as String? ?? '';
    _gradeLevel = profile['grade_level'] as String?;
    _role = userRoleOf(profile);
    _tutorStatus = tutorStatusOf(profile);
    _rejectionReason = profile['rejection_reason'] as String?;

    _expertise.addAll(_stringList(profile['expertise_subjects']));
    _interest.addAll(_stringList(profile['interest_subjects']));
  }

  @override
  void dispose() {
    _name.dispose();
    _institution.dispose();
    _education.dispose();
    _bio.dispose();
    super.dispose();
  }

  void _toggleSubject(Set<String> selection, String subject) {
    if (selection.contains(subject)) {
      setState(() => selection.remove(subject));
      return;
    }

    if (selection.length >= 5) {
      _showSnack('Maksimal 5 mata pelajaran.');
      return;
    }

    setState(() => selection.add(subject));
  }

  Future<void> _save({bool resubmit = false}) async {
    if (_saving) return;

    final isTutor = _role.isTutor;
    final name = _name.text.trim();
    final bio = _bio.text.trim();
    final institution = _institution.text.trim();
    final education = _education.text.trim();

    String? nameError;
    String? bioError;

    if (name.length < 2) {
      nameError = 'Nama lengkap minimal 2 karakter.';
    } else if (name.length > 100) {
      nameError = 'Nama lengkap maksimal 100 karakter.';
    }

    if (bio.length > 300) {
      bioError = 'Bio maksimal 300 karakter.';
    }

    if (isTutor && resubmit && (bio.isEmpty || bio.length < 20)) {
      bioError = 'Bio minimal 20 karakter untuk pengajuan verifikasi.';
    }

    if (nameError != null || bioError != null) {
      setState(() {
        _nameError = nameError;
        _bioError = bioError;
      });
      return;
    }

    setState(() {
      _nameError = null;
      _bioError = null;
      _saving = true;
    });

    try {
      await ref
          .read(authStateProvider.notifier)
          .updateProfile(
            name: name,
            bio: bio,
            institution: institution,
            education: isTutor ? education : null,
            gradeLevel: isTutor ? null : _gradeLevel,
            clearGradeLevel: !isTutor && _gradeLevel == null,
            expertiseSubjects: isTutor ? _expertise.toList() : null,
            interestSubjects: isTutor ? null : _interest.toList(),
          );

      if (resubmit) {
        await ref.read(authStateProvider.notifier).resubmitTutor();
      }

      ref.invalidate(accountStatsProvider);
      ref.invalidate(accountActivityProvider);

      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                resubmit
                    ? 'Profil diperbarui dan pengajuan verifikasi dikirim ulang.'
                    : 'Profil berhasil diperbarui.',
              ),
            ),
          );
        Navigator.of(context).pop();
      }
    } on ApiException catch (error) {
      if (mounted) _showSnack(mapAuthError(error));
    } catch (_) {
      if (mounted) {
        _showSnack('Gagal menyimpan profil. Silakan coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final subjectsAsync = ref.watch(subjectsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.black),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text('EDIT PROFIL', style: AppText.headlineMd),
        centerTitle: true,
      ),
      body: SafeArea(
        child: CenteredMaxWidth(
          maxWidth: 720,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                NeoBox(
                  shadowOffset: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _SectionHeader(
                        icon: Icons.badge_outlined,
                        title: 'IDENTITAS',
                      ),
                      const SizedBox(height: 16),
                      _ProfileField(
                        label: 'NAMA LENGKAP',
                        controller: _name,
                        hint: 'Nama yang tampil di profil',
                        maxLength: 100,
                        errorText: _nameError,
                        onChanged: (_) {
                          if (_nameError != null) {
                            setState(() => _nameError = null);
                          }
                        },
                      ),
                      const SizedBox(height: 16),
                      _ProfileField(
                        label: 'SEKOLAH / KAMPUS / INSTANSI',
                        controller: _institution,
                        hint: 'Contoh: SMA Negeri 1',
                        maxLength: 100,
                      ),
                      const SizedBox(height: 16),
                      _ProfileField(
                        label: 'BIO SINGKAT',
                        controller: _bio,
                        hint: 'Ceritakan sedikit tentang kamu',
                        maxLines: 3,
                        maxLength: 300,
                        errorText: _bioError,
                        onChanged: (_) {
                          if (_bioError != null) {
                            setState(() => _bioError = null);
                          }
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (!_role.isTutor)
                  NeoBox(
                    color: AppColors.secondary,
                    shadowOffset: 4,
                    child: Row(
                      children: [
                        const Icon(Icons.visibility_outlined),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Profilmu terlihat oleh tutor sesi yang kamu ikuti.',
                            style: AppText.bodySm,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (!_role.isTutor) const SizedBox(height: 16),
                if (_role.isTutor)
                  NeoBox(
                    shadowOffset: 4,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _SectionHeader(
                          icon: Icons.school_outlined,
                          title: 'PROFIL TUTOR',
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _tutorStatus == 'rejected'
                              ? 'Perbarui data di bawah, lalu ajukan ulang verifikasi.'
                              : 'Data ini tampil di profil publik dan kartu sesi.',
                          style: AppText.bodySm,
                        ),
                        if (_tutorStatus == 'rejected') ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.alert,
                              border: Border.all(
                                color: AppColors.black,
                                width: 2,
                              ),
                            ),
                            child: Text(
                              _rejectionReason?.trim().isNotEmpty == true
                                  ? 'Alasan penolakan: $_rejectionReason'
                                  : 'Pengajuan sebelumnya ditolak admin.',
                              style: AppText.bodySm.copyWith(
                                color: AppColors.white,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        _ProfileField(
                          label: 'GELAR / STATUS PENDIDIKAN',
                          controller: _education,
                          hint: 'Contoh: S1 Pendidikan Matematika',
                          maxLength: 100,
                        ),
                        const SizedBox(height: 24),
                        Text('MAPEL KEAHLIAN', style: AppText.labelLg),
                        const SizedBox(height: 4),
                        Text(
                          'Pilih maksimal 5 mata pelajaran.',
                          style: AppText.bodySm,
                        ),
                        const SizedBox(height: 12),
                        _SubjectChips(
                          subjectsAsync: subjectsAsync,
                          selected: _expertise,
                          onToggle: (subject) =>
                              _toggleSubject(_expertise, subject),
                          onRetry: () => ref.invalidate(subjectsProvider),
                        ),
                      ],
                    ),
                  )
                else
                  NeoBox(
                    shadowOffset: 4,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _SectionHeader(
                          icon: Icons.school_outlined,
                          title: 'PROFIL SISWA',
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Lengkapi jenjang dan minat belajarmu.',
                          style: AppText.bodySm,
                        ),
                        const SizedBox(height: 16),
                        Text('JENJANG', style: AppText.labelLg),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _gradeOptions
                              .map((option) {
                                return _SelectableChip(
                                  label: option.label,
                                  selected: _gradeLevel == option.value,
                                  onTap: () {
                                    setState(() {
                                      _gradeLevel = _gradeLevel == option.value
                                          ? null
                                          : option.value;
                                    });
                                  },
                                );
                              })
                              .toList(growable: false),
                        ),
                        const SizedBox(height: 24),
                        Text('MINAT MAPEL', style: AppText.labelLg),
                        const SizedBox(height: 4),
                        Text(
                          'Pilih maksimal 5 mata pelajaran.',
                          style: AppText.bodySm,
                        ),
                        const SizedBox(height: 12),
                        _SubjectChips(
                          subjectsAsync: subjectsAsync,
                          selected: _interest,
                          onToggle: (subject) =>
                              _toggleSubject(_interest, subject),
                          onRetry: () => ref.invalidate(subjectsProvider),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 24),
                NeoBox(
                  color: AppColors.primary,
                  shadowOffset: 4,
                  onTap: _saving ? null : _save,
                  child: Center(
                    child: _saving
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              color: AppColors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : Text(
                            'SIMPAN PERUBAHAN',
                            style: AppText.labelLg.copyWith(
                              color: AppColors.white,
                            ),
                          ),
                  ),
                ),
                if (_role.isTutor && _tutorStatus == 'rejected') ...[
                  const SizedBox(height: 12),
                  NeoBox(
                    color: AppColors.secondary,
                    shadowOffset: 4,
                    onTap: _saving ? null : () => _save(resubmit: true),
                    child: Center(
                      child: Text(
                        'SIMPAN & AJUKAN ULANG VERIFIKASI',
                        style: AppText.labelLg,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;

  const _SectionHeader({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: AppColors.secondary,
            border: Border.all(color: AppColors.black, width: 2),
            borderRadius: BorderRadius.circular(2),
          ),
          child: Icon(icon, size: 18),
        ),
        const SizedBox(width: 8),
        Text(title, style: AppText.headlineMd),
      ],
    );
  }
}

class _ProfileField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String hint;
  final int? maxLength;
  final int maxLines;
  final String? errorText;
  final ValueChanged<String>? onChanged;

  const _ProfileField({
    required this.label,
    required this.controller,
    required this.hint,
    this.maxLength,
    this.maxLines = 1,
    this.errorText,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: AppText.labelLg),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.white,
            border: Border.all(color: AppColors.black, width: 3),
            borderRadius: BorderRadius.circular(4),
            boxShadow: const [
              BoxShadow(color: AppColors.black, offset: Offset(4, 4)),
            ],
          ),
          child: TextField(
            controller: controller,
            maxLines: maxLines,
            maxLength: maxLength,
            onChanged: onChanged,
            style: AppText.bodyMd,
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: AppText.bodyMd.copyWith(color: AppColors.black),
              border: InputBorder.none,
              isDense: true,
              counterText: '',
            ),
          ),
        ),
        if (errorText != null && errorText!.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            errorText!,
            style: AppText.bodySm.copyWith(color: AppColors.alert),
          ),
        ],
      ],
    );
  }
}

class _SubjectChips extends StatelessWidget {
  final AsyncValue<List<String>> subjectsAsync;
  final Set<String> selected;
  final ValueChanged<String> onToggle;
  final VoidCallback onRetry;

  const _SubjectChips({
    required this.subjectsAsync,
    required this.selected,
    required this.onToggle,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return subjectsAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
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
              (subject) => _SelectableChip(
                label: subject,
                selected: selected.contains(subject),
                onTap: () => onToggle(subject),
              ),
            )
            .toList(growable: false),
      ),
    );
  }
}

class _SelectableChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SelectableChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.white,
          border: Border.all(color: AppColors.black, width: 2),
          borderRadius: BorderRadius.circular(2),
          boxShadow: const [
            BoxShadow(color: AppColors.black, offset: Offset(2, 2)),
          ],
        ),
        child: Text(
          selected ? '$label ✓' : label,
          style: AppText.labelMd.copyWith(
            color: selected ? AppColors.white : AppColors.black,
          ),
        ),
      ),
    );
  }
}

List<String> _stringList(dynamic value) {
  if (value is List) {
    return value.map((item) => item.toString()).toList(growable: false);
  }
  return const [];
}
