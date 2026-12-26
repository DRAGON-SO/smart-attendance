import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/models.dart';

class DatabaseService {
  DatabaseService._();
  static final DatabaseService instance = DatabaseService._();

  Database? _db;

  Future<Database> get db async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, 'smart_attendance.db');
    _db = await openDatabase(
      fullPath,
      version: 1,
      onConfigure: (database) async {
        await database.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (database, version) async {
        await database.execute('''
          CREATE TABLE students (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            student_code TEXT DEFAULT '',
            group_name TEXT DEFAULT '',
            primary_photo_path TEXT,
            created_at TEXT NOT NULL
          )
        ''');

        await database.execute('''
          CREATE TABLE student_photos (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            student_id INTEGER NOT NULL,
            image_path TEXT NOT NULL,
            embedding_json TEXT NOT NULL,
            created_at TEXT NOT NULL,
            FOREIGN KEY (student_id) REFERENCES students(id) ON DELETE CASCADE
          )
        ''');

        await database.execute('''
          CREATE TABLE attendance_records (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            student_id INTEGER NOT NULL,
            date_key TEXT NOT NULL,
            status TEXT NOT NULL DEFAULT 'absent',
            check_in_time TEXT,
            check_out_time TEXT,
            source TEXT NOT NULL DEFAULT 'manual',
            confidence REAL,
            notes TEXT DEFAULT '',
            UNIQUE(student_id, date_key),
            FOREIGN KEY (student_id) REFERENCES students(id) ON DELETE CASCADE
          )
        ''');

        await database.execute(
          'CREATE INDEX idx_attendance_date ON attendance_records(date_key)',
        );
        await database.execute(
          'CREATE INDEX idx_photos_student ON student_photos(student_id)',
        );
      },
    );
    return _db!;
  }

  Future<List<Student>> getAllStudents() async {
    final database = await db;
    final studentMaps = await database.query('students', orderBy: 'name COLLATE NOCASE ASC');
    final photoMaps = await database.query('student_photos', orderBy: 'created_at ASC');

    final Map<int, List<StudentPhoto>> photosByStudent = {};
    for (final pm in photoMaps) {
      final photo = StudentPhoto.fromMap(pm);
      photosByStudent.putIfAbsent(photo.studentId, () => []).add(photo);
    }

    return studentMaps
        .map((m) => Student.fromMap(m, photos: photosByStudent[m['id'] as int] ?? []))
        .toList();
  }

  Future<int> insertStudent(Student student) async {
    final database = await db;
    return database.insert('students', student.toMap());
  }

  Future<void> updateStudent(Student student) async {
    if (student.id == null) return;
    final database = await db;
    await database.update(
      'students',
      student.toMap(),
      where: 'id = ?',
      whereArgs: [student.id],
    );
  }

  Future<void> deleteStudent(int studentId) async {
    final database = await db;
    final photos = await database.query(
      'student_photos',
      where: 'student_id = ?',
      whereArgs: [studentId],
    );
    for (final pm in photos) {
      final path = pm['image_path'] as String?;
      if (path != null) {
        final f = File(path);
        if (await f.exists()) {
          try {
            await f.delete();
          } catch (_) {}
        }
      }
    }
    await database.delete('students', where: 'id = ?', whereArgs: [studentId]);
  }

  Future<int> insertStudentPhoto(StudentPhoto photo) async {
    final database = await db;
    final id = await database.insert('student_photos', photo.toMap());
    // Ensure primary_photo_path is set if empty
    final rows = await database.query(
      'students',
      columns: ['primary_photo_path'],
      where: 'id = ?',
      whereArgs: [photo.studentId],
    );
    if (rows.isNotEmpty) {
      final existing = rows.first['primary_photo_path'] as String?;
      if (existing == null || existing.isEmpty) {
        await database.update(
          'students',
          {'primary_photo_path': photo.imagePath},
          where: 'id = ?',
          whereArgs: [photo.studentId],
        );
      }
    }
    return id;
  }

  Future<void> deleteStudentPhoto(StudentPhoto photo) async {
    if (photo.id == null) return;
    final database = await db;
    await database.delete('student_photos', where: 'id = ?', whereArgs: [photo.id]);
    final f = File(photo.imagePath);
    if (await f.exists()) {
      try {
        await f.delete();
      } catch (_) {}
    }
    // Reassign primary photo if needed
    final remaining = await database.query(
      'student_photos',
      where: 'student_id = ?',
      whereArgs: [photo.studentId],
      orderBy: 'created_at ASC',
      limit: 1,
    );
    await database.update(
      'students',
      {'primary_photo_path': remaining.isNotEmpty ? remaining.first['image_path'] : null},
      where: 'id = ?',
      whereArgs: [photo.studentId],
    );
  }

  Future<List<AttendanceRecord>> getRecordsForDate(String dateKey) async {
    final database = await db;
    final rows = await database.query(
      'attendance_records',
      where: 'date_key = ?',
      whereArgs: [dateKey],
    );
    return rows.map(AttendanceRecord.fromMap).toList();
  }

  Future<AttendanceRecord?> getRecordForStudentDate(int studentId, String dateKey) async {
    final database = await db;
    final rows = await database.query(
      'attendance_records',
      where: 'student_id = ? AND date_key = ?',
      whereArgs: [studentId, dateKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return AttendanceRecord.fromMap(rows.first);
  }

  Future<void> upsertAttendanceRecord(AttendanceRecord record) async {
    final database = await db;
    final existing = await getRecordForStudentDate(record.studentId, record.dateKey);
    if (existing == null) {
      await database.insert('attendance_records', record.toMap());
    } else {
      await database.update(
        'attendance_records',
        record.copyWith(id: existing.id).toMap(),
        where: 'id = ?',
        whereArgs: [existing.id],
      );
    }
  }

  Future<void> clearRecordsForDate(String dateKey) async {
    final database = await db;
    await database.delete(
      'attendance_records',
      where: 'date_key = ?',
      whereArgs: [dateKey],
    );
  }

  Future<void> clearAllData() async {
    final database = await db;
    final photos = await database.query('student_photos');
    for (final pm in photos) {
      final path = pm['image_path'] as String?;
      if (path != null) {
        final f = File(path);
        if (await f.exists()) {
          try {
            await f.delete();
          } catch (_) {}
        }
      }
    }
    await database.delete('attendance_records');
    await database.delete('student_photos');
    await database.delete('students');
  }
}
