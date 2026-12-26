import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../models/models.dart';
import '../services/face_recognition_service.dart';
import '../services/media_channel_service.dart';
import '../services/pdf_import_service.dart';
import '../state/app_provider.dart';

class PdfImportScreen extends StatefulWidget {
  final String pdfPath;

  const PdfImportScreen({super.key, required this.pdfPath});

  @override
  State<PdfImportScreen> createState() => _PdfImportScreenState();
}

class _PdfImportScreenState extends State<PdfImportScreen> {
  late String _currentPdfPath;
  bool _loading = true;
  bool _saving = false;
  String? _error;
  List<DraftImportedStudent> _drafts = [];

  @override
  void initState() {
    super.initState();
    _currentPdfPath = widget.pdfPath;
    _parsePdf();
  }

  Future<void> _parsePdf() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final parsed = await PdfImportService.parseStudentsFromPdf(_currentPdfPath);
      if (mounted) {
        setState(() => _drafts = parsed);
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickAnotherPdf() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (res == null || res.files.single.path == null) return;
    _currentPdfPath = res.files.single.path!;
    await _parsePdf();
  }

  Future<void> _attachPhoto(int index, ImageSource source) async {
    final s = AppStrings.of(context);
    final picked = await ImagePicker().pickImage(source: source, maxWidth: 1200, imageQuality: 90);
    if (picked == null || !mounted) return;

    final faces = await FaceRecognitionService.instance.extractFacesFromFile(
      picked.path,
      largestOnly: true,
    );
    if (!mounted) return;

    setState(() {
      _drafts[index].photoPath = picked.path;
      _drafts[index].embedding = faces.isNotEmpty ? faces.first.embedding : null;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(faces.isNotEmpty ? s.faceDetectedOk : s.noFaceInPhoto),
        backgroundColor: faces.isNotEmpty ? AppColors.present : AppColors.late,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _previewPdfPages() async {
    final tempDir = await getTemporaryDirectory();
    final outDir = p.join(tempDir.path, 'pdf_preview_pages');
    final pages = await MediaChannelService.renderPdfPages(
      pdfPath: _currentPdfPath,
      outDir: outDir,
      maxPages: 12,
    );
    if (!mounted || pages.isEmpty) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        builder: (_, controller) => ListView.builder(
          controller: controller,
          padding: const EdgeInsets.all(14),
          itemCount: pages.length,
          itemBuilder: (_, idx) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(File(pages[idx])),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _saveAll() async {
    final s = AppStrings.of(context);
    final valid = _drafts.where((d) => d.name.trim().isNotEmpty).toList();
    if (valid.isEmpty) return;

    setState(() => _saving = true);
    await context.read<AppProvider>().bulkSaveImportedStudents(valid);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${valid.length} ${s.savedSuccess}'),
          backgroundColor: AppColors.present,
        ),
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.pdfImportTitle),
        actions: [
          IconButton(
            tooltip: s.viewPdfPages,
            onPressed: _previewPdfPages,
            icon: const Icon(Icons.preview_rounded),
          ),
          IconButton(
            tooltip: s.pickAnotherPdf,
            onPressed: _pickAnotherPdf,
            icon: const Icon(Icons.folder_open_rounded),
          ),
        ],
      ),
      bottomNavigationBar: _loading
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: () {
                        setState(() => _drafts.add(DraftImportedStudent(name: '')));
                      },
                      icon: const Icon(Icons.add_rounded),
                      label: Text(s.addRow),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _saving || _drafts.isEmpty ? null : _saveAll,
                        icon: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.check_rounded),
                        label: Text('${s.saveAllStudents} (${_drafts.length})'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      body: _loading
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 12),
                  Text(s.pdfParsing),
                ],
              ),
            )
          : Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  color: cs.primaryContainer.withValues(alpha: 0.45),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_drafts.length} ${s.pdfParsedCount}',
                        style: TextStyle(fontWeight: FontWeight.w700, color: cs.primary, fontSize: 14),
                      ),
                      Text(
                        _error ?? (_drafts.isEmpty ? s.pdfEmpty : s.pdfReviewHint),
                        style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                    itemCount: _drafts.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, idx) {
                      final d = _drafts[idx];
                      final hasPhoto = d.photoPath != null && File(d.photoPath!).existsSync();
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 22,
                                backgroundColor: d.embedding != null
                                    ? AppColors.presentSoftLight
                                    : cs.primaryContainer,
                                backgroundImage: hasPhoto ? FileImage(File(d.photoPath!)) : null,
                                child: !hasPhoto
                                    ? Text(
                                        '${idx + 1}',
                                        style: TextStyle(color: cs.primary, fontWeight: FontWeight.w700),
                                      )
                                    : null,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  children: [
                                    TextFormField(
                                      key: ValueKey('pdf_name_$idx'),
                                      initialValue: d.name,
                                      decoration: InputDecoration(
                                        isDense: true,
                                        labelText: s.studentName,
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                                      ),
                                      onChanged: (v) => d.name = v,
                                    ),
                                    const SizedBox(height: 6),
                                    TextFormField(
                                      key: ValueKey('pdf_code_$idx'),
                                      initialValue: d.studentCode,
                                      decoration: InputDecoration(
                                        isDense: true,
                                        labelText: s.studentId,
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                      ),
                                      onChanged: (v) => d.studentCode = v,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 4),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: s.retakePhoto,
                                    onPressed: () => _attachPhoto(idx, ImageSource.camera),
                                    icon: Icon(
                                      Icons.camera_alt_outlined,
                                      size: 20,
                                      color: d.embedding != null ? AppColors.present : cs.primary,
                                    ),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: s.pickPhoto,
                                    onPressed: () => _attachPhoto(idx, ImageSource.gallery),
                                    icon: const Icon(Icons.photo_outlined, size: 20),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: s.delete,
                                    onPressed: () => setState(() => _drafts.removeAt(idx)),
                                    icon: const Icon(Icons.delete_outline, size: 19, color: AppColors.absent),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}
