import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../core/age_calculator.dart';
import '../core/cdc_calculator.dart';
import '../core/growth_assessment.dart';
import '../data/antro_models.dart';
import '../data/antro_repository.dart';
import 'widgets/app_date_picker.dart';
import 'widgets/assessment_cards.dart';

/// Halaman Hitung Cepat Antropometri: hitung Z-score, BBI, Height Age, BMI, dan TPG
/// tanpa wajib menyimpan dulu, dengan tombol "Simpan ke Data RS" bila mau dicatat.
class QuickCalcScreen extends StatefulWidget {
  final VoidCallback? onSavedOpenPatient;
  const QuickCalcScreen({super.key, this.onSavedOpenPatient});

  @override
  State<QuickCalcScreen> createState() => _QuickCalcScreenState();
}

class _QuickCalcScreenState extends State<QuickCalcScreen> {
  static const _uuid = Uuid();

  final _nameCtrl = TextEditingController();
  final _rmCtrl = TextEditingController();
  final _unitCtrl = TextEditingController();
  final _gestCtrl = TextEditingController();
  final _wCtrl = TextEditingController();
  final _hCtrl = TextEditingController();
  final _hcCtrl = TextEditingController();
  final _fatherCtrl = TextEditingController();
  final _motherCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  String _sex = 'L';
  bool _isPremature = false;
  DateTime _birthDate = DateTime.now().subtract(const Duration(days: 365 * 2));
  DateTime _examDate = DateTime.now();
  bool _measuredLying = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _rmCtrl.dispose();
    _unitCtrl.dispose();
    _gestCtrl.dispose();
    _wCtrl.dispose();
    _hCtrl.dispose();
    _hcCtrl.dispose();
    _fatherCtrl.dispose();
    _motherCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  double? _num(TextEditingController c) {
    final v = double.tryParse(c.text.trim().replaceAll(',', '.'));
    if (v == null || v <= 0) return null;
    return v;
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _birthDate,
      firstDate: DateTime(now.year - 20, 1, 1),
      lastDate: now,
      initialDatePickerMode: DatePickerMode.year,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _birthDate = picked;
      final age = AgeCalculator.calculate(birthDate: _birthDate, examDate: _examDate);
      _measuredLying = age.chronologicalMonths < 24;
    });
  }

  Future<void> _pickExamDate() async {
    final now = DateTime.now();
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _examDate,
      firstDate: _birthDate,
      lastDate: now.add(const Duration(days: 1)),
      initialDatePickerMode: DatePickerMode.day,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _examDate = picked;
      final age = AgeCalculator.calculate(birthDate: _birthDate, examDate: _examDate);
      _measuredLying = age.chronologicalMonths < 24;
    });
  }

  Future<void> _saveToHospital() async {
    final w = _num(_wCtrl);
    final h = _num(_hCtrl);
    final hc = _num(_hcCtrl);
    if (w == null && h == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Isi minimal Berat Badan (kg) atau Tinggi Badan (cm).'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final repo = context.read<AntroRepository>();
    final name = _nameCtrl.text.trim().isEmpty
        ? 'Pasien Cepat ${AgeCalculator.formatDate(_examDate)}'
        : _nameCtrl.text.trim();
    final rm = _rmCtrl.text.trim().isEmpty ? null : _rmCtrl.text.trim();
    final gest = _isPremature ? int.tryParse(_gestCtrl.text.trim()) : null;

    final meas = AntroMeasurement(
      id: _uuid.v4(),
      examDate: _examDate,
      weightKg: w,
      heightCm: h,
      headCircumferenceCm: hc,
      measuredLying: _measuredLying,
      note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
    );

    final patient = AntroPatient(
      id: _uuid.v4(),
      medicalRecordNo: rm,
      name: name,
      sex: _sex,
      birthDate: _birthDate,
      isPremature: _isPremature,
      gestationalWeeks: gest,
      fatherHeightCm: _num(_fatherCtrl),
      motherHeightCm: _num(_motherCtrl),
      unitOrWard: _unitCtrl.text.trim().isEmpty ? null : _unitCtrl.text.trim(),
      measurements: [meas],
    );

    await repo.importPatientsBatch([patient]);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Data "$name" tersimpan ke Daftar Pasien RS.'),
        backgroundColor: Colors.teal,
      ),
    );
    widget.onSavedOpenPatient?.call();
  }

  @override
  Widget build(BuildContext context) {
    final w = _num(_wCtrl);
    final h = _num(_hCtrl);
    final hc = _num(_hcCtrl);
    final gest = _isPremature ? int.tryParse(_gestCtrl.text.trim()) : null;

    final assessment = GrowthAssessment.compute(
      birthDate: _birthDate,
      examDate: _examDate,
      gestationalWeeks: gest,
      sex: _sex,
      weightKg: w,
      heightCm: h,
      headCircumferenceCm: hc,
      measuredLying: _measuredLying,
    );

    final bmi = CdcCalculator.calculateBmi(
      weightKg: w,
      heightCm: assessment.effectiveHeightCm,
    );
    final tpg = CdcCalculator.calculateTPG(
      fatherHeightCm: _num(_fatherCtrl),
      motherHeightCm: _num(_motherCtrl),
      sex: _sex,
    );
    final realtimeTpg = CdcCalculator.calculateRealtimeTPG(
      currentHeightCm: assessment.effectiveHeightCm,
      ageMonths: assessment.age.chronologicalMonths,
      tpg: tpg,
    );

    final formCard = _buildInputCard(assessment);
    final resultCard = _buildResultCard(assessment, bmi, tpg, realtimeTpg);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 900) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 5, child: formCard),
                    const SizedBox(width: 18),
                    Expanded(flex: 6, child: resultCard),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  formCard,
                  const SizedBox(height: 16),
                  resultCard,
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildInputCard(GrowthAssessment assessment) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Hitung Cepat Status Gizi Anak',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              'Isi data di bawah, hasil Z-score, BBI, & TPG langsung muncul otomatis.',
              style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
            ),
            const Divider(height: 22),
            Row(
              children: [
                Expanded(
                  flex: 6,
                  child: TextField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nama Anak (opsional)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 4,
                  child: TextField(
                    controller: _rmCtrl,
                    decoration: const InputDecoration(
                      labelText: 'No. RM (opsional)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'L', label: Text('Laki-laki')),
                      ButtonSegment(value: 'P', label: Text('Perempuan')),
                    ],
                    selected: {_sex},
                    onSelectionChanged: (v) => setState(() => _sex = v.first),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _unitCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Poli / Unit',
                      hintText: 'Poli Anak',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _DateButton(
                    label: 'Tanggal Lahir',
                    date: _birthDate,
                    onTap: _pickBirthDate,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _DateButton(
                    label: 'Tanggal Ukur',
                    date: _examDate,
                    onTap: _pickExamDate,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Usia saat ukur: ${assessment.age.chronologicalLabel}'
              '${assessment.age.correctionApplied ? " (Koreksi prematur: ${assessment.age.correctedLabel})" : ""}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.teal.shade800,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Checkbox(
                  value: _isPremature,
                  onChanged: (v) => setState(() => _isPremature = v ?? false),
                ),
                const Text('Lahir prematur (<37 mgg)', style: TextStyle(fontSize: 13)),
                if (_isPremature) ...[
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 110,
                    child: TextField(
                      controller: _gestCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Gestasi (mgg)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('Berbaring (Panjang)')),
                ButtonSegment(value: false, label: Text('Berdiri (Tinggi)')),
              ],
              selected: {_measuredLying},
              onSelectionChanged: (v) => setState(() => _measuredLying = v.first),
            ),
            if (assessment.lengthAdjustmentApplied)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Koreksi WHO ±0,7 cm diterapkan (TB efektif untuk Z-score: ${assessment.effectiveHeightCm?.toStringAsFixed(1)} cm).',
                  style: TextStyle(fontSize: 11.5, color: Colors.orange.shade900),
                ),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _wCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Berat Badan (kg)',
                      hintText: 'mis. 8.2',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _hCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Panjang/Tinggi (cm)',
                      hintText: 'mis. 73.0',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _hcCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'LK (cm, opsional)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _fatherCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'TB Ayah (cm, opsional)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _motherCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'TB Ibu (cm, opsional)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Catatan (opsional)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _saveToHospital,
              icon: const Icon(Icons.save_alt),
              label: const Text('Simpan ke Data Pasien RS'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultCard(
    GrowthAssessment assessment,
    double? bmi,
    TpgResult? tpg,
    RealtimeTpgResult? realtimeTpg,
  ) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Hasil Status Gizi & Klinis',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                RiskBadge(
                  label: assessment.riskSummaryLabel,
                  isAlert: assessment.indicatesMalnutrition || assessment.hasOverweightOrObese,
                  isSevere: assessment.hasSevereWasting || assessment.hasSevereStunting,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                _statPill(
                  'BB Ideal (BBI)',
                  assessment.idealWeightKg != null
                      ? '${assessment.idealWeightKg!.toStringAsFixed(1)} kg'
                      : '—',
                ),
                _statPill(
                  'Height Age',
                  assessment.heightAgeMonths != null
                      ? '${assessment.heightAgeMonths!.toStringAsFixed(1)} bln'
                      : '—',
                ),
                _statPill(
                  'BMI',
                  bmi != null ? '${bmi.toStringAsFixed(1)} kg/m²' : '—',
                ),
                _statPill(
                  'TPG Dewasa',
                  tpg != null ? tpg.label : 'Isi TB Ayah & Ibu',
                ),
              ],
            ),
            if (realtimeTpg != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: realtimeTpg.isBelow ? Colors.red.shade50 : Colors.green.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: realtimeTpg.isBelow ? Colors.red.shade200 : Colors.green.shade200,
                  ),
                ),
                child: Text(
                  realtimeTpg.statusLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: realtimeTpg.isBelow ? Colors.red.shade900 : Colors.green.shade900,
                  ),
                ),
              ),
            ],
            const Divider(height: 24),
            if (assessment.results.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(
                  child: Text(
                    'Masukkan Berat Badan dan/atau Tinggi Badan di panel input untuk melihat perhitungan Z-score.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
              )
            else
              ...assessment.results.map(
                (r) => IndicatorZCard(
                  result: r,
                  isWaterlowPct:
                      assessment.outOfRange && r.indicator.code == 'BB/TB',
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _statPill(String title, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

class _DateButton extends StatelessWidget {
  final String label;
  final DateTime date;
  final VoidCallback onTap;
  const _DateButton({required this.label, required this.date, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade400),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_today, size: 16, color: Colors.teal),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TextStyle(fontSize: 10.5, color: Colors.grey.shade600)),
                  Text(
                    AgeCalculator.formatDate(date),
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
