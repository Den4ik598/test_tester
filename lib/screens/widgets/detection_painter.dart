import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../services/yolo_world_detector.dart';

class DetectionPainter extends CustomPainter {
  const DetectionPainter({
    required this.detections,
    required this.originalImageWidth,
    required this.originalImageHeight,
  });

  final List<RoboflowTimberDetection> detections;
  final double originalImageWidth;
  final double originalImageHeight;

  @override
  void paint(Canvas canvas, Size size) {
    if (originalImageWidth <= 0 || originalImageHeight <= 0) {
      return;
    }

    final scaleX = size.width / originalImageWidth;
    final scaleY = size.height / originalImageHeight;

    final boxPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = Colors.red;

    for (final detection in detections) {
      if (detection.width <= 0 || detection.height <= 0) {
        continue;
      }

      final left = detection.left * scaleX;
      final top = detection.top * scaleY;
      final right = detection.right * scaleX;
      final bottom = detection.bottom * scaleY;

      final rect = Rect.fromLTRB(
        math.max(0, left),
        math.max(0, top),
        math.min(size.width, right),
        math.min(size.height, bottom),
      );

      canvas.drawRect(rect, boxPaint);
    }
  }

  @override
  bool shouldRepaint(covariant DetectionPainter oldDelegate) {
    return oldDelegate.detections != detections ||
        oldDelegate.originalImageWidth != originalImageWidth ||
        oldDelegate.originalImageHeight != originalImageHeight;
  }
}
