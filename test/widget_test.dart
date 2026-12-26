import 'package:flutter_test/flutter_test.dart';
import 'package:smart_attendance/core/app_strings.dart';
import 'package:smart_attendance/models/models.dart';

void main() {
  test('AppStrings provides both Arabic and English labels', () {
    const ar = AppStrings(true);
    const en = AppStrings(false);
    expect(ar.appName, 'حضور ذكي');
    expect(en.appName, 'Smart Attendance');
    expect(ar.present, isNotEmpty);
    expect(en.present, 'Present');
  });

  test('AttendanceRecord serializes and restores properly', () {
    final now = DateTime(2026, 12, 26, 8, 10);
    final rec = AttendanceRecord(
      studentId: 1,
      dateKey: '2026-12-26',
      status: AttendanceStatus.present,
      checkInTime: now,
      source: AttendanceSource.camera,
      confidence: 0.87,
    );
    final restored = AttendanceRecord.fromMap(rec.toMap());
    expect(restored.studentId, 1);
    expect(restored.status, AttendanceStatus.present);
    expect(restored.source, AttendanceSource.camera);
    expect(restored.confidence, closeTo(0.87, 0.001));
  });
}
