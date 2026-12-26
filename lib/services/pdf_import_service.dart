import 'dart:io';

import 'package:syncfusion_flutter_pdf/pdf.dart';

import '../models/models.dart';

class PdfImportService {
  static final RegExp _leadingIndex = RegExp(r'^[\s\d\u0660-\u0669]+[\.\-\)\:\s]+');
  static final RegExp _studentCodePattern = RegExp(r'\b[\d\u0660-\u0669]{4,14}\b');
  static final RegExp _noiseKeywords = RegExp(
    r'^(page|صفحة|الرقم|رقم الطالب|اسم الطالب|الاسم|الجدول|التاريخ|المادة|الصف|الشعبة|المعلم|الأستاذ|مدرسة|جامعة|كشف|قائمة|تقرير|الحضور|الغياب|ملاحظات|name|student name|id|student id|no\.?|#|date|class|section|signature|total|present|absent|late)\b',
    caseSensitive: false,
  );

  /// Extracts student names and optional student codes from a text-based PDF file
  /// supporting both Arabic and English lists.
  static Future<List<DraftImportedStudent>> parseStudentsFromPdf(String pdfPath) async {
    final bytes = await File(pdfPath).readAsBytes();
    final document = PdfDocument(inputBytes: bytes);
    final extractor = PdfTextExtractor(document);

    final buffer = StringBuffer();
    for (int i = 0; i < document.pages.count; i++) {
      final pageText = extractor.extractText(startPageIndex: i, endPageIndex: i);
      buffer.writeln(pageText);
    }
    document.dispose();

    final rawText = buffer.toString();
    if (rawText.trim().isEmpty) return [];

    final lines = rawText.split(RegExp(r'[\r\n]+'));
    final seenNames = <String>{};
    final result = <DraftImportedStudent>[];

    for (var rawLine in lines) {
      var line = rawLine.trim();
      if (line.isEmpty || line.length < 3) continue;

      // Normalize tabs / multiple spaces / CSV-like separators
      line = line.replaceAll(RegExp(r'[\t|,;]+'), '  ').trim();

      // Skip obvious headers or page numbers
      if (_noiseKeywords.hasMatch(line)) continue;
      if (RegExp(r'^[\d\u0660-\u0669\s/\-\.\:]+$').hasMatch(line)) continue;

      // Extract optional student ID (4-14 digits)
      String code = '';
      final codeMatch = _studentCodePattern.firstMatch(line);
      if (codeMatch != null) {
        code = _arabicDigitsToLatin(codeMatch.group(0) ?? '');
        line = line.replaceFirst(codeMatch.group(0)!, ' ').trim();
      }

      // Remove leading row numbering like "1. " or "١٢ - "
      line = line.replaceFirst(_leadingIndex, '').trim();
      // Remove stray punctuation at ends
      line = line.replaceAll(RegExp(r'^[\-\.\:\|\(\)\[\]\s]+|[\-\.\:\|\(\)\[\]\s]+$'), '').trim();
      line = line.replaceAll(RegExp(r'\s{2,}'), ' ');

      // Keep lines that contain letters (Arabic or Latin) and reasonable name length
      final hasLetters = RegExp(r'[a-zA-Z\u0600-\u06FF]').hasMatch(line);
      if (!hasLetters || line.length < 2 || line.length > 80) continue;

      // Skip pure status keywords if extracted in separate column
      final lower = line.toLowerCase();
      if (const [
        'حاضر',
        'غائب',
        'متأخر',
        'منصرف',
        'present',
        'absent',
        'late',
        'checked out',
        'yes',
        'no',
      ].contains(lower)) {
        continue;
      }

      // Filter duplicates within same import
      final dedupKey = line.toLowerCase();
      if (seenNames.contains(dedupKey)) continue;
      seenNames.add(dedupKey);

      result.add(DraftImportedStudent(name: line, studentCode: code));
    }

    return result;
  }

  static String _arabicDigitsToLatin(String input) {
    const ar = '٠١٢٣٤٥٦٧٨٩';
    const en = '0123456789';
    final sb = StringBuffer();
    for (final ch in input.split('')) {
      final idx = ar.indexOf(ch);
      sb.write(idx >= 0 ? en[idx] : ch);
    }
    return sb.toString();
  }
}
