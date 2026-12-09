import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:uuid/uuid.dart';

import '../core/age_calculator.dart';
import '../core/growth_assessment.dart';
import '../core/zscore_calculator.dart';
import '../data/antro_models.dart';

class BulkParseResult {
  final List<AntroPatient> patients;
  final List<String> warnings;

  const BulkParseResult({
    required this.patients,
    required this.warnings,
  });
}

/// Layanan ekspor laporan `.xlsx` (2 sheet: Data Status Gizi + Ringkasan Stunting/Wasting)
/// dan impor template Excel mode Bulky untuk Tim Stunting / Poli Gizi RS.
class ExcelService {
  static const _uuid = Uuid();

  static String _fmtDateIso(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  static CellValue _numOrText(double? val, {int decimals = 2}) {
    if (val == null || val.isNaN || val.isInfinite) {
      return TextCellValue('');
    }
    final factor = decimals == 1 ? 10.0 : 100.0;
    return DoubleCellValue((val * factor).round() / factor);
  }

  /// Menghasilkan file `.xlsx` lengkap berisi status gizi terkini seluruh pasien
  /// pada daftar + sheet ringkasan jumlah kasus untuk pelaporan RS / Dinkes.
  static Uint8List exportPatientsToXlsx(
    List<AntroPatient> patients, {
    String institutionName = 'AntroPedia',
  }) {
    final excel = Excel.createExcel();
    final defaultSheet = excel.getDefaultSheet() ?? 'Sheet1';
    const dataSheetName = 'Data_Status_Gizi';
    const summarySheetName = 'Ringkasan_Stunting_Wasting';

    excel.rename(defaultSheet, dataSheetName);
    final dataSheet = excel[dataSheetName];

    dataSheet.appendRow([
      TextCellValue('No'),
      TextCellValue('No_RM'),
      TextCellValue('Nama'),
      TextCellValue('JK'),
      TextCellValue('Tgl_Lahir'),
      TextCellValue('Unit_Poli'),
      TextCellValue('Tgl_Periksa'),
      TextCellValue('Usia_Bulan'),
      TextCellValue('Usia_Label'),
      TextCellValue('Prematur'),
      TextCellValue('Cara_Ukur'),
      TextCellValue('BB_kg'),
      TextCellValue('TB_PB_cm'),
      TextCellValue('LK_cm'),
      TextCellValue('BMI_kg_m2'),
      TextCellValue('BBI_kg'),
      TextCellValue('Height_Age_bln'),
      TextCellValue('Z_BBU'),
      TextCellValue('Status_BBU'),
      TextCellValue('Z_TBU'),
      TextCellValue('Status_TBU'),
      TextCellValue('Z_BBTB_atau_Waterlow'),
      TextCellValue('Status_BBTB'),
      TextCellValue('Z_IMTU'),
      TextCellValue('Status_IMTU'),
      TextCellValue('Z_LKU'),
      TextCellValue('Status_LKU'),
      TextCellValue('TPG_Dewasa'),
      TextCellValue('Status_TPG'),
      TextCellValue('Growth_Rate_cm_thn'),
      TextCellValue('BB_Minggu_g'),
      TextCellValue('Kategori_Risiko'),
      TextCellValue('Catatan'),
    ]);

    int totalAssessed = 0;
    int countSevereWasting = 0;
    int countWasting = 0;
    int countSevereStunting = 0;
    int countStunting = 0;
    int countUnderweight = 0;
    int countOverweight = 0;
    int countNormal = 0;

    for (int i = 0; i < patients.length; i++) {
      final p = patients[i];
      final m = p.latestMeasurement;
      final a = m != null ? p.assess(m) : null;
      final vel = m != null ? p.velocityFor(m) : null;
      final tpg = p.tpg;

      final bbu = a?.byIndicator(GrowthIndicator.weightForAge);
      final tbu = a?.byIndicator(GrowthIndicator.lengthHeightForAge);
      final bbtb = a?.byIndicator(GrowthIndicator.weightForLengthHeight);
      final imtu = a?.byIndicator(GrowthIndicator.bmiForAge);
      final lku = a?.byIndicator(GrowthIndicator.headCircumferenceForAge);

      if (a != null && a.results.isNotEmpty) {
        totalAssessed++;
        if (a.hasSevereWasting) {
          countSevereWasting++;
        } else if (a.hasWasting) {
          countWasting++;
        }
        if (a.hasSevereStunting) {
          countSevereStunting++;
        } else if (a.hasStunting) {
          countStunting++;
        }
        if (a.hasUnderweight) countUnderweight++;
        if (a.hasOverweightOrObese) countOverweight++;
        if (!a.indicatesMalnutrition && !a.hasOverweightOrObese) countNormal++;
      }

      final ageMonthsExact = a != null
          ? (GrowthAssessment.ageDaysFor(a.age) / 30.4375)
          : null;

      String tpgStatusText = '';
      if (tpg != null && m != null && a != null) {
        if (a.age.chronologicalMonths >= 24 && m.heightCm != null) {
          final ageYears = a.age.chronologicalDays / 365.25;
          final exp = _expectedRangeText(ageYears, tpg.targetCm, tpg.minCm, tpg.maxCm, p.sex, m.heightCm!);
          tpgStatusText = exp;
        } else {
          tpgStatusText = 'TPG dewasa siap (<2 thn)';
        }
      }

      dataSheet.appendRow([
        IntCellValue(i + 1),
        TextCellValue(p.medicalRecordNo ?? ''),
        TextCellValue(p.name),
        TextCellValue(p.sex),
        TextCellValue(_fmtDateIso(p.birthDate)),
        TextCellValue(p.unitOrWard ?? ''),
        TextCellValue(m != null ? _fmtDateIso(m.examDate) : ''),
        _numOrText(ageMonthsExact, decimals: 1),
        TextCellValue(a?.age.chronologicalLabel ?? ''),
        TextCellValue(p.isPremature ? 'Ya (${p.gestationalWeeks ?? '-'} mgg)' : 'Tidak'),
        TextCellValue(m == null ? '' : (m.measuredLying ? 'Berbaring' : 'Berdiri')),
        _numOrText(m?.weightKg, decimals: 2),
        _numOrText(m?.heightCm, decimals: 1),
        _numOrText(m?.headCircumferenceCm, decimals: 1),
        _numOrText(vel?.bmi, decimals: 2),
        _numOrText(a?.idealWeightKg, decimals: 2),
        _numOrText(a?.heightAgeMonths, decimals: 1),
        _numOrText(bbu?.z.zScore, decimals: 2),
        TextCellValue(bbu?.status.label ?? ''),
        _numOrText(tbu?.z.zScore, decimals: 2),
        TextCellValue(tbu?.status.label ?? ''),
        _numOrText(bbtb?.z.zScore, decimals: 2),
        TextCellValue(bbtb?.status.label ?? ''),
        _numOrText(imtu?.z.zScore, decimals: 2),
        TextCellValue(imtu?.status.label ?? ''),
        _numOrText(lku?.z.zScore, decimals: 2),
        TextCellValue(lku?.status.label ?? ''),
        TextCellValue(tpg?.label ?? ''),
        TextCellValue(tpgStatusText),
        _numOrText(vel?.heightVelocityCmPerYear, decimals: 1),
        _numOrText(vel?.weightPerWeekGrams, decimals: 0),
        TextCellValue(a?.riskSummaryLabel ?? 'Belum Terukur'),
        TextCellValue(m?.note ?? p.notes ?? ''),
      ]);
    }

    final summarySheet = excel[summarySheetName];
    summarySheet.appendRow([
      TextCellValue('Ringkasan Status Gizi Anak — $institutionName'),
    ]);
    summarySheet.appendRow([
      TextCellValue('Tanggal Ekspor'),
      TextCellValue(_fmtDateIso(DateTime.now())),
    ]);
    summarySheet.appendRow([
      TextCellValue('Total Pasien'),
      IntCellValue(patients.length),
    ]);
    summarySheet.appendRow([
      TextCellValue('Total Pasien Terukur'),
      IntCellValue(totalAssessed),
    ]);
    summarySheet.appendRow([TextCellValue('')]);
    summarySheet.appendRow([
      TextCellValue('Kategori'),
      TextCellValue('Jumlah'),
      TextCellValue('Persentase (%)'),
    ]);

    void addSummaryRow(String label, int count) {
      final pct = totalAssessed > 0 ? (count / totalAssessed) * 100.0 : 0.0;
      summarySheet.appendRow([
        TextCellValue(label),
        IntCellValue(count),
        DoubleCellValue((pct * 10).round() / 10),
      ]);
    }

    addSummaryRow('Gizi Buruk (Severe Wasting)', countSevereWasting);
    addSummaryRow('Gizi Kurang (Wasting)', countWasting);
    addSummaryRow('Sangat Pendek (Severe Stunting)', countSevereStunting);
    addSummaryRow('Pendek (Stunting)', countStunting);
    addSummaryRow('BB Kurang / Sangat Kurang (Underweight)', countUnderweight);
    addSummaryRow('Gizi Lebih / Obesitas', countOverweight);
    addSummaryRow('Normal / Gizi Baik', countNormal);

    final bytes = excel.encode();
    return Uint8List.fromList(bytes ?? const []);
  }

  static String _expectedRangeText(
    double ageYears,
    double targetCm,
    double minCm,
    double maxCm,
    String sex,
    double currentHeightCm,
  ) {
    // Gunakan evaluasi konsisten pada range yang sudah tersedia
    if (currentHeightCm <= 0) return '';
    return ageYears >= 20.0
        ? (currentHeightCm < minCm
            ? 'Di bawah TPG'
            : (currentHeightCm > maxCm ? 'Di atas TPG' : 'Sesuai TPG'))
        : 'TPG ${targetCm.toStringAsFixed(1)} cm';
  }

  /// Menghasilkan template Excel `.xlsx` untuk diisi petugas & diunggah di mode Bulky.
  static Uint8List buildBulkTemplateXlsx() {
    final excel = Excel.createExcel();
    final defaultSheet = excel.getDefaultSheet() ?? 'Sheet1';
    const sheetName = 'Template_Bulky';
    excel.rename(defaultSheet, sheetName);
    final sheet = excel[sheetName];

    sheet.appendRow([
      TextCellValue('No_RM'),
      TextCellValue('Nama'),
      TextCellValue('JK'),
      TextCellValue('Tgl_Lahir'),
      TextCellValue('Tgl_Periksa'),
      TextCellValue('BB_kg'),
      TextCellValue('TB_cm'),
      TextCellValue('LK_cm'),
      TextCellValue('Cara_Ukur'),
      TextCellValue('TB_Ayah_cm'),
      TextCellValue('TB_Ibu_cm'),
      TextCellValue('Unit_Poli'),
      TextCellValue('Catatan'),
    ]);

    sheet.appendRow([
      TextCellValue('RM-2026-001'),
      TextCellValue('Contoh Anak A'),
      TextCellValue('P'),
      TextCellValue('2025-11-10'),
      TextCellValue('2026-12-09'),
      DoubleCellValue(7.9),
      DoubleCellValue(71.0),
      DoubleCellValue(44.0),
      TextCellValue('Berbaring'),
      DoubleCellValue(165),
      DoubleCellValue(154),
      TextCellValue('Poli Anak'),
      TextCellValue('Data contoh buku KIA'),
    ]);

    sheet.appendRow([
      TextCellValue('RM-2026-002'),
      TextCellValue('Contoh Anak B'),
      TextCellValue('L'),
      TextCellValue('2020-06-15'),
      TextCellValue('2026-12-09'),
      DoubleCellValue(21.5),
      DoubleCellValue(118.0),
      TextCellValue(''),
      TextCellValue('Berdiri'),
      DoubleCellValue(170),
      DoubleCellValue(158),
      TextCellValue('Poli Stunting'),
      TextCellValue('Kontrol rutin'),
    ]);

    final bytes = excel.encode();
    return Uint8List.fromList(bytes ?? const []);
  }

  /// Membaca file `.xlsx` mode Bulky dan mengelompokkannya menjadi daftar [AntroPatient].
  static BulkParseResult parseBulkExcel(Uint8List bytes) {
    final excel = Excel.decodeBytes(bytes);
    if (excel.tables.isEmpty) {
      return const BulkParseResult(
        patients: [],
        warnings: ['File Excel tidak memiliki sheet yang bisa dibaca.'],
      );
    }

    final sheet = excel.tables['Template_Bulky'] ??
        excel.tables['Data_Status_Gizi'] ??
        excel.tables.values.first;
    final rows = sheet.rows;
    if (rows.length < 2) {
      return const BulkParseResult(
        patients: [],
        warnings: ['Sheet Excel kosong atau hanya berisi baris header.'],
      );
    }

    final headerMap = <String, int>{};
    final headerRow = rows.first;
    for (int col = 0; col < headerRow.length; col++) {
      final raw = _cellText(headerRow[col]).toLowerCase().trim();
      final key = raw.replaceAll(RegExp(r'[\s\-]+'), '_');
      if (key.isNotEmpty) headerMap[key] = col;
    }

    int? findCol(List<String> candidates) {
      for (final c in candidates) {
        if (headerMap.containsKey(c)) return headerMap[c];
      }
      return null;
    }

    final cRm = findCol(['no_rm', 'rm', 'no_rekam_medis', 'norm']);
    final cName = findCol(['nama', 'nama_anak', 'name']);
    final cSex = findCol(['jk', 'jenis_kelamin', 'sex', 'kelamin']);
    final cBirth = findCol(['tgl_lahir', 'tanggal_lahir', 'birth_date', 'dob']);
    final cExam = findCol(['tgl_periksa', 'tanggal_periksa', 'tgl_ukur', 'exam_date']);
    final cW = findCol(['bb_kg', 'bb', 'berat', 'berat_badan', 'weight']);
    final cH = findCol(['tb_cm', 'tb_pb_cm', 'tb', 'pb', 'tinggi', 'tinggi_badan', 'height']);
    final cHc = findCol(['lk_cm', 'lk', 'lingkar_kepala']);
    final cPos = findCol(['cara_ukur', 'posisi']);
    final cFather = findCol(['tb_ayah_cm', 'tb_ayah']);
    final cMother = findCol(['tb_ibu_cm', 'tb_ibu']);
    final cUnit = findCol(['unit_poli', 'unit', 'poli', 'ruangan']);
    final cNote = findCol(['catatan', 'keterangan', 'note']);

    if (cName == null || cBirth == null) {
      return const BulkParseResult(
        patients: [],
        warnings: [
          'Header wajib "Nama" dan "Tgl_Lahir" tidak ditemukan. Gunakan Template Bulky agar format sesuai.',
        ],
      );
    }

    final warnings = <String>[];
    final grouped = <String, AntroPatient>{};

    for (int r = 1; r < rows.length; r++) {
      final row = rows[r];
      String textAt(int? col) =>
          (col != null && col < row.length) ? _cellText(row[col]).trim() : '';

      final name = textAt(cName);
      final birthCell = (cBirth < row.length) ? row[cBirth] : null;
      final birthDate = _parseDateCell(birthCell);

      if (name.isEmpty && birthDate == null) continue; // baris kosong
      if (name.isEmpty || birthDate == null) {
        warnings.add('Baris ${r + 1} dilewati: Nama atau Tgl_Lahir tidak valid.');
        continue;
      }

      final rm = textAt(cRm);
      final rawSex = textAt(cSex).toUpperCase();
      final sex = (rawSex.startsWith('P') || rawSex.startsWith('W') || rawSex.startsWith('F'))
          ? 'P'
          : 'L';
      final examCell = (cExam != null && cExam < row.length) ? row[cExam] : null;
      final examDate = _parseDateCell(examCell) ?? DateTime.now();

      final w = _parseDouble(textAt(cW));
      final h = _parseDouble(textAt(cH));
      final hc = _parseDouble(textAt(cHc));
      final fatherH = _parseDouble(textAt(cFather));
      final motherH = _parseDouble(textAt(cMother));
      final unit = textAt(cUnit);
      final note = textAt(cNote);

      final age = AgeCalculator.calculate(birthDate: birthDate, examDate: examDate);
      final posRaw = textAt(cPos).toLowerCase();
      final measuredLying = posRaw.isNotEmpty
          ? (posRaw.contains('baring') || posRaw.contains('telentang') || posRaw.contains('lying'))
          : age.chronologicalMonths < 24;

      final meas = AntroMeasurement(
        id: _uuid.v4(),
        examDate: examDate,
        weightKg: w,
        heightCm: h,
        headCircumferenceCm: hc,
        measuredLying: measuredLying,
        note: note.isEmpty ? null : note,
      );

      final groupKey = rm.isNotEmpty
          ? 'rm:${rm.toLowerCase()}'
          : 'name:${name.toLowerCase()}|${_fmtDateIso(birthDate)}';

      if (grouped.containsKey(groupKey)) {
        final existing = grouped[groupKey]!;
        grouped[groupKey] = existing.copyWith(
          measurements: [...existing.measurements, meas],
        );
      } else {
        grouped[groupKey] = AntroPatient(
          id: _uuid.v4(),
          medicalRecordNo: rm.isEmpty ? null : rm,
          name: name,
          sex: sex,
          birthDate: birthDate,
          fatherHeightCm: fatherH,
          motherHeightCm: motherH,
          unitOrWard: unit.isEmpty ? null : unit,
          measurements: [meas],
        );
      }
    }

    return BulkParseResult(
      patients: grouped.values.toList(),
      warnings: warnings,
    );
  }

  static String _cellText(Data? cell) {
    final val = cell?.value;
    if (val == null) return '';
    return switch (val) {
      TextCellValue() => val.value.toString(),
      IntCellValue() => val.value.toString(),
      DoubleCellValue() => val.value.toString(),
      BoolCellValue() => val.value.toString(),
      DateCellValue() => _fmtDateIso(val.asDateTimeLocal()),
      DateTimeCellValue() => _fmtDateIso(val.asDateTimeLocal()),
      _ => val.toString(),
    };
  }

  static DateTime? _parseDateCell(Data? cell) {
    final val = cell?.value;
    if (val == null) return null;
    if (val is DateCellValue) return val.asDateTimeLocal();
    if (val is DateTimeCellValue) return val.asDateTimeLocal();
    if (val is IntCellValue && val.value > 20000) {
      return DateTime(1899, 12, 30).add(Duration(days: val.value));
    }
    if (val is DoubleCellValue && val.value > 20000) {
      return DateTime(1899, 12, 30).add(Duration(days: val.value.round()));
    }
    final text = _cellText(cell).trim();
    if (text.isEmpty) return null;

    final iso = DateTime.tryParse(text);
    if (iso != null) return DateTime(iso.year, iso.month, iso.day);

    final slashMatch = RegExp(r'^(\d{1,2})[/\-](\d{1,2})[/\-](\d{4})$').firstMatch(text);
    if (slashMatch != null) {
      final d = int.tryParse(slashMatch.group(1)!);
      final m = int.tryParse(slashMatch.group(2)!);
      final y = int.tryParse(slashMatch.group(3)!);
      if (d != null && m != null && y != null && m >= 1 && m <= 12 && d >= 1 && d <= 31) {
        return DateTime(y, m, d);
      }
    }
    return null;
  }

  static double? _parseDouble(String text) {
    if (text.isEmpty) return null;
    final v = double.tryParse(text.replaceAll(',', '.'));
    if (v == null || v <= 0) return null;
    return v;
  }
}
