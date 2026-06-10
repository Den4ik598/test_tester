import 'package:flutter/material.dart';

class RoboflowBoardModel {
  const RoboflowBoardModel({
    required this.label,
    required this.modelId,
    required this.family,
  });

  static const _baseUrl = 'https://serverless.roboflow.com';

  final String label;
  final String modelId;
  final String family;

  String get endpoint => '$_baseUrl/$modelId';
}

const roboflowBoardModels = <RoboflowBoardModel>[
  RoboflowBoardModel(
    label: 'timber_counting',
    modelId: 'timber_counting-c7xed/3',
    family: 'Roboflow 3.0',
  ),
  RoboflowBoardModel(
    label: 'FIBY_Bricks',
    modelId: 'fiby_bricks_segment/11',
    family: 'YOLO',
  ),
  RoboflowBoardModel(
    label: 'wood_plank_final',
    modelId: 'wood_plank_final/1',
    family: 'YOLO',
  ),
];

class RoboflowModelDropdown extends StatelessWidget {
  const RoboflowModelDropdown({
    super.key,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final RoboflowBoardModel value;
  final bool enabled;
  final ValueChanged<RoboflowBoardModel> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<RoboflowBoardModel>(
      initialValue: value,
      isExpanded: true,
      decoration: const InputDecoration(
        prefixIcon: Icon(Icons.model_training_outlined),
        labelText: 'Модель Roboflow',
        border: OutlineInputBorder(),
      ),
      selectedItemBuilder: (context) {
        return [
          for (final model in roboflowBoardModels)
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '${model.label} · ${model.modelId}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ];
      },
      items: [
        for (final model in roboflowBoardModels)
          DropdownMenuItem(
            value: model,
            child: _RoboflowModelOption(model: model),
          ),
      ],
      onChanged: enabled
          ? (model) {
              if (model != null) {
                onChanged(model);
              }
            }
          : null,
    );
  }
}

class _RoboflowModelOption extends StatelessWidget {
  const _RoboflowModelOption({required this.model});

  final RoboflowBoardModel model;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          model.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodyMedium,
        ),
        Text(
          '${model.family} · ${model.modelId}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodySmall,
        ),
      ],
    );
  }
}
