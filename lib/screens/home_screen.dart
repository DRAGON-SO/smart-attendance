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

class HomeScreen extends StatelessWidget {
  final VoidCallback onStartCamera;
  final VoidCallback onStartVideo;
  final VoidCallback onOpenStudents;
  final VoidCallback onOpenRecords;
  final VoidCallback onOpenSettings;

  const HomeScreen({
    super.key,
    required this.onStartCamera,
    required this.onStartVideo,
    required this.onOpenStudents,
    required this.onOpenRecords,
    required this.onOpenSettings,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final provider = context.watch<AppProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;

    final entries = provider.todayEntries;
    final total = entries.length;
    final presentCount = entries.where((e) => e.status == AttendanceStatus.present).length;
    final lateCount = entries.where((e) => e.status == AttendanceStatus.late).length;
    final absentCount = entries.where((e) => e.status == AttendanceStatus.absent).length;
    final checkedOutCount = entries.where((e) => e.checkOutTime != null).length;
    final attended = presentCount + lateCount;
    final rate = total > 0 ? attended / total : 0.0;

    final recent = provider.recentTodayActivity;
    final timeFmt = DateFormat('hh:mm a');
    final dateFmt = DateFormat('EEEE, d MMM yyyy', provider.languageCode);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: cs.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.face_retouching_natural, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.appName, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, height: 1.15)),
                  Text(
                    provider.institutionName.isNotEmpty ? provider.institutionName : s.appTagline,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant, fontWeight: FontWeight.w400),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: s.language,
            onPressed: () => provider.setLanguage(provider.isArabic ? 'en' : 'ar'),
            icon: Text(
              provider.isArabic ? 'EN' : 'ع',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: cs.primary),
            ),
          ),
          IconButton(
            tooltip: s.themeMode,
            onPressed: () => provider.setThemeMode(isDark ? ThemeMode.light : ThemeMode.dark),
            icon: Icon(isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
          ),
          IconButton(
            tooltip: s.settings,
            onPressed: onOpenSettings,
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => provider.init(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            // Hero Attendance Overview Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isDark
                      ? [const Color(0xFF0F4C46), const Color(0xFF132E2B)]
                      : [AppColors.primary, const Color(0xFF0E8F85)],
                  begin: AlignmentDirectional.topStart,
                  end: AlignmentDirectional.bottomEnd,
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              provider.teacherName.isNotEmpty
                                  ? '${s.welcomeBack}، ${provider.teacherName}'
                                  : s.welcomeBack,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              dateFmt.format(DateTime.now()),
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12.5),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          '${(rate * 100).round()}%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: rate,
                      minHeight: 8,
                      backgroundColor: Colors.white.withValues(alpha: 0.22),
                      valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Text(
                        '${s.attendanceRate}: $attended / $total',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.92), fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                      const Spacer(),
                      if (provider.className.isNotEmpty)
                        Text(
                          provider.className,
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12),
                        ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 4 Metric Tiles
            Row(
              children: [
                Expanded(
                  child: _MetricTile(
                    label: s.present,
                    value: '$presentCount',
                    color: isDark ? const Color(0xFF34D399) : AppColors.present,
                    bg: isDark ? AppColors.presentSoftDark : AppColors.presentSoftLight,
                    icon: Icons.check_circle_outline_rounded,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MetricTile(
                    label: s.late,
                    value: '$lateCount',
                    color: isDark ? const Color(0xFFFBBF24) : AppColors.late,
                    bg: isDark ? AppColors.lateSoftDark : AppColors.lateSoftLight,
                    icon: Icons.schedule_rounded,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _MetricTile(
                    label: s.absent,
                    value: '$absentCount',
                    color: isDark ? const Color(0xFFF87171) : AppColors.absent,
                    bg: isDark ? AppColors.absentSoftDark : AppColors.absentSoftLight,
                    icon: Icons.person_off_outlined,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MetricTile(
                    label: s.checkedOut,
                    value: '$checkedOutCount',
                    color: isDark ? const Color(0xFF60A5FA) : AppColors.checkedOut,
                    bg: isDark ? AppColors.checkedOutSoftDark : AppColors.checkedOutSoftLight,
                    icon: Icons.logout_rounded,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 22),

            Text(
              s.quickActions,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),

            Row(
              children: [
                Expanded(
                  child: _ActionCard(
                    icon: Icons.videocam_rounded,
                    title: s.startLiveCamera,
                    subtitle: s.startLiveCameraDesc,
                    accent: cs.primary,
                    onTap: onStartCamera,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ActionCard(
                    icon: Icons.video_file_rounded,
                    title: s.scanVideo,
                    subtitle: s.scanVideoDesc,
                    accent: isDark ? const Color(0xFF60A5FA) : AppColors.checkedOut,
                    onTap: onStartVideo,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _ActionCard(
                    icon: Icons.person_add_alt_1_rounded,
                    title: s.addStudents,
                    subtitle: s.addStudentsDesc,
                    accent: isDark ? const Color(0xFFFBBF24) : AppColors.late,
                    onTap: onOpenStudents,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ActionCard(
                    icon: Icons.picture_as_pdf_rounded,
                    title: s.exportPdf,
                    subtitle: s.exportPdfDesc,
                    accent: isDark ? const Color(0xFFF87171) : AppColors.absent,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => PdfPreviewScreen(dateKey: provider.todayKey),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),

            const SizedBox(height: 22),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  s.recentActivity,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                if (recent.isNotEmpty)
                  TextButton(
                    onPressed: onOpenRecords,
                    child: Text(s.viewAll),
                  ),
              ],
            ),
            const SizedBox(height: 6),

            if (recent.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 18),
                  child: Column(
                    children: [
                      Icon(Icons.qr_code_scanner_rounded, size: 42, color: cs.onSurfaceVariant.withValues(alpha: 0.6)),
                      const SizedBox(height: 10),
                      Text(
                        s.noActivityYet,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13.5),
                      ),
                    ],
                  ),
                ),
              )
            else
              Card(
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: recent.length,
                  separatorBuilder: (_, _) => const Divider(),
                  itemBuilder: (context, idx) {
                    final entry = recent[idx];
                    final photoPath = entry.student.primaryPhotoPath;
                    final inStr = entry.checkInTime != null ? timeFmt.format(entry.checkInTime!) : '—';
                    final outStr = entry.checkOutTime != null ? timeFmt.format(entry.checkOutTime!) : null;
                    return ListTile(
                      leading: CircleAvatar(
                        radius: 21,
                        backgroundColor: cs.primaryContainer,
                        backgroundImage: photoPath != null && File(photoPath).existsSync()
                            ? FileImage(File(photoPath))
                            : null,
                        child: photoPath == null || !File(photoPath).existsSync()
                            ? Text(
                                entry.student.name.isNotEmpty ? entry.student.name[0] : '?',
                                style: TextStyle(color: cs.primary, fontWeight: FontWeight.w700),
                              )
                            : null,
                      ),
                      title: Text(
                        entry.student.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                      ),
                      subtitle: Text(
                        outStr != null
                            ? '${s.checkInTime}: $inStr  •  ${s.checkOutTime}: $outStr'
                            : '${s.checkInTime}: $inStr',
                        style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                      ),
                      trailing: StatusBadge(
                        status: entry.status,
                        checkedOut: entry.checkOutTime != null,
                        compact: true,
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final Color bg;
  final IconData icon;

  const _MetricTile({
    required this.label,
    required this.value,
    required this.color,
    required this.bg,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outline, width: 1),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(11)),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: cs.onSurface, height: 1.1),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final VoidCallback onTap;

  const _ActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: cs.outline, width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: accent, size: 22),
            ),
            const SizedBox(height: 11),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant, height: 1.3),
            ),
          ],
        ),
      ),
    );
  }
}
