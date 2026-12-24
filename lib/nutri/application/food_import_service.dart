import 'dart:convert';
import 'dart:typed_data';

import 'package:csv/csv.dart';
import 'package:excel/excel.dart';

import '../domain/food.dart';
import '../domain/nutrition/nutrient.dart';

class FoodImportPreview {
  final List<Food> foods;
  final int rowsRead;
  final int rejectedRows;
  final List<String> warnings;
  final String? baseSourceName;

  const FoodImportPreview({
    required this.foods,
    required this.rowsRead,
    required this.rejectedRows,
    required this.warnings,
    this.baseSourceName,
  });

  FoodImportPreview withSourceName(String sourceName) => FoodImportPreview(
    foods: foods
        .map((food) {
          final previous = food.sourceName?.trim();
          final base = baseSourceName;
          final replacement = sourceName.trim();
          if (previous == null || previous.isEmpty || previous == base) {
            return food.copyWith(sourceName: replacement);
          }
          if (base != null && previous.startsWith('$base · ')) {
            return food.copyWith(
              sourceName: replacement + previous.substring(base.length),
            );
          }
          if (previous == replacement || previous.startsWith('$replacement · ')) {
            return food;
          }
          return food.copyWith(sourceName: '$replacement · $previous');
        })
        .toList(growable: false),
    rowsRead: rowsRead,
    rejectedRows: rejectedRows,
    warnings: warnings,
    baseSourceName: sourceName.trim(),
  );
}

class FoodImportService {
  static const _required = {'name', 'energy', 'protein', 'carbs', 'fat'};
  static const _numericUnits = {
    'energy': NutrientUnit.kilocalorie,
    'protein': NutrientUnit.gram,
    'carbs': NutrientUnit.gram,
    'fat': NutrientUnit.gram,
    'fiber': NutrientUnit.gram,
    'sugars': NutrientUnit.gram,
    'sodium': NutrientUnit.milligram,
    'calcium': NutrientUnit.milligram,
    'iron': NutrientUnit.milligram,
    'potassium': NutrientUnit.milligram,
    'vitamin_a': NutrientUnit.microgram,
    'vitamin_c': NutrientUnit.milligram,
    'vitamin_d': NutrientUnit.microgram,
    'serving': NutrientUnit.gram,
  };
  static const _optionalCodes = {
    'fiber': NutrientCodes.fiber,
    'sugars': NutrientCodes.sugars,
    'sodium': NutrientCodes.sodium,
    'calcium': NutrientCodes.calcium,
    'iron': NutrientCodes.iron,
    'potassium': NutrientCodes.potassium,
    'vitamin_a': NutrientCodes.vitaminA,
    'vitamin_c': NutrientCodes.vitaminC,
    'vitamin_d': NutrientCodes.vitaminD,
  };

  static const Map<String, List<String>> _aliases = {
    'id': ['id', 'codigo', 'código', 'food id', 'food_id'],
    'name': [
      'nombre',
      'alimento',
      'name',
      'food',
      'food name',
      'food_name',
      'descripcion',
      'descripción',
      'description',
    ],
    'brand': ['marca', 'brand'],
    'country': ['pais', 'país', 'country', 'country code', 'country_code'],
    'source': ['fuente', 'source', 'procedencia', 'origen', 'referencia'],
    'energy': [
      'calorias',
      'calorías',
      'energia',
      'energía',
      'kcal',
      'energy',
      'energy kcal',
      'energy_kcal',
    ],
    'protein': [
      'proteina',
      'proteína',
      'proteinas',
      'proteínas',
      'protein',
      'proteins',
    ],
    'carbs': [
      'hidratos',
      'hidratos de carbono',
      'carbohidrato',
      'carbohidratos',
      'carbohydrate',
      'carbohydrates',
      'carbs',
    ],
    'fat': ['lipidos', 'lípidos', 'grasa', 'grasas', 'fat', 'total fat'],
    'fiber': ['fibra', 'fiber', 'fibre'],
    'sugars': ['azucar', 'azúcar', 'azucares', 'azúcares', 'sugar', 'sugars'],
    'sodium': ['sodio', 'sodium', 'sodio mg', 'sodium mg'],
    'calcium': ['calcio', 'calcium', 'calcio mg', 'calcium mg'],
    'iron': ['hierro', 'iron', 'hierro mg', 'iron mg'],
    'potassium': ['potasio', 'potassium', 'potasio mg', 'potassium mg'],
    'vitamin_a': ['vitamina a', 'vitamin a'],
    'vitamin_c': ['vitamina c', 'vitamin c'],
    'vitamin_d': ['vitamina d', 'vitamin d'],
    'serving': [
      'porcion g',
      'porción g',
      'porcion gramos',
      'porción gramos',
      'serving grams',
      'serving_g',
      'serving',
    ],
    'measure': [
      'medida casera',
      'household measure',
      'household_measure',
      'measure',
    ],
    'allergens': ['alergenos', 'alérgenos', 'allergens'],
    'notes': ['notas', 'notes', 'observaciones', 'observación'],
  };

