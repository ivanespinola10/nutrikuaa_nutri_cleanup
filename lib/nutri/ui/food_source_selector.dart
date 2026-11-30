import 'package:flutter/material.dart';

import '../application/food_catalog_mode.dart';

class FoodSourceSelector extends StatelessWidget {
  const FoodSourceSelector({
    required this.mode,
    required this.onChanged,
    this.compact = false,
    super.key,
  });

  final FoodCatalogMode mode;
  final ValueChanged<FoodCatalogMode> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!compact) ...[
          Text(
            'Fuente de alimentos',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 6),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Selección Nutrikuaa'),
              selected: mode == FoodCatalogMode.nutrikuaa,
              onSelected: (_) => onChanged(FoodCatalogMode.nutrikuaa),
            ),
            ChoiceChip(
              label: const Text('USDA completo'),
              selected: mode == FoodCatalogMode.usda,
              onSelected: (_) => onChanged(FoodCatalogMode.usda),
            ),
            ChoiceChip(
              label: const Text('Ambas'),
              selected: mode == FoodCatalogMode.both,
              onSelected: (_) => onChanged(FoodCatalogMode.both),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          '+ Mi biblioteca · siempre incluida · funcionamiento offline',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}
