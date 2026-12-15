import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';
import 'admin_widgets.dart';
import 'data/admin_repository.dart';

class AdminSessionsScreen extends ConsumerStatefulWidget {
  const AdminSessionsScreen({super.key});

  @override
  ConsumerState<AdminSessionsScreen> createState() =>
      _AdminSessionsScreenState();
}

class _AdminSessionsScreenState extends ConsumerState<AdminSessionsScreen> {
  String? _status;
  int _page = 1;

  static const _filters = [
    (value: null, label: 'SEMUA'),
    (value: 'scheduled', label: 'TERJADWAL'),
    (value: 'live', label: 'BERLANGSUNG'),
    (value: 'done', label: 'SELESAI'),
    (value: 'cancelled', label: 'DIBATALKAN'),
  ];

  void _selectStatus(String? status) {
    setState(() {
      _status = status;
      _page = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final sessionsAsync = ref.watch(
      adminSessionsProvider((status: _status, page: _page)),
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AdminPageHeader(
            title: 'SESI',
            subtitle: 'Seluruh sesi belajar. Data hanya bisa dibaca dari sini.',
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
                  onTap: () => _selectStatus(filter.value),
                ),
            ],
          ),
          const SizedBox(height: 16),
          sessionsAsync.when(
            loading: () => const AdminLoading(),
            error: (error, _) => AdminErrorBox(
              error: error,
              onRetry: () => ref.invalidate(
                adminSessionsProvider((status: _status, page: _page)),
              ),
            ),
            data: (pageData) {
              if (pageData.items.isEmpty) {
                return const AdminStateBox(
                  icon: Icons.event_busy_outlined,
                  title: 'Belum ada sesi',
                  message: 'Sesi akan muncul di sini setelah dibuat tutor.',
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      if (constraints.maxWidth >= 900) {
                        return _SessionsTable(sessions: pageData.items);
                      }

                      return Column(
                        children: [
                          for (final session in pageData.items)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _SessionCard(session: session),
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

class _SessionsTable extends StatelessWidget {
  final List<AdminSession> sessions;

  const _SessionsTable({required this.sessions});

  @override
  Widget build(BuildContext context) {
    return AdminTable(
      columns: const [
        DataColumn(label: Text('JUDUL')),
        DataColumn(label: Text('MAPEL')),
        DataColumn(label: Text('TUTOR')),
        DataColumn(label: Text('MULAI')),
        DataColumn(label: Text('STATUS')),
        DataColumn(label: Text('PESERTA')),
        DataColumn(label: Text('HARGA')),
      ],
      rows: [
        for (final session in sessions)
          DataRow(
            cells: [
              DataCell(
                SizedBox(
                  width: 190,
                  child: Text(
                    session.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              DataCell(Text(session.subject)),
              DataCell(
                SizedBox(
                  width: 120,
                  child: Text(
                    session.tutorName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              DataCell(Text(shortDateTime(session.startTime))),
              DataCell(AdminStatusPill(status: session.status)),
              DataCell(Text('${session.enrolledCount}/${session.quota}')),
              DataCell(Text(rupiah(session.price))),
            ],
          ),
      ],
    );
  }
}

class _SessionCard extends StatelessWidget {
  final AdminSession session;

  const _SessionCard({required this.session});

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
                  session.title,
                  style: AppText.labelLg,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              AdminStatusPill(status: session.status),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.secondary,
                  border: Border.all(color: AppColors.black, width: 2),
                ),
                child: Text(session.subject, style: AppText.labelSm),
              ),
              Text('Tutor ${session.tutorName}', style: AppText.bodySm),
            ],
          ),
          const SizedBox(height: 8),
          Text(shortDateTime(session.startTime), style: AppText.bodySm),
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(Icons.groups_outlined, size: 16),
              const SizedBox(width: 4),
              Text(
                '${session.enrolledCount}/${session.quota} peserta',
                style: AppText.bodySm,
              ),
              const Spacer(),
              Text(rupiah(session.price), style: AppText.labelMd),
            ],
          ),
        ],
      ),
    );
  }
}
