import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/neo_box.dart';
import 'data/session_repository.dart';
import 'sessions_provider.dart';

class CreateSessionScreen extends ConsumerStatefulWidget {
  const CreateSessionScreen({super.key});

  @override
  ConsumerState<CreateSessionScreen> createState() =>
      _CreateSessionScreenState();
}

class _CreateSessionScreenState extends ConsumerState<CreateSessionScreen> {
  final _titleCtrl = TextEditingController();
  final _subjectCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _quotaCtrl = TextEditingController(text: '10');
  final _priceCtrl = TextEditingController(text: '0');
  final _durationCtrl = TextEditingController(text: '60');
  DateTime? _date;
  TimeOfDay? _time;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _subjectCtrl.dispose();
    _descCtrl.dispose();
    _quotaCtrl.dispose();
    _priceCtrl.dispose();
    _durationCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 9, minute: 0),
    );
    if (picked != null) setState(() => _time = picked);
  }

  String? _validate() {
    if (_titleCtrl.text.trim().isEmpty) return 'Judul wajib diisi.';
    if (_subjectCtrl.text.trim().isEmpty) return 'Mata pelajaran wajib diisi.';
    if (_date == null) return 'Tanggal wajib dipilih.';
    if (_time == null) return 'Jam wajib dipilih.';
    final duration = int.tryParse(_durationCtrl.text);
    if (duration == null || duration < 15) return 'Durasi minimal 15 menit.';
    final quota = int.tryParse(_quotaCtrl.text);
    if (quota == null || quota < 1) return 'Kuota minimal 1 peserta.';
    final price = num.tryParse(_priceCtrl.text);
    if (price == null || price < 0) return 'Harga tidak valid.';
    final start = DateTime(
      _date!.year,
      _date!.month,
      _date!.day,
      _time!.hour,
      _time!.minute,
    );
    if (!start.isAfter(DateTime.now())) {
      return 'Waktu sesi harus di masa depan.';
    }
    return null;
  }

  Future<void> _submit() async {
    final err = _validate();
    if (err != null) {
      setState(() => _error = err);
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final startTime = DateTime(
        _date!.year,
        _date!.month,
        _date!.day,
        _time!.hour,
        _time!.minute,
      );

      await ref.read(sessionRepositoryProvider).create({
        'title': _titleCtrl.text.trim(),
        'subject': _subjectCtrl.text.trim(),
        'description': _descCtrl.text.trim().isEmpty
            ? null
            : _descCtrl.text.trim(),
        'start_time': startTime.toUtc().toIso8601String(),
        'duration_minutes': int.parse(_durationCtrl.text),
        'quota': int.parse(_quotaCtrl.text),
        'price': num.parse(_priceCtrl.text),
      });

      ref.invalidate(mySchedulesProvider);
      if (mounted) context.pop();
    } on ApiException catch (e) {
      debugPrint('Create session error: $e');
      if (mounted) {
        setState(() {
          _error = e.fieldErrors.isNotEmpty ? e.firstFieldError : e.message;
        });
      }
    } catch (e) {
      debugPrint('Create session error: $e');
      if (mounted) {
        setState(() => _error = 'Gagal membuat sesi. Coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.black),
          onPressed: () => context.pop(),
        ),
        title: Text('BUAT SESI BARU', style: AppText.headlineMd),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Field(controller: _titleCtrl, label: 'Judul Sesi'),
            const SizedBox(height: 16),
            _Field(controller: _subjectCtrl, label: 'Mata Pelajaran'),
            const SizedBox(height: 16),
            _Field(
              controller: _descCtrl,
              label: 'Deskripsi (opsional)',
              maxLines: 3,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: NeoBox(
                    onTap: _pickDate,
                    child: Text(
                      _date == null
                          ? 'PILIH TANGGAL'
                          : '${_date!.day}/${_date!.month}/${_date!.year}',
                      style: AppText.labelLg,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: NeoBox(
                    onTap: _pickTime,
                    child: Text(
                      _time == null
                          ? 'PILIH JAM'
                          : '${_time!.hour.toString().padLeft(2, '0')}:${_time!.minute.toString().padLeft(2, '0')}',
                      style: AppText.labelLg,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _Field(
                    controller: _durationCtrl,
                    label: 'Durasi (menit)',
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Field(
                    controller: _quotaCtrl,
                    label: 'Kuota',
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _Field(
              controller: _priceCtrl,
              label: 'Harga (0 = gratis)',
              keyboardType: TextInputType.number,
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
            const SizedBox(height: 24),
            NeoBox(
              color: AppColors.primary,
              shadowOffset: 6,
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
                        'PUBLIKASIKAN SESI',
                        style: AppText.labelLg.copyWith(color: AppColors.white),
                      ),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final int maxLines;
  final TextInputType? keyboardType;

  const _Field({
    required this.controller,
    required this.label,
    this.maxLines = 1,
    this.keyboardType,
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
            border: Border.all(color: AppColors.black, width: 3),
            borderRadius: BorderRadius.circular(4),
            boxShadow: const [
              BoxShadow(color: AppColors.black, offset: Offset(4, 4)),
            ],
          ),
          child: TextField(
            controller: controller,
            maxLines: maxLines,
            keyboardType: keyboardType,
            style: AppText.bodyLg,
            decoration: InputDecoration(
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
