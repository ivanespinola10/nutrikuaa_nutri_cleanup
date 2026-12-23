import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutrikuaa_app/nutri/application/food_import_service.dart';
import 'package:nutrikuaa_app/nutri/domain/food.dart';
import 'package:nutrikuaa_app/nutri/domain/nutrition/nutrient.dart';

void main() {
  final service = FoodImportService();

  test('imports Spanish semicolon CSV with decimal comma', () {
    final csv = [
      'Nombre;Calorias;Proteinas;Hidratos;Lipidos;Fibra;Alergenos',
      'Chipa;320;11,5;42,0;12,5;2,1;Leche|Huevo',
      'Mandioca hervida;125;1,0;30,0;0,3;1,8;',
    ].join('\n');

    final preview = service.parse(
      bytes: Uint8List.fromList(utf8.encode(csv)),
      fileName: 'paraguay.csv',
      sourceName: 'Base Paraguay',
      countryCode: 'PY',
    );

    expect(preview.foods, hasLength(2));
    expect(preview.rejectedRows, 0);
    final chipa = preview.foods.first;
    expect(chipa.sourceType, FoodSourceType.imported);
    expect(chipa.sourceName, 'Base Paraguay');
    expect(chipa.countryCode, 'PY');
    expect(chipa.nutrient(NutrientCodes.energyKcal)?.valuePer100g, 320);
    expect(chipa.nutrient(NutrientCodes.protein)?.valuePer100g, 11.5);
    expect(chipa.allergens, containsAll(['milk', 'egg']));
  });

  test('rejects impossible required macros', () {
    final csv = [
      'Nombre,Calorias,Proteinas,Hidratos,Lipidos',
      'Correcto,100,5,10,2',
      'Roto,100,150,10,2',
    ].join('\n');
    final preview = service.parse(
      bytes: Uint8List.fromList(utf8.encode(csv)),
      fileName: 'foods.csv',
    );
    expect(preview.foods, hasLength(1));
    expect(preview.rejectedRows, 1);
  });

  test('requires five clinical calculation columns', () {
    final csv = ['Nombre,Calorias,Proteinas', 'Arroz,130,2.5'].join('\n');
    expect(
      () => service.parse(
        bytes: Uint8List.fromList(utf8.encode(csv)),
        fileName: 'incomplete.csv',
      ),
      throwsFormatException,
    );
  });

  test('rejects misleading numeric suffixes and qualifiers', () {
    final csv = [
      'Nombre;Calorias;Proteinas;Hidratos;Lipidos;Calcio;Sodio',
      'Correcto;100 kcal;5 g;10;0;0 mg;N/D',
      'Unidad incorrecta;100 kJ;5;10;2;100;100',
      'Rango;100;1-2;10;2;100;100',
      'Limite;100;5;10;2;<0,1;2 g',
      'Texto;100;abc5;10;2;100;100',
    ].join('\n');
    final preview = service.parse(bytes: Uint8List.fromList(utf8.encode(csv)),
        fileName: 'foods.csv');
    expect(preview.foods, hasLength(2));
    expect(preview.rejectedRows, 3);
    expect(preview.foods.first.nutrient(NutrientCodes.calcium)?.valuePer100g, 0);
    expect(preview.foods.first.nutrient(NutrientCodes.sodium), isNull);
    expect(preview.foods.last.nutrient(NutrientCodes.calcium), isNull);
    expect(preview.foods.last.nutrient(NutrientCodes.sodium), isNull);
    expect(preview.warnings.any((w) => w.contains('N/D')), isTrue);
  });

  test('accepts explicit canonical headers and decimal comma', () {
    final csv = 'Nombre;Energía (kcal);Proteínas (g);Carbohidratos (g);Grasas (g);Calcio (mg)\n'
        'Ejemplo;100;5,5;10;2;20';
    final preview = service.parse(bytes: Uint8List.fromList(utf8.encode(csv)),
        fileName: 'foods.csv');
    expect(preview.foods.single.nutrient(NutrientCodes.protein)?.valuePer100g, 5.5);
    expect(preview.foods.single.nutrient(NutrientCodes.calcium)?.valuePer100g, 20);
  });

  test('rejects explicit incompatible optional units and duplicate columns', () {
    for (final header in [
      'Nombre;Calorias;Proteinas;Hidratos;Lipidos;Calcio (g)',
      'Nombre;Calorias;Proteinas;Hidratos;Lipidos;Calcio;Calcio mg',
      'Nombre;Calorias;Proteinas;Hidratos;Lipidos;Calcio mg por porción',
    ]) {
      expect(() => service.parse(
        bytes: Uint8List.fromList(utf8.encode('$header\nEjemplo;100;5;10;2;20;20')),
        fileName: 'foods.csv'), throwsFormatException);
    }
  });
}
