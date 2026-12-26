import 'package:flutter/material.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../models/models.dart';

class StatusBadge extends StatelessWidget {
  final AttendanceStatus status;
  final bool checkedOut;
  final bool compact;

  const StatusBadge({
    super.key,
    required this.status,
    this.checkedOut = false,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Color fg;
    Color bg;
    String label;
    IconData icon;

    switch (status) {
      case AttendanceStatus.present:
        fg = isDark ? const Color(0xFF34D399) : AppColors.present;
        bg = isDark ? AppColors.presentSoftDark : AppColors.presentSoftLight;
        label = checkedOut ? s.checkedOut : s.present;
        icon = checkedOut ? Icons.logout_rounded : Icons.check_circle_rounded;
        if (checkedOut) {
          fg = isDark ? const Color(0xFF60A5FA) : AppColors.checkedOut;
          bg = isDark ? AppColors.checkedOutSoftDark : AppColors.checkedOutSoftLight;
        }
        break;
      case AttendanceStatus.late:
        fg = isDark ? const Color(0xFFFBBF24) : AppColors.late;
        bg = isDark ? AppColors.lateSoftDark : AppColors.lateSoftLight;
        label = checkedOut ? '${s.late} • ${s.checkedOut}' : s.late;
        icon = Icons.schedule_rounded;
        break;
      case AttendanceStatus.absent:
        fg = isDark ? const Color(0xFFF87171) : AppColors.absent;
        bg = isDark ? AppColors.absentSoftDark : AppColors.absentSoftLight;
        label = s.absent;
        icon = Icons.cancel_outlined;
        break;
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: compact ? 13 : 14, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: compact ? 11.5 : 12,
              fontWeight: FontWeight.w700,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}