  FoodImportPreview parse({
    required Uint8List bytes,
    required String fileName,
    String? sourceName,
    String? countryCode,
  }) {
    final lower = fileName.toLowerCase();
    final rows = lower.endsWith('.csv')
        ? _readCsv(bytes)
        : lower.endsWith('.xlsx')
        ? _readExcel(bytes)
        : throw const FormatException('Formato no compatible. Usa CSV o XLSX.');

    if (rows.isEmpty)
      throw const FormatException('El archivo no contiene filas.');

    final headerIndex = _detectHeaderRow(rows);
    final normalizedHeaders = rows[headerIndex]
        .map(_normalize)
        .toList(growable: false);
    // The legacy Latin American export has two numeric IDs (ID and
    // Alimento), while Nombre is the actual food name.
    final legacyLatam = _isLegacyLatam(normalizedHeaders);
    if (legacyLatam && lower.endsWith('.xlsx')) {
      throw const FormatException(
        'Para esta base latinoamericana usa el CSV original. Excel puede '
        'convertir los decimales en fechas; no se recuperan valores alterados.',
      );
    }
    final columns = _resolveColumns(
      normalizedHeaders,
      legacyLatam: legacyLatam,
    );
    final missing = _required
        .where((key) => !columns.containsKey(key))
        .toList();

    if (missing.isNotEmpty) {
      throw FormatException(
        'Faltan columnas obligatorias: ${missing.map(_label).join(', ')}. '
        'Se requieren nombre, kcal, proteínas, carbohidratos y grasas por 100 g.',
      );
    }

    final foods = <Food>[];
    final warnings = <String>[
      if (normalizedHeaders.contains('retinol'))
        'Retinol no se importa como vitamina A total: no son equivalentes.',
      if (legacyLatam)
        'Se conservan los campos compatibles por 100 g y la procedencia '
        'declarada. Zinc, ácidos grasos y colesterol no se importan en este formato.',
    ];
    final seen = <String>{};
    var rejected = 0;
    final defaultSource = sourceName?.trim().isNotEmpty == true
        ? sourceName!.trim()
        : _baseName(fileName);

    for (var rowIndex = headerIndex + 1; rowIndex < rows.length; rowIndex++) {
      final row = rows[rowIndex];
      if (row.every((cell) => cell.trim().isEmpty)) continue;

      final name = _value(row, columns['name']).trim();
      if (legacyLatam) {
        final id = _value(row, columns['id']);
        final oldFoodId = _value(row, normalizedHeaders.indexOf('alimento'));
        final status = _value(row, normalizedHeaders.indexOf('estado'));
        final flags = _value(row, normalizedHeaders.indexOf('flags'));
        final active = _normalize(
          _value(row, normalizedHeaders.indexOf('activo')),
        );
        final isActive = const {'verdadero', 'true', '1'}.contains(active);
        if (!RegExp(r'^[0-9]+$').hasMatch(id) ||
            id != oldFoodId ||
            status.toUpperCase() != 'OK' ||
            flags.isNotEmpty ||
            !isActive) {
          rejected++;
          if (warnings.length < 10) {
            warnings.add(
              'Fila ${rowIndex + 1}: "$name" omitida por ID inconsistente, '
              'estado, marca de revisión o inactividad.',
            );
          }
          continue;
        }
      }
      final energy = _number(_value(row, columns['energy']), NutrientUnit.kilocalorie);
      final protein = _number(_value(row, columns['protein']), NutrientUnit.gram);
      final carbs = _number(_value(row, columns['carbs']), NutrientUnit.gram);
      final fat = _number(_value(row, columns['fat']), NutrientUnit.gram);

      if (name.isEmpty ||
          !_requiredNumber(energy, 1000) ||
          !_requiredNumber(protein, 100) ||
          !_requiredNumber(carbs, 100) ||
          !_requiredNumber(fat, 100)) {
        rejected++;
        if (warnings.length < 10) {
          warnings.add(
            'Fila ${rowIndex + 1}: "${name.isEmpty ? 'sin nombre' : name}" omitida por datos básicos inválidos.',
          );
        }
        continue;
      }

      final brand = _nullable(_value(row, columns['brand']));
      final dedupeKey = '${_normalize(name)}|${_normalize(brand ?? '')}';
      if (!seen.add(dedupeKey)) {
        rejected++;
        if (warnings.length < 10)
          warnings.add(
            'Fila ${rowIndex + 1}: "$name" duplicado dentro del archivo.',
          );
        continue;
      }

      final nutrients = <NutrientValue>[
        NutrientValue(
          code: NutrientCodes.energyKcal,
          valuePer100g: energy!,
          unit: NutrientUnit.kilocalorie,
        ),
        NutrientValue(
          code: NutrientCodes.protein,
          valuePer100g: protein!,
          unit: NutrientUnit.gram,
        ),
        NutrientValue(
          code: NutrientCodes.carbohydrate,
          valuePer100g: carbs!,
          unit: NutrientUnit.gram,
        ),
        NutrientValue(
          code: NutrientCodes.fat,
          valuePer100g: fat!,
          unit: NutrientUnit.gram,
        ),
      ];

      _optionalNutrient(
        nutrients,
        NutrientCodes.fiber,
        NutrientUnit.gram,
        _value(row, columns['fiber']),
        100,
      );
      _optionalNutrient(
        nutrients,
        NutrientCodes.sugars,
        NutrientUnit.gram,
        _value(row, columns['sugars']),
        100,
      );
      _optionalNutrient(
        nutrients,
        NutrientCodes.sodium,
        NutrientUnit.milligram,
        _value(row, columns['sodium']),
        100000,
      );
      _optionalNutrient(
        nutrients,
        NutrientCodes.calcium,
        NutrientUnit.milligram,
        _value(row, columns['calcium']),
        100000,
      );
      _optionalNutrient(
        nutrients,
        NutrientCodes.iron,
        NutrientUnit.milligram,
        _value(row, columns['iron']),
        10000,
      );
      _optionalNutrient(
        nutrients,
        NutrientCodes.potassium,
        NutrientUnit.milligram,
        _value(row, columns['potassium']),
        100000,
      );
      _optionalNutrient(
        nutrients,
        NutrientCodes.vitaminA,
        NutrientUnit.microgram,
        _value(row, columns['vitamin_a']),
        1000000,
      );
      _optionalNutrient(
        nutrients,
        NutrientCodes.vitaminC,
        NutrientUnit.milligram,
        _value(row, columns['vitamin_c']),
        100000,
      );
      _optionalNutrient(
        nutrients,
        NutrientCodes.vitaminD,
        NutrientUnit.microgram,
        _value(row, columns['vitamin_d']),
        100000,
      );

      final serving = _boundedNumber(_value(row, columns['serving']), 10000, NutrientUnit.gram);
      final invalidOptional = <String>[
        for (final key in _numericUnits.keys)
          if (!_required.contains(key) &&
              key != 'serving' &&
              _value(row, columns[key]).isNotEmpty &&
              !nutrients.any((n) => n.code == _optionalCodes[key]))
            _label(key),
        if (_value(row, columns['serving']).isNotEmpty && serving == null)
          'porción',
      ];
      if (invalidOptional.isNotEmpty && warnings.length < 10) {
        warnings.add('Fila ${rowIndex + 1}: "$name": datos opcionales '
            'no interpretables omitidos (N/D): ${invalidOptional.join(', ')}.');
      }
      final rowSource = _nullable(_value(row, columns['source']));
      final rowCountry = _nullable(_value(row, columns['country']));
      final originalAllergens = _value(row, columns['allergens']);
      final originalGroup = _value(row, normalizedHeaders.indexOf('grupo txt'));
      final notes = [
        if (_value(row, columns['notes']).isNotEmpty)
          _value(row, columns['notes']),
        if (legacyLatam) ...[
          if (rowCountry != null) 'Origen declarado: $rowCountry',
          if (rowSource != null) 'Código de procedencia: $rowSource',
          if (originalGroup.isNotEmpty) 'Grupo original: $originalGroup',
          if (originalAllergens.isNotEmpty)
            'Alérgenos declarados en archivo: $originalAllergens',
        ],
      ].join(' · ');

      foods.add(
        Food(
          name: name,
          brand: brand,
          countryCode: legacyLatam
              ? null
              : (rowCountry ?? countryCode)?.trim().toUpperCase(),
          sourceType: FoodSourceType.imported,
          sourceName: legacyLatam
              ? [defaultSource, if (rowCountry != null) rowCountry].join(' · ')
              : rowSource ?? defaultSource,
          sourceFoodId: _nullable(_value(row, columns['id'])),
          sourceRelease:
              'Importación local ${DateTime.now().toIso8601String().substring(0, 10)}',
          servingQuantity: serving,
          servingUnit: serving == null ? null : 'g',
          householdMeasure: _nullable(_value(row, columns['measure'])),
          notes: _nullable(notes),
          nutrients: nutrients,
          allergens: _allergens(originalAllergens),
        ),
      );
    }

    if (foods.isEmpty)
      throw const FormatException(
        'No se encontró ningún alimento válido para importar.',
      );

    return FoodImportPreview(
      foods: foods,
      rowsRead: rows.length - headerIndex - 1,
      rejectedRows: rejected,
      warnings: warnings,
      baseSourceName: defaultSource,
    );
  }

