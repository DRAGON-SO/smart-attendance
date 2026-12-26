import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import '../services/database_service.dart';
import '../services/face_recognition_service.dart';

class AppProvider extends ChangeNotifier {
  final DatabaseService _db = DatabaseService.instance;
  final FaceRecognitionService faceService = FaceRecognitionService.instance;

  bool _isLoading = true;
  bool get isLoading => _isLoading;

  // Settings
  String _languageCode = 'ar';
  ThemeMode _themeMode = ThemeMode.light;
  String _institutionName = '';
  String _teacherName = '';
  String _className = '';
  int _lateCutoffHour = 8;
  int _lateCutoffMinute = 15;
  double _matchThreshold = 0.62;
  double _videoIntervalSeconds = 1.0;

  // Data
  List<Student> _students = [];
  String _selectedDateKey = DateFormat('yyyy-MM-dd').format(DateTime.now());
  Map<int, AttendanceRecord> _recordsByStudentId = {};
  Map<int, AttendanceRecord> _todayRecordsByStudentId = {};

  // Getters
  String get languageCode => _languageCode;
  bool get isArabic => _languageCode == 'ar';
  ThemeMode get themeMode => _themeMode;
  String get institutionName => _institutionName;
  String get teacherName => _teacherName;
  String get className => _className;
  TimeOfDay get lateCutoffTime => TimeOfDay(hour: _lateCutoffHour, minute: _lateCutoffMinute);
  double get matchThreshold => _matchThreshold;
  double get videoIntervalSeconds => _videoIntervalSeconds;

  List<Student> get students => _students;
  String get selectedDateKey => _selectedDateKey;
  String get todayKey => DateFormat('yyyy-MM-dd').format(DateTime.now());

  int get totalEmbeddingsCount =>
      _students.fold<int>(0, (sum, s) => sum + s.photos.length);

  List<StudentAttendanceEntry> get selectedEntries => _students
      .map((s) => StudentAttendanceEntry(
            student: s,
            record: s.id != null ? _recordsByStudentId[s.id!] : null,
          ))
      .toList();

  List<StudentAttendanceEntry> get todayEntries => _students
      .map((s) => StudentAttendanceEntry(
            student: s,
            record: s.id != null ? _todayRecordsByStudentId[s.id!] : null,
          ))
      .toList();

  List<StudentAttendanceEntry> get recentTodayActivity {
    final active = todayEntries
        .where((e) => e.checkInTime != null || e.checkOutTime != null)
        .toList();
    active.sort((a, b) {
      final tA = a.checkOutTime ?? a.checkInTime ?? DateTime(2000);
      final tB = b.checkOutTime ?? b.checkInTime ?? DateTime(2000);
      return tB.compareTo(tA);
    });
    return active.take(8).toList();
  }

