import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';
import 'admin_widgets.dart';
import 'data/admin_repository.dart';

class AdminUsersScreen extends ConsumerStatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  ConsumerState<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends ConsumerState<AdminUsersScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  String? _role;
  int _page = 1;

  static const _filters = [
    (value: null, label: 'SEMUA'),
    (value: 'student', label: 'SISWA'),
    (value: 'tutor', label: 'TUTOR'),
    (value: 'admin', label: 'ADMIN'),
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _search() {
    setState(() {
      _query = _searchCtrl.text.trim();
      _page = 1;
    });
  }

  void _selectRole(String? role) {
    setState(() {
      _role = role;
      _page = 1;
    });
  }

  void _clearSearch() {
    _searchCtrl.clear();
    setState(() {
      _query = '';
      _page = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final usersAsync = ref.watch(
      adminUsersProvider((role: _role, q: _query, page: _page)),
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AdminPageHeader(
            title: 'PENGGUNA',
            subtitle: 'Daftar seluruh akun. Data hanya bisa dibaca dari sini.',
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final filter in _filters)
                AdminFilterChip(
                  label: filter.label,
                  selected: _role == filter.value,
                  onTap: () => _selectRole(filter.value),
                ),
            ],
          ),
          const SizedBox(height: 12),
          _SearchBar(
            controller: _searchCtrl,
            onSubmitted: (_) => _search(),
            onSearch: _search,
            onClear: _query.isEmpty ? null : _clearSearch,
          ),
          const SizedBox(height: 16),
          usersAsync.when(
            loading: () => const AdminLoading(),
            error: (error, _) => AdminErrorBox(
              error: error,
              onRetry: () => ref.invalidate(
                adminUsersProvider((role: _role, q: _query, page: _page)),
              ),
            ),
            data: (pageData) {
              if (pageData.items.isEmpty) {
                return AdminStateBox(
                  icon: Icons.person_search_outlined,
                  title: 'Pengguna tidak ditemukan',
                  message: _query.isEmpty
                      ? 'Belum ada pengguna pada filter ini.'
                      : 'Coba kata kunci lain.',
                  actionLabel: _query.isEmpty ? null : 'RESET PENCARIAN',
                  onAction: _query.isEmpty ? null : _clearSearch,
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      if (constraints.maxWidth >= 900) {
                        return _UsersTable(users: pageData.items);
                      }

                      return Column(
                        children: [
                          for (final user in pageData.items)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _UserCard(user: user),
                            ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 16),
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

class _SearchBar extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onSearch;
  final VoidCallback? onClear;

  const _SearchBar({
    required this.controller,
    required this.onSubmitted,
    required this.onSearch,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            onSubmitted: onSubmitted,
            textInputAction: TextInputAction.search,
            style: AppText.bodyMd,
            decoration: InputDecoration(
              hintText: 'Cari nama atau email',
              hintStyle: AppText.bodyMd.copyWith(color: Colors.black45),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: onClear == null
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: onClear,
                    ),
              filled: true,
              fillColor: AppColors.white,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              enabledBorder: OutlineInputBorder(
                borderSide: const BorderSide(color: AppColors.black, width: 2),
                borderRadius: BorderRadius.circular(2),
              ),
              focusedBorder: OutlineInputBorder(
                borderSide: const BorderSide(color: AppColors.black, width: 2),
                borderRadius: BorderRadius.circular(2),
              ),
              border: OutlineInputBorder(
                borderSide: const BorderSide(color: AppColors.black, width: 2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        NeoBox(
          color: AppColors.primary,
          shadowOffset: 3,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          onTap: onSearch,
          child: Text(
            'CARI',
            style: AppText.labelMd.copyWith(color: AppColors.white),
          ),
        ),
      ],
    );
  }
}

class _UsersTable extends StatelessWidget {
  final List<AdminUser> users;

  const _UsersTable({required this.users});

  @override
  Widget build(BuildContext context) {
    return AdminTable(
      columns: const [
        DataColumn(label: Text('NAMA')),
        DataColumn(label: Text('EMAIL')),
        DataColumn(label: Text('PERAN')),
        DataColumn(label: Text('STATUS TUTOR')),
        DataColumn(label: Text('INSTITUSI')),
        DataColumn(label: Text('TERDAFTAR')),
      ],
      rows: [
        for (final user in users)
          DataRow(
            cells: [
              DataCell(
                SizedBox(
                  width: 150,
                  child: Text(
                    user.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              DataCell(
                SizedBox(
                  width: 190,
                  child: Text(
                    user.email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              DataCell(AdminStatusPill(status: user.role)),
              DataCell(
                user.role == 'tutor'
                    ? AdminStatusPill(status: user.tutorStatus ?? 'pending')
                    : const Text('-'),
              ),
              DataCell(
                SizedBox(
                  width: 150,
                  child: Text(
                    user.institution ?? '-',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              DataCell(Text(shortDate(user.createdAt))),
            ],
          ),
      ],
    );
  }
}

class _UserCard extends StatelessWidget {
  final AdminUser user;

  const _UserCard({required this.user});

  @override
  Widget build(BuildContext context) {
    return NeoBox(
      shadowOffset: 3,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  user.name,
                  style: AppText.labelLg,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              AdminStatusPill(status: user.role),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            user.email,
            style: AppText.bodySm,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (user.role == 'tutor')
                AdminStatusPill(status: user.tutorStatus ?? 'pending'),
              if ((user.institution ?? '').isNotEmpty)
                Text(user.institution!, style: AppText.bodySm),
              if ((user.gradeLevel ?? '').isNotEmpty)
                Text(user.gradeLevel!, style: AppText.bodySm),
              Text(
                'Terdaftar ${shortDate(user.createdAt)}',
                style: AppText.bodySm,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