  List<List<String>> _readCsv(Uint8List bytes) {
    String text;
    try {
      text = utf8.decode(bytes);
    } on FormatException {
      text = latin1.decode(bytes);
    }
    if (text.startsWith('\ufeff')) text = text.substring(1);
    text = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final firstLine = text
        .split('\n')
        .firstWhere((line) => line.trim().isNotEmpty, orElse: () => '');
    final delimiter = _delimiter(firstLine);
    return CsvToListConverter(
          fieldDelimiter: delimiter,
          shouldParseNumbers: false,
          allowInvalid: true,
          eol: '\n',
        )
        .convert(text)
        .map((row) => row.map((value) => value?.toString() ?? '').toList())
        .toList();
  }

  List<List<String>> _readExcel(Uint8List bytes) {
    final excel = Excel.decodeBytes(bytes);
    for (final name in excel.tables.keys) {
      final sheet = excel.tables[name];
      if (sheet == null || sheet.maxRows == 0 || sheet.maxColumns == 0)
        continue;
      return sheet.rows
          .map((row) => row.map(_excelCellText).toList(growable: false))
          .toList(growable: false);
    }
    throw const FormatException('El libro de Excel no contiene datos.');
  }

  String _excelCellText(Data? cell) {
    final value = cell?.value;
    if (value == null) return '';

    return switch (value) {
      TextCellValue() => _excelTextSpan(value.value),
      IntCellValue() => value.value.toString(),
      DoubleCellValue() => value.value.toString(),
      BoolCellValue() => value.value ? 'true' : 'false',
      DateCellValue() => '',
      TimeCellValue() => '',
      DateTimeCellValue() => '',
      FormulaCellValue() => '',
    };
  }

