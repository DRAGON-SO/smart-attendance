import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/models.dart';

class FaceOverlayPainter extends CustomPainter {
  final List<DetectedFaceResult> faces;
  final Size imageSize;
  final bool isFrontCamera;

  FaceOverlayPainter({
    required this.faces,
    required this.imageSize,
    required this.isFrontCamera,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (faces.isEmpty || imageSize.isEmpty) return;

    // BoxFit.cover scaling mapping from oriented image coords -> preview widget coords
    final scaleX = size.width / imageSize.width;
    final scaleY = size.height / imageSize.height;
    final scale = scaleX > scaleY ? scaleX : scaleY;

    final renderedW = imageSize.width * scale;
    final renderedH = imageSize.height * scale;
    final offsetX = (size.width - renderedW) / 2;
    final offsetY = (size.height - renderedH) / 2;

    for (final face in faces) {
      double left = face.boundingBox.left * scale + offsetX;
      double right = face.boundingBox.right * scale + offsetX;
      final top = face.boundingBox.top * scale + offsetY;
      final bottom = face.boundingBox.bottom * scale + offsetY;

      if (isFrontCamera) {
        final mirroredLeft = size.width - right;
        final mirroredRight = size.width - left;
        left = mirroredLeft;
        right = mirroredRight;
      }

      final rect = Rect.fromLTRB(left, top, right, bottom);
      final color = face.isRecognized ? AppColors.primaryLight : const Color(0xFFF59E0B);

      // Subtle translucent fill
      final fillPaint = Paint()
        ..color = color.withValues(alpha: 0.12)
        ..style = PaintingStyle.fill;
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(14)),
        fillPaint,
      );

      // Crisp corner brackets
      final bracketPaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round;

      final len = (rect.shortestSide * 0.22).clamp(14.0, 34.0);
      final path = Path()
        // top-left
        ..moveTo(rect.left, rect.top + len)
        ..lineTo(rect.left, rect.top + 8)
        ..quadraticBezierTo(rect.left, rect.top, rect.left + 8, rect.top)
        ..lineTo(rect.left + len, rect.top)
        // top-right
        ..moveTo(rect.right - len, rect.top)
        ..lineTo(rect.right - 8, rect.top)
        ..quadraticBezierTo(rect.right, rect.top, rect.right, rect.top + 8)
        ..lineTo(rect.right, rect.top + len)
        // bottom-right
        ..moveTo(rect.right, rect.bottom - len)
        ..lineTo(rect.right, rect.bottom - 8)
        ..quadraticBezierTo(rect.right, rect.bottom, rect.right - 8, rect.bottom)
        ..lineTo(rect.right - len, rect.bottom)
        // bottom-left
        ..moveTo(rect.left + len, rect.bottom)
        ..lineTo(rect.left + 8, rect.bottom)
        ..quadraticBezierTo(rect.left, rect.bottom, rect.left, rect.bottom - 8)
        ..lineTo(rect.left, rect.bottom - len);
      canvas.drawPath(path, bracketPaint);

      // Name & confidence pill above face
      final pct = (face.similarity * 100).round();
      final labelText = face.isRecognized ? '${face.label}  $pct%' : face.label;
      final tp = TextPainter(
        text: TextSpan(
          text: labelText,
          style: const TextStyle(
            fontFamily: 'Cairo',
            color: Colors.white,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.rtl,
      )..layout(maxWidth: size.width * 0.72);

      const padH = 10.0;
      const padV = 4.0;
      final pillW = tp.width + padH * 2;
      final pillH = tp.height + padV * 2;
      final pillLeft = (rect.center.dx - pillW / 2).clamp(8.0, size.width - pillW - 8.0);
      final pillTop = (rect.top - pillH - 8).clamp(8.0, size.height - pillH - 8.0);

      final pillRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(pillLeft, pillTop, pillW, pillH),
        const Radius.circular(10),
      );
      canvas.drawRRect(pillRect, Paint()..color = color.withValues(alpha: 0.92));
      tp.paint(canvas, Offset(pillLeft + padH, pillTop + padV));
    }
  }

  @override
  bool shouldRepaint(covariant FaceOverlayPainter oldDelegate) {
    return oldDelegate.faces != faces ||
        oldDelegate.imageSize != imageSize ||
        oldDelegate.isFrontCamera != isFrontCamera;
  }
}
