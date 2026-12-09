import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../core/age_calculator.dart';
import '../core/zscore_calculator.dart';
import '../data/antro_models.dart';
import '../data/antro_repository.dart';
import '../services/excel_service.dart';
import '../utils/file_downloader.dart';
import 'widgets/assessment_cards.dart';

/// Mode Bulky (Kelompok / Massal): unduh template Excel, unggah file `.xlsx`
/// berisi ratusan pasien sekaligus, analisis otomatis Z-score/Stunting/Wasting/BBI,
/// simpan ke database RS, dan tarik hasilnya ke Excel (`.xlsx`).
class BulkyScreen extends StatefulWidget {
  const BulkyScreen({super.key});

  @override
  State<BulkyScreen> createState() => _BulkyScreenState();
}

class _BulkyScreenState extends State<BulkyScreen> {
  static const _uuid = Uuid();
  List<AntroPatient> _batch = [];
  List<String> _warnings = [];
  bool _busy = false;

  Future<void> _downloadTemplate() async {
    final bytes = ExcelService.buildBulkTemplateXlsx();
    final ok = await downloadBytesFile(bytes, 'Template_Bulky_AntroPedia.xlsx');
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Template_Bulky_AntroPedia.xlsx berhasil diunduh.'
              : 'Unduhan file hanya berjalan di browser web.',
        ),
        backgroundColor: Colors.teal,
      ),
    );
  }

  Future<void> _pickAndImportExcel() async {
    setState(() => _busy = true);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final bytes = result.files.first.bytes;
      if (bytes == null) return;

      final parsed = ExcelService.parseBulkExcel(bytes);
      if (!mounted) return;
      setState(() {
        _batch = parsed.patients;
        _warnings = parsed.warnings;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Berhasil membaca ${parsed.patients.length} pasien dari Excel.'),
          backgroundColor: Colors.teal,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal membaca file Excel: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportBatchToExcel() async {
    if (_batch.isEmpty) return;
    final repo = context.read<AntroRepository>();
    final bytes = ExcelService.exportPatientsToXlsx(
      _batch,
      institutionName: repo.session?.institutionName ?? 'AntroPedia',
    );
    await downloadBytesFile(bytes, 'Hasil_Bulky_Status_Gizi.xlsx');
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Hasil_Bulky_Status_Gizi.xlsx berhasil diunduh.'),
        backgroundColor: Colors.teal,
      ),
    );
  }

  Future<void> _saveBatchToRepo() async {
    if (_batch.isEmpty) return;
    final repo = context.read<AntroRepository>();
    final count = await repo.importPatientsBatch(_batch);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$count pasien berhasil disimpan ke Data RS.'),
        backgroundColor: Colors.teal,
      ),
    );
  }

  Future<void> _showAddRowDialog() async {
    final nameCtrl = TextEditingController();
    final rmCtrl = TextEditingController();
    final wCtrl = TextEditingController();
    final hCtrl = TextEditingController();
    var sex = 'L';
    var birth = DateTime.now().subtract(const Duration(days: 365 * 2));

    final added = await showDialog<AntroPatient>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Tambah Baris Bulky'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: rmCtrl,
                  decoration: const InputDecoration(labelText: 'No. RM (opsional)', isDense: true),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Nama Anak', isDense: true),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: sex,
                  decoration: const InputDecoration(labelText: 'Jenis Kelamin', isDense: true),
                  items: const [
                    DropdownMenuItem(value: 'L', child: Text('Laki-laki')),
                    DropdownMenuItem(value: 'P', child: Text('Perempuan')),
                  ],
                  onChanged: (v) => setDlg(() => sex = v ?? 'L'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: wCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'BB (kg)', isDense: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: hCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'TB (cm)', isDense: true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text('Tgl Lahir'),
                  subtitle: Text(AgeCalculator.formatDate(birth)),
                  trailing: const Icon(Icons.calendar_today, size: 18),
                  onTap: () async {
                    final d = await showDatePicker(
                      context: ctx,
                      initialDate: birth,
                      firstDate: DateTime(DateTime.now().year - 19),
                      lastDate: DateTime.now(),
                    );
                    if (d != null) setDlg(() => birth = d);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
            FilledButton(
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty) return;
                final w = double.tryParse(wCtrl.text.trim().replaceAll(',', '.'));
                final h = double.tryParse(hCtrl.text.trim().replaceAll(',', '.'));
                final now = DateTime.now();
                final age = AgeCalculator.calculate(birthDate: birth, examDate: now);
                Navigator.pop(
                  ctx,
                  AntroPatient(
                    id: _uuid.v4(),
                    medicalRecordNo: rmCtrl.text.trim().isEmpty ? null : rmCtrl.text.trim(),
                    name: nameCtrl.text.trim(),
                    sex: sex,
                    birthDate: birth,
                    measurements: [
                      AntroMeasurement(
                        id: _uuid.v4(),
                        examDate: now,
                        weightKg: w,
                        heightCm: h,
                        measuredLying: age.chronologicalMonths < 24,
                      ),
                    ],
                  ),
                );
              },
              child: const Text('Tambah'),
            ),
          ],
        ),
      ),
    );

    if (added != null && mounted) {
      setState(() => _batch = [added, ..._batch]);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                elevation: 0,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: Colors.grey.shade200),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Mode Kelompok / Massal (Bulky Excel)',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Cocok untuk rekap poli, bangsal, atau data Posyandu/Tim Stunting: unduh template Excel, isi daftar anak, unggah kembali untuk hitung Z-score, BBI, dan status gizi massal, lalu ekspor hasilnya ke Excel.',
                        style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _downloadTemplate,
                            icon: const Icon(Icons.download_outlined),
                            label: const Text('1. Unduh Template Excel (.xlsx)'),
                          ),
                          FilledButton.icon(
                            onPressed: _busy ? null : _pickAndImportExcel,
                            icon: const Icon(Icons.upload_file),
                            label: const Text('2. Unggah Excel (.xlsx)'),
                          ),
                          OutlinedButton.icon(
                            onPressed: _showAddRowDialog,
                            icon: const Icon(Icons.add),
                            label: const Text('Tambah Baris Manual'),
                          ),
                          if (_batch.isNotEmpty) ...[
                            FilledButton.tonalIcon(
                              onPressed: _saveBatchToRepo,
                              icon: const Icon(Icons.save_alt),
                              label: Text('Simpan ke Data RS (${_batch.length})'),
                            ),
                            FilledButton.icon(
                              onPressed: _exportBatchToExcel,
                              style: FilledButton.styleFrom(backgroundColor: Colors.indigo),
                              icon: const Icon(Icons.table_view),
                              label: const Text('Tarik Hasil Analisis (.xlsx)'),
                            ),
                          ],
                        ],
                      ),
                      if (_warnings.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.orange.shade200),
                          ),
                          child: Text(
                            _warnings.join('\n'),
                            style: TextStyle(fontSize: 12, color: Colors.orange.shade900),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Card(
                elevation: 0,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: Colors.grey.shade200),
                ),
                child: _batch.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(40),
                        child: Column(
                          children: [
                            Icon(Icons.table_chart_outlined,
                                size: 48, color: Colors.grey.shade400),
                            const SizedBox(height: 10),
                            const Text(
                              'Belum ada data Bulky dimuat.',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Klik "Unduh Template Excel (.xlsx)" lalu unggah kembali di sini.',
                              style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
                            ),
                          ],
                        ),
                      )
                    : SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          headingRowColor: WidgetStateProperty.all(Colors.teal.shade50),
                          columns: const [
                            DataColumn(label: Text('No. RM')),
                            DataColumn(label: Text('Nama')),
                            DataColumn(label: Text('JK')),
                            DataColumn(label: Text('Usia')),
                            DataColumn(label: Text('BB (kg)')),
                            DataColumn(label: Text('TB (cm)')),
                            DataColumn(label: Text('BBI (kg)')),
                            DataColumn(label: Text('Z BB/U')),
                            DataColumn(label: Text('Z TB/U')),
                            DataColumn(label: Text('BB/TB')),
                            DataColumn(label: Text('Status Risiko')),
                          ],
                          rows: _batch.map((p) {
                            final m = p.latestMeasurement;
                            final a = m != null ? p.assess(m) : null;
                            final bbu = a?.byIndicator(GrowthIndicator.weightForAge);
                            final tbu = a?.byIndicator(GrowthIndicator.lengthHeightForAge);
                            final bbtb = a?.byIndicator(GrowthIndicator.weightForLengthHeight);
                            return DataRow(
                              cells: [
                                DataCell(Text(p.medicalRecordNo ?? '-')),
                                DataCell(Text(p.name,
                                    style: const TextStyle(fontWeight: FontWeight.w600))),
                                DataCell(Text(p.sex)),
                                DataCell(Text(a?.age.chronologicalLabel ?? '-')),
                                DataCell(Text(m?.weightKg?.toStringAsFixed(1) ?? '-')),
                                DataCell(Text(m?.heightCm?.toStringAsFixed(1) ?? '-')),
                                DataCell(Text(a?.idealWeightKg?.toStringAsFixed(1) ?? '-')),
                                DataCell(Text(bbu?.z.zScore.toStringAsFixed(2) ?? '-')),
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
