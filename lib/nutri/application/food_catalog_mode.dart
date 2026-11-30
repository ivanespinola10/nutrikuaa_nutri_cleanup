import 'package:shared_preferences/shared_preferences.dart';

enum FoodCatalogMode { nutrikuaa, usda, both }

class FoodCatalogModeStore {
  static const _key = 'nutri_food_catalog_mode';

  Future<FoodCatalogMode> load() async {
    final preferences = await SharedPreferences.getInstance();
    final stored = preferences.getString(_key);
    return FoodCatalogMode.values.where((mode) => mode.name == stored).firstOrNull ??
        FoodCatalogMode.nutrikuaa;
  }

  Future<void> save(FoodCatalogMode mode) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_key, mode.name);
  }
}
