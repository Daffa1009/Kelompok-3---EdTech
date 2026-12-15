import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';
import '../../core/widgets/user_avatar.dart';
import 'admin_widgets.dart';
import 'data/admin_repository.dart';

class AdminVerificationScreen extends ConsumerStatefulWidget {
  const AdminVerificationScreen({super.key});

  @override
  ConsumerState<AdminVerificationScreen> createState() =>
      _AdminVerificationScreenState();
}

class _AdminVerificationScreenState
    extends ConsumerState<AdminVerificationScreen> {
  String _status = 'pending';
  int _page = 1;
  final Set<int> _busy = {};

  static const _filters = [
    (value: 'pending', label: 'MENUNGGU'),
    (value: 'approved', label: 'DISETUJUI'),
    (value: 'rejected', label: 'DITOLAK'),
  ];

  void _refresh() {
    ref.invalidate(adminTutorsProvider);
    ref.invalidate(adminSummaryProvider);
  }

  void _reloadQueue() {
    setState(() => _page = 1);
    _refresh();
  }

  Future<void> _approve(TutorApplication tutor) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.white,
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: AppColors.black, width: 3),
          borderRadius: BorderRadius.circular(4),
        ),
        title: Text('Setujui ${tutor.name}?', style: AppText.headlineMd),
        content: Text(
          'Akun tutor akan langsung bisa membuat sesi dan tampil di Beranda.',
          style: AppText.bodyMd,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('BATAL'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('SETUJUI'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _busy.add(tutor.id));
    try {
      await ref.read(adminRepositoryProvider).approveTutor(tutor.id);
      _reloadQueue();
      _snack('Tutor ${tutor.name} disetujui.');
    } on ApiException catch (error) {
      _snack(error.message);
    } catch (_) {
      _snack('Gagal menyetujui tutor.');
    } finally {
      if (mounted) setState(() => _busy.remove(tutor.id));
    }
  }

  Future<void> _reject(TutorApplication tutor) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _RejectDialog(tutorName: tutor.name),
    );

    if (reason == null || !mounted) return;

    setState(() => _busy.add(tutor.id));
    try {
      await ref.read(adminRepositoryProvider).rejectTutor(tutor.id, reason);
      _reloadQueue();
      _snack('Pengajuan ${tutor.name} ditolak.');
    } on ApiException catch (error) {
      _snack(error.message);
    } catch (_) {
      _snack('Gagal menolak pengajuan tutor.');
    } finally {
      if (mounted) setState(() => _busy.remove(tutor.id));
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final tutorsAsync = ref.watch(
      adminTutorsProvider((status: _status, page: _page)),
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminPageHeader(
            title: 'VERIFIKASI TUTOR',
            subtitle: 'Tinjau pengajuan tutor sebelum mereka bisa mengajar.',
            trailing: NeoBox(
              color: AppColors.white,
              shadowOffset: 2,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              onTap: _refresh,
              child: const Icon(Icons.refresh, size: 18),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final filter in _filters)
                AdminFilterChip(
                  label: filter.label,
                  selected: _status == filter.value,
                  onTap: () => setState(() {
                    _status = filter.value;
                    _page = 1;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 20),
          tutorsAsync.when(
            loading: () => const AdminLoading(),
            error: (error, _) => AdminErrorBox(
              error: error,
              onRetry: () => ref.invalidate(
                adminTutorsProvider((status: _status, page: _page)),
              ),
            ),
            data: (pageData) {
              if (pageData.items.isEmpty) {
                return AdminStateBox(
                  icon: _status == 'pending'
                      ? Icons.task_alt
                      : Icons.inbox_outlined,
                  title: switch (_status) {
                    'approved' => 'Belum ada tutor terverifikasi',
                    'rejected' => 'Belum ada pengajuan ditolak',
                    _ => 'Tidak ada pengajuan baru',
                  },
                  message: _status == 'pending'
                      ? 'Semua pengajuan tutor sudah ditinjau.'
                      : 'Daftar akan muncul di sini.',
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final tutor in pageData.items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _TutorCard(
                        tutor: tutor,
                        busy: _busy.contains(tutor.id),
                        onApprove: () => _approve(tutor),
                        onReject: () => _reject(tutor),
                      ),
                    ),
                  const SizedBox(height: 4),
                  AdminPagination(
                    page: pageData.page,
                    lastPage: pageData.lastPage,
                    total: pageData.total,
                    onPrevious: pageData.page > 1
                        ? () => setState(() => _page--)
                        : null,
                    onNext: pageData.page < pageData.lastPage
                        ? () => setState(() => _page++)
                        : null,
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _TutorCard extends StatelessWidget {
  final TutorApplication tutor;
  final bool busy;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  const _TutorCard({
    required this.tutor,
    required this.busy,
    required this.onApprove,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final details = [
      tutor.institution,
      tutor.education,
    ].whereType<String>().where((value) => value.trim().isNotEmpty).join(' • ');

    return NeoBox(
      shadowOffset: 4,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              UserAvatar(
                name: tutor.name,
                avatarUrl: tutor.avatarUrl,
                size: 52,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            tutor.name,
                            style: AppText.headlineMd,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        AdminStatusPill(status: tutor.status),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tutor.email,
                      style: AppText.bodySm,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (details.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(details, style: AppText.bodyMd),
                    ],
                    const SizedBox(height: 2),
                    Text(
                      'Mendaftar ${shortDate(tutor.registeredAt)}',
                      style: AppText.bodySm,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if ((tutor.bio ?? '').isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.background,
                border: Border.all(color: AppColors.black, width: 2),
              ),
              child: Text(tutor.bio!, style: AppText.bodyMd),
            ),
          ],
          if (tutor.expertiseSubjects.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final subject in tutor.expertiseSubjects)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.secondary,
                      border: Border.all(color: AppColors.black, width: 2),
                    ),
                    child: Text(subject, style: AppText.labelSm),
                  ),
              ],
            ),
          ],
          if (tutor.status == 'rejected' &&
              (tutor.rejectionReason ?? '').isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.alert,
                border: Border.all(color: AppColors.black, width: 2),
              ),
              child: Text(
                'Alasan penolakan: ${tutor.rejectionReason}',
                style: AppText.bodySm.copyWith(color: AppColors.white),
              ),
            ),
          ],
          if (tutor.status == 'pending') ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _ActionButton(
                  label: busy ? 'MEMPROSES...' : 'SETUJUI',
                  color: AppColors.primary,
                  foreground: AppColors.white,
                  icon: Icons.check,
                  onTap: busy ? null : onApprove,
                ),
                _ActionButton(
                  label: 'TOLAK',
                  color: AppColors.alert,
                  foreground: AppColors.white,
                  icon: Icons.close,
                  onTap: busy ? null : onReject,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final String label;
  final Color color;
  final Color foreground;
  final IconData icon;
  final VoidCallback? onTap;

  const _ActionButton({
    required this.label,
    required this.color,
    required this.foreground,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: color,
          border: Border.all(color: AppColors.black, width: 3),
          boxShadow: const [
            BoxShadow(color: AppColors.black, offset: Offset(3, 3)),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: foreground),
            const SizedBox(width: 6),
            Text(label, style: AppText.labelMd.copyWith(color: foreground)),
          ],
        ),
      ),
    );
  }
}

class _RejectDialog extends StatefulWidget {
  final String tutorName;

  const _RejectDialog({required this.tutorName});

  @override
  State<_RejectDialog> createState() => _RejectDialogState();
}

class _RejectDialogState extends State<_RejectDialog> {
  final _reason = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _submit() {
    final reason = _reason.text.trim();
    if (reason.length < 3) {
      setState(() => _error = 'Alasan penolakan minimal 3 karakter.');
      return;
    }

    Navigator.of(context).pop(reason);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.white,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: AppColors.black, width: 3),
        borderRadius: BorderRadius.circular(4),
      ),
      title: Text('Tolak ${widget.tutorName}', style: AppText.headlineMd),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Alasan akan dilihat tutor di halaman Akun dan Edit Profil.',
              style: AppText.bodySm,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _reason,
              autofocus: true,
              maxLines: 3,
              maxLength: 500,
              style: AppText.bodyMd,
              decoration: InputDecoration(
                hintText: 'Contoh: Bio belum menjelaskan pengalaman mengajar.',
                errorText: _error,
                filled: true,
                fillColor: AppColors.background,
                enabledBorder: OutlineInputBorder(
                  borderSide: const BorderSide(
                    color: AppColors.black,
                    width: 2,
                  ),
                  borderRadius: BorderRadius.circular(2),
                ),
                focusedBorder: OutlineInputBorder(
                  borderSide: const BorderSide(
                    color: AppColors.black,
                    width: 2,
                  ),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('BATAL'),
        ),
        TextButton(onPressed: _submit, child: const Text('TOLAK PENGAJUAN')),
      ],
    );
  }
}
