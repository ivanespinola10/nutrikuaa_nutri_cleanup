import '../domain/food.dart';

class NutrikuaaCuratedFoods {
  static const sourceFoodIds = <String>{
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
  };

  static bool contains(Food food) {
    final id = food.sourceFoodId;
    return id != null && sourceFoodIds.contains(id);
  }
}
