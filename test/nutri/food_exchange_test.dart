import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nutrikuaa_app/nutri/data/nutri_database.dart';
import 'package:nutrikuaa_app/nutri/application/food_exchange.dart';
import 'package:nutrikuaa_app/nutri/application/food_import_service.dart';
import 'package:nutrikuaa_app/nutri/domain/food.dart';
import 'package:nutrikuaa_app/nutri/domain/nutrition/nutrient.dart';

void main(){
  final example=Food(name:'Yogur',brand:'Ejemplo',sourceType:FoodSourceType.brandLabel,
    sourceName:'Etiqueta',servingQuantity:170,servingUnit:'g',
    householdMeasure:'1 pote',notes:'private',allergens:['milk'], nutrients:[
      for(final key in FoodExchange.columns.keys.take(4))
        NutrientValue(code:FoodExchange.columns[key]!,valuePer100g:key=='kcal'?60:3,
          unit:key=='kcal'?NutrientUnit.kilocalorie:NutrientUnit.gram),
      const NutrientValue(code:NutrientCodes.sodium,valuePer100g:0,unit:NutrientUnit.milligram),
    ]);
  test('normalizes portions and rejects invalid weights',(){
    expect(perHundred(102,170),60);
    expect(perHundred(0,170),0);
    for(final g in [0.0,-1.0,double.nan,double.infinity]){
      expect(()=>perHundred(5,g),throwsArgumentError);
    }
  });
  test('CSV round trip excludes official, archived and notes and keeps zeros',(){
    final bytes=FoodExchange.encode([example,example.copyWith(isArchived:true),
      example.copyWith(sourceType:FoodSourceType.officialSnapshot)]);
    final food=FoodImportService().parse(bytes:bytes,fileName:'foods.csv').foods.single;
    expect(food.servingQuantity,170);
    expect(food.householdMeasure,'1 pote');
    expect(food.allergens,contains('milk'));
    expect(food.nutrient(NutrientCodes.sodium)?.valuePer100g,0);
    expect(food.nutrient(NutrientCodes.fiber),isNull);
    expect(food.notes,isNot('private'));
    expect(FoodExchange.safe('=bad'),"'=bad");
  });
  test('free quota, imported foods and recipe revisions',()async{
    sqfliteFfiInit();
    databaseFactory=databaseFactoryFfi;
    final db=NutriDatabase.forTesting(inMemoryDatabasePath);
    addTearDown(db.close);
    final first=await db.insertLibraryFood(example,manualLimit:10);
    for(int i=1;i<10;i++){
      await db.insertLibraryFood(example.copyWith(name:'item $i'),manualLimit:10);
    }
    await db.importFoods([example.copyWith(sourceType:FoodSourceType.imported)]);
    expect(await db.countManual(),10);
    await expectLater(db.insertLibraryFood(example,manualLimit:10),throwsStateError);
    final sql=await db.database;
    final now=DateTime.now().toIso8601String();
    final recipe=await sql.insert('recipes',{'name':'R','created_at':now,'updated_at':now});
    await sql.insert('recipe_items',{'recipe_id':recipe,'food_id':first,'quantity_g':100});
    final revised=await db.updateFood(example.copyWith(id:first,name:'Revisión'));
    expect(revised,isNot(first));
    expect((await db.getFood(first))!.name,'Yogur');
    expect((await sql.query('recipe_items')).single['food_id'],first);
    expect(await db.countManual(),10);
    await db.insertLibraryFood(example);
    expect(await db.countManual(),11);
  });
}
