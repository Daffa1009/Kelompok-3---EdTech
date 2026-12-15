import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';
import 'admin_widgets.dart';
import 'data/admin_repository.dart';

class AdminTransactionsScreen extends ConsumerStatefulWidget {
  const AdminTransactionsScreen({super.key});

  @override
  ConsumerState<AdminTransactionsScreen> createState() =>
      _AdminTransactionsScreenState();
}

class _AdminTransactionsScreenState
    extends ConsumerState<AdminTransactionsScreen> {
  String? _status;
  int _page = 1;

  static const _filters = [
    (value: null, label: 'SEMUA'),
    (value: 'pending', label: 'MENUNGGU'),
    (value: 'paid', label: 'LUNAS'),
    (value: 'refund_pending', label: 'REFUND MENUNGGU'),
    (value: 'refunded', label: 'DIREFUND'),
    (value: 'expired', label: 'KEDALUWARSA'),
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
    final transactionsAsync = ref.watch(
      adminTransactionsProvider((status: _status, page: _page)),
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AdminPageHeader(
            title: 'TRANSAKSI',
            subtitle: 'Riwayat pembayaran seluruh sesi. Hanya bisa dibaca.',
          ),
          const SizedBox(height: 12),
          const AdminSandboxNote(
            message:
                'Mode uji (sandbox) — transaksi di bawah dibuat lewat '
                'Midtrans sandbox dan tidak melibatkan uang sungguhan.',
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
          transactionsAsync.when(
            loading: () => const AdminLoading(),
            error: (error, _) => AdminErrorBox(
              error: error,
              onRetry: () => ref.invalidate(
                adminTransactionsProvider((status: _status, page: _page)),
              ),
            ),
            data: (pageData) {
              if (pageData.items.isEmpty) {
                return const AdminStateBox(
                  icon: Icons.receipt_long_outlined,
                  title: 'Belum ada transaksi',
                  message:
                      'Transaksi akan muncul setelah siswa mendaftar sesi.',
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      if (constraints.maxWidth >= 900) {
                        return _TransactionsTable(transactions: pageData.items);
                      }

                      return Column(
                        children: [
                          for (final transaction in pageData.items)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _TransactionCard(transaction: transaction),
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

class _TransactionsTable extends StatelessWidget {
  final List<AdminTransaction> transactions;

  const _TransactionsTable({required this.transactions});

  @override
  Widget build(BuildContext context) {
    return AdminTable(
      columns: const [
        DataColumn(label: Text('ORDER ID')),
        DataColumn(label: Text('SISWA')),
        DataColumn(label: Text('SESI')),
        DataColumn(label: Text('JUMLAH')),
        DataColumn(label: Text('KOMISI')),
        DataColumn(label: Text('STATUS')),
        DataColumn(label: Text('TANGGAL')),
      ],
      rows: [
        for (final transaction in transactions)
          DataRow(
            cells: [
              DataCell(
                SizedBox(
                  width: 160,
                  child: Text(
                    transaction.orderId,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              DataCell(
                SizedBox(
                  width: 130,
                  child: Text(
                    transaction.studentName ?? '-',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              DataCell(
                SizedBox(
                  width: 170,
                  child: Text(
                    transaction.sessionTitle ?? '-',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              DataCell(Text(rupiah(transaction.amount))),
              DataCell(Text(rupiah(transaction.platformFee))),
              DataCell(AdminStatusPill(status: transaction.status)),
              DataCell(
                Text(
                  shortDateTime(transaction.paidAt ?? transaction.createdAt),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _TransactionCard extends StatelessWidget {
  final AdminTransaction transaction;

  const _TransactionCard({required this.transaction});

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
                  transaction.orderId,
                  style: AppText.labelMd,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              AdminStatusPill(status: transaction.status),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            transaction.sessionTitle ?? 'Sesi tidak ditemukan',
            style: AppText.labelLg,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            'Siswa: ${transaction.studentName ?? '-'}',
            style: AppText.bodySm,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(rupiah(transaction.amount), style: AppText.headlineMd),
              const Spacer(),
              Text(
                'Komisi ${rupiah(transaction.platformFee)}',
                style: AppText.bodySm,
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            shortDateTime(transaction.paidAt ?? transaction.createdAt),
            style: AppText.bodySm,
          ),
        ],
      ),
    );
  }
}
