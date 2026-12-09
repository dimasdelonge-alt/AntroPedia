import '../core/cdc_calculator.dart';
import '../core/growth_assessment.dart';

/// Satu entri pengukuran antropometri anak pada tanggal pemeriksaan tertentu.
class AntroMeasurement {
  final String id;
  final DateTime examDate;
  final double? weightKg;
  final double? heightCm;
  final double? headCircumferenceCm;
  final bool measuredLying;
  final double? boneAgeYears;
  final String? note;

  const AntroMeasurement({
    required this.id,
    required this.examDate,
    this.weightKg,
    this.heightCm,
    this.headCircumferenceCm,
    this.measuredLying = false,
    this.boneAgeYears,
    this.note,
  });

  AntroMeasurement copyWith({
    String? id,
    DateTime? examDate,
    double? weightKg,
    double? heightCm,
    double? headCircumferenceCm,
    bool? measuredLying,
    double? boneAgeYears,
    String? note,
    bool clearNote = false,
    bool clearBoneAge = false,
  }) {
    return AntroMeasurement(
      id: id ?? this.id,
      examDate: examDate ?? this.examDate,
      weightKg: weightKg ?? this.weightKg,
      heightCm: heightCm ?? this.heightCm,
      headCircumferenceCm: headCircumferenceCm ?? this.headCircumferenceCm,
      measuredLying: measuredLying ?? this.measuredLying,
      boneAgeYears: clearBoneAge ? null : (boneAgeYears ?? this.boneAgeYears),
      note: clearNote ? null : (note ?? this.note),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'examDate': examDate.toIso8601String(),
        'weightKg': weightKg,
        'heightCm': heightCm,
        'headCircumferenceCm': headCircumferenceCm,
        'measuredLying': measuredLying,
        'boneAgeYears': boneAgeYears,
        'note': note,
      };

  factory AntroMeasurement.fromJson(Map<String, dynamic> json) {
    return AntroMeasurement(
      id: json['id'] as String,
      examDate: DateTime.parse(json['examDate'] as String),
      weightKg: (json['weightKg'] as num?)?.toDouble(),
      heightCm: (json['heightCm'] as num?)?.toDouble(),
      headCircumferenceCm: (json['headCircumferenceCm'] as num?)?.toDouble(),
      measuredLying: (json['measuredLying'] as bool?) ?? false,
      boneAgeYears: (json['boneAgeYears'] as num?)?.toDouble(),
      note: json['note'] as String?,
    );
  }
}

/// Data pasien anak beserta riwayat pengukuran antropometri serialnya.
class AntroPatient {
  final String id;
  final String? medicalRecordNo;
  final String name;
  final String sex; // 'L' | 'P'
  final DateTime birthDate;
  final bool isPremature;
  final int? gestationalWeeks;
  final double? fatherHeightCm;
  final double? motherHeightCm;
  final String? unitOrWard;
  final String? notes;
  final List<AntroMeasurement> measurements;

  const AntroPatient({
    required this.id,
    this.medicalRecordNo,
    required this.name,
    required this.sex,
    required this.birthDate,
    this.isPremature = false,
    this.gestationalWeeks,
    this.fatherHeightCm,
    this.motherHeightCm,
    this.unitOrWard,
    this.notes,
    this.measurements = const [],
  });

  List<AntroMeasurement> get sortedMeasurements {
    final list = List<AntroMeasurement>.from(measurements);
    list.sort((a, b) => a.examDate.compareTo(b.examDate));
    return list;
  }

  AntroMeasurement? get latestMeasurement {
    final sorted = sortedMeasurements;
    return sorted.isEmpty ? null : sorted.last;
  }

  TpgResult? get tpg => CdcCalculator.calculateTPG(
        fatherHeightCm: fatherHeightCm,
        motherHeightCm: motherHeightCm,
        sex: sex,
      );

  GrowthAssessment assess(AntroMeasurement m) => GrowthAssessment.compute(
        birthDate: birthDate,
        examDate: m.examDate,
        gestationalWeeks: isPremature ? gestationalWeeks : null,
        sex: sex,
        weightKg: m.weightKg,
        heightCm: m.heightCm,
        headCircumferenceCm: m.headCircumferenceCm,
        measuredLying: m.measuredLying,
      );