  String _excelTextSpan(TextSpan span) {
    final buffer = StringBuffer(span.text ?? '');
    for (final child in span.children ?? const <TextSpan>[]) {
      buffer.write(_excelTextSpan(child));
    }
    return buffer.toString();
  }

  String _delimiter(String line) {
    final counts = {
      ',': ','.allMatches(line).length,
      ';': ';'.allMatches(line).length,
      '\t': '\t'.allMatches(line).length,
    };
    return counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  }

  int _detectHeaderRow(List<List<String>> rows) {
    var bestIndex = 0;
    var bestScore = -1;
    final limit = rows.length < 10 ? rows.length : 10;
    for (var index = 0; index < limit; index++) {
      final headers = rows[index].map(_normalize).toSet();
      var score = 0;
      for (final key in _aliases.keys) {
        if (headers.any((header) => _matchesHeader(key, header))) score++;
      }
      if (score > bestScore) {
        bestScore = score;
        bestIndex = index;
      }
    }
    return bestIndex;
  }

  bool _isLegacyLatam(List<String> headers) {
    const signature = {
      'id', 'alimento', 'nombre', 'grupo', 'grupo txt', 'pais',
      'procedencia', 'tipo', 'calorias', 'proteinas', 'hidratos', 'lipidos',
      'activo', 'estado', 'flags',
    };
    // Only disambiguate a known schema, not a generic ambiguous import.
    return signature.every((header) => headers.where((h) => h == header).length == 1);
  }

