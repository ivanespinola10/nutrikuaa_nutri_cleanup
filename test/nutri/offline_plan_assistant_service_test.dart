import 'package:flutter_test/flutter_test.dart';
import 'package:nutrikuaa_app/nutri/application/offline_plan_assistant_service.dart';
import 'package:nutrikuaa_app/nutri/application/unified_food_search_service.dart';
import 'package:nutrikuaa_app/nutri/domain/food.dart';
import 'package:nutrikuaa_app/nutri/domain/nutrition/nutrient.dart';

void main() {
  Food food(
    String name,
    double kcal,
    double protein,
    double carbs,
    double fat, {
    List<String> allergens = const [],
  }) {
    return Food(
      id: name.hashCode.abs(),
      name: name,
      sourceType: FoodSourceType.professionalCustom,
      allergens: allergens,
      nutrients: [
        NutrientValue(
          code: NutrientCodes.energyKcal,
          valuePer100g: kcal,
          unit: NutrientUnit.kilocalorie,
        ),
        NutrientValue(
          code: NutrientCodes.protein,
          valuePer100g: protein,
          unit: NutrientUnit.gram,
        ),
        NutrientValue(
          code: NutrientCodes.carbohydrate,
          valuePer100g: carbs,
          unit: NutrientUnit.gram,
        ),
        NutrientValue(
          code: NutrientCodes.fat,
          valuePer100g: fat,
          unit: NutrientUnit.gram,
        ),
      ],
    );
  }

  final catalog = <Food>[
    food('Egg burrito', 210, 10, 20, 10),
    food('Potato chips, baked, flavored', 470, 6, 65, 20),
    food('Egg', 143, 13, 1, 10, allergens: ['egg']),
    food('Oat', 389, 17, 66, 7, allergens: ['gluten']),
    food('Banana', 89, 1.1, 23, 0.3),
    food('Yogurt', 78, 4, 6, 4, allergens: ['milk']),
    food('Milk', 61, 3.2, 4.8, 3.3, allergens: ['milk']),
    food('Chicken breast', 165, 31, 0, 3.6),
    food('Fish fillet', 140, 25, 0, 4),
    food('Rice', 130, 2.7, 28, 0.3),
    food('Beans', 127, 8.7, 23, 0.5),
    food('Potato', 87, 1.9, 20, 0.1),
    food('Apple', 52, 0.3, 14, 0.2),
    food('Carrot', 41, 0.9, 10, 0.2),
    food('Broccoli', 34, 2.8, 7, 0.4),
    food('Tomato', 18, 0.9, 3.9, 0.2),
    food('Corn', 96, 3.4, 21, 1.5),
  ];

  Future<FoodSearchResults> search(String query) async {
    final q = query.trim().toLowerCase();
    final matches = q.isEmpty
        ? catalog
        : catalog.where((item) => item.name.toLowerCase().contains(q)).toList();
    return FoodSearchResults(professional: matches, official: const []);
  }

  test('drafts skip industrial matches and rotate on request', () async {
    final rejected = ['Egg, white, dried', 'HUEVO YEMA', 'Egg yolk',
      'Clara de huevo deshidratada', 'Harina de almendras', 'Flour, almond',
      'Rice, black, raw', 'Milk powder'];
    final service = OfflinePlanAssistantService(search: (query) async {
      final matches = await search(query);
      return FoodSearchResults(professional: [
        for (final name in rejected) food(name, 200, 10, 20, 8),
        if (query == 'yogurt') food('Greek yogurt', 80, 8, 5, 3),
        ...matches.professional,
      ], official: const []);
    });
    for (var i = 0; i < 2; i++) {
      final draft = await service.generate(OfflinePlanAssistantRequest(
        prompt: 'práctico', variation: i,
      ));
      final items = draft.meals.expand((meal) => meal.items);
      expect(items.any((item) => rejected.contains(item.food.name)), isFalse);
      expect(items.every((item) => item.grams % 5 == 0), isTrue);
      expect(items.first.food.name, i == 0 ? 'Egg' : 'Greek yogurt');
    }
  });

  test('varying a meal keeps the rest of the draft intact', () async {
    final service = OfflinePlanAssistantService(search: search);
    const request = OfflinePlanAssistantRequest(prompt: 'práctico');
    final original = await service.generate(request);
    final next = await service.varyMeal(request, original, 'Almuerzo');
    expect(next, isNotNull);
    final meals = next!.meals;
    expect(meals.length, original.meals.length);
    for (var i = 0; i < meals.length; i++) {
      if (meals[i].name == 'Almuerzo') {
        expect(meals[i].items.first.food.name, 'Fish fillet');
        expect(original.meals[i].items.first.food.name, 'Chicken breast');
      } else {
        expect(meals[i], same(original.meals[i]));
      }
    }
    final noChoices = OfflinePlanAssistantService(
      search: (_) async => FoodSearchResults(professional: const [], official: const []),
    );
    expect(await noChoices.varyMeal(request, original, 'Almuerzo'), isNull);
  });

  test('creates a local draft with five meal slots when foods exist', () async {
    final service = OfflinePlanAssistantService(search: search);
    final draft = await service.generate(
      const OfflinePlanAssistantRequest(
        prompt: '1800 kcal, alto en proteína y económico',
        targetProteinGrams: 110,
      ),
    );

    expect(draft.meals.length, greaterThanOrEqualTo(4));
    expect(draft.targetKcal, 1800);
    expect(draft.totals.value(NutrientCodes.energyKcal), greaterThan(1000));
  });

  test('vegetarian draft does not select meat or fish', () async {
    final service = OfflinePlanAssistantService(search: search);
    final draft = await service.generate(
      const OfflinePlanAssistantRequest(
        prompt: '2000 kcal, vegetariano, económico',
      ),
    );

    final names = draft.meals
        .expand((meal) => meal.items)
        .map((item) => item.food.name.toLowerCase())
        .join(' ');
    expect(names, isNot(contains('chicken')));
    expect(names, isNot(contains('fish')));
  });

  test('lactose-free draft excludes foods declared with milk', () async {
    final service = OfflinePlanAssistantService(search: search);
    final draft = await service.generate(
      const OfflinePlanAssistantRequest(prompt: '1900 kcal, sin lactosa'),
    );

    final items = draft.meals.expand((meal) => meal.items);
    expect(items.any((item) => item.food.allergens.contains('milk')), isFalse);
  });

  test(
    'avoids prepared catalog matches for automatic draft building',
    () async {
      final service = OfflinePlanAssistantService(search: search);
      final draft = await service.generate(
        const OfflinePlanAssistantRequest(prompt: '2000 kcal, práctico'),
      );

      final names = draft.meals
          .expand((meal) => meal.items)
          .map((item) => item.food.name.toLowerCase())
          .join(' ');

      expect(names, isNot(contains('burrito')));
      expect(names, isNot(contains('potato chips')));
    },
  );
}
