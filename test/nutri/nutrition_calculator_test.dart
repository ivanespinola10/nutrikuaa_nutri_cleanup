import 'package:flutter_test/flutter_test.dart';
import 'package:nutrikuaa_app/nutri/application/nutrition_calculator.dart';
import 'package:nutrikuaa_app/nutri/domain/food.dart';
import 'package:nutrikuaa_app/nutri/domain/nutrition/nutrient.dart';

void main() {
  test('calculates nutrients for a branded food portion', () {
    final yogurt = Food(
      name: 'Greek yogurt',
      brand: 'Local brand',
      sourceType: FoodSourceType.brandLabel,
      nutrients: const [
        NutrientValue(
          code: NutrientCodes.energyKcal,
          valuePer100g: 100,
          unit: NutrientUnit.kilocalorie,
        ),
        NutrientValue(
          code: NutrientCodes.protein,
          valuePer100g: 10,
          unit: NutrientUnit.gram,
        ),
      ],
    );

    final totals = NutritionCalculator.forFood(yogurt, 150);

    expect(totals.value(NutrientCodes.energyKcal), 150);
    expect(totals.value(NutrientCodes.protein), 15);
  });

  test('sums multiple food portions', () {
    final food = Food(
      name: 'Food',
      sourceType: FoodSourceType.professionalCustom,
      nutrients: const [
        NutrientValue(
          code: NutrientCodes.carbohydrate,
          valuePer100g: 20,
          unit: NutrientUnit.gram,
        ),
      ],
    );

    final totals = NutritionCalculator.forPortions([
      FoodAmount(food: food, grams: 100),
      FoodAmount(food: food, grams: 50),
    ]);

    expect(totals.value(NutrientCodes.carbohydrate), 30);
  });

  test('distinguishes confirmed zero, unknown and empty totals', () {
    final food = Food(
      name: 'Synthetic water',
      sourceType: FoodSourceType.professionalCustom,
      nutrients: const [
        NutrientValue(
          code: NutrientCodes.energyKcal,
          valuePer100g: 0,
          unit: NutrientUnit.kilocalorie,
        ),
      ],
    );
    final totals = NutritionCalculator.forFood(food, 100);
    expect(totals.completeValue(NutrientCodes.energyKcal), 0);
    expect(totals.coverage(NutrientCodes.energyKcal), NutrientCoverage.complete);
    expect(totals.coverage(NutrientCodes.calcium), NutrientCoverage.unknown);
    expect(totals.knownSubtotal(NutrientCodes.calcium), isNull);
    expect(const NutritionTotals({}).coverage(NutrientCodes.calcium),
        NutrientCoverage.empty);
  });

  test('partial known totals survive addition and recipe scaling', () {
    final a = Food(
      name: 'A',
      sourceType: FoodSourceType.professionalCustom,
      nutrients: const [
        NutrientValue(code: NutrientCodes.calcium, valuePer100g: 150,
            unit: NutrientUnit.milligram),
        NutrientValue(code: NutrientCodes.protein, valuePer100g: 10,
            unit: NutrientUnit.gram),
      ],
    );
    final b = Food(
      name: 'B',
      sourceType: FoodSourceType.professionalCustom,
      nutrients: const [
        NutrientValue(code: NutrientCodes.protein, valuePer100g: 5,
            unit: NutrientUnit.gram),
      ],
    );
    final c = NutritionCalculator.forPortions([
      FoodAmount(food: a, grams: 100),
      FoodAmount(food: b, grams: 100),
    ]);
    expect(c.knownSubtotal(NutrientCodes.calcium), 150);
    expect(c.completeValue(NutrientCodes.calcium), isNull);
    expect(c.coverage(NutrientCodes.calcium), NutrientCoverage.partial);
    expect(c.completeValue(NutrientCodes.protein), 15);
    final portion = c.scaled(0.5);
    expect(portion.knownSubtotal(NutrientCodes.calcium), 75);
    expect(portion.coverage(NutrientCodes.calcium), NutrientCoverage.partial);
    expect((portion + NutritionCalculator.forFood(a, 100))
        .knownCount(NutrientCodes.calcium), 2);
    expect((portion + NutritionCalculator.forFood(a, 100))
        .coverage(NutrientCodes.calcium), NutrientCoverage.partial);
  });

  test('invalid nutrients and incompatible units stay unknown', () {
    final food = Food(
      name: 'Invalid synthetic values',
      sourceType: FoodSourceType.professionalCustom,
      nutrients: const [
        NutrientValue(code: NutrientCodes.calcium, valuePer100g: 1,
            unit: NutrientUnit.gram),
        NutrientValue(code: NutrientCodes.protein, valuePer100g: -1,
            unit: NutrientUnit.gram),
        NutrientValue(code: NutrientCodes.fat, valuePer100g: double.nan,
            unit: NutrientUnit.gram),
      ],
    );
    final totals = NutritionCalculator.forFood(food, 100);
    expect(totals.contributionCount, 1);
    expect(totals.values, isEmpty);
    expect(totals.coverage(NutrientCodes.calcium), NutrientCoverage.unknown);
    expect(NutritionCalculator.forFood(food, 0).contributionCount, 0);
  });

  test('display distinguishes empty, unknown, partial and confirmed zero', () {
    const empty = NutritionTotals({});
    const unknown = NutritionTotals({}, contributionCount: 1);
    const confirmedZero = NutritionTotals({NutrientCodes.fat: 0});
    const partial = NutritionTotals(
      {NutrientCodes.fat: 4.5},
      contributionCount: 2,
      knownCounts: {NutrientCodes.fat: 1},
    );
    expect(empty.displayAmount(NutrientCodes.fat, 'g'), '-');
    expect(unknown.displayAmount(NutrientCodes.fat, 'g'), 'N/D');
    expect(confirmedZero.displayAmount(NutrientCodes.fat, 'g'), '0.0 g');
    expect(partial.displayAmount(NutrientCodes.fat, 'g'), '4.5 g (parcial)');
    expect(partial.displayAmount(NutrientCodes.fat, 'g',
        partialLabel: 'partial'), '4.5 g (partial)');
    expect(partial.completeValue(NutrientCodes.fat), isNull);
  });
}
