import 'dart:convert';
import 'package:flutter/services.dart';
import '../domain/food.dart';
import '../domain/nutrition/nutrient.dart';

class RegionalCatalog {
  static final shared = RegionalCatalog();
  Future<List<dynamic>>? _data;
  Future<List<dynamic>> get rows => _data ??= rootBundle
      .loadString('assets/data/regional.json')
      .then((s) => jsonDecode(s) as List<dynamic>);

  static String fold(String s) => s.toLowerCase()
    .replaceAll(RegExp('[áãâà]'),'a').replaceAll(RegExp('[éê]'),'e')
    .replaceAll('í','i').replaceAll(RegExp('[óôõ]'),'o')
    .replaceAll(RegExp('[úü]'),'u').replaceAll('ñ','n');

  static const codes = [NutrientCodes.energyKcal, NutrientCodes.protein,
    NutrientCodes.carbohydrate, NutrientCodes.fat, NutrientCodes.fiber,
    NutrientCodes.sodium, NutrientCodes.calcium, NutrientCodes.iron];

  static Food food(List<dynamic> r) => Food(
    name: r[1] as String, sourceName: 'LATAM · ${r[2]}',
    sourceFoodId: 'latam-${r[0]}', sourceRelease: 'qa-20261226',
    sourceType: FoodSourceType.officialDatabase,
    notes: r[3] as String,
    nutrients: [
      for (int i=0;i<codes.length;i++)
        if (r[5+i] != null) NutrientValue(code: codes[i],
          valuePer100g: (r[5+i] as num).toDouble(),
          unit: i==0 ? NutrientUnit.kilocalorie :
            i<5 ? NutrientUnit.gram : NutrientUnit.milligram),
    ],
  );

  Future<List<Food>> search(String query, int limit,
      {int offset=0, String? group, Set<String>? favorites}) async {
    final tokens = fold(query).split(RegExp(r'\s+'))
      .where((t)=>t.isNotEmpty && t!='de').toList();
    final matches=(await rows).where((r) =>
      (group==null || r[3]==group) &&
      (favorites==null || favorites.contains('latam-${r[0]}')) &&
      tokens.every((t)=>(r[4] as String).contains(t))).toList();
    if(tokens.isNotEmpty){
      final first=tokens.first;
      int rank(dynamic r){
        final name=fold(r[1] as String);
        if(name==first)return 0;
        if(name.startsWith(first))return 1;
        if(name.contains(' $first'))return 2;
        return 3;
      }
      matches.sort((a,b){
        final order=rank(a).compareTo(rank(b));
        return order!=0?order:(a[1] as String).length.compareTo((b[1] as String).length);
      });
    }
    return matches.skip(offset).take(limit).map<Food>((r)=>food(r as List<dynamic>)).toList();
  }
}
