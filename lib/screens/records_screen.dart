import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../models/models.dart';
import '../state/app_provider.dart';
import '../widgets/status_badge.dart';
import 'pdf_preview_screen.dart';

class RecordsScreen extends StatefulWidget {
  final VoidCallback onOpenSettings;

  const RecordsScreen({super.key, required this.onOpenSettings});

  @override
  State<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends State<RecordsScreen> {
  final _searchCtrl = TextEditingController();
  int _statusFilter = 0; // 0=all, 1=present, 2=late, 3=absent, 4=checkedOut

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate(AppProvider provider) async {
    final current = DateTime.tryParse(provider.selectedDateKey) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      await provider.selectDate(DateFormat('yyyy-MM-dd').format(picked));
    }
  }

  Future<void> _openManualEdit(StudentAttendanceEntry entry, String dateKey) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _ManualEditSheet(entry: entry, dateKey: dateKey),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final provider = context.watch<AppProvider>();
    final cs = Theme.of(context).colorScheme;
    final timeFmt = DateFormat('hh:mm a');

    final allEntries = provider.selectedEntries;
    final query = _searchCtrl.text.trim().toLowerCase();

    final presentCount = allEntries.where((e) => e.status == AttendanceStatus.present).length;
    final lateCount = allEntries.where((e) => e.status == AttendanceStatus.late).length;
    final absentCount = allEntries.where((e) => e.status == AttendanceStatus.absent).length;
    final outCount = allEntries.where((e) => e.checkOutTime != null).length;