  Future<void> init() async {
    _isLoading = true;
    notifyListeners();

    await _loadSettings();
    await _reloadStudents();
    await _reloadTodayRecords();
    await _reloadSelectedDateRecords();

    // Initialize ML model asynchronously so UI starts immediately
    faceService.initialize().then((_) => notifyListeners());

    _isLoading = false;
    notifyListeners();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _languageCode = prefs.getString('language_code') ?? 'ar';
    final themeStr = prefs.getString('theme_mode') ?? 'light';
    _themeMode = switch (themeStr) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };
    _institutionName = prefs.getString('institution_name') ?? '';
    _teacherName = prefs.getString('teacher_name') ?? '';
    _className = prefs.getString('class_name') ?? '';
    _lateCutoffHour = prefs.getInt('late_cutoff_hour') ?? 8;
    _lateCutoffMinute = prefs.getInt('late_cutoff_minute') ?? 15;
    _matchThreshold = prefs.getDouble('match_threshold') ?? 0.62;
    _videoIntervalSeconds = prefs.getDouble('video_interval_seconds') ?? 1.0;
  }

  Future<void> setLanguage(String code) async {
    _languageCode = code;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('language_code', code);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    final prefs = await SharedPreferences.getInstance();
    final str = switch (mode) {
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
      ThemeMode.light => 'light',
    };
    await prefs.setString('theme_mode', str);
    notifyListeners();
  }

  Future<void> updateProfile({
    required String institutionName,
    required String teacherName,
    required String className,
  }) async {
    _institutionName = institutionName.trim();
    _teacherName = teacherName.trim();
    _className = className.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('institution_name', _institutionName);
    await prefs.setString('teacher_name', _teacherName);
    await prefs.setString('class_name', _className);
    notifyListeners();
  }

  Future<void> setLateCutoffTime(TimeOfDay time) async {
    _lateCutoffHour = time.hour;
    _lateCutoffMinute = time.minute;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('late_cutoff_hour', time.hour);
    await prefs.setInt('late_cutoff_minute', time.minute);
    notifyListeners();
  }

  Future<void> setMatchThreshold(double value) async {
    _matchThreshold = value.clamp(0.45, 0.85);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('match_threshold', _matchThreshold);
    notifyListeners();
  }

  Future<void> setVideoIntervalSeconds(double value) async {
    _videoIntervalSeconds = value.clamp(0.5, 4.0);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('video_interval_seconds', _videoIntervalSeconds);
    notifyListeners();
  }

  Future<void> selectDate(String dateKey) async {
    _selectedDateKey = dateKey;
    await _reloadSelectedDateRecords();
    notifyListeners();
  }

  Future<void> _reloadStudents() async {
    _students = await _db.getAllStudents();
  }

  Future<void> _reloadTodayRecords() async {
    final rows = await _db.getRecordsForDate(todayKey);
    _todayRecordsByStudentId = {for (final r in rows) r.studentId: r};
  }

  Future<void> _reloadSelectedDateRecords() async {
    final rows = await _db.getRecordsForDate(_selectedDateKey);
    _recordsByStudentId = {for (final r in rows) r.studentId: r};
  }

  Future<String> _persistStudentPhotoFile(String tempPath) async {
    final appDir = await getApplicationDocumentsDirectory();
    final photosDir = Directory(p.join(appDir.path, 'student_photos'));
    if (!await photosDir.exists()) {
      await photosDir.create(recursive: true);
    }
    final ext = p.extension(tempPath).isNotEmpty ? p.extension(tempPath) : '.jpg';
    final destPath = p.join(
      photosDir.path,
      'stu_${DateTime.now().microsecondsSinceEpoch}$ext',
    );
    await File(tempPath).copy(destPath);
    return destPath;
  }

  Future<Student> addStudent({
    required String name,
    String studentCode = '',
    String groupName = '',
    String? tempPhotoPath,
    List<double>? embedding,
  }) async {
    String? savedPath;
    if (tempPhotoPath != null && tempPhotoPath.isNotEmpty) {
      savedPath = await _persistStudentPhotoFile(tempPhotoPath);
    }

    final student = Student(
      name: name.trim(),
      studentCode: studentCode.trim(),
      groupName: groupName.trim(),
      primaryPhotoPath: savedPath,
    );
    final studentId = await _db.insertStudent(student);

    if (savedPath != null && embedding != null && embedding.isNotEmpty) {
      await _db.insertStudentPhoto(
        StudentPhoto(
          studentId: studentId,
          imagePath: savedPath,
          embedding: embedding,
          createdAt: DateTime.now(),
        ),
      );
    }

    await _reloadStudents();
    notifyListeners();
    return _students.firstWhere((s) => s.id == studentId);
  }

  Future<void> updateStudentInfo(Student student) async {
    await _db.updateStudent(student);
    await _reloadStudents();
    notifyListeners();
  }

  Future<bool> addPhotoToStudent({
    required int studentId,
    required String tempPhotoPath,
    required List<double> embedding,
  }) async {
    final savedPath = await _persistStudentPhotoFile(tempPhotoPath);
    await _db.insertStudentPhoto(
      StudentPhoto(
        studentId: studentId,
        imagePath: savedPath,
        embedding: embedding,
        createdAt: DateTime.now(),
      ),
    );
    await _reloadStudents();
    notifyListeners();
    return true;
  }

  Future<void> deletePhotoFromStudent(StudentPhoto photo) async {
    await _db.deleteStudentPhoto(photo);
    await _reloadStudents();
    notifyListeners();
  }

  Future<void> deleteStudent(int studentId) async {
    await _db.deleteStudent(studentId);
    await _reloadStudents();
    await _reloadTodayRecords();
    await _reloadSelectedDateRecords();
    notifyListeners();
  }

  Future<void> bulkSaveImportedStudents(List<DraftImportedStudent> drafts) async {
    for (final draft in drafts) {
      final cleanName = draft.name.trim();
      if (cleanName.isEmpty) continue;
      await addStudent(
        name: cleanName,
        studentCode: draft.studentCode.trim(),
        groupName: _className,
        tempPhotoPath: draft.photoPath,
        embedding: draft.embedding,
      );
    }
  }

  /// Automatically logs Check-in or Check-out for today when a face is recognized.
  /// Returns the resulting [AttendanceRecord] and whether it was a new change.
  Future<({AttendanceRecord record, bool isNewEvent})> logRecognizedStudent({
    required Student student,
    required ScanActionMode mode,
    required AttendanceSource source,
    required double confidence,
    DateTime? eventTime,
  }) async {
    final now = eventTime ?? DateTime.now();
    final dateKey = todayKey;
    final existing = await _db.getRecordForStudentDate(student.id!, dateKey);

    AttendanceRecord updated;
    bool isNewEvent = false;

    if (mode == ScanActionMode.checkIn) {
      if (existing != null && existing.checkInTime != null) {
        updated = existing;
      } else {
        final isLate = _isAfterCutoff(now);
        updated = (existing ?? AttendanceRecord(studentId: student.id!, dateKey: dateKey)).copyWith(
          status: isLate ? AttendanceStatus.late : AttendanceStatus.present,
          checkInTime: now,
          source: source,
          confidence: confidence,
        );
        await _db.upsertAttendanceRecord(updated);
        isNewEvent = true;
      }
    } else {
      // Check-out mode
      if (existing != null && existing.checkOutTime != null) {
        updated = existing;
      } else {
        final status = existing?.isPresentOrLate == true
            ? existing!.status
            : (_isAfterCutoff(now) ? AttendanceStatus.late : AttendanceStatus.present);
        updated = (existing ?? AttendanceRecord(studentId: student.id!, dateKey: dateKey)).copyWith(
          status: status,
          checkInTime: existing?.checkInTime ?? now,
          checkOutTime: now,
          source: existing?.source ?? source,
          confidence: confidence,
        );
        await _db.upsertAttendanceRecord(updated);
        isNewEvent = true;
      }
    }

    if (isNewEvent) {
      await _reloadTodayRecords();
      if (_selectedDateKey == dateKey) {
        await _reloadSelectedDateRecords();
      }
      notifyListeners();
    }

    return (record: updated, isNewEvent: isNewEvent);
  }

  Future<void> saveManualAttendance(AttendanceRecord record) async {
    await _db.upsertAttendanceRecord(record);
    if (record.dateKey == todayKey) {
      await _reloadTodayRecords();
    }
    if (record.dateKey == _selectedDateKey) {
      await _reloadSelectedDateRecords();
    }
    notifyListeners();
  }

  Future<void> clearTodayRecords() async {
    await _db.clearRecordsForDate(todayKey);
    await _reloadTodayRecords();
    if (_selectedDateKey == todayKey) {
      await _reloadSelectedDateRecords();
    }
    notifyListeners();
  }

  Future<void> clearAllData() async {
    await _db.clearAllData();
    await _reloadStudents();
    await _reloadTodayRecords();
    await _reloadSelectedDateRecords();
    notifyListeners();
  }

  bool _isAfterCutoff(DateTime time) {
    final minutesNow = time.hour * 60 + time.minute;
    final cutoffMinutes = _lateCutoffHour * 60 + _lateCutoffMinute;
    return minutesNow > cutoffMinutes;
  }
}
