import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'antro_models.dart';

/// Repository state & penyimpanan lokal (SharedPreferences) berbasis akun instansi.
/// Dirancang agar mudah diganti ke REST API / Supabase bila dibutuhkan untuk sinkronisasi antar-PC RS.
class AntroRepository extends ChangeNotifier {
  static const _sessionKey = 'antropedia_active_session';
  static const _accountsKey = 'antropedia_custom_accounts';
  static const _uuid = Uuid();

  static const Map<String, ({String password, InstitutionSession profile})>
      builtInAccounts = {
    'rskota': (
      password: 'antropedia2026',
      profile: InstitutionSession(
        username: 'rskota',
        institutionName: 'RS Kota — Tim Stunting & Poli Anak',
        displayRole: 'Tim Stunting / Poli Anak',
        planLabel: 'Langganan Instansi RS',
      ),
    ),
    'admin': (
      password: 'admin123',
      profile: InstitutionSession(
        username: 'admin',
        institutionName: 'Klinik Pediatri & Gizi',
        displayRole: 'Dokter Spesialis Anak',
        planLabel: 'Akses Penuh',
      ),
    ),
  };

  InstitutionSession? _session;
  List<AntroPatient> _patients = [];
  bool _initialized = false;

  InstitutionSession? get session => _session;
  bool get isLoggedIn => _session != null;
  bool get initialized => _initialized;
  List<AntroPatient> get patients => List.unmodifiable(_patients);

  String _patientsKeyFor(String username) =>
      'antropedia_patients_${username.toLowerCase().trim()}';

  Future<void> init() async {
    if (_initialized) return;
    final prefs = await SharedPreferences.getInstance();
    final rawSession = prefs.getString(_sessionKey);
    if (rawSession != null && rawSession.isNotEmpty) {
      try {
        _session = InstitutionSession.fromJson(
          Map<String, dynamic>.from(json.decode(rawSession) as Map),
        );
        await _loadPatients();
      } catch (_) {
        _session = null;
      }
    }
    _initialized = true;
    notifyListeners();
  }

  Future<bool> login(String username, String password) async {
    final user = username.trim().toLowerCase();
    final pass = password.trim();
    if (user.isEmpty || pass.isEmpty) return false;

    final builtIn = builtInAccounts[user];
    if (builtIn != null && builtIn.password == pass) {
      _session = builtIn.profile;
    } else {
      final prefs = await SharedPreferences.getInstance();
      final rawCustom = prefs.getString(_accountsKey);
      if (rawCustom == null) return false;
      final map = Map<String, dynamic>.from(json.decode(rawCustom) as Map);
      final entry = map[user];
      if (entry is! Map) return false;
      if (entry['password'] != pass) return false;
      _session = InstitutionSession(
        username: user,
        institutionName: (entry['institutionName'] as String?) ?? user,
        displayRole: 'Admin / Petugas Gizi',
        planLabel: 'Akun Terdaftar',
      );
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sessionKey, json.encode(_session!.toJson()));
    await _loadPatients();
    notifyListeners();
    return true;
  }

  Future<void> registerAndLogin({
    required String username,
    required String password,
    required String institutionName,
  }) async {
    final user = username.trim().toLowerCase();
    final prefs = await SharedPreferences.getInstance();
    final rawCustom = prefs.getString(_accountsKey);
    final map = rawCustom != null
        ? Map<String, dynamic>.from(json.decode(rawCustom) as Map)
        : <String, dynamic>{};
    map[user] = {
      'password': password.trim(),
      'institutionName': institutionName.trim().isEmpty ? user : institutionName.trim(),
    };
    await prefs.setString(_accountsKey, json.encode(map));

    _session = InstitutionSession(
      username: user,
      institutionName: institutionName.trim().isEmpty ? user : institutionName.trim(),
      displayRole: 'Admin / Petugas Gizi',
      planLabel: 'Uji Coba 7 Hari',
    );
    await prefs.setString(_sessionKey, json.encode(_session!.toJson()));
    await _loadPatients();
    notifyListeners();
  }

