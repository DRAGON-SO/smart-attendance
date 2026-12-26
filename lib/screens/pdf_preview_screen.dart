import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../services/media_channel_service.dart';
import '../services/pdf_export_service.dart';
import '../state/app_provider.dart';

class PdfPreviewScreen extends StatefulWidget {
  final String dateKey;

  const PdfPreviewScreen({super.key, required this.dateKey});

  @override
  State<PdfPreviewScreen> createState() => _PdfPreviewScreenState();
}

class _PdfPreviewScreenState extends State<PdfPreviewScreen> {
  late bool _reportArabic;
  bool _saving = false;
  Uint8List? _cachedBytes;

  @override
  void initState() {
    super.initState();
    _reportArabic = context.read<AppProvider>().isArabic;
  }

  Future<Uint8List> _buildPdf(PdfPageFormat format) async {
    final provider = context.read<AppProvider>();
    final entries = widget.dateKey == provider.todayKey
        ? provider.todayEntries
        : provider.selectedEntries;

    final bytes = await PdfExportService.generateAttendanceReport(
      entries: entries,
      dateKey: widget.dateKey,
      isArabic: _reportArabic,
      institutionName: provider.institutionName,
      teacherName: provider.teacherName,
      className: provider.className,
    );
    _cachedBytes = bytes;
    return bytes;
  }

  String get _fileName => 'attendance_${widget.dateKey}_${_reportArabic ? "ar" : "en"}.pdf';

  Future<void> _printPdf() async {
    final bytes = _cachedBytes ?? await _buildPdf(PdfPageFormat.a4);
    await Printing.layoutPdf(onLayout: (_) async => bytes, name: _fileName);
  }

  Future<void> _sharePdf() async {
    final bytes = _cachedBytes ?? await _buildPdf(PdfPageFormat.a4);
    final tempDir = await getTemporaryDirectory();
    final file = File(p.join(tempDir.path, _fileName));
    await file.writeAsBytes(bytes, flush: true);
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/pdf')],
      subject: _fileName,
    );
  }

  Future<void> _downloadPdf() async {
    final s = AppStrings.of(context);
    setState(() => _saving = true);
    try {
      final bytes = _cachedBytes ?? await _buildPdf(PdfPageFormat.a4);
      final savedLocation = await MediaChannelService.savePdfToDownloads(
        bytes: bytes,
        fileName: _fileName,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${s.pdfSavedTo} ${savedLocation ?? _fileName}'),
            backgroundColor: AppColors.present,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${s.pdfSaveFailed}: $e'),
            backgroundColor: AppColors.absent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text('${s.pdfReportTitle} (${widget.dateKey})'),
        actions: [
          TextButton.icon(
            onPressed: () {
              setState(() {
                _reportArabic = !_reportArabic;
                _cachedBytes = null;
              });
            },
            icon: const Icon(Icons.translate_rounded, size: 18),
            label: Text(_reportArabic ? 'EN' : 'عربي', style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: PdfPreview(
              key: ValueKey('pdf_${widget.dateKey}_$_reportArabic'),
              build: _buildPdf,
              useActions: false,
              canChangePageFormat: false,
              canChangeOrientation: false,
              canDebug: false,
              pdfFileName: _fileName,
            ),
          ),
          SafeArea(
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                border: Border(
                  top: BorderSide(color: Theme.of(context).colorScheme.outline),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _printPdf,
                      icon: const Icon(Icons.print_rounded, size: 18),
                      label: Text(s.printPdf),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _sharePdf,
                      icon: const Icon(Icons.share_rounded, size: 18),
                      label: Text(s.sharePdf),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _saving ? null : _downloadPdf,
                      icon: _saving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.download_rounded, size: 18),
                      label: Text(s.isAr ? 'تنزيل' : 'Save'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
