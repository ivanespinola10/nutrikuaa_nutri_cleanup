import 'dart:convert';
import 'dart:typed_data';
import 'package:csv/csv.dart';
import '../domain/food.dart';
import '../domain/nutrition/nutrient.dart';

double perHundred(double value, double grams) {
  if (!value.isFinite || value < 0 || !grams.isFinite || grams <= 0 || grams > 10000) {
    throw ArgumentError('Cantidad o porción inválida');
  }
  final result = value * 100 / grams;
  if (!result.isFinite) throw ArgumentError('Cantidad fuera de rango');
  return result;
}

class FoodExchange {
  static const columns = {
    'kcal': NutrientCodes.energyKcal, 'Proteinas': NutrientCodes.protein,
    'Carbohidratos': NutrientCodes.carbohydrate, 'Grasas': NutrientCodes.fat,
    'Fibra': NutrientCodes.fiber, 'Azucares': NutrientCodes.sugars,
    'Sodio mg': NutrientCodes.sodium, 'Calcio mg': NutrientCodes.calcium,
    'Hierro mg': NutrientCodes.iron, 'Potasio mg': NutrientCodes.potassium,
    'Vitamina A': NutrientCodes.vitaminA, 'Vitamina C': NutrientCodes.vitaminC,
    'Vitamina D': NutrientCodes.vitaminD,
  };

  static String safe(String? value) {
    final text = (value ?? '').replaceAll(RegExp(r'[\r\n\t]'), ' ').trim();
    return RegExp(r'^[=+@\-]').hasMatch(text) ? "'$text" : text;
  }

  static Uint8List encode(Iterable<Food> foods) {
    final rows = <List<String>>[
      ['Nombre','Marca','Pais','Fuente',...columns.keys,'Porcion g','Medida casera','Alergenos'],
      for (final food in foods.where((f)=>f.isUserEditable && !f.isArchived))
        [safe(food.name),safe(food.brand),safe(food.countryCode),safe(food.sourceName),
         for (final code in columns.values)
           food.nutrient(code)?.valuePer100g.toString() ?? '',
         food.servingUnit == 'g' ? food.servingQuantity?.toString() ?? '' : '',
         safe(food.householdMeasure),safe(food.allergens.map((a)=>const {
           'tree_nuts':'frutos secos','molluscs':'moluscos','sulphites':'sulfitos',
         }[a] ?? a).join('|'))],
    ];
    final csv = const ListToCsvConverter(fieldDelimiter:';').convert(rows);
    return Uint8List.fromList(utf8.encode('\ufeff$csv'));
  }
}
