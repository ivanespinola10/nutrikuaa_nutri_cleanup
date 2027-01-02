import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import 'database_platform.dart';

import '../domain/food.dart';
import '../domain/nutrition/nutrient.dart';
import '../domain/patient.dart';

class NutriDatabase {
  NutriDatabase._({String? databasePathOverride})
    : _databasePathOverride = databasePathOverride;

  static final NutriDatabase instance = NutriDatabase._();

  @visibleForTesting
  factory NutriDatabase.forTesting(String databasePath) =>
      NutriDatabase._(databasePathOverride: databasePath);

  static const databaseName = 'nutrikuaa_nutri.db';
  static const databaseVersion = 10;

  final String? _databasePathOverride;
  Database? _database;
  Future<Database>? _opening;

  Future<Database> _openEncryptedWeb() async {
    final db = await openClinicalDatabase(
      version: databaseVersion,
      onCreate: _createSchema,
      onUpgrade: _upgradeSchema,
    );
    _database = db;
    return db;
  }

  Future<Database> get database async {
    final existing = _database;
    if (existing != null) return existing;
    if (kIsWeb && _databasePathOverride == null) {
      final pending = _opening ??= _openEncryptedWeb();
      try {
        return await pending;
      } finally {
        if (identical(_opening, pending)) _opening = null;
      }
    }

    final path =
        _databasePathOverride ??
        (kIsWeb ? databaseName : join(await getDatabasesPath(), databaseName));

    Future<Database> open() {
      return openDatabase(
        path,
        version: databaseVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: _createSchema,
        onUpgrade: _upgradeSchema,
      );
    }

    try {
      _database = await open().timeout(const Duration(seconds: 8));
    } catch (_) {
      if (!kIsWeb) rethrow;

      await recoverDatabasePlatform();
      _database = await open().timeout(const Duration(seconds: 8));
    }

    return _database!;
  }

  Future<void> close() async {
    final db = _database;
    if (db == null) return;
    await db.close();
    _database = null;
  }

