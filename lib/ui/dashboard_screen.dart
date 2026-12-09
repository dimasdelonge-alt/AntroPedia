import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../core/age_calculator.dart';
import '../core/growth_assessment.dart';
import '../core/zscore_calculator.dart';
import '../data/antro_models.dart';
import '../data/antro_repository.dart';
import '../services/excel_service.dart';
import '../utils/file_downloader.dart';
import 'patient_workspace_screen.dart';
import 'widgets/app_date_picker.dart';
import 'widgets/assessment_cards.dart';

enum RiskFilter {
  all('Semua'),
  stunting('Stunting'),
  wasting('Wasting / Gizi Buruk'),
  underweight('BB Kurang'),
  overweight('Gizi Lebih / Obesitas'),
  normal('Normal');

  final String label;
  const RiskFilter(this.label);
}

class DashboardScreen extends StatefulWidget {
  final VoidCallback onOpenQuickCalc;
  final VoidCallback onOpenBulky;

  const DashboardScreen({
    super.key,
    required this.onOpenQuickCalc,
    required this.onOpenBulky,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  static const _uuid = Uuid();
  String _query = '';
  RiskFilter _filter = RiskFilter.all;

  bool _matchesFilter(AntroPatient p, GrowthAssessment? a) {
    if (_filter == RiskFilter.all) return true;
    if (a == null || a.results.isEmpty) return false;
    return switch (_filter) {
      RiskFilter.all => true,
      RiskFilter.stunting => a.hasStunting,
      RiskFilter.wasting => a.hasWasting,
      RiskFilter.underweight => a.hasUnderweight,
      RiskFilter.overweight => a.hasOverweightOrObese,
      RiskFilter.normal => !a.indicatesMalnutrition && !a.hasOverweightOrObese,
    };
  }

  Future<void> _exportExcel(List<AntroPatient> list) async {
    if (list.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak ada data pasien untuk diekspor.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    final repo = context.read<AntroRepository>();
    final bytes = ExcelService.exportPatientsToXlsx(
      list,
      institutionName: repo.session?.institutionName ?? 'AntroPedia',
    );
    final suffix = _filter == RiskFilter.all ? 'Semua' : _filter.name;
    final ok = await downloadBytesFile(bytes, 'Rekap_AntroPedia_$suffix.xlsx');
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Berhasil ekspor ${list.length} pasien ke Rekap_AntroPedia_$suffix.xlsx'
              : 'File siap diunduh di browser (${list.length} pasien).',
        ),
        backgroundColor: Colors.teal,
      ),
    );
  }

