import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../services/yolo_world_detector.dart';
import 'detection_painter.dart';

class ImageWithDetections extends StatelessWidget {
  const ImageWithDetections({
    super.key,
    required this.imageBytes,
    required this.detections,
    required this.originalImageWidth,
    required this.originalImageHeight,
  });

  final Uint8List imageBytes;
  final List<RoboflowTimberDetection> detections;
  final int? originalImageWidth;
  final int? originalImageHeight;

  @override
  Widget build(BuildContext context) {
    final imageWidth = originalImageWidth;
    final imageHeight = originalImageHeight;

    if (imageWidth == null ||
        imageHeight == null ||
        imageWidth <= 0 ||
        imageHeight <= 0) {
      return Image.memory(
        imageBytes,
        fit: BoxFit.contain,
        width: double.infinity,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final displayedHeight = maxWidth * imageHeight / imageWidth;

        return SizedBox(
          width: maxWidth,
          height: displayedHeight,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.memory(imageBytes, fit: BoxFit.contain),
              CustomPaint(
                painter: DetectionPainter(
                  detections: detections,
                  originalImageWidth: imageWidth.toDouble(),
                  originalImageHeight: imageHeight.toDouble(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