  static Future<void> _createSchema(Database db, int version) async {
    await db.execute('''
      CREATE TABLE foods (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        brand TEXT,
        country_code TEXT,
        source_type TEXT NOT NULL,
        source_name TEXT,
        source_food_id TEXT,
        source_release TEXT,
        serving_quantity REAL,
        serving_unit TEXT,
        household_measure TEXT,
        notes TEXT,
        allergens_json TEXT,
        is_archived INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE food_nutrients (
        food_id INTEGER NOT NULL,
        nutrient_code TEXT NOT NULL,
        value_per_100g REAL NOT NULL,
        unit TEXT NOT NULL,
        PRIMARY KEY (food_id, nutrient_code),
        FOREIGN KEY (food_id) REFERENCES foods(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE food_portions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        food_id INTEGER NOT NULL,
        amount REAL,
        measure TEXT,
        gram_weight REAL NOT NULL,
        modifier TEXT,
        sequence INTEGER,
        FOREIGN KEY (food_id) REFERENCES foods(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE patients (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        first_name TEXT NOT NULL,
        last_name TEXT NOT NULL DEFAULT '',
        date_of_birth TEXT,
        sex TEXT,
        email TEXT,
        phone TEXT,
        notes TEXT,
        consultation_reason TEXT,
        dietary_history TEXT,
        food_context TEXT,
        reported_allergies TEXT,
        reported_intolerances TEXT,
        clinical_context TEXT,
        history_source TEXT,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE patient_measurements (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        patient_id INTEGER NOT NULL,
        measured_at TEXT NOT NULL,
        weight_kg REAL,
        height_cm REAL,
        waist_cm REAL,
        notes TEXT,
        FOREIGN KEY (patient_id) REFERENCES patients(id) ON DELETE CASCADE
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_patient_measurements_patient_date '
      'ON patient_measurements(patient_id, measured_at DESC)',
    );

    await db.execute('''
      CREATE TABLE patient_encounters (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        patient_id INTEGER NOT NULL,
        occurred_at TEXT NOT NULL,
        assessment TEXT,
        nutrition_problem TEXT,
        intervention TEXT,
        monitoring TEXT,
        next_review_at TEXT,
        information_source TEXT,
        plan_id INTEGER,
        created_at TEXT NOT NULL,
        FOREIGN KEY (patient_id) REFERENCES patients(id) ON DELETE CASCADE,
        FOREIGN KEY (plan_id) REFERENCES meal_plans(id) ON DELETE SET NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_patient_encounters_patient_date '
      'ON patient_encounters(patient_id, occurred_at DESC)',
    );
    await db.execute('''
      CREATE TABLE patient_observations (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        patient_id INTEGER NOT NULL,
        observed_at TEXT NOT NULL,
        indicator TEXT NOT NULL,
        value REAL NOT NULL,
        unit TEXT NOT NULL,
        source TEXT NOT NULL,
        reference_range TEXT,
        FOREIGN KEY (patient_id) REFERENCES patients(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_patient_observations_patient_date '
      'ON patient_observations(patient_id, observed_at DESC)',
    );

    await db.execute('''
      CREATE TABLE professional_profile (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        full_name TEXT NOT NULL DEFAULT '',
        credentials TEXT,
        registration_number TEXT,
        practice_name TEXT,
        phone TEXT,
        email TEXT,
        footer_text TEXT,
        logo_bytes BLOB,
        logo_file_name TEXT,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE app_settings (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        language_code TEXT NOT NULL DEFAULT 'es',
        country_code TEXT NOT NULL DEFAULT 'PY',
        unit_system TEXT NOT NULL DEFAULT 'metric',
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE nutrition_targets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        patient_id INTEGER NOT NULL,
        nutrient_code TEXT NOT NULL,
        target_value REAL NOT NULL,
        unit TEXT NOT NULL,
        minimum_value REAL,
        maximum_value REAL,
        UNIQUE(patient_id, nutrient_code),
        FOREIGN KEY (patient_id) REFERENCES patients(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE recipes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        description TEXT,
        servings REAL NOT NULL DEFAULT 1,
        yield_grams REAL,
        notes TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE recipe_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        recipe_id INTEGER NOT NULL,
        food_id INTEGER NOT NULL,
        quantity_g REAL NOT NULL,
        sort_order INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (recipe_id) REFERENCES recipes(id) ON DELETE CASCADE,
        FOREIGN KEY (food_id) REFERENCES foods(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE meal_plans (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        patient_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        start_date TEXT,
        end_date TEXT,
        notes TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (patient_id) REFERENCES patients(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE meals (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        plan_id INTEGER NOT NULL,
        day_index INTEGER NOT NULL DEFAULT 0,
        name TEXT NOT NULL,
        sort_order INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (plan_id) REFERENCES meal_plans(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE meal_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        meal_id INTEGER NOT NULL,
        item_type TEXT NOT NULL CHECK(item_type IN ('food', 'recipe')),
        food_id INTEGER,
        recipe_id INTEGER,
        quantity_g REAL,
        servings REAL,
        notes TEXT,
        sort_order INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (meal_id) REFERENCES meals(id) ON DELETE CASCADE,
        FOREIGN KEY (food_id) REFERENCES foods(id),
        FOREIGN KEY (recipe_id) REFERENCES recipes(id),
        CHECK (
          (item_type = 'food' AND food_id IS NOT NULL AND recipe_id IS NULL) OR
          (item_type = 'recipe' AND recipe_id IS NOT NULL AND food_id IS NULL)
        )
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_foods_name ON foods(name COLLATE NOCASE)',
    );
    await db.execute(
      'CREATE INDEX idx_foods_brand ON foods(brand COLLATE NOCASE)',
    );
    await db.execute('CREATE INDEX idx_foods_country ON foods(country_code)');
    await db.execute(
      'CREATE INDEX idx_recipes_name ON recipes(name COLLATE NOCASE)',
    );
    await db.execute('''
      CREATE UNIQUE INDEX idx_official_food_snapshot
      ON foods(source_name, source_food_id, source_release)
      WHERE source_type = 'officialSnapshot'
    ''');
    await db.execute(
      'CREATE INDEX idx_meals_plan_day ON meals(plan_id, day_index, sort_order)',
    );
  }

  static Future<bool> _columnExists(
    Database db,
    String table,
    String column,
  ) async {
    final columns = await db.rawQuery('PRAGMA table_info($table)');
    return columns.any((row) => row['name'] == column);
  }

  static Future<void> _addColumnIfMissing(
    Database db,
    String table,
    String column,
    String definition,
  ) async {
    if (await _columnExists(db, table, column)) return;
    await db.execute('ALTER TABLE $table ADD COLUMN $definition');
  }

  static Future<void> _upgradeSchema(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await _addColumnIfMissing(
        db,
        'foods',
        'source_release',
        'source_release TEXT',
      );
    }

    if (oldVersion < 3) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS food_portions (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          food_id INTEGER NOT NULL,
          amount REAL,
          measure TEXT,
          gram_weight REAL NOT NULL,
          modifier TEXT,
          sequence INTEGER,
          FOREIGN KEY (food_id) REFERENCES foods(id) ON DELETE CASCADE
        )
      ''');
    }

    if (oldVersion < 4) {
      await db.execute('''
        CREATE UNIQUE INDEX IF NOT EXISTS idx_official_food_snapshot
        ON foods(source_name, source_food_id, source_release)
        WHERE source_type = 'officialSnapshot'
      ''');
    }

    if (oldVersion < 5) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS patient_measurements (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          patient_id INTEGER NOT NULL,
          measured_at TEXT NOT NULL,
          weight_kg REAL,
          height_cm REAL,
          waist_cm REAL,
          notes TEXT,
          FOREIGN KEY (patient_id) REFERENCES patients(id) ON DELETE CASCADE
        )
      ''');

      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_patient_measurements_patient_date '
        'ON patient_measurements(patient_id, measured_at DESC)',
      );
    }

    if (oldVersion < 6) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS professional_profile (
          id INTEGER PRIMARY KEY CHECK (id = 1),
          full_name TEXT NOT NULL DEFAULT '',
          credentials TEXT,
          registration_number TEXT,
          practice_name TEXT,
          phone TEXT,
          email TEXT,
          footer_text TEXT,
          updated_at TEXT NOT NULL
        )
      ''');
    }

    if (oldVersion < 7) {
      await _addColumnIfMissing(
        db,
        'professional_profile',
        'logo_bytes',
        'logo_bytes BLOB',
      );
      await _addColumnIfMissing(
        db,
        'professional_profile',
        'logo_file_name',
        'logo_file_name TEXT',
      );
    }

    if (oldVersion < 8) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS app_settings (
          id INTEGER PRIMARY KEY CHECK (id = 1),
          language_code TEXT NOT NULL DEFAULT 'es',
          country_code TEXT NOT NULL DEFAULT 'PY',
          unit_system TEXT NOT NULL DEFAULT 'metric',
          updated_at TEXT NOT NULL
        )
      ''');
    }

    if (oldVersion < 9) {
      await _addColumnIfMissing(
        db,
        'foods',
        'allergens_json',
        'allergens_json TEXT',
      );
    }

    if (oldVersion < 10) {
      for (final column in [
        'consultation_reason',
        'dietary_history',
        'food_context',
        'reported_allergies',
        'reported_intolerances',
        'clinical_context',
        'history_source',
      ]) {
        await _addColumnIfMissing(db, 'patients', column, '$column TEXT');
      }

      await db.execute('''
        CREATE TABLE IF NOT EXISTS patient_encounters (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          patient_id INTEGER NOT NULL,
          occurred_at TEXT NOT NULL,
          assessment TEXT,
          nutrition_problem TEXT,
          intervention TEXT,
          monitoring TEXT,
          next_review_at TEXT,
          information_source TEXT,
          plan_id INTEGER,
          created_at TEXT NOT NULL,
          FOREIGN KEY (patient_id) REFERENCES patients(id) ON DELETE CASCADE,
          FOREIGN KEY (plan_id) REFERENCES meal_plans(id) ON DELETE SET NULL
        )
      ''');

      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_patient_encounters_patient_date '
        'ON patient_encounters(patient_id, occurred_at DESC)',
      );

      await db.execute('''
        CREATE TABLE IF NOT EXISTS patient_observations (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          patient_id INTEGER NOT NULL,
          observed_at TEXT NOT NULL,
          indicator TEXT NOT NULL,
          value REAL NOT NULL,
          unit TEXT NOT NULL,
          source TEXT NOT NULL,
          reference_range TEXT,
          FOREIGN KEY (patient_id) REFERENCES patients(id) ON DELETE CASCADE
        )
      ''');

      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_patient_observations_patient_date '
        'ON patient_observations(patient_id, observed_at DESC)',
      );
    }

    // Future migrations must be additive and preserve professional data.
  }

  static const manualFilter = "source_type IN ('professionalCustom','brandLabel') AND is_archived=0";
  static const editableFilter = "source_type IN ('professionalCustom','brandLabel','imported') AND is_archived=0";
  Future<int> countManual() async => Sqflite.firstIntValue(
    await (await database).rawQuery('SELECT COUNT(*) FROM foods WHERE $manualFilter')) ?? 0;

  Future<List<Food>> editablePage(String query, int offset, int size) async {
    final db=await database;
    final rows=await db.query('foods', columns:['id'],
      where: '$editableFilter AND (name LIKE ? OR brand LIKE ?)',
      whereArgs:['%$query%', '%$query%'],orderBy:'name COLLATE NOCASE, id',limit:size,offset:offset);
    final result=<Food>[];
    for(final row in rows){
      final food=await getFood(row['id'] as int);
      if(food!=null && !food.isArchived && food.isUserEditable) result.add(food);
    }
    return result;
  }

  Future<int> createFood(Food food) => insertLibraryFood(food);

  Future<int> insertLibraryFood(Food food,{int? manualLimit}) async {
    final db = await database;

    return db.transaction((txn) async {
      if(manualLimit!=null && (Sqflite.firstIntValue(await txn.rawQuery(
        'SELECT COUNT(*) FROM foods WHERE $manualFilter'))??0)>=manualLimit) {
        throw StateError('Se alcanzó el límite de alimentos personalizados.');
      }
      final foodId = await txn.insert('foods', _foodToMap(food));

      for (final nutrient in food.nutrients) {
        await txn.insert(
          'food_nutrients',
          _nutrientToMap(foodId, nutrient),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      for (final portion in food.portions) {
        await txn.insert('food_portions', _portionToMap(foodId, portion));
      }

      return foodId;
    });
  }

  Future<int> importFoods(List<Food> foods) async {
    if (foods.isEmpty) return 0;
    final db = await database;
    return db.transaction((txn) async {
      var imported = 0;
      for (final food in foods) {
        if (food.sourceType != FoodSourceType.imported) {
          throw ArgumentError('Bulk import accepts only imported foods.');
        }
        final duplicate = await txn.rawQuery(
          'SELECT id FROM foods '
          'WHERE is_archived = 0 '
          "AND source_type = 'imported' "
          "AND LOWER(COALESCE(source_name, '')) = LOWER(?) "
          'AND LOWER(name) = LOWER(?) '
          "AND LOWER(COALESCE(brand, '')) = LOWER(?) "
          'LIMIT 1',
          [food.sourceName ?? '', food.name, food.brand ?? ''],
        );
        if (duplicate.isNotEmpty) continue;
        final foodId = await txn.insert('foods', _foodToMap(food));
        for (final nutrient in food.nutrients) {
          await txn.insert(
            'food_nutrients',
            _nutrientToMap(foodId, nutrient),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        for (final portion in food.portions) {
          await txn.insert('food_portions', _portionToMap(foodId, portion));
        }
        imported++;
      }
      return imported;
    });
  }

  Future<int> countFoods({bool includeArchived = false}) async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) AS count FROM foods${includeArchived ? '' : ' WHERE is_archived = 0'}',
    );
    return (result.first['count'] as num?)?.toInt() ?? 0;
  }

  /// Returns the active food ID. A used food gets a new ID so existing
  /// recipes and delivered plans retain their original composition.
  Future<int> updateFood(Food food) async {
    final foodId = food.id;
    if (foodId == null) {
      throw ArgumentError('A persisted food must have an id before update.');
    }
    if (!food.isUserEditable) {
      throw StateError('Official database foods are read-only.');
    }

    final db = await database;

    return db.transaction((txn) async {
      final stored = await txn.query(
        'foods',
        columns: ['source_type'],
        where: 'id = ?',
        whereArgs: [foodId],
        limit: 1,
      );
      if (stored.isEmpty) throw StateError('Food no longer exists.');
      final sourceType = FoodSourceType.values.byName(
        stored.single['source_type'] as String,
      );
      if (sourceType != food.sourceType || !food.isUserEditable) {
        throw StateError('Official foods cannot be edited.');
      }

      final usage =
          Sqflite.firstIntValue(
            await txn.rawQuery(
              '''
        SELECT
          (SELECT COUNT(*) FROM recipe_items WHERE food_id = ?) +
          (SELECT COUNT(*) FROM meal_items WHERE food_id = ?)
      ''',
              [foodId, foodId],
            ),
          ) ??
          0;
      if (usage > 0) {
        final revision = Food(
          name: food.name,
          brand: food.brand,
          countryCode: food.countryCode,
          sourceType: food.sourceType,
          sourceName: food.sourceName,
          sourceFoodId: food.sourceFoodId,
          sourceRelease: food.sourceRelease,
          servingQuantity: food.servingQuantity,
          servingUnit: food.servingUnit,
          householdMeasure: food.householdMeasure,
          notes: food.notes,
          nutrients: food.nutrients,
          portions: food.portions,
          allergens: food.allergens,
        );
        final revisionId = await txn.insert('foods', _foodToMap(revision));
        for (final nutrient in revision.nutrients) {
          await txn.insert(
            'food_nutrients',
            _nutrientToMap(revisionId, nutrient),
          );
        }
        for (final portion in revision.portions) {
          await txn.insert('food_portions', _portionToMap(revisionId, portion));
        }
        await txn.update(
          'foods',
          {'is_archived': 1},
          where: 'id = ?',
          whereArgs: [foodId],
        );
        return revisionId;
      }

      await txn.update(
        'foods',
        _foodToMap(food.copyWith(updatedAt: DateTime.now())),
        where: 'id = ?',
        whereArgs: [foodId],
      );

      await txn.delete(
        'food_nutrients',
        where: 'food_id = ?',
        whereArgs: [foodId],
      );

      for (final nutrient in food.nutrients) {
        await txn.insert(
          'food_nutrients',
          _nutrientToMap(foodId, nutrient),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      await txn.delete(
        'food_portions',
        where: 'food_id = ?',
        whereArgs: [foodId],
      );

      for (final portion in food.portions) {
        await txn.insert('food_portions', _portionToMap(foodId, portion));
      }
      return foodId;
    });
  }

  Future<Food?> getFood(int id) async {
    final db = await database;
    final rows = await db.query(
      'foods',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );

    if (rows.isEmpty) return null;

    final nutrients = await _getFoodNutrients(db, id);
    final portions = await _getFoodPortions(db, id);
    return _foodFromMap(rows.first, nutrients, portions);
  }

  Future<List<Food>> searchFoods(
    String query, {
    String? countryCode,
    bool includeArchived = false,
    int limit = 50,
  }) async {
    final db = await database;
    final trimmed = query.trim();

    final where = <String>[];
    final args = <Object?>[];

    if (!includeArchived) {
      where.add('is_archived = 0');
    }

    if (trimmed.isNotEmpty) {
      where.add('(name LIKE ? OR brand LIKE ?)');
      args
        ..add('%$trimmed%')
        ..add('%$trimmed%');
    }

    if (countryCode != null && countryCode.trim().isNotEmpty) {
      where.add('(country_code = ? OR country_code IS NULL)');
      args.add(countryCode.trim().toUpperCase());
    }

    final rows = await db.query(
      'foods',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: '''
        CASE source_type
          WHEN 'professionalCustom' THEN 0
          WHEN 'brandLabel' THEN 1
          WHEN 'imported' THEN 2
          ELSE 3
        END,
        name COLLATE NOCASE
      ''',
      limit: limit,
    );

    final foods = <Food>[];
    for (final row in rows) {
      final id = row['id'] as int;
      final nutrients = await _getFoodNutrients(db, id);
      final portions = await _getFoodPortions(db, id);
      foods.add(_foodFromMap(row, nutrients, portions));
    }

    return foods;
  }

  Future<int> createPatient(Patient patient) async {
    final db = await database;
    return db.insert('patients', patientValues(patient));
  }

  static Map<String, Object?> patientValues(Patient patient) => {
      'first_name': patient.firstName,
      'last_name': patient.lastName,
      'date_of_birth': patient.dateOfBirth?.toIso8601String(),
      'sex': patient.sex,
      'email': patient.email,
      'phone': patient.phone,
      'notes': patient.notes,
      'consultation_reason': patient.consultationReason,
      'dietary_history': patient.dietaryHistory,
      'food_context': patient.foodContext,
      'reported_allergies': patient.reportedAllergies,
      'reported_intolerances': patient.reportedIntolerances,
      'clinical_context': patient.clinicalContext,
      'history_source': patient.historySource,
      'is_active': patient.isActive ? 1 : 0,
      'created_at': patient.createdAt.toIso8601String(),
      'updated_at': patient.updatedAt.toIso8601String(),
    };

  Future<void> upsertNutritionTarget(NutritionTarget target) async {
    final db = await database;

    await db.insert('nutrition_targets', {
      'patient_id': target.patientId,
      'nutrient_code': target.nutrientCode,
      'target_value': target.targetValue,
      'unit': target.unit.name,
      'minimum_value': target.minimumValue,
      'maximum_value': target.maximumValue,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<NutritionTarget>> getNutritionTargets(int patientId) async {
    final db = await database;
    final rows = await db.query(
      'nutrition_targets',
      where: 'patient_id = ?',
      whereArgs: [patientId],
      orderBy: 'nutrient_code',
    );

    return rows
        .map(
          (row) => NutritionTarget(
            id: row['id'] as int?,
            patientId: row['patient_id'] as int,
            nutrientCode: row['nutrient_code'] as String,
            targetValue: (row['target_value'] as num).toDouble(),
            unit: NutrientUnit.values.byName(row['unit'] as String),
            minimumValue: (row['minimum_value'] as num?)?.toDouble(),
            maximumValue: (row['maximum_value'] as num?)?.toDouble(),
          ),
        )
        .toList();
  }

  static Map<String, Object?> _foodToMap(Food food) {
    return {
      'name': food.name.trim(),
      'brand': _nullIfBlank(food.brand),
      'country_code': _nullIfBlank(food.countryCode)?.toUpperCase(),
      'source_type': food.sourceType.name,
      'source_name': _nullIfBlank(food.sourceName),
      'source_food_id': _nullIfBlank(food.sourceFoodId),
      'source_release': _nullIfBlank(food.sourceRelease),
      'serving_quantity': food.servingQuantity,
      'serving_unit': _nullIfBlank(food.servingUnit),
      'household_measure': _nullIfBlank(food.householdMeasure),
      'notes': _nullIfBlank(food.notes),
      'allergens_json': jsonEncode(food.allergens),
      'is_archived': food.isArchived ? 1 : 0,
      'created_at': food.createdAt.toIso8601String(),
      'updated_at': food.updatedAt.toIso8601String(),
    };
  }

  static Map<String, Object?> _nutrientToMap(
    int foodId,
    NutrientValue nutrient,
  ) {
    return {
      'food_id': foodId,
      'nutrient_code': nutrient.code,
      'value_per_100g': nutrient.valuePer100g,
      'unit': nutrient.unit.name,
    };
  }

  static Map<String, Object?> _portionToMap(int foodId, FoodPortion portion) {
    return {
      'food_id': foodId,
      'amount': portion.amount,
      'measure': _nullIfBlank(portion.measure),
      'gram_weight': portion.gramWeight,
      'modifier': _nullIfBlank(portion.modifier),
      'sequence': portion.sequence,
    };
  }

  static Future<List<NutrientValue>> _getFoodNutrients(
    DatabaseExecutor db,
    int foodId,
  ) async {
    final rows = await db.query(
      'food_nutrients',
      where: 'food_id = ?',
      whereArgs: [foodId],
      orderBy: 'nutrient_code',
    );

    return rows
        .map(
          (row) => NutrientValue(
            code: row['nutrient_code'] as String,
            valuePer100g: (row['value_per_100g'] as num).toDouble(),
            unit: NutrientUnit.values.byName(row['unit'] as String),
          ),
        )
        .toList();
  }

  static Future<List<FoodPortion>> _getFoodPortions(
    DatabaseExecutor db,
    int foodId,
  ) async {
    final rows = await db.query(
      'food_portions',
      where: 'food_id = ?',
      whereArgs: [foodId],
      orderBy: 'sequence, id',
    );

    return rows
        .map(
          (row) => FoodPortion(
            amount: (row['amount'] as num?)?.toDouble(),
            measure: row['measure'] as String?,
            gramWeight: (row['gram_weight'] as num).toDouble(),
            modifier: row['modifier'] as String?,
            sequence: row['sequence'] as int?,
          ),
        )
        .toList();
  }

  static Food _foodFromMap(
    Map<String, Object?> row,
    List<NutrientValue> nutrients,
    List<FoodPortion> portions,
  ) {
    return Food(
      id: row['id'] as int?,
      name: row['name'] as String,
      brand: row['brand'] as String?,
      countryCode: row['country_code'] as String?,
      sourceType: FoodSourceType.values.byName(row['source_type'] as String),
      sourceName: row['source_name'] as String?,
      sourceFoodId: row['source_food_id'] as String?,
      sourceRelease: row['source_release'] as String?,
      servingQuantity: (row['serving_quantity'] as num?)?.toDouble(),
      servingUnit: row['serving_unit'] as String?,
      householdMeasure: row['household_measure'] as String?,
      notes: row['notes'] as String?,
      allergens:
          (jsonDecode((row['allergens_json'] as String?) ?? '[]') as List)
              .cast<String>(),
      isArchived: (row['is_archived'] as int? ?? 0) == 1,
      createdAt: DateTime.parse(row['created_at'] as String),
      updatedAt: DateTime.parse(row['updated_at'] as String),
      nutrients: nutrients,
      portions: portions,
    );
  }

  static String? _nullIfBlank(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }
}
