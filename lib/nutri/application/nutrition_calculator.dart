import '../domain/food.dart';
import '../domain/nutrition/nutrient.dart';

class FoodAmount {
  final Food food;
  final double grams;

  const FoodAmount({required this.food, required this.grams});
}

enum NutrientCoverage { empty, unknown, partial, complete }

class NutritionTotals {
  /// Known subtotals only. Missing entries are not measured zeros.
  final Map<String, double> values;
  final int? _contributionCount;
  final Map<String, int>? _knownCounts;

  const NutritionTotals(
    this.values, {
    int? contributionCount,
    Map<String, int>? knownCounts,
  }) : _contributionCount = contributionCount,
       _knownCounts = knownCounts;

  int get contributionCount =>
      _contributionCount ?? (values.isEmpty ? 0 : 1);

  int knownCount(String code) =>
      _knownCounts?[code] ?? (values.containsKey(code) ? 1 : 0);

  NutrientCoverage coverage(String code) {
    if (contributionCount == 0) return NutrientCoverage.empty;
    final count = knownCount(code);
    if (count == 0) return NutrientCoverage.unknown;
    if (count < contributionCount) return NutrientCoverage.partial;
    return NutrientCoverage.complete;
  }

  double? knownSubtotal(String code) => values[code];

  double? completeValue(String code) =>
      coverage(code) == NutrientCoverage.complete ? values[code] : null;

  /// Display only measured totals or explicitly identified known subtotals.
  String displayAmount(
    String code,
    String unit, {
    int decimals = 1,
    String partialLabel = 'parcial',
    String unknownLabel = 'N/D',
  }) {
    final subtotal = knownSubtotal(code);
    final state = coverage(code);
    if (state == NutrientCoverage.empty) return '-';
    if (subtotal == null || !subtotal.isFinite) return unknownLabel;
    final amount = '${subtotal.toStringAsFixed(decimals)} $unit';
    return state == NutrientCoverage.complete
        ? amount
        : '$amount ($partialLabel)';
  }

  /// Legacy numeric accessor for existing optimization/visualization code.
  /// Never use it alone to certify completeness or display a measured zero.
  double value(String nutrientCode) => values[nutrientCode] ?? 0;

  NutritionTotals operator +(NutritionTotals other) {
    final merged = <String, double>{...values};
    for (final entry in other.values.entries) {
      merged.update(
        entry.key,
        (current) => current + entry.value,
        ifAbsent: () => entry.value,
      );
    }
    return NutritionTotals(
      Map.unmodifiable(merged),
      contributionCount: contributionCount + other.contributionCount,
      knownCounts: Map.unmodifiable({
        for (final code in merged.keys)
          code: knownCount(code) + other.knownCount(code),
      }),
    );
  }

  NutritionTotals scaled(double factor) {
    if (!factor.isFinite || factor <= 0) {
      return const NutritionTotals({});
    }
    return NutritionTotals(
      Map.unmodifiable({
        for (final entry in values.entries) entry.key: entry.value * factor,
      }),
      contributionCount: contributionCount,
      knownCounts: Map.unmodifiable({
        for (final code in values.keys) code: knownCount(code),
      }),
    );
  }
}

class NutritionCalculator {
  NutritionCalculator._();

  static NutritionTotals forFood(Food food, double grams) {
    if (!grams.isFinite || grams <= 0) {
      return const NutritionTotals({});
    }

    final known = <String, double>{};
    final ambiguous = <String>{};
    for (final nutrient in food.nutrients) {
      final code = nutrient.code;
      final expectedUnit = _expectedUnit(code);
      final amount = nutrient.valuePer100g * (grams / 100);
      if (known.containsKey(code) ||
          !amount.isFinite ||
          amount < 0 ||
          (expectedUnit != null && nutrient.unit != expectedUnit)) {
        ambiguous.add(code);
        continue;
      }
      known[code] = amount;
    }
    for (final code in ambiguous) {
      known.remove(code);
    }
    return NutritionTotals(
      Map.unmodifiable(known),
      contributionCount: 1,
      knownCounts: Map.unmodifiable({for (final code in known.keys) code: 1}),
    );
  }

  static NutrientUnit? _expectedUnit(String code) => switch (code) {
    NutrientCodes.energyKcal => NutrientUnit.kilocalorie,
    NutrientCodes.protein ||
    NutrientCodes.carbohydrate ||
    NutrientCodes.fat ||
    NutrientCodes.fiber ||
    NutrientCodes.sugars => NutrientUnit.gram,
    NutrientCodes.sodium ||
    NutrientCodes.calcium ||
    NutrientCodes.iron ||
    NutrientCodes.potassium ||
    NutrientCodes.vitaminC => NutrientUnit.milligram,
    NutrientCodes.vitaminA || NutrientCodes.vitaminD =>
      NutrientUnit.microgram,
    _ => null,
  };

  static NutritionTotals forPortions(Iterable<FoodAmount> portions) {
    var totals = const NutritionTotals(<String, double>{});

    for (final portion in portions) {
      totals = totals + forFood(portion.food, portion.grams);
    }

    return totals;
  }

  static double difference({required double actual, required double target}) {
    return actual - target;
  }

  static double percentOfTarget({
    required double actual,
    required double target,
  }) {
    if (target <= 0) return 0;
    return actual / target * 100;
  }
}
