import 'age_calculator.dart';
import 'cdc_growth_data.dart';
import 'nutrition_classifier.dart';
import 'waterlow_calculator.dart';
import 'who_growth_data.dart';
import 'zscore_calculator.dart';

/// Satu hasil indikator pertumbuhan: nilai terukur + Z-score + status.
class GrowthIndicatorResult {
  final GrowthIndicator indicator;

  /// Nilai pengukuran asli (kg / cm / IMT).
  final double value;

  final ZScoreResult z;
  final NutritionStatus status;

  /// Posisi sumbu-x kurva: hari (untuk *-menurut-umur) atau cm (BB/TB).
  final double chartX;

  const GrowthIndicatorResult({
    required this.indicator,
    required this.value,
    required this.z,
    required this.status,
    required this.chartX,
  });
}

/// Penilaian pertumbuhan antropometri anak berbasis WHO Child Growth Standards (2006),
/// WHO Growth Reference (2007), Permenkes No. 2 Tahun 2020, & Waterlow CDC 2000 (>5 thn).
class GrowthAssessment {
  final AgeResult age;
  final List<GrowthIndicatorResult> results;

  /// true bila usia kronologis melewati rentang WHO 0-5 tahun (60 bulan).
  final bool outOfRange;

  /// Detail perhitungan Waterlow untuk anak > 5 tahun.
  final WaterlowResult? waterlow;

  /// Berat badan ideal (kg) pada PB/TB atau Height Age anak.
  final double? idealWeightKg;

  /// Usia tinggi (bulan) berdasarkan median TB/U WHO atau CDC 2000.
  final double? heightAgeMonths;

  /// true bila koreksi WHO +-0.7 cm diterapkan karena posisi ukur berbeda dari standar usia.
  final bool lengthAdjustmentApplied;

  /// Tinggi badan efektif setelah koreksi +-0.7 cm (bila berlaku).
  final double? effectiveHeightCm;

  /// Tinggi badan mentah yang diinput pemeriksa.
  final double? rawHeightCm;

  const GrowthAssessment({
    required this.age,
    required this.results,
    required this.outOfRange,
    this.waterlow,
    this.idealWeightKg,
    this.heightAgeMonths,
    this.lengthAdjustmentApplied = false,
    this.effectiveHeightCm,
    this.rawHeightCm,
  });

  GrowthIndicatorResult? byIndicator(GrowthIndicator indicator) {
    for (final r in results) {
      if (r.indicator == indicator) return r;
    }
    return null;
  }

  bool get hasSevereStunting =>
      byIndicator(GrowthIndicator.lengthHeightForAge)?.status ==
      NutritionStatus.severeStunting;

  bool get hasStunting {
    final s = byIndicator(GrowthIndicator.lengthHeightForAge)?.status;
    return s == NutritionStatus.stunting || s == NutritionStatus.severeStunting;
  }

  bool get hasSevereWasting {
    final bbTb = byIndicator(GrowthIndicator.weightForLengthHeight)?.status;
    final imt = byIndicator(GrowthIndicator.bmiForAge)?.status;
    return bbTb == NutritionStatus.severeWasting ||
        imt == NutritionStatus.severeWasting;
  }

  bool get hasWasting {
    final bbTb = byIndicator(GrowthIndicator.weightForLengthHeight)?.status;
    final imt = byIndicator(GrowthIndicator.bmiForAge)?.status;
    return bbTb == NutritionStatus.wasting ||
        bbTb == NutritionStatus.severeWasting ||
        imt == NutritionStatus.wasting ||
        imt == NutritionStatus.severeWasting;
  }

  bool get hasUnderweight {
    final s = byIndicator(GrowthIndicator.weightForAge)?.status;
    return s == NutritionStatus.underweight ||
        s == NutritionStatus.severeUnderweight;
  }

  bool get hasOverweightOrObese {
    final bbTb = byIndicator(GrowthIndicator.weightForLengthHeight)?.status;
    final imt = byIndicator(GrowthIndicator.bmiForAge)?.status;
    return bbTb == NutritionStatus.overweight ||
        bbTb == NutritionStatus.obese ||
        imt == NutritionStatus.overweight ||
        imt == NutritionStatus.obese;
  }