  Map<String, int> _resolveColumns(
    List<String> headers, {
    required bool legacyLatam,
  }) {
    final result = <String, int>{};
    for (final entry in _aliases.entries) {
      for (var index = 0; index < headers.length; index++) {
        if (legacyLatam && entry.key == 'name' && headers[index] == 'alimento') {
          continue;
        }
        if (_matchesHeader(entry.key, headers[index])) {
          if (result.containsKey(entry.key)) {
            throw FormatException('Columnas duplicadas para ${_label(entry.key)}.');
          }
          result[entry.key] = index;
        } else if (_hasUnsupportedNumericHeader(entry.key, headers[index])) {
          throw FormatException('Unidad o base no compatible: "${headers[index]}". '
              'Usa las unidades indicadas por 100 g.');
        }
      }
    }
    return result;
  }

  bool _matchesHeader(String key, String header) {
    final aliases = _aliases[key]!.map(_normalize).toSet();
    if (aliases.contains(header)) return true;
    final unit = _numericUnits[key];
    if (unit == null) return false;
    final clean = header.replaceAll(RegExp(r'[()]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ').trim();
    for (final alias in aliases) {
      for (final suffix in _unitAliases(unit)) {
        if (clean == '$alias $suffix') return true;
        if (key != 'serving' &&
            (clean == '$alias $suffix/100 g' ||
             clean == '$alias $suffix/100g' ||
             clean == '$alias $suffix por 100 g')) return true;
      }
    }
    return false;
  }

  bool _hasUnsupportedNumericHeader(String key, String header) {
    if (!_numericUnits.containsKey(key)) return false;
    final clean = header.replaceAll(RegExp(r'[()]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ').trim();
    return _aliases[key]!.map(_normalize).any((alias) =>
        clean.startsWith('$alias ') &&
        RegExp(r'^(?:g|gr|mg|µg|μg|ug|mcg|kcal|kj|iu|ui|%|por|per)(?:\b|/|$)')
            .hasMatch(clean.substring(alias.length + 1)));
  }

  String _value(List<String> row, int? index) =>
      index == null || index < 0 || index >= row.length
      ? ''
      : row[index].trim();

  static Set<String> _unitAliases(NutrientUnit unit) => switch (unit) {
    NutrientUnit.kilocalorie => {'kcal'},
    NutrientUnit.gram => {'g', 'gr', 'gramos', 'grams'},
    NutrientUnit.milligram => {'mg'},
    NutrientUnit.microgram => {'µg', 'μg', 'ug', 'mcg'},
    NutrientUnit.internationalUnit => {'iu', 'ui'},
  };

  double? _number(String raw, NutrientUnit expectedUnit) {
    // No thousands separators, ranges, qualifiers, percentages or implicit
    // unit conversions. A comma or dot is interpreted as a decimal mark.
    final match = RegExp(
      r'^([+-]?(?:[0-9]+(?:[.,][0-9]+)?|[.,][0-9]+)(?:[eE][+-]?[0-9]+)?)\s*([a-zA-Zµμ]*)$',
    ).firstMatch(raw.trim());
    if (match == null) return null;
    final suffix = match.group(2)!.toLowerCase();
    if (suffix.isNotEmpty && !_unitAliases(expectedUnit).contains(suffix)) {
      return null;
    }
    final value = double.tryParse(match.group(1)!.replaceAll(',', '.'));
    return value != null && value.isFinite && value >= 0 ? value : null;
  }

  bool _requiredNumber(double? value, double max) =>
      value != null && value.isFinite && value >= 0 && value <= max;
  double? _boundedNumber(String raw, double max, NutrientUnit unit) {
    final value = _number(raw, unit);
    return value == null || !value.isFinite || value < 0 || value > max
        ? null
        : value;
  }

  void _optionalNutrient(
    List<NutrientValue> nutrients,
    String code,
    NutrientUnit unit,
    String raw,
    double max,
  ) {
    final value = _boundedNumber(raw, max, unit);
    if (value != null)
      nutrients.add(NutrientValue(code: code, valuePer100g: value, unit: unit));
  }

  List<String> _allergens(String raw) {
    final result = <String>{};
    for (final item in raw.split(RegExp(r'[,;|/]')).map(_normalize)) {
      if (item.contains('gluten') ||
          item.contains('trigo') ||
          item.contains('wheat'))
        result.add('gluten');
      else if (item.contains('leche') ||
          item.contains('lacteo') ||
          item == 'milk' ||
          item.contains('dairy'))
        result.add('milk');
      else if (item.contains('huevo') || item == 'egg')
        result.add('egg');
      else if (item.contains('mani') ||
          item.contains('cacahu') ||
          item.contains('peanut'))
        result.add('peanut');
      else if (item.contains('almendra') ||
          item.contains('nuez') ||
          item.contains('avellana') ||
          item.contains('tree nut') ||
          item == 'frutos secos')
        result.add('tree_nuts');
      else if (item.contains('soja') || item.contains('soy'))
        result.add('soy');
      else if (item.contains('pescado') || item.contains('fish'))
        result.add('fish');
      else if (item.contains('crustace'))
        result.add('crustaceans');
      else if (item.contains('molusc'))
        result.add('molluscs');
      else if (item.contains('sesamo') || item.contains('sesame'))
        result.add('sesame');
      else if (item.contains('apio') || item.contains('celery'))
        result.add('celery');
      else if (item.contains('mostaza') || item.contains('mustard'))
        result.add('mustard');
      else if (item.contains('altramuz') || item.contains('lupin'))
        result.add('lupin');
      else if (item.contains('sulfit'))
        result.add('sulphites');
    }
    return result.toList()..sort();
  }

  String _normalize(String value) {
    var text = value.trim().toLowerCase();
    const replacements = {
      'á': 'a',
      'é': 'e',
      'í': 'i',
      'ó': 'o',
      'ú': 'u',
      'ü': 'u',
      'ñ': 'n',
    };
    replacements.forEach((from, to) => text = text.replaceAll(from, to));
    return text
        .replaceAll(RegExp(r'[_\-]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  String _label(String key) => switch (key) {
    'name' => 'nombre',
    'energy' => 'kcal',
    'protein' => 'proteínas',
    'carbs' => 'carbohidratos',
    'fat' => 'grasas',
    _ => key,
  };
  String? _nullable(String value) {
    final clean = value.trim();
    return clean.isEmpty ? null : clean;
  }

  String _baseName(String fileName) {
    final name = fileName.replaceAll('\\', '/').split('/').last;
    final dot = name.lastIndexOf('.');
    return dot > 0 ? name.substring(0, dot) : name;
  }
}
