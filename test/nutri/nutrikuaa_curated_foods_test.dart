import 'package:flutter_test/flutter_test.dart';
import 'package:nutrikuaa_app/nutri/application/nutrikuaa_curated_foods.dart';
import 'package:nutrikuaa_app/nutri/domain/food.dart';

void main() {
  test('Nutrikuaa curated selection contains the 15 validated FDC foods', () {
    expect(NutrikuaaCuratedFoods.sourceFoodIds.length, 15);
    expect(
      NutrikuaaCuratedFoods.sourceFoodIds,
      containsAll(<String>[
        '330137',
        '331960',
        '746782',
        '747447',
        '1999634',
        '2259793',
        '2512381',
        '2644288',
        '2646170',
        '2710824',
        '2512380',
        '2644285',
        '2514743',
        '2647437',
        '2346398',
      ]),
    );
  });

  test('curated membership is based on the official FDC id', () {
    final curated = Food(
      name: 'Curated food',
      sourceType: FoodSourceType.officialDatabase,
      sourceFoodId: '330137',
    );
    final other = Food(
      name: 'Other food',
      sourceType: FoodSourceType.officialDatabase,
      sourceFoodId: '999999999',
    );

    expect(NutrikuaaCuratedFoods.contains(curated), isTrue);
    expect(NutrikuaaCuratedFoods.contains(other), isFalse);
  });
}
