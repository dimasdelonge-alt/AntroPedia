import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/age_calculator.dart';
import '../core/cdc_calculator.dart';
import '../core/growth_assessment.dart';
import '../core/zscore_calculator.dart';
import '../data/antro_models.dart';
import '../data/antro_repository.dart';
import '../services/excel_service.dart';
import '../utils/file_downloader.dart';
import 'widgets/app_date_picker.dart';
import 'widgets/assessment_cards.dart';
import 'widgets/cdc_chart_painter.dart';
import 'widgets/who_growth_chart_widget.dart';

/// Ruang kerja lengkap untuk 1 pasien:
/// Tab 1: Input Serial 1 Halaman & Status Gizi (Z-score, BBI, BMI, Growth Velocity)
/// Tab 2: Kurva Pertumbuhan WHO interaktif
/// Tab 3: Kurva CDC 2-20 Thn, TPG & Bone Age
class PatientWorkspaceScreen extends StatefulWidget {
  final String patientId;
  const PatientWorkspaceScreen({super.key, required this.patientId});

  @override
  State<PatientWorkspaceScreen> createState() => _PatientWorkspaceScreenState();
}

class _PatientWorkspaceScreenState extends State<PatientWorkspaceScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  // State tab Input Serial
  late DateTime _examDate;
  late bool _lying;
  bool _editingExisting = false;
  final _wCtrl = TextEditingController();
  final _hCtrl = TextEditingController();
  final _hcCtrl = TextEditingController();
  final _boneAgeCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  // State tab Kurva WHO
  GrowthIndicator _selectedWhoIndicator = GrowthIndicator.lengthHeightForAge;

  // State tab CDC & TPG
  final _fatherCtrl = TextEditingController();
  final _motherCtrl = TextEditingController();
  final _cdcBoneAgeCtrl = TextEditingController();
  ui.Image? _cdcImage;
  String? _loadedCdcSex;
  bool _showAgeLine = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _examDate = DateTime.now();
    _lying = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final p = context.read<AntroRepository>().findById(widget.patientId);
      if (p != null) {
        final age = AgeCalculator.calculate(
          birthDate: p.birthDate,
          examDate: _examDate,
          gestationalWeeks: p.isPremature ? p.gestationalWeeks : null,
        );
        _lying = age.chronologicalMonths < 24;
        if (p.fatherHeightCm != null) {
          _fatherCtrl.text = p.fatherHeightCm!.toStringAsFixed(0);
        }
        if (p.motherHeightCm != null) {
          _motherCtrl.text = p.motherHeightCm!.toStringAsFixed(0);
        }
        final latestBa = p.latestMeasurement?.boneAgeYears;
        if (latestBa != null) {
          _cdcBoneAgeCtrl.text = latestBa.toStringAsFixed(1);
        }
        _loadCdcImage(p.sex);
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _wCtrl.dispose();
    _hCtrl.dispose();
    _hcCtrl.dispose();
    _boneAgeCtrl.dispose();
    _noteCtrl.dispose();
    _fatherCtrl.dispose();
    _motherCtrl.dispose();
    _cdcBoneAgeCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCdcImage(String sex) async {
    final isBoy = sex.toUpperCase() == 'L' || sex.toUpperCase() == 'M';
    final key = isBoy ? 'L' : 'P';
    if (_loadedCdcSex == key && _cdcImage != null) return;
    final path = isBoy ? 'assets/cdc/cdc_boys.jpg' : 'assets/cdc/cdc_girls.jpg';
    try {
      final data = await rootBundle.load(path);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      if (mounted) {
        setState(() {
          _cdcImage = frame.image;
          _loadedCdcSex = key;
        });
      }
    } catch (_) {}
  }

  double? _parseNum(TextEditingController c) {
    final v = double.tryParse(c.text.trim().replaceAll(',', '.'));
    if (v == null || v <= 0) return null;
    return v;
  }

  Future<void> _pickExamDate(AntroPatient p) async {
    final now = DateTime.now();
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _examDate,
      firstDate: p.birthDate,
      lastDate: now.add(const Duration(days: 1)),
      initialDatePickerMode: DatePickerMode.day,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _examDate = picked;
      final age = AgeCalculator.calculate(
        birthDate: p.birthDate,
        examDate: _examDate,
      );
      _lying = age.chronologicalMonths < 24;
    });
  }

  void _loadEntryForEdit(AntroMeasurement m) {
    setState(() {
      _examDate = m.examDate;
      _lying = m.measuredLying;
      _wCtrl.text = m.weightKg?.toString() ?? '';
      _hCtrl.text = m.heightCm?.toString() ?? '';
      _hcCtrl.text = m.headCircumferenceCm?.toString() ?? '';
      _boneAgeCtrl.text = m.boneAgeYears?.toString() ?? '';
      _noteCtrl.text = m.note ?? '';
      _editingExisting = true;
    });
  }

  void _resetInputForm(AntroPatient p, {bool resetDate = false}) {
    setState(() {
      if (resetDate) {
        _examDate = DateTime.now();
        final age = AgeCalculator.calculate(
          birthDate: p.birthDate,
          examDate: _examDate,
        );
        _lying = age.chronologicalMonths < 24;
      }
      _wCtrl.clear();
      _hCtrl.clear();
      _hcCtrl.clear();
      _boneAgeCtrl.clear();
      _noteCtrl.clear();
      _editingExisting = false;
    });
  }

  Future<void> _saveMeasurement(AntroPatient p) async {
    final w = _parseNum(_wCtrl);
    final h = _parseNum(_hCtrl);
    final hc = _parseNum(_hcCtrl);
    final ba = _parseNum(_boneAgeCtrl);
    if (w == null && h == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Isi minimal Berat Badan (kg) atau Tinggi Badan (cm).'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    await context.read<AntroRepository>().saveMeasurementForDate(
          patientId: p.id,
          examDate: _examDate,
          weightKg: w,
          heightCm: h,
          headCircumferenceCm: hc,
          measuredLying: _lying,
          boneAgeYears: ba,
          note: _noteCtrl.text,
        );
    if (ba != null) {
      _cdcBoneAgeCtrl.text = ba.toStringAsFixed(1);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Pengukuran tanggal ${AgeCalculator.formatDate(_examDate)} disimpan.'),
        backgroundColor: Colors.teal,
      ),
    );
    _resetInputForm(p);
  }

  Future<void> _saveParentHeights(AntroPatient p) async {
    final fH = _parseNum(_fatherCtrl);
    final mH = _parseNum(_motherCtrl);
    await context.read<AntroRepository>().addOrUpdatePatient(
          p.copyWith(fatherHeightCm: fH, motherHeightCm: mH),
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('TB Orang Tua & TPG diperbarui.'),
        backgroundColor: Colors.teal,
      ),
    );
  }

  Future<void> _exportSinglePatient(AntroPatient p) async {
    final repo = context.read<AntroRepository>();
    final bytes = ExcelService.exportPatientsToXlsx(
      [p],
      institutionName: repo.session?.institutionName ?? 'AntroPedia',
    );
    final safeName = p.name.replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_');
    await downloadBytesFile(bytes, 'Status_Gizi_$safeName.xlsx');
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Status_Gizi_$safeName.xlsx diunduh.'),
        backgroundColor: Colors.teal,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<AntroRepository>();
    final patient = repo.findById(widget.patientId);
    if (patient == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Pasien')),
        body: const Center(child: Text('Data pasien tidak ditemukan.')),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(patient.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            Text(
              '${patient.medicalRecordNo != null ? "${patient.medicalRecordNo} • " : ""}'
              '${patient.sex == "L" ? "Laki-laki" : "Perempuan"} • Lahir ${AgeCalculator.formatDate(patient.birthDate)}',
              style: const TextStyle(fontSize: 11.5),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () => _exportSinglePatient(patient),
            icon: const Icon(Icons.table_view, size: 18),
            label: const Text('Ekspor Excel'),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.add_chart), text: 'Input Serial & Status Gizi'),
            Tab(icon: Icon(Icons.ssid_chart), text: 'Kurva WHO'),
            Tab(icon: Icon(Icons.show_chart), text: 'Kurva CDC & TPG'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildInputAndStatusTab(patient),
          _buildWhoTab(patient),
          _buildCdcTab(patient),
        ],
      ),
    );
  }

  Widget _buildInputAndStatusTab(AntroPatient p) {
    final w = _parseNum(_wCtrl);
    final h = _parseNum(_hCtrl);
    final hc = _parseNum(_hcCtrl);
    final age = AgeCalculator.calculate(
      birthDate: p.birthDate,
      examDate: _examDate,
      gestationalWeeks: p.isPremature ? p.gestationalWeeks : null,
    );

    final liveAssessment = (w != null || h != null || hc != null)
        ? GrowthAssessment.compute(
            birthDate: p.birthDate,
            examDate: _examDate,
            gestationalWeeks: p.isPremature ? p.gestationalWeeks : null,
            sex: p.sex,
            weightKg: w,
            heightCm: h,
            headCircumferenceCm: hc,
            measuredLying: _lying,
          )
        : p.assessLatest();

    final sortedAsc = p.sortedMeasurements;
    final simpleHistory = sortedAsc
        .map((m) => (date: m.examDate, weightKg: m.weightKg, heightCm: m.heightCm))
        .toList();

    final liveVel = (w != null || h != null)
        ? CdcCalculator.calculateVelocityMetrics(
            currentDate: _examDate,
            currentWeightKg: w,
            currentHeightCm: h,
            history: simpleHistory,
          )
        : p.latestVelocity;

    final sortedDesc = List<AntroMeasurement>.from(sortedAsc.reversed);

    final formPane = Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Input Cepat BB & TB (Ganti Tanggal di Halaman Ini)',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            InkWell(
              onTap: () => _pickExamDate(p),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.teal.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.teal.shade200),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.calendar_today, color: Colors.teal, size: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AgeCalculator.formatDate(_examDate),
                            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            'Usia: ${age.chronologicalLabel}'
                            '${age.correctionApplied ? " (koreksi: ${age.correctedLabel})" : ""}',
                            style: TextStyle(fontSize: 11.5, color: Colors.teal.shade900),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.edit_calendar, color: Colors.teal),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _wCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Berat (kg)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _hCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Tinggi / PB (cm)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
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
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _boneAgeCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Bone Age (thn, opsional)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Catatan (mis. Buku KIA / Dokter lain)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text('Diukur berbaring (standar < 2 thn)', style: TextStyle(fontSize: 12.5)),
              value: _lying,
              onChanged: (v) => setState(() => _lying = v),
            ),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _saveMeasurement(p),
                    icon: Icon(_editingExisting ? Icons.save : Icons.add_task),
                    label: Text(
                      _editingExisting
                          ? 'Perbarui Tanggal Ini'
                          : 'Simpan & Input Tanggal Lain',
                    ),
                  ),
                ),
                if (_editingExisting) ...[
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: () => _resetInputForm(p, resetDate: true),
                    child: const Text('Batal'),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );

    final statusPane = Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  (w != null || h != null) ? 'Pratinjau Perhitungan' : 'Status Gizi Terkini',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
                if (liveAssessment != null)
                  RiskBadge(
                    label: liveAssessment.riskSummaryLabel,
                    isAlert: liveAssessment.indicatesMalnutrition ||
                        liveAssessment.hasOverweightOrObese,
                    isSevere: liveAssessment.hasSevereWasting ||
                        liveAssessment.hasSevereStunting,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _chipStat(
                  'BB Ideal (BBI)',
                  liveAssessment?.idealWeightKg != null
                      ? '${liveAssessment!.idealWeightKg!.toStringAsFixed(1)} kg'
                      : '—',
                ),
                _chipStat(
                  'BMI',
                  liveVel?.bmi != null ? '${liveVel!.bmi!.toStringAsFixed(1)} kg/m²' : '—',
                ),
                _chipStat(
                  'Weight / week',
                  liveVel?.weightPerWeekGrams != null
                      ? '${liveVel!.weightPerWeekGrams! >= 0 ? "+" : ""}${liveVel.weightPerWeekGrams!.toStringAsFixed(0)} g/mgg'
                      : '—',
                ),
                _chipStat(
                  'Growth rate',
                  liveVel?.heightVelocityCmPerYear != null
                      ? '${liveVel!.heightVelocityCmPerYear! >= 0 ? "+" : ""}${liveVel.heightVelocityCmPerYear!.toStringAsFixed(1)} cm/thn'
                      : '—',
                ),
                if (p.tpg != null) _chipStat('TPG Dewasa', p.tpg!.label),
              ],
            ),
            const Divider(height: 20),
            if (liveAssessment == null || liveAssessment.results.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  'Belum ada pengukuran terhitung.',
                  style: TextStyle(color: Colors.grey),
                ),
              )
            else
              ...liveAssessment.results.map(
                (r) => IndicatorZCard(
                  result: r,
                  isWaterlowPct:
                      liveAssessment.outOfRange && r.indicator.code == 'BB/TB',
                  onOpenChart: () {
                    setState(() => _selectedWhoIndicator = r.indicator);
                    _tabController.animateTo(1);
                  },
                ),
              ),
          ],
        ),
      ),
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, c) {
                  if (c.maxWidth >= 900) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 5, child: formPane),
                        const SizedBox(width: 14),
                        Expanded(flex: 6, child: statusPane),
                      ],
                    );
                  }
                  return Column(
                    children: [formPane, const SizedBox(height: 12), statusPane],
                  );
                },
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Riwayat Pengukuran Serial (${sortedDesc.length})',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    'Tap baris untuk edit • Grafik CDC & WHO otomatis mengikuti riwayat ini',
                    style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (sortedDesc.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(child: Text('Belum ada riwayat pengukuran.')),
                  ),
                )
              else
                ...sortedDesc.map((m) {
                  final a = p.assess(m);
                  final vel = p.velocityFor(m);
                  return Card(
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 6),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(color: Colors.grey.shade200),
                    ),
                    child: ListTile(
                      dense: true,
                      onTap: () => _loadEntryForEdit(m),
                      leading: const Icon(Icons.timeline, color: Colors.teal),
                      title: Text(
                        '${AgeCalculator.formatDate(m.examDate)} • Usia ${a.age.chronologicalLabel}',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      subtitle: Text(
                        [
                          if (m.weightKg != null) 'BB ${m.weightKg!.toStringAsFixed(1)} kg',
                          if (m.heightCm != null) 'TB ${m.heightCm!.toStringAsFixed(1)} cm',
                          if (a.idealWeightKg != null) 'BBI ${a.idealWeightKg!.toStringAsFixed(1)} kg',
                          if (vel?.weightPerWeekGrams != null)
                            '${vel!.weightPerWeekGrams! >= 0 ? "+" : ""}${vel.weightPerWeekGrams!.toStringAsFixed(0)} g/mgg',
                          if (vel?.heightVelocityCmPerYear != null)
                            '${vel!.heightVelocityCmPerYear! >= 0 ? "+" : ""}${vel.heightVelocityCmPerYear!.toStringAsFixed(1)} cm/thn',
                          if (m.note != null && m.note!.isNotEmpty) m.note!,
                        ].join(' • '),
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          RiskBadge(
                            label: a.riskSummaryLabel,
                            isAlert: a.indicatesMalnutrition || a.hasOverweightOrObese,
                            isSevere: a.hasSevereWasting || a.hasSevereStunting,
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.red, size: 19),
                            onPressed: () =>
                                context.read<AntroRepository>().deleteMeasurement(p.id, m.id),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWhoTab(AntroPatient p) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Card(
            elevation: 0,
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: Colors.grey.shade200),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: GrowthIndicator.values
                        .map(
                          (ind) => ChoiceChip(
                            label: Text('${ind.code} (${ind.label})'),
                            selected: _selectedWhoIndicator == ind,
                            onSelected: (_) => setState(() => _selectedWhoIndicator = ind),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: WhoGrowthChartWidget(
                      patient: p,
                      indicator: _selectedWhoIndicator,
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

  Widget _buildCdcTab(AntroPatient p) {
    _loadCdcImage(p.sex);
    final sorted = p.sortedMeasurements;
    final latest = sorted.isNotEmpty ? sorted.last : null;
    final activeDate = latest?.examDate ?? DateTime.now();
    final ageYears = CdcCalculator.ageYearsAt(p.birthDate, activeDate);
    final ageRes = AgeCalculator.calculate(birthDate: p.birthDate, examDate: activeDate);

    final fH = _parseNum(_fatherCtrl);
    final mH = _parseNum(_motherCtrl);
    final tpg = CdcCalculator.calculateTPG(
      fatherHeightCm: fH,
      motherHeightCm: mH,
      sex: p.sex,
    );
    final realtimeTpg = CdcCalculator.calculateRealtimeTPG(
      currentHeightCm: latest?.heightCm,
      ageMonths: ageRes.chronologicalMonths,
      tpg: tpg,
    );

    final cdcPoints = <CdcPoint>[];
    for (int i = 0; i < sorted.length; i++) {
      final m = sorted[i];
      if ((m.heightCm != null && m.heightCm! > 0) ||
          (m.weightKg != null && m.weightKg! > 0)) {
        cdcPoints.add(
          CdcPoint(
            date: m.examDate,
            ageYears: CdcCalculator.ageYearsAt(p.birthDate, m.examDate),
            heightCm: m.heightCm,
            weightKg: m.weightKg,
            isCurrentExam: i == sorted.length - 1,
          ),
        );
      }
    }

    final vel = p.latestVelocity;
    final baYears = _parseNum(_cdcBoneAgeCtrl);

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          color: const Color(0xFFEFF6FF),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _fatherCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'TB Ayah (cm)',
                            border: OutlineInputBorder(),
                            isDense: true,
                            fillColor: Colors.white,
                            filled: true,
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _motherCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'TB Ibu (cm)',
                            border: OutlineInputBorder(),
                            isDense: true,
                            fillColor: Colors.white,
                            filled: true,
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _cdcBoneAgeCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Bone Age (thn)',
                            border: OutlineInputBorder(),
                            isDense: true,
                            fillColor: Colors.white,
                            filled: true,
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        onPressed: () => _saveParentHeights(p),
                        icon: const Icon(Icons.save, size: 16),
                        label: const Text('Simpan TPG'),
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        tooltip: _showAgeLine ? 'Sembunyikan Garis Usia' : 'Tampilkan Garis Usia',
                        icon: Icon(_showAgeLine ? Icons.line_style : Icons.show_chart),
                        onPressed: () => setState(() => _showAgeLine = !_showAgeLine),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text('${cdcPoints.length} titik riwayat CDC', style: const TextStyle(fontSize: 11.5)),
                      ),
                      if (vel?.heightVelocityCmPerYear != null)
                        Chip(
                          visualDensity: VisualDensity.compact,
                          backgroundColor: Colors.blue.shade50,
                          label: Text(
                            'Growth rate: ${vel!.heightVelocityCmPerYear!.toStringAsFixed(1)} cm/thn',
                            style: TextStyle(fontSize: 11.5, color: Colors.blue.shade900, fontWeight: FontWeight.w600),
                          ),
                        ),
                      if (vel?.weightPerWeekGrams != null)
                        Chip(
                          visualDensity: VisualDensity.compact,
                          backgroundColor: Colors.orange.shade50,
                          label: Text(
                            'BB: ${vel!.weightPerWeekGrams!.toStringAsFixed(0)} g/mgg',
                            style: TextStyle(fontSize: 11.5, color: Colors.deepOrange.shade900, fontWeight: FontWeight.w600),
                          ),
                        ),
                      if (tpg != null)
                        Text(
                          'TPG Dewasa: ${tpg.label}${realtimeTpg != null ? " • ${realtimeTpg.statusLabel}" : ""}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: (realtimeTpg?.isBelow ?? false)
                                ? Colors.red.shade900
                                : Colors.green.shade900,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: _cdcImage == null
              ? const Center(child: CircularProgressIndicator())
              : InteractiveViewer(
                  maxScale: 4.0,
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: 1.0 / 1.294,
                      child: CustomPaint(
                        painter: CdcChartPainter(
                          image: _cdcImage,
                          currentAgeYears: ageYears,
                          points: cdcPoints,
                          tpg: tpg,
                          realtimeTpg: realtimeTpg,
                          showAgeLine: _showAgeLine,
                          sex: p.sex,
                          boneAgeYears: baYears,
                          boneAgeHeightCm: latest?.heightCm,
                        ),
                      ),
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _chipStat(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 10.5, color: Colors.grey.shade600)),
          Text(value, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