    final filtered = allEntries.where((e) {
      final matchesFilter = switch (_statusFilter) {
        1 => e.status == AttendanceStatus.present,
        2 => e.status == AttendanceStatus.late,
        3 => e.status == AttendanceStatus.absent,
        4 => e.checkOutTime != null,
        _ => true,
      };
      if (!matchesFilter) return false;
      if (query.isEmpty) return true;
      return e.student.name.toLowerCase().contains(query) ||
          e.student.studentCode.toLowerCase().contains(query);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(s.recordsTitle),
        actions: [
          IconButton(
            tooltip: s.settings,
            onPressed: widget.onOpenSettings,
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => PdfPreviewScreen(dateKey: provider.selectedDateKey),
            ),
          );
        },
        icon: const Icon(Icons.picture_as_pdf_rounded),
        label: Text(s.exportPdfReport, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: Column(
        children: [
          // Date picker bar
          Container(
            color: cs.surface,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(
              children: [
                InkWell(
                  onTap: () => _pickDate(provider),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: cs.primaryContainer.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.calendar_today_rounded, size: 18, color: cs.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            provider.selectedDateKey,
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, color: cs.primary),
                          ),
                        ),
                        Icon(Icons.arrow_drop_down_rounded, color: cs.primary),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: s.searchStudents,
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  ),
                ),
              ],
            ),
          ),

          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                ChoiceChip(
                  label: Text('${s.all} (${allEntries.length})'),
                  selected: _statusFilter == 0,
                  onSelected: (_) => setState(() => _statusFilter = 0),
                ),
                const SizedBox(width: 7),
                ChoiceChip(
                  label: Text('${s.present} ($presentCount)'),
                  selected: _statusFilter == 1,
                  onSelected: (_) => setState(() => _statusFilter = 1),
                ),
                const SizedBox(width: 7),
                ChoiceChip(
                  label: Text('${s.late} ($lateCount)'),
                  selected: _statusFilter == 2,
                  onSelected: (_) => setState(() => _statusFilter = 2),
                ),
                const SizedBox(width: 7),
                ChoiceChip(
                  label: Text('${s.absent} ($absentCount)'),
                  selected: _statusFilter == 3,
                  onSelected: (_) => setState(() => _statusFilter = 3),
                ),
                const SizedBox(width: 7),
                ChoiceChip(
                  label: Text('${s.checkedOut} ($outCount)'),
                  selected: _statusFilter == 4,
                  onSelected: (_) => setState(() => _statusFilter = 4),
                ),
              ],
            ),
          ),

          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text(
                      allEntries.isEmpty ? s.noStudentsYet : s.noActivityYet,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 92),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, idx) {
                      final entry = filtered[idx];
                      final photoPath = entry.student.primaryPhotoPath;
                      final hasFile = photoPath != null && File(photoPath).existsSync();
                      final inStr = entry.checkInTime != null ? timeFmt.format(entry.checkInTime!) : s.notRecorded;
                      final outStr = entry.checkOutTime != null ? timeFmt.format(entry.checkOutTime!) : s.notRecorded;
                      final srcIcon = entry.source == AttendanceSource.camera
                          ? Icons.videocam_outlined
                          : (entry.source == AttendanceSource.video
                              ? Icons.video_file_outlined
                              : Icons.edit_outlined);

                      return Card(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => _openManualEdit(entry, provider.selectedDateKey),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 22,
                                  backgroundColor: cs.primaryContainer,
                                  backgroundImage: hasFile ? FileImage(File(photoPath)) : null,
                                  child: !hasFile
                                      ? Text(
                                          entry.student.name.isNotEmpty ? entry.student.name[0] : '?',
                                          style: TextStyle(color: cs.primary, fontWeight: FontWeight.w700),
                                        )
                                      : null,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        entry.student.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                                      ),
                                      const SizedBox(height: 3),
                                      Wrap(
                                        spacing: 12,
                                        runSpacing: 2,
                                        crossAxisAlignment: WrapCrossAlignment.center,
                                        children: [
                                          Text(
                                            '${s.checkInTime}: $inStr',
                                            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                                          ),
                                          Text(
                                            '${s.checkOutTime}: $outStr',
                                            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                                          ),
                                          if (entry.status != AttendanceStatus.absent)
                                            Icon(srcIcon, size: 14, color: cs.onSurfaceVariant),
                                        ],
                                      ),
                                      if (entry.notes.isNotEmpty)
                                        Padding(
                                          padding: const EdgeInsets.only(top: 2),
                                          child: Text(
                                            entry.notes,
                                            style: TextStyle(fontSize: 11.5, color: cs.primary),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                StatusBadge(
                                  status: entry.status,
                                  checkedOut: entry.checkOutTime != null,
                                  compact: true,
                                ),
                              ],
                            ),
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

class _ManualEditSheet extends StatefulWidget {
  final StudentAttendanceEntry entry;
  final String dateKey;

  const _ManualEditSheet({required this.entry, required this.dateKey});

  @override
  State<_ManualEditSheet> createState() => _ManualEditSheetState();
}

class _ManualEditSheetState extends State<_ManualEditSheet> {
  late AttendanceStatus _status;
  DateTime? _checkIn;
  DateTime? _checkOut;
  late TextEditingController _notesCtrl;

  @override
  void initState() {
    super.initState();
    _status = widget.entry.status;
    _checkIn = widget.entry.checkInTime;
    _checkOut = widget.entry.checkOutTime;
    _notesCtrl = TextEditingController(text: widget.entry.notes);
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickTime({required bool isCheckIn}) async {
    final base = (isCheckIn ? _checkIn : _checkOut) ?? DateTime.now();
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(base),
    );
    if (picked == null) return;
    final date = DateTime.tryParse(widget.dateKey) ?? DateTime.now();
    final dt = DateTime(date.year, date.month, date.day, picked.hour, picked.minute);
    setState(() {
      if (isCheckIn) {
        _checkIn = dt;
        if (_status == AttendanceStatus.absent) _status = AttendanceStatus.present;
      } else {
        _checkOut = dt;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final timeFmt = DateFormat('hh:mm a');
    final provider = context.read<AppProvider>();

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          4,
          16,
          MediaQuery.of(context).viewInsets.bottom + 18,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.entry.student.name,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              Text(
                s.manualEdit,
                style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              SegmentedButton<AttendanceStatus>(
                segments: [
                  ButtonSegment(value: AttendanceStatus.present, label: Text(s.present)),
                  ButtonSegment(value: AttendanceStatus.late, label: Text(s.late)),
                  ButtonSegment(value: AttendanceStatus.absent, label: Text(s.absent)),
                ],
                selected: {_status},
                onSelectionChanged: (sel) {
                  setState(() {
                    _status = sel.first;
                    if (_status == AttendanceStatus.absent) {
                      _checkIn = null;
                      _checkOut = null;
                    } else {
                      _checkIn ??= DateTime.now();
                    }
                  });
                },
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickTime(isCheckIn: true),
                      icon: const Icon(Icons.login_rounded, size: 17),
                      label: Text(_checkIn != null ? timeFmt.format(_checkIn!) : s.checkInTime),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (_checkIn != null)
                    IconButton(
                      tooltip: s.clearTime,
                      onPressed: () => setState(() => _checkIn = null),
                      icon: const Icon(Icons.close_rounded, size: 18),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickTime(isCheckIn: false),
                      icon: const Icon(Icons.logout_rounded, size: 17),
                      label: Text(_checkOut != null ? timeFmt.format(_checkOut!) : s.checkOutTime),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (_checkOut != null)
                    IconButton(
                      tooltip: s.clearTime,
                      onPressed: () => setState(() => _checkOut = null),
                      icon: const Icon(Icons.close_rounded, size: 18),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _notesCtrl,
                decoration: InputDecoration(labelText: s.notes),
                maxLines: 2,
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () async {
                  final rec = AttendanceRecord(
                    id: widget.entry.record?.id,
                    studentId: widget.entry.student.id!,
                    dateKey: widget.dateKey,
                    status: _status,
                    checkInTime: _status == AttendanceStatus.absent ? null : _checkIn,
                    checkOutTime: _status == AttendanceStatus.absent ? null : _checkOut,
                    source: AttendanceSource.manual,
                    notes: _notesCtrl.text.trim(),
                  );
                  await provider.saveManualAttendance(rec);
                  if (context.mounted) {
                    Navigator.pop(context);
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
    );
  }
}