  Future<void> logout() async {
    _session = null;
    _patients = [];
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionKey);
    notifyListeners();
  }

  Future<void> _loadPatients() async {
    if (_session == null) {
      _patients = [];
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_patientsKeyFor(_session!.username));
    if (raw == null || raw.isEmpty) {
      _patients = [];
      return;
    }
    try {
      final list = json.decode(raw) as List;
      _patients = list
          .map((e) => AntroPatient.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      _patients = [];
    }
  }

  Future<void> _persistPatients() async {
    if (_session == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _patientsKeyFor(_session!.username),
      json.encode(_patients.map((p) => p.toJson()).toList()),
    );
  }

  AntroPatient? findById(String id) {
    for (final p in _patients) {
      if (p.id == id) return p;
    }
    return null;
  }

  Future<AntroPatient> addOrUpdatePatient(AntroPatient patient) async {
    final idx = _patients.indexWhere((p) => p.id == patient.id);
    if (idx >= 0) {
      _patients[idx] = patient;
    } else {
      _patients.insert(0, patient);
    }
    await _persistPatients();
    notifyListeners();
    return patient;
  }

  /// Menambah atau memperbarui pengukuran pada tanggal kalender yang sama
  /// agar tidak terjadi duplikasi kunjungan di tanggal yang sama.
  Future<AntroPatient?> saveMeasurementForDate({
    required String patientId,
    required DateTime examDate,
    double? weightKg,
    double? heightCm,
    double? headCircumferenceCm,
    required bool measuredLying,
    double? boneAgeYears,
    String? note,
  }) async {
    final idx = _patients.indexWhere((p) => p.id == patientId);
    if (idx < 0) return null;
    final p = _patients[idx];
    final list = List<AntroMeasurement>.from(p.measurements);

    final sameDayIdx = list.indexWhere((m) =>
        m.examDate.year == examDate.year &&
        m.examDate.month == examDate.month &&
        m.examDate.day == examDate.day);

    final trimmedNote = note?.trim();
    final cleanNote = (trimmedNote != null && trimmedNote.isNotEmpty) ? trimmedNote : null;

    if (sameDayIdx >= 0) {
      final existing = list[sameDayIdx];
      list[sameDayIdx] = existing.copyWith(
        examDate: examDate,
        weightKg: weightKg,
        heightCm: heightCm,
        headCircumferenceCm: headCircumferenceCm,
        measuredLying: measuredLying,
        boneAgeYears: boneAgeYears,
        clearBoneAge: boneAgeYears == null,
        note: cleanNote,
        clearNote: cleanNote == null,
      );
    } else {
      list.add(
        AntroMeasurement(
          id: _uuid.v4(),
          examDate: examDate,
          weightKg: weightKg,
          heightCm: heightCm,
          headCircumferenceCm: headCircumferenceCm,
          measuredLying: measuredLying,
          boneAgeYears: boneAgeYears,
          note: cleanNote,
        ),
      );
    }

    final updated = p.copyWith(measurements: list);
    _patients[idx] = updated;
    await _persistPatients();
    notifyListeners();
    return updated;
  }

  Future<AntroPatient?> deleteMeasurement(String patientId, String measurementId) async {
    final idx = _patients.indexWhere((p) => p.id == patientId);
    if (idx < 0) return null;
    final p = _patients[idx];
    final updated = p.copyWith(
      measurements: p.measurements.where((m) => m.id != measurementId).toList(),
    );
    _patients[idx] = updated;
    await _persistPatients();
    notifyListeners();
    return updated;
  }

  Future<void> deletePatient(String patientId) async {
    _patients.removeWhere((p) => p.id == patientId);
    await _persistPatients();
    notifyListeners();
  }

  /// Impor massal (mode Bulky): menggabungkan pasien yang memiliki No. RM
  /// sama (jika ada) agar pengukuran lintas tanggal masuk ke riwayat pasien tersebut.
  Future<int> importPatientsBatch(List<AntroPatient> incoming) async {
    var addedOrMerged = 0;
    for (final item in incoming) {
      final rm = item.medicalRecordNo?.trim();
      final existingIdx = (rm != null && rm.isNotEmpty)
          ? _patients.indexWhere((p) =>
              (p.medicalRecordNo ?? '').trim().toLowerCase() == rm.toLowerCase())
          : -1;

      if (existingIdx >= 0) {
        var existing = _patients[existingIdx];
        for (final m in item.measurements) {
          existing = (await saveMeasurementForDate(
                patientId: existing.id,
                examDate: m.examDate,
                weightKg: m.weightKg,
                heightCm: m.heightCm,
                headCircumferenceCm: m.headCircumferenceCm,
                measuredLying: m.measuredLying,
                boneAgeYears: m.boneAgeYears,
                note: m.note,
              )) ??
              existing;
        }
        addedOrMerged++;
      } else {
        _patients.insert(0, item);
        addedOrMerged++;
      }
    }
    await _persistPatients();
    notifyListeners();
    return addedOrMerged;
  }

  Future<void> clearAllPatients() async {
    _patients = [];
    await _persistPatients();
    notifyListeners();
  }

  /// Memuat 5 pasien contoh realistis RS Kota untuk demo & rapat Tim Stunting.
  Future<void> seedDemoData() async {
    final now = DateTime.now();
    DateTime agoDays(int d) => DateTime(now.year, now.month, now.day).subtract(Duration(days: d));

    final demos = <AntroPatient>[
      AntroPatient(
        id: _uuid.v4(),
        medicalRecordNo: 'RM-2026-0101',
        name: 'Hana Putri',
        sex: 'P',
        birthDate: agoDays(398), // ~13 bulan
        fatherHeightCm: 165,
        motherHeightCm: 154,
        unitOrWard: 'Poli Anak',
        measurements: [
          AntroMeasurement(
            id: _uuid.v4(),
            examDate: agoDays(180),
            weightKg: 6.8,
            heightCm: 64.5,
            measuredLying: true,
            note: 'Buku KIA',
          ),
          AntroMeasurement(
            id: _uuid.v4(),
            examDate: agoDays(90),
            weightKg: 7.4,
            heightCm: 69.0,
            measuredLying: true,
            note: 'Kontrol Puskesmas',
          ),
          AntroMeasurement(
            id: _uuid.v4(),
            examDate: agoDays(2),
            weightKg: 7.9,
            heightCm: 71.0,
            headCircumferenceCm: 44.0,
            measuredLying: true,
            note: 'Evaluasi Poli Stunting',
          ),
        ],
      ),
      AntroPatient(
        id: _uuid.v4(),
        medicalRecordNo: 'RM-2026-0102',
        name: 'Milana Sari',
        sex: 'P',
        birthDate: agoDays(305), // ~10 bulan
        fatherHeightCm: 168,
        motherHeightCm: 156,
        unitOrWard: 'Bangsal Melati',
        measurements: [
          AntroMeasurement(
            id: _uuid.v4(),
            examDate: agoDays(3),
            weightKg: 6.1,
            heightCm: 71.5,
            headCircumferenceCm: 43.0,
            measuredLying: true,
            note: 'Wasting berat, rencana F-75/F-100',
          ),
        ],
      ),
      AntroPatient(
        id: _uuid.v4(),
        medicalRecordNo: 'RM-2026-0103',
        name: 'Akmal Pratama',
        sex: 'L',
        birthDate: agoDays((7.5 * 365.25).round()), // 7.5 tahun
        fatherHeightCm: 170,
        motherHeightCm: 158,
        unitOrWard: 'Poli Endokrin Anak',
        measurements: [
          AntroMeasurement(
            id: _uuid.v4(),
            examDate: agoDays((2.5 * 365.25).round()),
            weightKg: 19.5,
            heightCm: 108.0,
            measuredLying: false,
            note: 'Usia 5 thn',
          ),
          AntroMeasurement(
            id: _uuid.v4(),
            examDate: agoDays((1.5 * 365.25).round()),
            weightKg: 23.0,
            heightCm: 117.5,
            measuredLying: false,
            note: 'Usia 6 thn',
          ),
          AntroMeasurement(
            id: _uuid.v4(),
            examDate: agoDays((0.7 * 365.25).round()),
            weightKg: 27.5,
            heightCm: 127.0,
            measuredLying: false,
            note: 'Akselerasi tinggi',
          ),
          AntroMeasurement(
            id: _uuid.v4(),
            examDate: agoDays(1),
            weightKg: 33.5,
            heightCm: 136.5,
            measuredLying: false,
            boneAgeYears: 10.5,
            note: 'Curiga pubertas dini, BA 10.5 thn',
          ),
        ],
      ),
      AntroPatient(
        id: _uuid.v4(),
        medicalRecordNo: 'RM-2026-0104',
        name: 'Bima Nugroho',
        sex: 'L',
        birthDate: agoDays(730), // 24 bulan
        fatherHeightCm: 172,
        motherHeightCm: 160,
        unitOrWard: 'Poli Tumbuh Kembang',
        measurements: [
          AntroMeasurement(
            id: _uuid.v4(),
            examDate: agoDays(5),
            weightKg: 12.4,
            heightCm: 87.5,
            headCircumferenceCm: 48.5,
            measuredLying: false,
            note: 'Kontrol rutin sehat',
          ),
        ],
      ),
      AntroPatient(
        id: _uuid.v4(),
        medicalRecordNo: 'RM-2026-0105',
        name: 'Rafa Wijaya',
        sex: 'L',
        birthDate: agoDays(1461), // 4 tahun
        fatherHeightCm: 174,
        motherHeightCm: 162,
        unitOrWard: 'Poli Gizi',
        measurements: [
          AntroMeasurement(
            id: _uuid.v4(),
            examDate: agoDays(4),
            weightKg: 23.5,
            heightCm: 105.0,
            measuredLying: false,
            note: 'Skrining obesitas anak',
          ),
        ],
      ),
    ];

    _patients = [...demos, ..._patients];
    await _persistPatients();
    notifyListeners();
  }
}