  Future<void> _showAddPatientDialog() async {
    final nameCtrl = TextEditingController();
    final rmCtrl = TextEditingController();
    final unitCtrl = TextEditingController();
    final fatherCtrl = TextEditingController();
    final motherCtrl = TextEditingController();
    var sex = 'L';
    var birth = DateTime.now().subtract(const Duration(days: 365));
    var isPremature = false;
    final gestCtrl = TextEditingController();

    final created = await showDialog<AntroPatient>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Tambah Pasien Baru'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nama Lengkap Anak *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: rmCtrl,
                          decoration: const InputDecoration(
                            labelText: 'No. RM (opsional)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: unitCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Unit / Poli',
                            hintText: 'Poli Anak',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: sex,
                          decoration: const InputDecoration(
                            labelText: 'Jenis Kelamin',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items: const [
                            DropdownMenuItem(value: 'L', child: Text('Laki-laki')),
                            DropdownMenuItem(value: 'P', child: Text('Perempuan')),
                          ],
                          onChanged: (v) => setDlg(() => sex = v ?? 'L'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            final picked = await showAppDatePicker(
                              context: ctx,
                              initialDate: birth,
                              firstDate: DateTime(DateTime.now().year - 20, 1, 1),
                              lastDate: DateTime.now(),
                              initialDatePickerMode: DatePickerMode.year,
                            );
                            if (picked != null) setDlg(() => birth = picked);
                          },
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Tgl Lahir',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            child: Text(AgeCalculator.formatDate(birth)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Checkbox(
                        value: isPremature,
                        onChanged: (v) => setDlg(() => isPremature = v ?? false),
                      ),
                      const Text('Prematur (<37 mgg)', style: TextStyle(fontSize: 13)),
                      if (isPremature) ...[
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 95,
                          child: TextField(
                            controller: gestCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Minggu',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: fatherCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'TB Ayah (cm, opsional)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: motherCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'TB Ibu (cm, opsional)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
            FilledButton(
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty) return;
                Navigator.pop(
                  ctx,
                  AntroPatient(
                    id: _uuid.v4(),
                    medicalRecordNo: rmCtrl.text.trim().isEmpty ? null : rmCtrl.text.trim(),
                    name: nameCtrl.text.trim(),
                    sex: sex,
                    birthDate: birth,
                    isPremature: isPremature,
                    gestationalWeeks:
                        isPremature ? int.tryParse(gestCtrl.text.trim()) : null,
                    fatherHeightCm: double.tryParse(fatherCtrl.text.replaceAll(',', '.')),
                    motherHeightCm: double.tryParse(motherCtrl.text.replaceAll(',', '.')),
                    unitOrWard: unitCtrl.text.trim().isEmpty ? null : unitCtrl.text.trim(),
                  ),
                );
              },
              child: const Text('Simpan & Buka'),
            ),
          ],
        ),
      ),
    );

    if (created != null && mounted) {
      await context.read<AntroRepository>().addOrUpdatePatient(created);
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => PatientWorkspaceScreen(patientId: created.id)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<AntroRepository>();
    final allPatients = repo.patients;

    final assessedMap = <String, GrowthAssessment?>{
      for (final p in allPatients) p.id: p.assessLatest(),
    };

    var countStunting = 0;
    var countWasting = 0;
    var countUnderweight = 0;
    var countNormal = 0;
    for (final p in allPatients) {
      final a = assessedMap[p.id];
      if (a == null || a.results.isEmpty) continue;
      if (a.hasStunting) countStunting++;
      if (a.hasWasting) countWasting++;
      if (a.hasUnderweight) countUnderweight++;
      if (!a.indicatesMalnutrition && !a.hasOverweightOrObese) countNormal++;
    }

    final q = _query.trim().toLowerCase();
    final filtered = allPatients.where((p) {
      final matchText = q.isEmpty ||
          p.name.toLowerCase().contains(q) ||
          (p.medicalRecordNo?.toLowerCase().contains(q) ?? false) ||
          (p.unitOrWard?.toLowerCase().contains(q) ?? false);
      return matchText && _matchesFilter(p, assessedMap[p.id]);
    }).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1240),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 5 Kartu KPI Ringkasan Tim Stunting RS
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  _KpiCard(
                    title: 'Total Pasien',
                    value: '${allPatients.length}',
                    color: Colors.blueGrey.shade800,
                    icon: Icons.groups_outlined,
                    onTap: () => setState(() => _filter = RiskFilter.all),
                  ),
                  _KpiCard(
                    title: 'Stunting / Pendek',
                    value: '$countStunting',
                    color: Colors.deepOrange.shade800,
                    icon: Icons.height,
                    onTap: () => setState(() => _filter = RiskFilter.stunting),
                  ),
                  _KpiCard(
                    title: 'Wasting / Gizi Buruk',
                    value: '$countWasting',
                    color: Colors.red.shade700,
                    icon: Icons.warning_amber_rounded,
                    onTap: () => setState(() => _filter = RiskFilter.wasting),
                  ),
                  _KpiCard(
                    title: 'BB Kurang',
                    value: '$countUnderweight',
                    color: Colors.amber.shade800,
                    icon: Icons.monitor_weight_outlined,
                    onTap: () => setState(() => _filter = RiskFilter.underweight),
                  ),
                  _KpiCard(
                    title: 'Gizi Baik / Normal',
                    value: '$countNormal',
                    color: Colors.teal.shade700,
                    icon: Icons.verified_outlined,
                    onTap: () => setState(() => _filter = RiskFilter.normal),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Toolbar Cari, Filter, Aksi, & Ekspor Excel
              Card(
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
                        spacing: 10,
                        runSpacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SizedBox(
                            width: 280,
                            child: TextField(
                              onChanged: (v) => setState(() => _query = v),
                              decoration: const InputDecoration(
                                hintText: 'Cari nama, No. RM, atau Poli...',
                                prefixIcon: Icon(Icons.search),
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          FilledButton.icon(
                            onPressed: _showAddPatientDialog,
                            icon: const Icon(Icons.person_add_alt_1),
                            label: const Text('Tambah Pasien'),
                          ),
                          FilledButton.tonalIcon(
                            onPressed: widget.onOpenQuickCalc,
                            icon: const Icon(Icons.bolt),
                            label: const Text('Hitung Cepat'),
                          ),
                          OutlinedButton.icon(
                            onPressed: widget.onOpenBulky,
                            icon: const Icon(Icons.upload_file),
                            label: const Text('Mode Bulky'),
                          ),
                          FilledButton.icon(
                            onPressed: () => _exportExcel(filtered),
                            style: FilledButton.styleFrom(backgroundColor: Colors.indigo),
                            icon: const Icon(Icons.table_view),
                            label: Text('Tarik Excel (${filtered.length})'),
                          ),
                          if (allPatients.isEmpty)
                            OutlinedButton.icon(
                              onPressed: () => repo.seedDemoData(),
                              icon: const Icon(Icons.auto_awesome),
                              label: const Text('Muat 5 Contoh RS'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: RiskFilter.values
                            .map(
                              (f) => ChoiceChip(
                                label: Text(f.label),
                                selected: _filter == f,
                                onSelected: (_) => setState(() => _filter = f),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Daftar / Tabel Pasien
              Card(
                elevation: 0,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: Colors.grey.shade200),
                ),
                child: filtered.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(36),
                        child: Column(
                          children: [
                            Icon(Icons.folder_open_outlined,
                                size: 48, color: Colors.grey.shade400),
                            const SizedBox(height: 10),
                            const Text(
                              'Belum ada pasien yang sesuai.',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              allPatients.isEmpty
                                  ? 'Klik "Tambah Pasien", "Hitung Cepat", atau "Muat 5 Contoh RS" untuk demo.'
                                  : 'Ubah kata kunci pencarian atau pilih filter "Semua".',
                              style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
                            ),
                          ],
                        ),
                      )
                    : SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          headingRowColor: WidgetStateProperty.all(Colors.teal.shade50),
                          showCheckboxColumn: false,
                          columns: const [
                            DataColumn(label: Text('No. RM')),
                            DataColumn(label: Text('Nama Anak')),
                            DataColumn(label: Text('JK / Usia')),
                            DataColumn(label: Text('Poli / Unit')),
                            DataColumn(label: Text('Tgl Ukur')),
                            DataColumn(label: Text('BB / TB')),
                            DataColumn(label: Text('BBI (kg)')),
                            DataColumn(label: Text('Z TB/U')),
                            DataColumn(label: Text('BB/TB')),
                            DataColumn(label: Text('Status Risiko')),
                            DataColumn(label: Text('Aksi')),
                          ],
                          rows: filtered.map((p) {
                            final m = p.latestMeasurement;
                            final a = assessedMap[p.id];
                            final tbu = a?.byIndicator(GrowthIndicator.lengthHeightForAge);
                            final bbtb = a?.byIndicator(GrowthIndicator.weightForLengthHeight);
                            return DataRow(
                              onSelectChanged: (_) => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => PatientWorkspaceScreen(patientId: p.id),
                                ),
                              ),
                              cells: [
                                DataCell(Text(p.medicalRecordNo ?? '-')),
                                DataCell(
                                  Text(
                                    p.name,
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                ),
                                DataCell(Text(
                                    '${p.sex} • ${a?.age.chronologicalLabel ?? AgeCalculator.calculate(birthDate: p.birthDate, examDate: DateTime.now()).chronologicalLabel}')),
                                DataCell(Text(p.unitOrWard ?? '-')),
                                DataCell(Text(m != null ? AgeCalculator.formatDate(m.examDate) : '-')),
                                DataCell(Text(m == null
                                    ? '-'
                                    : '${m.weightKg?.toStringAsFixed(1) ?? "-"} kg / ${m.heightCm?.toStringAsFixed(1) ?? "-"} cm')),
                                DataCell(Text(a?.idealWeightKg?.toStringAsFixed(1) ?? '-')),
                                DataCell(Text(tbu?.z.zScore.toStringAsFixed(2) ?? '-')),
                                DataCell(Text(bbtb == null
                                    ? '-'
                                    : (a!.outOfRange
                                        ? '${bbtb.z.zScore.toStringAsFixed(0)}%'
                                        : bbtb.z.zScore.toStringAsFixed(2)))),
                                DataCell(
                                  RiskBadge(
                                    label: a?.riskSummaryLabel ?? 'Belum Terukur',
                                    isAlert: (a?.indicatesMalnutrition ?? false) ||
                                        (a?.hasOverweightOrObese ?? false),
                                    isSevere: (a?.hasSevereWasting ?? false) ||
                                        (a?.hasSevereStunting ?? false),
                                  ),
                                ),
                                DataCell(
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: 'Buka Ruang Kerja & Grafik',
                                        icon: const Icon(Icons.open_in_new, size: 18, color: Colors.teal),
                                        onPressed: () => Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) => PatientWorkspaceScreen(patientId: p.id),
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Hapus Pasien',
                                        icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                                        onPressed: () => repo.deletePatient(p.id),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          }).toList(),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  final String title;
  final String value;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;

  const _KpiCard({
    required this.title,
    required this.value,
    required this.color,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 228,
      child: Card(
        elevation: 0,
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: Colors.grey.shade200),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600)),
                      Text(
                        value,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
