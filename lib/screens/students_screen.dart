import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../models/models.dart';
import '../services/face_recognition_service.dart';
import '../state/app_provider.dart';
import 'pdf_import_screen.dart';

class StudentsScreen extends StatefulWidget {
  final VoidCallback onOpenSettings;

  const StudentsScreen({super.key, required this.onOpenSettings});

  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen> {
  final _searchCtrl = TextEditingController();
  int _filter = 0; // 0 = all, 1 = face ready, 2 = missing photo

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _showAddOptionsSheet() {
    final s = AppStrings.of(context);
    final cs = Theme.of(context).colorScheme;

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                s.addStudent,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                tileColor: cs.primaryContainer.withValues(alpha: 0.45),
                leading: Icon(Icons.camera_alt_rounded, color: cs.primary),
                title: Text(s.addFromCamera, style: const TextStyle(fontWeight: FontWeight.w700)),
                onTap: () {
                  Navigator.pop(ctx);
                  _openAddStudentDialog(initialPhotoSource: ImageSource.camera);
                },
              ),
              const SizedBox(height: 8),
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                tileColor: cs.primaryContainer.withValues(alpha: 0.3),
                leading: Icon(Icons.photo_library_rounded, color: cs.primary),
                title: Text(s.addFromGallery, style: const TextStyle(fontWeight: FontWeight.w700)),
                onTap: () {
                  Navigator.pop(ctx);
                  _openAddStudentDialog(initialPhotoSource: ImageSource.gallery);
                },
              ),
              const SizedBox(height: 8),
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                tileColor: AppColors.checkedOutSoftLight,
                leading: const Icon(Icons.picture_as_pdf_rounded, color: AppColors.checkedOut),
                title: Text(
                  s.importFromPdf,
                  style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.lightText),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickPdfAndImport();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickPdfAndImport() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (result == null || result.files.single.path == null || !mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PdfImportScreen(pdfPath: result.files.single.path!),
      ),
    );
  }

  Future<void> _openAddStudentDialog({ImageSource? initialPhotoSource}) async {
    String? tempPhotoPath;
    List<double>? embedding;

    if (initialPhotoSource != null) {
      final picked = await ImagePicker().pickImage(
        source: initialPhotoSource,
        maxWidth: 1200,
        imageQuality: 90,
      );
      if (picked != null && mounted) {
        final s = AppStrings.of(context);
        final faces = await FaceRecognitionService.instance.extractFacesFromFile(
          picked.path,
          largestOnly: true,
        );
        if (faces.isNotEmpty) {
          tempPhotoPath = picked.path;
          embedding = faces.first.embedding;
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(s.faceDetectedOk), backgroundColor: AppColors.present),
            );
          }
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(s.noFaceInPhoto), backgroundColor: AppColors.late),
          );
          tempPhotoPath = picked.path; // allow retry in dialog
        }
      }
    }

    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (_) => _AddEditStudentDialog(
        initialPhotoPath: tempPhotoPath,
        initialEmbedding: embedding,
      ),
    );
  }

  void _openStudentDetails(Student student) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => _StudentDetailScreen(studentId: student.id!)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final provider = context.watch<AppProvider>();
    final cs = Theme.of(context).colorScheme;

    final query = _searchCtrl.text.trim().toLowerCase();
    final filtered = provider.students.where((st) {
      final matchesFilter = _filter == 0 ||
          (_filter == 1 && st.hasFaceData) ||
          (_filter == 2 && !st.hasFaceData);
      if (!matchesFilter) return false;
      if (query.isEmpty) return true;
      return st.name.toLowerCase().contains(query) ||
          st.studentCode.toLowerCase().contains(query) ||
          st.groupName.toLowerCase().contains(query);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text('${s.studentsTitle} (${provider.students.length})'),
        actions: [
          IconButton(
            tooltip: s.importFromPdf,
            onPressed: _pickPdfAndImport,
            icon: const Icon(Icons.upload_file_rounded),
          ),
          IconButton(
            tooltip: s.settings,
            onPressed: widget.onOpenSettings,
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddOptionsSheet,
        icon: const Icon(Icons.add_rounded),
        label: Text(s.addStudent, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: s.searchStudents,
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {});
                        },
                        icon: const Icon(Icons.close_rounded, size: 18),
                      )
                    : null,
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                _FilterChipBtn(
                  label: '${s.all} (${provider.students.length})',
                  selected: _filter == 0,
                  onTap: () => setState(() => _filter = 0),
                ),
                const SizedBox(width: 8),
                _FilterChipBtn(
                  label: '${s.withFaceData} (${provider.students.where((e) => e.hasFaceData).length})',
                  selected: _filter == 1,
                  onTap: () => setState(() => _filter = 1),
                ),
                const SizedBox(width: 8),
                _FilterChipBtn(
                  label: '${s.missingPhoto} (${provider.students.where((e) => !e.hasFaceData).length})',
                  selected: _filter == 2,
                  onTap: () => setState(() => _filter = 2),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.groups_2_outlined, size: 60, color: cs.onSurfaceVariant.withValues(alpha: 0.55)),
                          const SizedBox(height: 12),
                          Text(s.noStudentsYet, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          Text(
                            s.noStudentsHint,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 92),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, idx) {
                      final st = filtered[idx];
                      final photoPath = st.primaryPhotoPath;
                      final hasFile = photoPath != null && File(photoPath).existsSync();
                      return Card(
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          onTap: () => _openStudentDetails(st),
                          leading: CircleAvatar(
                            radius: 25,
                            backgroundColor: cs.primaryContainer,
                            backgroundImage: hasFile ? FileImage(File(photoPath)) : null,
                            child: !hasFile
                                ? Text(
                                    st.name.isNotEmpty ? st.name[0] : '?',
                                    style: TextStyle(color: cs.primary, fontWeight: FontWeight.w700, fontSize: 18),
                                  )
                                : null,
                          ),
                          title: Text(st.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Row(
                              children: [
                                if (st.studentCode.isNotEmpty) ...[
                                  Text(
                                    '#${st.studentCode}',
                                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: st.hasFaceData
                                        ? AppColors.presentSoftLight
                                        : AppColors.lateSoftLight,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    st.hasFaceData
                                        ? '${s.withFaceData} (${st.photos.length})'
                                        : s.missingPhoto,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: st.hasFaceData ? AppColors.present : AppColors.late,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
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

class _FilterChipBtn extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChipBtn({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
    );
  }
}

class _AddEditStudentDialog extends StatefulWidget {
  final String? initialPhotoPath;
  final List<double>? initialEmbedding;

  const _AddEditStudentDialog({
    this.initialPhotoPath,
    this.initialEmbedding,
  });

  @override
  State<_AddEditStudentDialog> createState() => _AddEditStudentDialogState();
}

class _AddEditStudentDialogState extends State<_AddEditStudentDialog> {
  final _nameCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _groupCtrl = TextEditingController();
  String? _photoPath;
  List<double>? _embedding;
  bool _processing = false;

  @override
  void initState() {
    super.initState();
    _photoPath = widget.initialPhotoPath;
    _embedding = widget.initialEmbedding;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _groupCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final s = AppStrings.of(context);
    final picked = await ImagePicker().pickImage(source: source, maxWidth: 1200, imageQuality: 90);
    if (picked == null) return;
    setState(() => _processing = true);
    try {
      final faces = await FaceRecognitionService.instance.extractFacesFromFile(
        picked.path,
        largestOnly: true,
      );
      if (mounted) {
        setState(() {
          _photoPath = picked.path;
          _embedding = faces.isNotEmpty ? faces.first.embedding : null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(faces.isNotEmpty ? s.faceDetectedOk : s.noFaceInPhoto),
            backgroundColor: faces.isNotEmpty ? AppColors.present : AppColors.late,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<void> _save() async {
    final s = AppStrings.of(context);
    if (_nameCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.nameRequired)));
      return;
    }
    setState(() => _processing = true);
    final provider = context.read<AppProvider>();
    await provider.addStudent(
      name: _nameCtrl.text.trim(),
      studentCode: _codeCtrl.text.trim(),
      groupName: _groupCtrl.text.trim().isNotEmpty ? _groupCtrl.text.trim() : provider.className,
      tempPhotoPath: _photoPath,
      embedding: _embedding,
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final cs = Theme.of(context).colorScheme;

    return AlertDialog(
      title: Text(s.addStudent),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 42,
              backgroundColor: cs.primaryContainer,
              backgroundImage: _photoPath != null && File(_photoPath!).existsSync()
                  ? FileImage(File(_photoPath!))
                  : null,
              child: _photoPath == null || !File(_photoPath!).existsSync()
                  ? Icon(Icons.person_rounded, size: 42, color: cs.primary)
                  : null,
            ),
            const SizedBox(height: 8),
            if (_photoPath != null)
              Text(
                _embedding != null ? s.faceDetectedOk : s.noFaceInPhoto,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  color: _embedding != null ? AppColors.present : AppColors.late,
                  fontWeight: FontWeight.w600,
                ),
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _processing ? null : () => _pickPhoto(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_rounded, size: 17),
                    label: Text(s.retakePhoto, style: const TextStyle(fontSize: 12)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _processing ? null : () => _pickPhoto(ImageSource.gallery),
                    icon: const Icon(Icons.photo_rounded, size: 17),
                    label: Text(s.pickPhoto, style: const TextStyle(fontSize: 12)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _nameCtrl,
              decoration: InputDecoration(labelText: s.studentName),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _codeCtrl,
              decoration: InputDecoration(labelText: s.studentId),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _groupCtrl,
              decoration: InputDecoration(labelText: s.studentGroup),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s.cancel)),
        ElevatedButton(
          onPressed: _processing ? null : _save,
          child: _processing
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(s.save),
        ),
      ],
    );
  }
}

class _StudentDetailScreen extends StatefulWidget {
  final int studentId;
  const _StudentDetailScreen({required this.studentId});

  @override
  State<_StudentDetailScreen> createState() => _StudentDetailScreenState();
}

class _StudentDetailScreenState extends State<_StudentDetailScreen> {
  final _nameCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _groupCtrl = TextEditingController();
  bool _initialized = false;
  bool _busy = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _groupCtrl.dispose();
    super.dispose();
  }

  Future<void> _addPhoto(Student student, ImageSource source) async {
    final s = AppStrings.of(context);
    final picked = await ImagePicker().pickImage(source: source, maxWidth: 1200, imageQuality: 90);
    if (picked == null || !mounted) return;

    setState(() => _busy = true);
    try {
      final faces = await FaceRecognitionService.instance.extractFacesFromFile(
        picked.path,
        largestOnly: true,
      );
      if (faces.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(s.noFaceInPhoto), backgroundColor: AppColors.late),
          );
        }
        return;
      }
      if (mounted) {
        await context.read<AppProvider>().addPhotoToStudent(
              studentId: student.id!,
              tempPhotoPath: picked.path,
              embedding: faces.first.embedding,
            );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(s.faceDetectedOk), backgroundColor: AppColors.present),
          );
        }
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmDelete(Student student) async {
    final s = AppStrings.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.delete),
        content: Text(s.deleteStudentConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.absent, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.delete),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await context.read<AppProvider>().deleteStudent(student.id!);
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final provider = context.watch<AppProvider>();
    final student = provider.students.where((st) => st.id == widget.studentId).firstOrNull;
    if (student == null) {
      return Scaffold(appBar: AppBar(), body: const SizedBox.shrink());
    }
    if (!_initialized) {
      _nameCtrl.text = student.name;
      _codeCtrl.text = student.studentCode;
      _groupCtrl.text = student.groupName;
      _initialized = true;
    }

    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.editStudent),
        actions: [
          IconButton(
            tooltip: s.delete,
            onPressed: () => _confirmDelete(student),
            icon: const Icon(Icons.delete_outline_rounded, color: AppColors.absent),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _nameCtrl,
                    decoration: InputDecoration(labelText: s.studentName),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _codeCtrl,
                    decoration: InputDecoration(labelText: s.studentId),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _groupCtrl,
                    decoration: InputDecoration(labelText: s.studentGroup),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: () async {
                      if (_nameCtrl.text.trim().isEmpty) return;
                      await provider.updateStudentInfo(
                        student.copyWith(
                          name: _nameCtrl.text.trim(),
                          studentCode: _codeCtrl.text.trim(),
                          groupName: _groupCtrl.text.trim(),
                        ),
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(s.savedSuccess), backgroundColor: AppColors.present),
                        );
                      }
                    },
                    icon: const Icon(Icons.save_rounded),
                    label: Text(s.save),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${student.photos.length} ${s.photosCount}',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              if (_busy) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _busy ? null : () => _addPhoto(student, ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_rounded),
                  label: Text(s.retakePhoto),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : () => _addPhoto(student, ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_rounded),
                  label: Text(s.pickPhoto),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (student.photos.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(Icons.add_a_photo_outlined, size: 42, color: cs.onSurfaceVariant),
                    const SizedBox(height: 8),
                    Text(s.missingPhoto, style: TextStyle(color: cs.onSurfaceVariant)),
                  ],
                ),
              ),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
              ),
              itemCount: student.photos.length,
              itemBuilder: (context, idx) {
                final ph = student.photos[idx];
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: File(ph.imagePath).existsSync()
                          ? Image.file(File(ph.imagePath), fit: BoxFit.cover)
                          : Container(
                              color: cs.primaryContainer,
                              child: const Icon(Icons.broken_image_outlined),
                            ),
                    ),
                    Positioned(
                      top: 4,
                      right: 4,
                      child: InkWell(
                        onTap: () => provider.deletePhotoFromStudent(ph),
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            color: Colors.black54,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.close, size: 15, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}
