import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:math';
import 'dart:typed_data';

import 'package:dio/dio.dart';

class RoboflowTimberDetector {
  RoboflowTimberDetector({required this.apiKey, Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 30),
                sendTimeout: const Duration(seconds: 60),
                receiveTimeout: const Duration(seconds: 60),
              ),
            );

  final String apiKey;
  final Dio _dio;

  Future<RoboflowTimberResult> detect(
    Uint8List imageBytes, {
    required String fileName,
    required String endpoint,
    int? onlyClassId = 0,
    bool applyClientNms = true,
    double clientNmsIouThreshold = 0.5,
    int confidence = 30,
    int overlap = 40,
  }) async {
    final base64Image = base64Encode(imageBytes);

    try {
      final response = await _dio.post<dynamic>(
        endpoint,
        queryParameters: {
          'api_key': apiKey,
          'confidence': confidence,
          'overlap': overlap,
          'max_detections': 32000,
          'format': 'json',
        },
        data: base64Image,
        options: Options(
          headers: const {
            'Content-Type': 'application/x-www-form-urlencoded',
            'Accept': 'application/json',
          },
          responseType: ResponseType.json,
        ),
      );

      final data = response.data;

      final Map<String, dynamic> json;

      if (data is Map<String, dynamic>) {
        json = data;
      } else if (data is Map) {
        json = Map<String, dynamic>.from(data);
      } else {
        throw Exception('Roboflow вернул неожиданный ответ: $data');
      }

      var result = RoboflowTimberResult.fromJson(json);
      if (onlyClassId != null) {
        result = result.filterByClassId(onlyClassId);
      }
      if (applyClientNms) {
        result = result.applyNms(clientNmsIouThreshold);
      }

      return result;
    } on DioException catch (e) {
      developer.log(
        'Roboflow request failed. '
        'Status: ${e.response?.statusCode}. '
        'Data: ${e.response?.data}. '
        'Message: ${e.message}. '
        'Type: ${e.type}',
        name: 'RoboflowTimberDetector',
      );

      throw Exception(
        'Roboflow request failed. '
        'Status: ${e.response?.statusCode}. '
        'Data: ${e.response?.data}. '
        'Message: ${e.message}. '
        'Type: ${e.type}',
      );
    } catch (e) {
      developer.log(
        'Roboflow unknown error: $e',
        name: 'RoboflowTimberDetector',
      );
      throw Exception('Roboflow error: $e');
    }
  }
}

class RoboflowTimberResult {
  const RoboflowTimberResult({
    required this.detections,
    required this.imageWidth,
    required this.imageHeight,
    required this.time,
  });

  final List<RoboflowTimberDetection> detections;
  final int? imageWidth;
  final int? imageHeight;
  final double? time;

  int get count => detections.length;

  RoboflowTimberResult filterByClassId(int classId) {
    return copyWith(
      detections: detections.where((e) => e.classId == classId).toList(),
    );
  }

  RoboflowTimberResult applyNms(double iouThreshold) {
    if (detections.isEmpty) return this;

    final sorted = [...detections]
      ..sort((a, b) => b.confidence.compareTo(a.confidence));

    final selected = <RoboflowTimberDetection>[];

    for (final detection in sorted) {
      var shouldKeep = true;

      for (final alreadySelected in selected) {
        final sameClass = detection.classId == alreadySelected.classId;

        if (!sameClass) {
          continue;
        }

        final iou = detection.iou(alreadySelected);

        if (iou > iouThreshold) {
          shouldKeep = false;
          break;
        }
      }

      if (shouldKeep) {
        selected.add(detection);
      }
    }

    return copyWith(detections: selected);
  }

  RoboflowTimberResult copyWith({
    List<RoboflowTimberDetection>? detections,
    int? imageWidth,
    int? imageHeight,
    double? time,
  }) {
    return RoboflowTimberResult(
      detections: detections ?? this.detections,
      imageWidth: imageWidth ?? this.imageWidth,
      imageHeight: imageHeight ?? this.imageHeight,
      time: time ?? this.time,
    );
  }

  factory RoboflowTimberResult.fromJson(Map<String, dynamic> json) {
    final predictionsRaw = json['predictions'];
    final predictions = predictionsRaw is List ? predictionsRaw : const [];

    final imageRaw = json['image'];

    int? width;
    int? height;

    if (imageRaw is Map) {
      width = _readInt(imageRaw['width']);
      height = _readInt(imageRaw['height']);
    }

    return RoboflowTimberResult(
      detections: predictions
          .whereType<Map>()
          .map(
            (e) =>
                RoboflowTimberDetection.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList(),
      imageWidth:
          width ?? _readInt(json['image_width']) ?? _readInt(json['width']),
      imageHeight:
          height ?? _readInt(json['image_height']) ?? _readInt(json['height']),
      time: _readDoubleNullable(json['time']),
    );
  }

  static int? _readInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is double) return value.round();
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static double? _readDoubleNullable(dynamic value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }
}

class RoboflowTimberDetection {
  const RoboflowTimberDetection({
    required this.label,
    required this.classId,
    required this.confidence,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.points,
  });

  final String label;

  /// В Python ты делаешь:
  /// detections = detections[detections.class_id == 0]
  ///
  /// Вот это поле — аналог class_id.
  final int? classId;

  final double confidence;

  /// Roboflow обычно возвращает x/y как центр bbox.
  final double x;
  final double y;
  final double width;
  final double height;

  final List<RoboflowPoint> points;

  double get left => x - width / 2;
  double get top => y - height / 2;
  double get right => x + width / 2;
  double get bottom => y + height / 2;

  num get area {
    final w = max(0, right - left);
    final h = max(0, bottom - top);
    return w * h;
  }

  double iou(RoboflowTimberDetection other) {
    final intersectionLeft = max(left, other.left);
    final intersectionTop = max(top, other.top);
    final intersectionRight = min(right, other.right);
    final intersectionBottom = min(bottom, other.bottom);

    final intersectionWidth = max(0, intersectionRight - intersectionLeft);
    final intersectionHeight = max(0, intersectionBottom - intersectionTop);
    final intersectionArea = intersectionWidth * intersectionHeight;

    final unionArea = area + other.area - intersectionArea;

    if (unionArea <= 0) return 0;

    return intersectionArea / unionArea;
  }

  factory RoboflowTimberDetection.fromJson(Map<String, dynamic> json) {
    final rawPoints = json['points'];

    return RoboflowTimberDetection(
      label: (json['class'] ?? json['label'] ?? json['class_name'] ?? 'timber')
          .toString(),
      classId: _readIntNullable(
        json['class_id'] ??
            json['classId'] ??
            json['class_index'] ??
            json['classIndex'],
      ),
      confidence: _readDouble(json['confidence']),
      x: _readDouble(json['x']),
      y: _readDouble(json['y']),
      width: _readDouble(json['width']),
      height: _readDouble(json['height']),
      points: rawPoints is List
          ? rawPoints
              .whereType<Map>()
              .map(
                (e) => RoboflowPoint.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList()
          : const [],
    );
  }

  static int? _readIntNullable(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static double _readDouble(dynamic value) {
    if (value == null) return 0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0;
    return 0;
  }
}

class RoboflowPoint {
  const RoboflowPoint({required this.x, required this.y});

  final double x;
  final double y;

  factory RoboflowPoint.fromJson(Map<String, dynamic> json) {
    return RoboflowPoint(x: _readDouble(json['x']), y: _readDouble(json['y']));
  }

  static double _readDouble(dynamic value) {
    if (value == null) return 0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0;
    return 0;
  }
}