  GrowthAssessment? assessLatest() {
    final latest = latestMeasurement;
    if (latest == null) return null;
    return assess(latest);
  }

  GrowthVelocityMetrics? velocityFor(AntroMeasurement target) {
    final sorted = sortedMeasurements;
    final simple = sorted
        .map((m) => (
              date: m.examDate,
              weightKg: m.weightKg,
              heightCm: m.heightCm,
            ))
        .toList();
    return CdcCalculator.calculateVelocityMetrics(
      currentDate: target.examDate,
      currentWeightKg: target.weightKg,
      currentHeightCm: target.heightCm,
      history: simple,
    );
  }

  GrowthVelocityMetrics? get latestVelocity {
    final latest = latestMeasurement;
    if (latest == null) return null;
    return velocityFor(latest);
  }

  AntroPatient copyWith({
    String? id,
    String? medicalRecordNo,
    String? name,
    String? sex,
    DateTime? birthDate,
    bool? isPremature,
    int? gestationalWeeks,
    double? fatherHeightCm,
    double? motherHeightCm,
    String? unitOrWard,
    String? notes,
    List<AntroMeasurement>? measurements,
  }) {
    return AntroPatient(
      id: id ?? this.id,
      medicalRecordNo: medicalRecordNo ?? this.medicalRecordNo,
      name: name ?? this.name,
      sex: sex ?? this.sex,
      birthDate: birthDate ?? this.birthDate,
      isPremature: isPremature ?? this.isPremature,
      gestationalWeeks: gestationalWeeks ?? this.gestationalWeeks,
      fatherHeightCm: fatherHeightCm ?? this.fatherHeightCm,
      motherHeightCm: motherHeightCm ?? this.motherHeightCm,
      unitOrWard: unitOrWard ?? this.unitOrWard,
      notes: notes ?? this.notes,
      measurements: measurements ?? this.measurements,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'medicalRecordNo': medicalRecordNo,
        'name': name,
        'sex': sex,
        'birthDate': birthDate.toIso8601String(),
        'isPremature': isPremature,
        'gestationalWeeks': gestationalWeeks,
        'fatherHeightCm': fatherHeightCm,
        'motherHeightCm': motherHeightCm,
        'unitOrWard': unitOrWard,
        'notes': notes,
        'measurements': measurements.map((m) => m.toJson()).toList(),
      };

  factory AntroPatient.fromJson(Map<String, dynamic> json) {
    final rawList = (json['measurements'] as List?) ?? const [];
    return AntroPatient(
      id: json['id'] as String,
      medicalRecordNo: json['medicalRecordNo'] as String?,
      name: json['name'] as String,
      sex: json['sex'] as String,
      birthDate: DateTime.parse(json['birthDate'] as String),
      isPremature: (json['isPremature'] as bool?) ?? false,
      gestationalWeeks: json['gestationalWeeks'] as int?,
      fatherHeightCm: (json['fatherHeightCm'] as num?)?.toDouble(),
      motherHeightCm: (json['motherHeightCm'] as num?)?.toDouble(),
      unitOrWard: json['unitOrWard'] as String?,
      notes: json['notes'] as String?,
      measurements: rawList
          .map((e) => AntroMeasurement.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}

/// Sesi login instansi / dokter.
class InstitutionSession {
  final String username;
  final String institutionName;
  final String displayRole;
  final String planLabel;

  const InstitutionSession({
    required this.username,
    required this.institutionName,
    required this.displayRole,
    required this.planLabel,
  });

  Map<String, dynamic> toJson() => {
        'username': username,
        'institutionName': institutionName,
        'displayRole': displayRole,
        'planLabel': planLabel,
      };

  factory InstitutionSession.fromJson(Map<String, dynamic> json) {
    return InstitutionSession(
      username: json['username'] as String,
      institutionName: json['institutionName'] as String,
      displayRole: json['displayRole'] as String,
      planLabel: json['planLabel'] as String,
    );
  }
}
