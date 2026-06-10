import 'package:counter_test_clean/screens/widgets/image_with_detections.dart';
import 'package:counter_test_clean/screens/widgets/roboflow_model_dropdown.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/preprocess_image_with_opencv.dart';
import '../services/yolo_world_detector.dart';

class SingleImageScreen extends StatefulWidget {
  const SingleImageScreen({super.key});

  @override
  State<SingleImageScreen> createState() => _SingleImageScreenState();
}

class _SingleImageScreenState extends State<SingleImageScreen> {
  final _picker = ImagePicker();

  final _detector = RoboflowTimberDetector(apiKey: 'BbOeeYXte044a0gP52gt');

  Uint8List? _imageBytes;
  List<RoboflowTimberDetection> _detections = const [];

  bool _isInferring = false;
  String? _fileName;
  String? _statusMessage;

  RoboflowBoardModel _selectedModel = roboflowBoardModels.first;
  bool _applyBlackAndWhite = false;
  bool _applySharpness = false;
  int _confidence = 30;
  int _overlap = 40;

  int? _imageWidth;
  int? _imageHeight;

  Future<void> _pickAndPredict() async {
    final file = await _picker.pickImage(source: ImageSource.gallery);

    if (file == null) {
      return;
    }

    final bytes = await file.readAsBytes();

    late final Uint8List modelImageBytes;

    try {
      modelImageBytes = PreprocessImageWithOpencv.preprocessImageWithOpenCv(
        file.path,
        blackAndWhite: _applyBlackAndWhite,
        sharpen: _applySharpness,
      );
    } catch (e) {
      debugPrint('OpenCV preprocessing failed: $e');
      modelImageBytes = bytes;
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _fileName = file.name;
      _imageBytes = modelImageBytes;
      _detections = const [];
      _imageWidth = null;
      _imageHeight = null;
      _isInferring = true;
      _statusMessage = null;
    });

    try {
      final decodedSize = await PreprocessImageWithOpencv.readImageSize(
        modelImageBytes,
      );

      final result = await _detector.detect(
        modelImageBytes,
        endpoint: _selectedModel.endpoint,
        fileName: file.name,
        onlyClassId: null,
        applyClientNms: true,
        clientNmsIouThreshold: 0.72,
        confidence: _confidence,
        overlap: _overlap,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _detections = result.detections;
        _imageWidth = result.imageWidth ?? decodedSize.width;
        _imageHeight = result.imageHeight ?? decodedSize.height;
        _isInferring = false;
        _statusMessage = result.detections.isEmpty
            ? '${_selectedModel.label} не нашла доски'
            : '${_selectedModel.label}: найдено ${result.detections.length}';
      });
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isInferring = false;
        _statusMessage = 'Ошибка ${_selectedModel.label}: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final image = _imageBytes;

