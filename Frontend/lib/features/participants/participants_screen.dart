import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';
import '../../core/widgets/responsive_content.dart';
import '../../core/widgets/user_avatar.dart';
import 'data/participant_repository.dart';

class ParticipantsScreen extends ConsumerStatefulWidget {
  final String sessionId;

  const ParticipantsScreen({super.key, required this.sessionId});

  @override
  ConsumerState<ParticipantsScreen> createState() => _ParticipantsScreenState();
}

class _ParticipantsScreenState extends ConsumerState<ParticipantsScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dataAsync = ref.watch(participantsProvider(widget.sessionId));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.black),
          onPressed: () => context.pop(),
        ),
        title: Text('PESERTA', style: AppText.headlineMd),
        centerTitle: true,
      ),
      body: SafeArea(
        child: CenteredMaxWidth(
          maxWidth: 900,
          child: dataAsync.when(
            loading: () => const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
            error: (error, _) => _ErrorState(
              message: error is ApiException
                  ? error.message
                  : 'Gagal memuat daftar peserta.',
              onRetry: () =>
                  ref.invalidate(participantsProvider(widget.sessionId)),
            ),
            data: _buildContent,
          ),
        ),
      ),
    );
  }

  Widget _buildContent(ParticipantData data) {
    final filtered = data.participants
        .where(_matchesQuery)
        .toList(growable: false);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (data.isCancelled) ...[
            NeoBox(
              color: AppColors.alert,
              shadowOffset: 4,
              child: Row(
                children: [
                  const Icon(Icons.event_busy, color: AppColors.white),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Sesi ini dibatalkan. Daftar peserta sebelumnya tetap ditampilkan.',
                      style: AppText.bodySm.copyWith(color: AppColors.white),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _SummaryCard(
                label: 'TERDAFTAR',
                value: data.summary.registered,
                color: AppColors.success,
              ),
              _SummaryCard(
                label: 'MENUNGGU BAYAR',
                value: data.summary.waitingPayment,
                color: AppColors.secondary,
              ),
              _SummaryCard(
                label: 'KUOTA',
                value: data.summary.quota,
                color: AppColors.white,
              ),
              _SummaryCard(
                label: 'SISA',
                value: data.summary.remaining,
                color: AppColors.primary,
              ),
            ],
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _searchCtrl,
            onChanged: (value) => setState(() => _query = value),
            style: AppText.bodyMd,
            decoration: InputDecoration(
              hintText: 'Cari nama, sekolah, atau jenjang',
              hintStyle: AppText.bodyMd.copyWith(color: Colors.black54),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() {
                        _searchCtrl.clear();
                        _query = '';
                      }),
                    ),
              filled: true,
              fillColor: AppColors.white,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              enabledBorder: OutlineInputBorder(
                borderSide: const BorderSide(color: AppColors.black, width: 3),
                borderRadius: BorderRadius.circular(4),
              ),
              focusedBorder: OutlineInputBorder(
                borderSide: const BorderSide(color: AppColors.black, width: 3),
                borderRadius: BorderRadius.circular(4),
              ),
              border: OutlineInputBorder(
                borderSide: const BorderSide(color: AppColors.black, width: 3),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (filtered.isEmpty)
            _EmptyState(
              hasQuery: _query.trim().isNotEmpty,
              onReset: () => setState(() {
                _searchCtrl.clear();
                _query = '';
              }),
            )
          else
            ...filtered.map(
              (participant) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _ParticipantTile(participant: participant),
              ),
            ),
        ],
      ),
    );
  }

  bool _matchesQuery(SessionParticipant participant) {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return true;

    return participant.name.toLowerCase().contains(query) ||
        (participant.institution ?? '').toLowerCase().contains(query) ||
        (participant.gradeLevel ?? '').toLowerCase().contains(query);
  }
}

class _SummaryCard extends StatelessWidget {
  final String label;
  final int value;
  final Color color;

  const _SummaryCard({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 150,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color,
        border: Border.all(color: AppColors.black, width: 3),
        boxShadow: const [
          BoxShadow(color: AppColors.black, offset: Offset(4, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value.toString(),
            style: AppText.headlineLg.copyWith(
              color: color == AppColors.primary
                  ? AppColors.white
                  : AppColors.black,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppText.labelSm.copyWith(
              color: color == AppColors.primary
                  ? AppColors.white
                  : AppColors.black,
            ),
          ),
        ],
      ),
    );
  }
}

class _ParticipantTile extends StatelessWidget {
  final SessionParticipant participant;

  const _ParticipantTile({required this.participant});

  @override
  Widget build(BuildContext context) {
    final registered = participant.registeredAt;
    final confirmed = participant.isConfirmed;

    return NeoBox(
      shadowOffset: 4,
      onTap: () => context.push('/siswa/${participant.id}'),
      child: Row(
        children: [
          UserAvatar(
            name: participant.name,
            avatarUrl: participant.avatarUrl,
            size: 44,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  participant.name,
                  style: AppText.labelLg,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if ((participant.institution ?? '').isNotEmpty ||
                    (participant.gradeLevel ?? '').isNotEmpty)
                  Text(
                    [
                      participant.institution,
                      participant.gradeLevel,
                    ].whereType<String>().join(' • '),
                    style: AppText.bodySm,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                if (registered != null)
                  Text(
                    'Daftar ${DateFormat('dd MMM yyyy', 'id_ID').format(registered.toLocal())}',
                    style: AppText.bodySm,
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: confirmed ? AppColors.success : AppColors.secondary,
                  border: Border.all(color: AppColors.black, width: 2),
                ),
                child: Text(
                  confirmed ? 'TERDAFTAR' : 'MENUNGGU BAYAR',
                  style: AppText.labelSm,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                participant.paid ? 'Lunas' : 'Belum lunas',
                style: AppText.bodySm.copyWith(
                  color: participant.paid ? AppColors.black : AppColors.alert,
                ),
              ),
            ],
          ),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right, size: 18),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final bool hasQuery;
  final VoidCallback onReset;

  const _EmptyState({required this.hasQuery, required this.onReset});

  @override
  Widget build(BuildContext context) {
    return NeoBox(
      shadowOffset: 4,
      child: Column(
        children: [
          Icon(hasQuery ? Icons.search_off : Icons.groups_outlined, size: 48),
          const SizedBox(height: 12),
          Text(
            hasQuery ? 'Peserta tidak ditemukan' : 'Belum ada peserta',
            style: AppText.headlineMd,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            hasQuery
                ? 'Coba kata kunci lain.'
                : 'Peserta yang mendaftar akan muncul di sini.',
            style: AppText.bodyMd,
            textAlign: TextAlign.center,
          ),
          if (hasQuery) ...[
            const SizedBox(height: 12),
            NeoBox(
              color: AppColors.secondary,
              onTap: onReset,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text('RESET PENCARIAN', style: AppText.labelLg),
            ),
          ],
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: NeoBox(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.wifi_off, size: 48),
              const SizedBox(height: 16),
              Text('Gagal memuat peserta', style: AppText.headlineMd),
              const SizedBox(height: 8),
              Text(message, style: AppText.bodyMd, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              NeoBox(
                color: AppColors.primary,
                onTap: onRetry,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Text(
                  'COBA LAGI',
                  style: AppText.labelLg.copyWith(color: AppColors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