  bool get indicatesMalnutrition =>
      hasStunting || hasWasting || hasUnderweight;

  /// Ringkasan singkat kategori risiko gizi untuk tabel & filter Tim Stunting RS.
  String get riskSummaryLabel {
    final flags = <String>[];
    if (hasSevereWasting) {
      flags.add('Gizi Buruk');
    } else if (hasWasting) {
      flags.add('Wasting');
    }
    if (hasSevereStunting) {
      flags.add('Sangat Pendek');
    } else if (hasStunting) {
      flags.add('Stunting');
    }
    if (hasUnderweight && !hasSevereWasting && !hasWasting) {
      flags.add('BB Kurang');
    }
    if (hasOverweightOrObese && flags.isEmpty) {
      final imt = byIndicator(GrowthIndicator.bmiForAge)?.status;
      final bbtb = byIndicator(GrowthIndicator.weightForLengthHeight)?.status;
      if (imt == NutritionStatus.obese || bbtb == NutritionStatus.obese) {
        flags.add('Obesitas');
      } else {
        flags.add('Gizi Lebih');
      }
    }
    if (flags.isEmpty) {
      return results.isEmpty ? 'Belum Terukur' : 'Normal / Gizi Baik';
    }
    return flags.join(' + ');
  }

  /// Usia (hari) yang dipakai untuk Z-score: koreksi prematur bila berlaku (<24 bln).
  static double ageDaysFor(AgeResult age) =>
      (age.correctionApplied ? age.correctedDays : age.chronologicalDays)
          .toDouble();