    return Scaffold(
      appBar: AppBar(title: const Text('Roboflow YOLO доски')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _isInferring ? null : _pickAndPredict,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Загрузить фото'),
                  ),
                ),
                const SizedBox(width: 12),
                _CountBadge(
                  count: _detections.length,
                  isProcessing: _isInferring,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: RoboflowModelDropdown(
              value: _selectedModel,
              enabled: !_isInferring,
              onChanged: (model) {
                setState(() => _selectedModel = model);
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: _PreprocessOptions(
              blackAndWhite: _applyBlackAndWhite,
              sharpness: _applySharpness,
              enabled: !_isInferring,
              onBlackAndWhiteChanged: (value) {
                setState(() => _applyBlackAndWhite = value);
              },
              onSharpnessChanged: (value) {
                setState(() => _applySharpness = value);
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: _InferenceOptions(
              confidence: _confidence,
              overlap: _overlap,
              enabled: !_isInferring,
              onConfidenceChanged: (value) {
                setState(() => _confidence = value);
              },
              onOverlapChanged: (value) {
                setState(() => _overlap = value);
              },
            ),
          ),
          if (_fileName != null || _statusMessage != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _statusMessage ?? _fileName!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          if (_isInferring) const LinearProgressIndicator(minHeight: 2),
          if (image == null)
            const SizedBox(height: 360, child: _EmptyState())
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Theme.of(
                          context,
                        ).colorScheme.surfaceContainerHighest,
                      ),
                      child: ImageWithDetections(
                        imageBytes: image,
                        detections: _detections,
                        originalImageWidth: _imageWidth,
                        originalImageHeight: _imageHeight,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (_detections.isNotEmpty)
                    _DetectionSummary(detections: _detections),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _InferenceOptions extends StatelessWidget {
  const _InferenceOptions({
    required this.confidence,
    required this.overlap,
    required this.enabled,
    required this.onConfidenceChanged,
    required this.onOverlapChanged,
  });

  final int confidence;
  final int overlap;
  final bool enabled;
  final ValueChanged<int> onConfidenceChanged;
  final ValueChanged<int> onOverlapChanged;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: const InputDecoration(
        prefixIcon: Icon(Icons.tune_outlined),
        labelText: 'Параметры модели',
        border: OutlineInputBorder(),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _InferenceSlider(
            label: 'Confidence',
            value: confidence,
            enabled: enabled,
            onChanged: onConfidenceChanged,
          ),
          _InferenceSlider(
            label: 'Overlap',
            value: overlap,
            enabled: enabled,
            onChanged: onOverlapChanged,
          ),
        ],
      ),
    );
  }
}

class _InferenceSlider extends StatelessWidget {
  const _InferenceSlider({
    required this.label,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final String label;
  final int value;
  final bool enabled;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Row(
      children: [
        SizedBox(
          width: 52,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall,
          ),
        ),
        Expanded(
          child: Slider(
            value: value.toDouble(),
            min: 0,
            max: 50,
            divisions: 50,
            label: value.toString(),
            onChanged: enabled
                ? (newValue) => onChanged(newValue.round())
                : null,
          ),
        ),
        SizedBox(
          width: 22,
          child: Text(
            value.toString(),
            textAlign: TextAlign.end,
            style: textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}

class _PreprocessOptions extends StatelessWidget {
  const _PreprocessOptions({
    required this.blackAndWhite,
    required this.sharpness,
    required this.enabled,
    required this.onBlackAndWhiteChanged,
    required this.onSharpnessChanged,
  });

  final bool blackAndWhite;
  final bool sharpness;
  final bool enabled;
  final ValueChanged<bool> onBlackAndWhiteChanged;
  final ValueChanged<bool> onSharpnessChanged;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: const InputDecoration(
        prefixIcon: Icon(Icons.tune_outlined),
        labelText: 'Предобработка',
        border: OutlineInputBorder(),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 4,
        children: [
          _PreprocessCheckbox(
            label: 'Мягкое ЧБ',
            value: blackAndWhite,
            enabled: enabled,
            onChanged: onBlackAndWhiteChanged,
          ),
          _PreprocessCheckbox(
            label: 'Резкость',
            value: sharpness,
            enabled: enabled,
            onChanged: onSharpnessChanged,
          ),
        ],
      ),
    );
  }
}

class _PreprocessCheckbox extends StatelessWidget {
  const _PreprocessCheckbox({
    required this.label,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: enabled ? () => onChanged(!value) : null,
      child: Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IgnorePointer(
              child: Checkbox(
                value: value,
                onChanged: enabled ? (_) {} : null,
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
            const SizedBox(width: 4),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count, required this.isProcessing});

  final int count;
  final bool isProcessing;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final label = isProcessing ? '...' : count.toString();

    return Container(
      constraints: const BoxConstraints(minWidth: 82, minHeight: 46),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: colorScheme.onPrimaryContainer,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            'досок',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: colorScheme.onPrimaryContainer,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.photo_size_select_actual_outlined,
              size: 56,
              color: colorScheme.outline,
            ),
            const SizedBox(height: 12),
            Text(
              'Фото не выбрано',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ],
        ),
      ),
    );
  }
}

class _DetectionSummary extends StatelessWidget {
  const _DetectionSummary({required this.detections});

  final List<RoboflowTimberDetection> detections;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Найдено: ${detections.length}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < detections.length; i++)
              _DetectionChip(index: i + 1, detection: detections[i]),
          ],
        ),
      ],
    );
  }
}

class _DetectionChip extends StatelessWidget {
  const _DetectionChip({required this.index, required this.detection});

  final int index;
  final RoboflowTimberDetection detection;

  @override
  Widget build(BuildContext context) {
    final confidence = (detection.confidence * 100).toStringAsFixed(1);

    return Chip(
      label: Text('$confidence%'),
      visualDensity: VisualDensity.compact,
    );
  }
}
