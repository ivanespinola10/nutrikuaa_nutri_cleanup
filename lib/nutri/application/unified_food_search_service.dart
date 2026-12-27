import 'package:flutter/foundation.dart' show debugPrint;
import '../data/nutri_database.dart';
import '../data/official_food_catalog.dart';
import '../domain/food.dart';
import 'food_catalog_mode.dart';
import 'regional_catalog.dart';
import 'nutrikuaa_curated_foods.dart';
import 'official_food_search_aliases.dart';

class FoodSearchResults {
  final List<Food> professional;
  final List<Food> curated;
  final List<Food> official;

  const FoodSearchResults({
    required this.professional,
    this.curated = const [],
    required this.official,
  });

  bool get isEmpty =>
      professional.isEmpty && curated.isEmpty && official.isEmpty;

  List<Food> get combined => [...professional, ...curated, ...official];
}

class UnifiedFoodSearchService {
  final NutriDatabase privateDatabase;
  final OfficialFoodCatalog officialCatalog;

  UnifiedFoodSearchService({
    NutriDatabase? privateDatabase,
    OfficialFoodCatalog? officialCatalog,
  }) : privateDatabase = privateDatabase ?? NutriDatabase.instance,
       officialCatalog = officialCatalog ?? OfficialFoodCatalog();

  Future<FoodSearchResults> search(
    String query, {
    String? countryCode,
    int professionalLimit = 20,
    int officialLimit = 50,
    bool includeProfessional = true,
    bool includeOfficial = true,
    FoodCatalogMode catalogMode = FoodCatalogMode.usda,
  }) async {
    final trimmed = query.trim();
    final officialQuery = OfficialFoodSearchAliases.forOfficialCatalog(trimmed);

    final professional = <Food>[];
    if (includeProfessional) {
      final privateQueries = <String>{
        trimmed,
        officialQuery,
        ...OfficialFoodSearchAliases.forProfessionalCatalog(trimmed),
      };
      final seen = <String>{};

      for (final privateQuery in privateQueries) {
        final matches = await privateDatabase.searchFoods(
          privateQuery,
          countryCode: countryCode,
          limit: professionalLimit,
        );

        for (final food in matches) {
          final key = food.id != null
              ? 'id:${food.id}'
              : '${food.sourceType.name}|${food.name}|${food.brand ?? ''}';
          if (seen.add(key)) professional.add(food);
          if (professional.length >= professionalLimit) break;
        }
        if (professional.length >= professionalLimit) break;
      }
    }

    List<Food> curated = <Food>[];
    List<Food> official = <Food>[];

    if (includeOfficial) {
      try {
        if (catalogMode == FoodCatalogMode.nutrikuaa ||
            catalogMode == FoodCatalogMode.both) {
          curated = await officialCatalog.searchBySourceFoodIds(
            officialQuery,
            NutrikuaaCuratedFoods.sourceFoodIds,
            limit: officialLimit,
          );
        }

        if (catalogMode == FoodCatalogMode.usda ||
            catalogMode == FoodCatalogMode.both) {
          official = await officialCatalog.search(
            officialQuery,
            limit: officialLimit,
          );
          if (catalogMode == FoodCatalogMode.both) {
            official = official
                .where((food) => !NutrikuaaCuratedFoods.contains(food))
                .toList();
          }
        }
      } catch (error) {
        if (const bool.fromEnvironment('NUTRI_CLINICAL_QA_LOGS') && Uri.base.host == '127.0.0.1') {
          debugPrint('NUTRI_QA catalog search failed (${error.runtimeType})');
        }
        curated = const [];
        official = const [];
      }
    }

    if (includeOfficial && catalogMode != FoodCatalogMode.usda) {
      final local = await RegionalCatalog.shared.search(trimmed, officialLimit);
      official = [
        for (int i=0; i<local.length || i<official.length; i++) ...[
          if (i<local.length) local[i],
          if (i<official.length) official[i],
        ]
      ];
    }
    final snapshotKeys = professional
        .where((food) => food.sourceType == FoodSourceType.officialSnapshot)
        .map(_sourceKey)
        .whereType<String>()
        .toSet();

    curated = _withoutSnapshots(curated, snapshotKeys);
    official = _withoutSnapshots(official, snapshotKeys);

    return FoodSearchResults(
      professional: professional,
      curated: curated,
      official: official,
    );
  }

  static List<Food> _withoutSnapshots(
    List<Food> foods,
    Set<String> snapshotKeys,
  ) {
    return foods.where((food) {
      final key = _sourceKey(food);
      return key == null || !snapshotKeys.contains(key);
    }).toList();
  }

  static String? _sourceKey(Food food) {
    final sourceName = food.sourceName;
    final sourceFoodId = food.sourceFoodId;
    if (sourceName == null || sourceFoodId == null) return null;

    return [sourceName, sourceFoodId, food.sourceRelease ?? ''].join('|');
  }
}
