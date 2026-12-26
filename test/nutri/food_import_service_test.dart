import 'dart:convert';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutrikuaa_app/nutri/application/food_import_service.dart';
import 'package:nutrikuaa_app/nutri/domain/food.dart';
import 'package:nutrikuaa_app/nutri/domain/nutrition/nutrient.dart';

void main() {
  final service = FoodImportService();

  const legacyHeader = 'ID;Alimento;Nombre;Grupo;Grupo_txt;Pais;Procedencia;Tipo;Calorias;Proteinas;Hidratos;Fibra;Lipidos;Retinol;Sodio;Activo;Estado;Flags;Alergenos';

  test('recognizes legacy Latin American CSV and preserves provenance', () {
    final csv = [
      legacyHeader,
      '100;100;Abacate;2;FRUTAS;BRASIL-FAO;13;0;56;1.1;5.6;1.7;4;12;0;VERDADERO;OK;;Frutos Secos',
      '101;101;Sal;1;OTROS;CHILE-INTA;2;0;0;0;0;0;0;;39300;VERDADERO;REVISAR;SODIO_SOSPECHOSO_EN_SAL;',
      '102;103;ID incorrecto;1;OTROS;INCAP;3;0;100;5;10;2;4;;;VERDADERO;OK;;',
      '104;104;Arroz;1;CEREALES;CHILE-INTA;2;0;129;2.69;27.9;361;0.28;;;VERDADERO;OK;;',
      '105;105;Sin hidratos;1;OTROS;INCAP;3;0;100;5;;2;4;;;VERDADERO;OK;;',
    ].join('\n');
    final preview = service.parse(
      bytes: Uint8List.fromList(utf8.encode(csv)),
      fileName: 'ingredients.csv',
    );
    expect(preview.rowsRead, 5);
    expect(preview.rejectedRows, 3);
    expect(preview.foods, hasLength(2));
    final avocado = preview.foods.first;
    expect(avocado.name, 'Abacate');
    expect(avocado.sourceFoodId, '100');
    expect(avocado.sourceName, 'ingredients · BRASIL-FAO');
    expect(avocado.countryCode, isNull);
    expect(preview.withSourceName('Base LATAM').foods.first.sourceName,
        'Base LATAM · BRASIL-FAO');
    expect(avocado.notes, contains('Código de procedencia: 13'));
    expect(avocado.notes, contains('Grupo original: FRUTAS'));
    expect(avocado.allergens, contains('tree_nuts'));
    expect(avocado.nutrient(NutrientCodes.protein)?.valuePer100g, 1.1);
    expect(avocado.nutrient(NutrientCodes.sodium)?.valuePer100g, 0);
    expect(avocado.nutrient(NutrientCodes.vitaminA), isNull);
    expect(preview.foods.last.nutrient(NutrientCodes.fiber), isNull);
    expect(preview.warnings.join(' '), contains('N/D'));
  });

  test('requires original CSV for the affected legacy workbook schema', () {
    final workbook = Excel.createExcel();
    final sheet = workbook['Sheet1'];
    sheet.appendRow(legacyHeader.split(';').map(TextCellValue.new).toList());
    sheet.appendRow(
      '100;100;Abacate;2;FRUTAS;BRASIL-FAO;13;0;56;1.1;5.6;1.7;4;12;0;VERDADERO;OK;;'
          .split(';').map(TextCellValue.new).toList(),
    );
    expect(
      () => service.parse(
        bytes: Uint8List.fromList(workbook.encode()!),
        fileName: 'legacy.xlsx',
      ),
      throwsA(isA<FormatException>().having(
        (e) => e.message, 'message', contains('CSV original'),
      )),
    );
  });

  test('keeps the generic duplicate-name guard', () {
    final csv = 'Nombre;Alimento;Calorias;Proteinas;Hidratos;Lipidos\n'
        'Arroz;100;130;2;28;1';
    expect(
      () => service.parse(
        bytes: Uint8List.fromList(utf8.encode(csv)),
        fileName: 'ambiguous.csv',
      ),
      throwsFormatException,
    );
  });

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
