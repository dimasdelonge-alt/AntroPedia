import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:antropedia/core/growth_assessment.dart';
import 'package:antropedia/core/nutrition_classifier.dart';
import 'package:antropedia/core/who_growth_data.dart';
import 'package:antropedia/core/zscore_calculator.dart';
import 'package:antropedia/data/antro_repository.dart';
import 'package:antropedia/services/excel_service.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await WhoGrowthData.instance.ensureLoaded();
  });

  group('AntroPedia Clinical Engine Tests', () {
    test('Penilaian WHO 0-5 tahun menghitung Z-score, BBI, Height Age, dan stunting flag', () {
      final birth = DateTime(2025, 11, 1);
      final exam = DateTime(2026, 12, 9); // ~13 bulan
      final res = GrowthAssessment.compute(
        birthDate: birth,
        examDate: exam,
        sex: 'P',
        weightKg: 7.9,
        heightCm: 70.0,
        measuredLying: true,
      );

      final tbu = res.byIndicator(GrowthIndicator.lengthHeightForAge);
      final bbu = res.byIndicator(GrowthIndicator.weightForAge);
      final bbtb = res.byIndicator(GrowthIndicator.weightForLengthHeight);

      expect(tbu, isNotNull);
      expect(bbu, isNotNull);
      expect(bbtb, isNotNull);
      expect(res.hasStunting, isTrue);
      expect(res.idealWeightKg, isNotNull);
      expect(res.idealWeightKg!, greaterThan(7.5));
      expect(res.heightAgeMonths, isNotNull);
    });

    test('Koreksi cara ukur WHO ±0.7 cm aktif bila posisi ukur tidak sesuai usia', () {
      final birth = DateTime(2025, 11, 1);
      final exam = DateTime(2026, 12, 9); // 13 bln (< 24 bln)
      final standing = GrowthAssessment.compute(
        birthDate: birth,
        examDate: exam,
        sex: 'L',
        weightKg: 9.5,
        heightCm: 75.0,
        measuredLying: false, // berdiri padahal <24 bln -> +0.7 cm
      );
      expect(standing.lengthAdjustmentApplied, isTrue);
      expect(standing.effectiveHeightCm, closeTo(75.7, 0.001));

      final olderBirth = DateTime(2023, 1, 1);
      final olderLying = GrowthAssessment.compute(
        birthDate: olderBirth,
        examDate: exam, // > 24 bln
        sex: 'L',
        weightKg: 15.0,
        heightCm: 98.0,
        measuredLying: true, // berbaring padahal >=24 bln -> -0.7 cm
      );
      expect(olderLying.lengthAdjustmentApplied, isTrue);
      expect(olderLying.effectiveHeightCm, closeTo(97.3, 0.001));
    });

    test('Anak > 5 tahun memakai Waterlow BB/TB + WHO 2007 TB/U & IMT/U', () {
      final birth = DateTime(2019, 6, 1);
      final exam = DateTime(2026, 12, 9); // ~7.5 thn
      final res = GrowthAssessment.compute(
        birthDate: birth,
        examDate: exam,
        sex: 'L',
        weightKg: 24.0,
        heightCm: 124.0,
        measuredLying: false,
      );

      expect(res.outOfRange, isTrue);
      expect(res.waterlow, isNotNull);
      expect(res.byIndicator(GrowthIndicator.lengthHeightForAge), isNotNull);
      expect(res.byIndicator(GrowthIndicator.bmiForAge), isNotNull);
      expect(res.byIndicator(GrowthIndicator.weightForLengthHeight)?.status,
          equals(NutritionStatus.normalNutrition));
    });
  });

  group('AntroPedia Excel & Repository Tests', () {
    test('buildBulkTemplateXlsx & parseBulkExcel melakukan round-trip pasien dengan benar', () {
      final templateBytes = ExcelService.buildBulkTemplateXlsx();
      expect(templateBytes.length, greaterThan(1000));

      final parsed = ExcelService.parseBulkExcel(templateBytes);
      expect(parsed.warnings, isEmpty);
      expect(parsed.patients.length, equals(2));
      expect(parsed.patients[0].medicalRecordNo, equals('RM-2026-001'));
      expect(parsed.patients[0].name, equals('Contoh Anak A'));
      expect(parsed.patients[0].measurements.length, equals(1));
      expect(parsed.patients[0].measurements.first.weightKg, closeTo(7.9, 0.01));
      expect(parsed.patients[0].measurements.first.heightCm, closeTo(71.0, 0.01));
    });

    test('exportPatientsToXlsx menghasilkan 2 sheet lengkap (Data_Status_Gizi & Ringkasan_Stunting_Wasting)', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = AntroRepository();
      await repo.init();
      final loggedIn = await repo.login('rskota', 'antropedia2026');
      expect(loggedIn, isTrue);

      await repo.seedDemoData();
      expect(repo.patients.length, equals(5));

      final xlsxBytes = ExcelService.exportPatientsToXlsx(
        repo.patients,
        institutionName: repo.session!.institutionName,
      );
      expect(xlsxBytes.length, greaterThan(2000));

      final decoded = Excel.decodeBytes(xlsxBytes);
      expect(decoded.tables.keys, contains('Data_Status_Gizi'));
      expect(decoded.tables.keys, contains('Ringkasan_Stunting_Wasting'));
      // 1 header + 5 pasien demo = 6 baris
      expect(decoded.tables['Data_Status_Gizi']!.rows.length, equals(6));
    });
  });
}
