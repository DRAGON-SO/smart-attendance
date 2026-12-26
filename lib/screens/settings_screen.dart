import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../state/app_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late TextEditingController _instCtrl;
  late TextEditingController _teacherCtrl;
  late TextEditingController _classCtrl;

  @override
  void initState() {
    super.initState();
    final p = context.read<AppProvider>();
    _instCtrl = TextEditingController(text: p.institutionName);
    _teacherCtrl = TextEditingController(text: p.teacherName);
    _classCtrl = TextEditingController(text: p.className);
  }

  @override
  void dispose() {
    _instCtrl.dispose();
    _teacherCtrl.dispose();
    _classCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    final s = AppStrings.of(context);
    await context.read<AppProvider>().updateProfile(
          institutionName: _instCtrl.text,
          teacherName: _teacherCtrl.text,
          className: _classCtrl.text,
        );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.savedSuccess), backgroundColor: AppColors.present),
      );
    }
  }

  Future<void> _pickCutoff(AppProvider provider) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: provider.lateCutoffTime,
    );
    if (picked != null) {
      await provider.setLateCutoffTime(picked);
    }
  }

  Future<void> _confirmAction({
    required String title,
    required String message,
    required Future<void> Function() onConfirm,
  }) async {
    final s = AppStrings.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.absent, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.confirm),
          ),
        ],
      ),
    );
    if (ok == true) {
      await onConfirm();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.done), backgroundColor: AppColors.primary),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final provider = context.watch<AppProvider>();
    final cs = Theme.of(context).colorScheme;
    final cutoffStr = provider.lateCutoffTime.format(context);

    return Scaffold(
      appBar: AppBar(title: Text(s.settingsTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
        children: [
          // Language & Theme
          _SectionTitle(title: s.appearanceAndLang),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(s.language, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                  const SizedBox(height: 8),
                  SegmentedButton<String>(
                    segments: [
                      ButtonSegment(value: 'ar', label: Text(s.arabic)),
                      ButtonSegment(value: 'en', label: Text(s.english)),
                    ],
                    selected: {provider.languageCode},
                    onSelectionChanged: (sel) => provider.setLanguage(sel.first),
                  ),
                  const SizedBox(height: 16),
                  Text(s.themeMode, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                  const SizedBox(height: 8),
                  SegmentedButton<ThemeMode>(
                    segments: [
                      ButtonSegment(
                        value: ThemeMode.light,
                        icon: const Icon(Icons.light_mode_outlined, size: 17),
                        label: Text(s.lightMode),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        icon: const Icon(Icons.dark_mode_outlined, size: 17),
                        label: Text(s.darkMode),
                      ),
                      ButtonSegment(
                        value: ThemeMode.system,
                        icon: const Icon(Icons.brightness_auto_outlined, size: 17),
                        label: Text(s.systemMode),
                      ),
                    ],
                    selected: {provider.themeMode},
                    onSelectionChanged: (sel) => provider.setThemeMode(sel.first),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),

          // Institution & Teacher Profile
          _SectionTitle(title: s.institutionInfo),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _instCtrl,
                    decoration: InputDecoration(
                      labelText: s.institutionName,
                      prefixIcon: const Icon(Icons.school_outlined),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _teacherCtrl,
                    decoration: InputDecoration(
                      labelText: s.teacherName,
                      prefixIcon: const Icon(Icons.person_outline_rounded),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _classCtrl,
                    decoration: InputDecoration(
                      labelText: s.className,
                      prefixIcon: const Icon(Icons.class_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: _saveProfile,
                    icon: const Icon(Icons.save_rounded),
                    label: Text(s.save),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),

          // AI Recognition & Attendance Rules
          _SectionTitle(title: s.recognitionSettings),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.schedule_rounded, color: cs.primary),
                    title: Text(s.lateCutoff, style: const TextStyle(fontWeight: FontWeight.w700)),
                    trailing: FilledButton.tonal(
                      onPressed: () => _pickCutoff(provider),
                      child: Text(cutoffStr, style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                  const Divider(),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(s.matchThreshold, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                      Text(
                        '${(provider.matchThreshold * 100).round()}%',
                        style: TextStyle(fontWeight: FontWeight.w700, color: cs.primary),
                      ),
                    ],
                  ),
                  Slider(
                    value: provider.matchThreshold,
                    min: 0.45,
                    max: 0.85,
                    divisions: 16,
                    onChanged: (v) => provider.setMatchThreshold(v),
                  ),
                  Text(
                    s.matchThresholdHint,
                    style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(s.videoInterval, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                      Text(
                        '${provider.videoIntervalSeconds.toStringAsFixed(1)} ${s.secondsUnit}',
                        style: TextStyle(fontWeight: FontWeight.w700, color: cs.primary),
                      ),
                    ],
                  ),
                  Slider(
                    value: provider.videoIntervalSeconds,
                    min: 0.5,
                    max: 4.0,
                    divisions: 7,
                    onChanged: (v) => provider.setVideoIntervalSeconds(v),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),

          // Offline AI Status
          _SectionTitle(title: s.aiEngineStatus),
          Card(
            child: ListTile(
              leading: Icon(
                provider.faceService.isReady ? Icons.verified_user_rounded : Icons.hourglass_top_rounded,
                color: provider.faceService.isReady ? AppColors.present : AppColors.late,
              ),
              title: Text(
                provider.faceService.isReady ? s.offlineReady : s.aiNotReady,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: Text(
                'MobileFaceNet ${provider.faceService.inputSize}x${provider.faceService.inputSize} • ${s.embeddingsStored}: ${provider.totalEmbeddingsCount}',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
            ),
          ),

          const SizedBox(height: 18),

          // Data Management
          _SectionTitle(title: s.dataManagement),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.event_busy_outlined, color: AppColors.late),
                  title: Text(s.clearTodayLogs, style: const TextStyle(fontWeight: FontWeight.w700)),
                  onTap: () => _confirmAction(
                    title: s.clearTodayLogs,
                    message: s.confirmClearToday,
                    onConfirm: provider.clearTodayRecords,
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.delete_forever_outlined, color: AppColors.absent),
                  title: Text(
                    s.clearAllData,
                    style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.absent),
                  ),
                  onTap: () => _confirmAction(
                    title: s.clearAllData,
                    message: s.confirmClearAll,
                    onConfirm: provider.clearAllData,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  const _SectionTitle({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}
