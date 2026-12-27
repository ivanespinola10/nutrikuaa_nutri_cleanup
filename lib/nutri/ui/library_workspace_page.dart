import 'package:flutter/material.dart';

import '../application/food_catalog_mode.dart';
import '../config/app_build_info.dart';

import 'nutri_catalog_workspace_page.dart';
import 'recipe_editor_page.dart';

class LibraryWorkspacePage extends StatelessWidget {
  const LibraryWorkspacePage({
    this.premium = false,
    required this.foodCatalogMode,
    required this.onFoodCatalogModeChanged,
    super.key,
  });

  final bool premium;
  final FoodCatalogMode foodCatalogMode;
  final ValueChanged<FoodCatalogMode> onFoodCatalogModeChanged;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'Biblioteca',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.inventory_2_outlined), text: 'Alimentos'),
              Tab(icon: Icon(Icons.restaurant_menu_outlined), text: 'Recetas'),
            ],
          ),
          actions: const [
            Padding(
              padding: EdgeInsets.only(right: 18),
              child: Center(child: Text(NutriBuildInfo.displayLabel)),
            ),
          ],
        ),
        body: TabBarView(
          children: [
            NutriCatalogWorkspacePage(premium:premium,
              embedded: true,
              foodCatalogMode: foodCatalogMode,
              onFoodCatalogModeChanged: onFoodCatalogModeChanged,
            ),
            RecipeEditorPage(
              embedded: true,
              foodCatalogMode: foodCatalogMode,
              onFoodCatalogModeChanged: onFoodCatalogModeChanged,
            ),
          ],
        ),
      ),
    );
  }
}