  /// Hitung penilaian antropometri lengkap dari nilai mentah pengukuran.
  static GrowthAssessment compute({
    required DateTime birthDate,
    required DateTime examDate,
    int? gestationalWeeks,
    required String sex,
    double? weightKg,
    double? heightCm,
    double? headCircumferenceCm,
    required bool measuredLying,
  }) {
    final age = AgeCalculator.calculate(
      birthDate: birthDate,
      examDate: examDate,
      gestationalWeeks: gestationalWeeks,
    );
    final ageDays = ageDaysFor(age);
    final who = WhoGrowthData.instance;
    final results = <GrowthIndicatorResult>[];
    WaterlowResult? waterlowResult;

    // Koreksi cara ukur standar WHO:
    // - < 24 bln diukur berdiri -> +0.7 cm untuk konversi ke panjang badan (PB)
    // - >= 24 bln diukur berbaring -> -0.7 cm untuk konversi ke tinggi badan (TB)
    double? effectiveHeight = heightCm;
    bool lengthAdjusted = false;
    bool effectiveLying = measuredLying;
    if (heightCm != null && heightCm > 0) {
      if (age.chronologicalMonths < 24 && !measuredLying) {
        effectiveHeight = heightCm + 0.7;
        lengthAdjusted = true;
        effectiveLying = true;
      } else if (age.chronologicalMonths >= 24 && measuredLying) {
        effectiveHeight = (heightCm - 0.7).clamp(30.0, 250.0);
        lengthAdjusted = true;
        effectiveLying = false;
      }
    }

    void addAge(GrowthIndicator ind, double? value) {
      if (value == null || value <= 0) return;
      final z = who.zscoreForAge(
        indicator: ind,
        sex: sex,
        value: value,
        ageDays: ageDays,
      );
      if (z == null) return;
      results.add(GrowthIndicatorResult(
        indicator: ind,
        value: value,
        z: z,
        status: NutritionClassifier.classify(
          ind,
          z.zScore,
          ageMonths: age.chronologicalMonths,
        ),
        chartX: ageDays,
      ));
    }

    addAge(GrowthIndicator.weightForAge, weightKg);
    addAge(GrowthIndicator.lengthHeightForAge, effectiveHeight);

    double? idealWeight;
    double? heightAgeMo;

    if (effectiveHeight != null && effectiveHeight > 0) {
      if (age.chronologicalMonths <= 60) {
        heightAgeMo = who.heightAgeMonths(
          sex: sex,
          lengthHeightCm: effectiveHeight,
        );
        idealWeight = who.medianWeightForLength(
          sex: sex,
          lengthHeightCm: effectiveHeight,
          measuredLying: effectiveLying,
        );
      }
    }

    if (weightKg != null && weightKg > 0 && effectiveHeight != null && effectiveHeight > 0) {
      if (age.chronologicalMonths > 60) {
        waterlowResult = WaterlowCalculator.calculate(
          weightKg: weightKg,
          heightCm: effectiveHeight,
          sex: sex,
          ageMonths: age.chronologicalMonths,
        );
        idealWeight ??= waterlowResult.idealWeightKg;
        heightAgeMo ??= waterlowResult.heightAgeMonths;
        results.add(GrowthIndicatorResult(
          indicator: GrowthIndicator.weightForLengthHeight,
          value: weightKg,
          z: ZScoreResult(
            indicator: GrowthIndicator.weightForLengthHeight,
            zScore: waterlowResult.percentage,
            percentile: 50.0,
            median: waterlowResult.idealWeightKg,
          ),
          status: waterlowResult.status,
          chartX: effectiveHeight,
        ));
      } else {
        final z = who.zscoreWeightForLength(
          sex: sex,
          weightKg: weightKg,
          lengthHeightCm: effectiveHeight,
          measuredLying: effectiveLying,
        );
        if (z != null) {
          idealWeight ??= z.median;
          results.add(GrowthIndicatorResult(
            indicator: GrowthIndicator.weightForLengthHeight,
            value: weightKg,
            z: z,
            status: NutritionClassifier.classify(
              GrowthIndicator.weightForLengthHeight,
              z.zScore,
              ageMonths: age.chronologicalMonths,
            ),
            chartX: effectiveHeight,
          ));
        }
      }

      final bmi = weightKg / ((effectiveHeight / 100) * (effectiveHeight / 100));
      addAge(GrowthIndicator.bmiForAge, bmi);
    }

    // Fallback BBI / Height Age bila > 60 bln namun hanya TB yang diisi (atau WHO <120cm tidak tersedia)
    if (effectiveHeight != null &&
        effectiveHeight > 0 &&
        (idealWeight == null || heightAgeMo == null) &&
        age.chronologicalMonths >= 24) {
      final wFallback = WaterlowCalculator.calculate(
        weightKg: weightKg ?? 10.0,
        heightCm: effectiveHeight,
        sex: sex,
        ageMonths: age.chronologicalMonths,
      );
      idealWeight ??= wFallback.idealWeightKg;
      heightAgeMo ??= _cdcHeightAgeMonths(sex: sex, heightCm: effectiveHeight);
    }

    addAge(GrowthIndicator.headCircumferenceForAge, headCircumferenceCm);

    return GrowthAssessment(
      age: age,
      results: results,
      outOfRange: age.chronologicalMonths > 60,
      waterlow: waterlowResult,
      idealWeightKg: idealWeight,
      heightAgeMonths: heightAgeMo,
      lengthAdjustmentApplied: lengthAdjusted,
      effectiveHeightCm: effectiveHeight,
      rawHeightCm: heightCm,
    );
  }

  static double _cdcHeightAgeMonths({
    required String sex,
    required double heightCm,
  }) {
    final table =
        sex.toUpperCase() == 'L' ? CdcGrowthData.statureBoys : CdcGrowthData.statureGirls;
    if (heightCm <= table.first.value) return table.first.key;
    if (heightCm >= table.last.value) return table.last.key;
    for (int i = 0; i < table.length - 1; i++) {
      final p1 = table[i];
      final p2 = table[i + 1];
      if (heightCm >= p1.value && heightCm <= p2.value) {
        final t = (heightCm - p1.value) / (p2.value - p1.value);
        return p1.key + t * (p2.key - p1.key);
      }
    }
    return table.last.key;
  }
}
