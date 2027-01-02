import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../localization/nutri_i18n.dart';

import '../application/food_catalog_mode.dart';
import '../application/food_placement_service.dart';
import '../application/nutrikuaa_curated_foods.dart';
import '../application/meal_plan_service.dart';
import '../application/offline_plan_assistant_service.dart';
import '../application/patient_document_text.dart';
import '../application/plan_nutrition_service.dart';
import '../application/nutrition_calculator.dart';
import '../application/portion_converter.dart';
import '../application/recipe_service.dart';
import '../application/recipe_nutrition_service.dart';
import '../application/shopping_list_service.dart';
import '../application/unified_food_search_service.dart';
import '../data/nutri_database.dart';
import '../data/patient_repository.dart';
import '../config/app_build_info.dart';
import '../domain/food.dart';
import '../domain/meal_plan.dart';
import '../domain/nutrition/nutrient.dart';
import '../domain/patient.dart';
import '../domain/recipe.dart';
import 'food_source_selector.dart';
import 'nutri_guide.dart';
import 'planner_week_picker.dart';
import 'offline_plan_assistant_sheet.dart';

class WeeklyPlannerPage extends StatefulWidget {
  final int refreshToken;
  final FoodCatalogMode foodCatalogMode;
  final ValueChanged<FoodCatalogMode>? onFoodCatalogModeChanged;
  final int? preferredPatientId;
  final int? preferredPlanId;
  final VoidCallback? onCreatePatient;
  final void Function(int patientId, int planId)? onReviewDocument;

  const WeeklyPlannerPage({
    super.key,
    this.refreshToken = 0,
    this.foodCatalogMode = FoodCatalogMode.both,
    this.onFoodCatalogModeChanged,
    this.preferredPatientId,
    this.preferredPlanId,
    this.onCreatePatient,
    this.onReviewDocument,
  });

  @override
  State<WeeklyPlannerPage> createState() => _WeeklyPlannerPageState();
}

class _WeeklyPlannerPageState extends State<WeeklyPlannerPage> {
  static const _days = [
    'Lunes',
    'Martes',
    'Miércoles',
    'Jueves',
    'Viernes',
    'Sábado',
    'Domingo',
  ];

  static const _mealNames = [
    'Desayuno',
    'Media mañana',
    'Almuerzo',
    'Merienda',
    'Cena',
  ];

  final PatientRepository _patients = PatientRepository();
  final MealPlanService _plans = MealPlanService();
  final PlanNutritionService _nutrition = PlanNutritionService();
  final UnifiedFoodSearchService _foodSearch = UnifiedFoodSearchService();
  final FoodPlacementService _placement = FoodPlacementService();
  final RecipeService _recipes = RecipeService();
  final RecipeNutritionService _recipeNutrition = RecipeNutritionService();
  final NutriDatabase _database = NutriDatabase.instance;

  final _query = TextEditingController();
  final _grams = TextEditingController(text: '150');
  final _servings = TextEditingController(text: '1');
  final _portionAmount = TextEditingController(text: '1');

  List<Patient> _patientList = const [];
  List<MealPlan> _patientPlans = const [];
  List<NutritionTarget> _targets = const [];
  MealPlanDetails? _details;
  PlanNutritionSummary? _summary;
  FoodSearchResults _foodResults = const FoodSearchResults(
    professional: [],
    official: [],
  );
  List<Recipe> _recipeResults = const [];

  final Map<int, String> _itemLabels = {};

  int? _selectedPatientId;
  int? _selectedPlanId;
  int _selectedDay = 0;
  String _selectedMealName = 'Desayuno';
  Food? _selectedFood;
  List<FoodPortion> _portionOptions = const [];
  FoodPortion? _selectedPortion;
  Recipe? _selectedRecipe;
  RecipeNutritionSummary? _selectedRecipeNutrition;
  bool _recipePreviewFailed = false;
  int _searchGeneration = 0;
  int _recipeChoiceGeneration = 0;
  int _visibleRecipeCount = 8;
  bool _searching = false;
  bool _recipeMode = false;
  bool _usePortion = false;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  late FoodCatalogMode _localFoodCatalogMode;

  FoodCatalogMode get _effectiveFoodCatalogMode =>
      widget.onFoodCatalogModeChanged == null
      ? _localFoodCatalogMode
      : widget.foodCatalogMode;

  @override
  void initState() {
    super.initState();
    _localFoodCatalogMode = widget.foodCatalogMode;
    _initialize();
  }

  @override
  void didUpdateWidget(covariant WeeklyPlannerPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      _refreshFromDatabase(
        preferredPatientId: widget.preferredPatientId,
        preferredPlanId: widget.preferredPlanId,
      );
    }
    if (oldWidget.foodCatalogMode != widget.foodCatalogMode &&
        !_recipeMode &&
        (_query.text.trim().isNotEmpty || !_foodResults.isEmpty)) {
      _search();
    }
  }

  void _changeFoodCatalogMode(FoodCatalogMode mode) {
    if (widget.onFoodCatalogModeChanged != null) {
      widget.onFoodCatalogModeChanged!(mode);
      return;
    }
    setState(() => _localFoodCatalogMode = mode);
    if (!_recipeMode &&
        (_query.text.trim().isNotEmpty || !_foodResults.isEmpty)) {
      _search();
    }
  }

  @override
  void dispose() {
    _query.dispose();
    _grams.dispose();
    _servings.dispose();
    _portionAmount.dispose();
    super.dispose();
  }

  Future<void> _initialize() async {
    try {
      await _database.database;
      await _refreshFromDatabase(
        preferredPatientId: widget.preferredPatientId,
        preferredPlanId: widget.preferredPlanId,
      );
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refreshFromDatabase({
    int? preferredPatientId,
    int? preferredPlanId,
  }) async {
    final patients = await _patients.search('', activeOnly: false);
    if (!mounted) return;

    if (patients.isEmpty) {
      setState(() {
        _patientList = const [];
        _selectedPatientId = null;
        _patientPlans = const [];
        _targets = const [];
        _selectedPlanId = null;
        _details = null;
        _summary = null;
      });
      return;
    }

    var patientId = preferredPatientId ?? _selectedPatientId;
    final stillExists = patients.any((patient) => patient.id == patientId);
    if (!stillExists) {
      patientId = patients.first.id;
    }

    setState(() {
      _patientList = patients;
      _selectedPatientId = patientId;
    });

    await _loadPatient(patientId!, preferredPlanId: preferredPlanId);
  }

  Future<void> _loadPatient(int patientId, {int? preferredPlanId}) async {
    final plans = await _plans.listForPatient(patientId);
    final targets = await _patients.targetsFor(patientId);
    final candidatePlanId = preferredPlanId ?? _selectedPlanId;
    final selectedPlanId = plans.any((plan) => plan.id == candidatePlanId)
        ? candidatePlanId
        : plans.isEmpty
        ? null
        : plans.first.id;

    if (!mounted) return;
    setState(() {
      _selectedPatientId = patientId;
      _patientPlans = plans;
      _targets = targets;
      _selectedPlanId = selectedPlanId;
      _details = null;
      _summary = null;
    });

    if (_selectedPlanId != null) {
      await _loadPlan(_selectedPlanId!);
    }
  }

  Future<void> _loadPlan(int planId) async {
    final details = await _plans.getById(planId);
    if (details == null) return;

    final summary = await _nutrition.calculate(planId);
    final labels = <int, String>{};

    for (final meal in details.meals) {
      for (final item in meal.items) {
        final itemId = item.id;
        if (itemId == null) continue;

        if (item.itemType == MealItemType.food) {
          final food = await _database.getFood(item.foodId!);
          labels[itemId] = food == null
              ? NutriI18n.t('Alimentos')
              : PatientDocumentText.foodDisplayName(
                  food,
                  NutriI18n.languageCode,
                );
        } else {
          final recipe = await _recipes.getById(item.recipeId!);
          labels[itemId] = recipe?.recipe.name ?? NutriI18n.t('Receta');
        }
      }
    }

    if (!mounted) return;
    setState(() {
      _selectedPlanId = planId;
      _details = details;
      _summary = summary;
      _itemLabels
        ..clear()
        ..addAll(labels);
    });
  }

  Future<void> _createWeek() async {
    final patientId = _selectedPatientId;
    if (patientId == null) {
      _message(NutriI18n.t('Primero crea o selecciona un paciente.'));
      return;
    }

    final monday = await showDialog<DateTime>(
      context: context,
      builder: (_) => PlannerWeekPicker(
        initialDate: _details?.plan.startDate ?? DateTime.now(),
        existing: {
          for (final plan in _patientPlans)
            if (plan.startDate != null) weekMonday(plan.startDate!),
        },
      ),
    );
    if (monday == null || !mounted || _selectedPatientId != patientId || _busy) return;
    await _execute(() async {
      final current = await _plans.listForPatient(patientId);
      if (!mounted || _selectedPatientId != patientId) return;
      for (final plan in current) {
        final start = plan.startDate;
        if (start == null || weekMonday(start) != monday || plan.id == null) continue;
        setState(() {
          _patientPlans = current;
          _selectedDay = 0;
          _selectedMealName = _mealNames.first;
        });
        await _loadPlan(plan.id!);
        return;
      }
      final sunday = weekOffset(monday, 6);
      final name =
          '${NutriI18n.t('Semana')} ${_two(monday.day)}/${_two(monday.month)}/${monday.year}';

      final planId = await _plans.createPlan(
        MealPlan(
          patientId: patientId,
          name: name,
          startDate: monday,
          endDate: sunday,
        ),
      );

      for (var dayIndex = 0; dayIndex < 7; dayIndex++) {
        for (var i = 0; i < _mealNames.length; i++) {
          await _plans.addMeal(
            planId: planId,
            dayIndex: dayIndex,
            name: _mealNames[i],
            sortOrder: i,
          );
        }
      }

      final plans = await _plans.listForPatient(patientId);
      if (!mounted) return;
      setState(() {
        _patientPlans = plans;
        _selectedPlanId = planId;
        _selectedDay = 0;
        _selectedMealName = _mealNames.first;
      });
      await _loadPlan(planId);
      _message(NutriI18n.t('Semana creada con 7 días y 5 comidas por día.'));
    });
  }

  void _clearComposerSelection() {
    _recipeChoiceGeneration++;
    _selectedRecipe = null;
    _selectedRecipeNutrition = null;
    _recipePreviewFailed = false;
    _selectedFood = null;
    _portionOptions = const [];
    _selectedPortion = null;
    _usePortion = false;
  }

  void _queryChanged(String _) {
    setState(() {
      _searchGeneration++;
      _searching = false;
      _clearComposerSelection();
      _recipeResults = const [];
      _foodResults = const FoodSearchResults(professional: [], official: []);
    });
  }

  Future<void> _search() async {
    final query = _query.text.trim();
    final recipeMode = _recipeMode;
    final request = ++_searchGeneration;
    setState(() {
      _searching = true;
      _clearComposerSelection();
      _recipeResults = const [];
      _foodResults = const FoodSearchResults(professional: [], official: []);
      _visibleRecipeCount = 8;
    });
    try {
      if (recipeMode) {
        final recipes = await _recipes.search(query, limit: null);
        if (!mounted || request != _searchGeneration) return;
        setState(() => _recipeResults = recipes);
      } else {
        final foods = await _foodSearch.search(
          query,
          professionalLimit: 20,
          officialLimit: 20,
          catalogMode: _effectiveFoodCatalogMode,
        );
        if (!mounted || request != _searchGeneration) return;
        setState(() => _foodResults = foods);
      }
    } catch (error) {
      if (mounted && request == _searchGeneration) {
        setState(() => _error = error.toString());
      }
    } finally {
      if (mounted && request == _searchGeneration) {
        setState(() => _searching = false);
      }
    }
  }

  Future<void> _chooseRecipe(Recipe recipe) async {
    if (_busy || _searching || recipe.id == null) return;
    final request = ++_recipeChoiceGeneration;
    setState(() {
      _selectedRecipe = recipe;
      _selectedRecipeNutrition = null;
      _recipePreviewFailed = false;
    });
    try {
      final summary = await _recipeNutrition.calculate(recipe.id!);
      if (!mounted || request != _recipeChoiceGeneration) return;
      setState(() => _selectedRecipeNutrition = summary);
    } catch (_) {
      if (!mounted || request != _recipeChoiceGeneration) return;
      setState(() => _recipePreviewFailed = true);
    }
  }

  List<FoodPortion> get _availablePortions => _portionOptions;

  void _selectFood(Food food) {
    if (_busy || _searching) return;
    final portions = <FoodPortion>[...food.portions];
    if (portions.isEmpty &&
        food.householdMeasure != null &&
        food.servingQuantity != null &&
        food.servingQuantity! > 0 &&
        food.servingUnit?.toLowerCase() == 'g') {
      portions.add(
        FoodPortion(
          amount: 1,
          measure: food.householdMeasure,
          gramWeight: food.servingQuantity!,
        ),
      );
    }

    setState(() {
      _selectedFood = food;
      _portionOptions = List.unmodifiable(portions);
      _selectedPortion = _portionOptions.isEmpty ? null : _portionOptions.first;
      _usePortion = false;
    });
  }

  double _selectedFoodGrams() {
    if (!_usePortion) {
      return double.tryParse(_grams.text.replaceAll(',', '.')) ?? 0;
    }

    final portion = _selectedPortion;
    final requested =
        double.tryParse(_portionAmount.text.replaceAll(',', '.')) ?? 0;
    if (portion == null || requested <= 0) return 0;

    return PortionConverter.toGrams(
      portion: portion,
      requestedAmount: requested,
    );
  }

  double get _requestedRecipeServings =>
      double.tryParse(_servings.text.replaceAll(',', '.')) ?? 0;

  Future<void> _addSelected() async {
    if (_busy || _searching) return;
    final planId = _selectedPlanId;
    if (planId == null) {
      _message(NutriI18n.t('Crea una semana primero.'));
      return;
    }

    final recipeMode = _recipeMode;
    final recipe = _selectedRecipe;
    final food = _selectedFood;
    final servings = _requestedRecipeServings;
    final grams = recipeMode ? 0.0 : _selectedFoodGrams();
    final day = _selectedDay;
    final mealName = _selectedMealName;
    final portionNote = _usePortion && _selectedPortion != null
        ? '${_portionAmount.text.trim()} × ${_selectedPortion!.measure ?? 'porción'}'
        : null;
    if (recipeMode) {
      if (recipe == null || _selectedRecipeNutrition == null) {
        _message(NutriI18n.t('Selecciona una receta.'));
        return;
      }
      if (!servings.isFinite || servings <= 0) {
        _message(NutriI18n.t('Las porciones deben ser mayores que cero.'));
        return;
      }
    } else {
      if (food == null) {
        _message(NutriI18n.t('Selecciona un alimento.'));
        return;
      }
      if (!grams.isFinite || grams <= 0) {
        _message(NutriI18n.t('Los gramos deben ser mayores que cero.'));
        return;
      }
    }

    await _execute(() async {
      final mealId = await _plans.getOrCreateMeal(
        planId: planId,
        dayIndex: day,
        name: mealName,
        sortOrder: _mealNames.indexOf(mealName),
      );
      if (recipeMode) {
        await _plans.addRecipe(
          mealId: mealId,
          recipeId: recipe!.id!,
          servings: servings,
        );
      } else {
        await _placement.addSelectedFoodToMeal(
          mealId: mealId,
          selectedFood: food!,
          quantityGrams: grams,
          notes: portionNote,
        );
      }

      if (!mounted) return;
      if (_selectedPlanId == planId) await _loadPlan(planId);
      if (!mounted) return;
      await _search();
      _message(_addedMessage());
    });
  }

  Future<void> _editItem(MealItem item) async {
    final planId = _selectedPlanId;
    if (planId == null || item.id == null) return;

    final initial = item.itemType == MealItemType.food
        ? item.quantityGrams ?? 0
        : item.servings ?? 1;
    final controller = TextEditingController(
      text: initial.toStringAsFixed(item.itemType == MealItemType.food ? 0 : 1),
    );

    final value = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          item.itemType == MealItemType.food
              ? 'Editar cantidad'
              : 'Editar porciones',
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: item.itemType == MealItemType.food
                ? 'Gramos'
                : 'Porciones',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(NutriI18n.t('Cancelar')),
          ),
          FilledButton(
            onPressed: () {
              final parsed = double.tryParse(
                controller.text.replaceAll(',', '.'),
              );
              Navigator.pop(context, parsed);
            },
            child: Text(NutriI18n.t('Guardar')),
          ),
        ],
      ),
    );
    controller.dispose();

    if (value == null || value <= 0) return;

    await _execute(() async {
      if (item.itemType == MealItemType.food) {
        await _plans.updateFoodQuantity(
          mealItemId: item.id!,
          quantityGrams: value,
        );
      } else {
        await _plans.updateRecipeServings(
          mealItemId: item.id!,
          servings: value,
        );
      }
      await _loadPlan(planId);
      _message(NutriI18n.t('Cantidad actualizada.'));
    });
  }

  Future<void> _copyMealToDay(MealWithItems meal) async {
    final planId = _selectedPlanId;
    if (planId == null || meal.meal.id == null) return;

    final targetDay = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(_copyMealTitle(meal.meal.name)),
        children: List.generate(7, (index) {
          if (index == _selectedDay) return const SizedBox.shrink();
          return SimpleDialogOption(
            onPressed: () => Navigator.pop(context, index),
            child: Text(_dayLabel(index)),
          );
        }),
      ),
    );

    if (targetDay == null) return;

    await _execute(() async {
      final targetMealId = await _plans.getOrCreateMeal(
        planId: planId,
        dayIndex: targetDay,
        name: meal.meal.name,
        sortOrder: meal.meal.sortOrder,
      );
      await _plans.copyMealItems(
        sourceMealId: meal.meal.id!,
        targetMealId: targetMealId,
        replaceTarget: true,
      );
      await _loadPlan(planId);
      _message(_copiedMealMessage(meal.meal.name, targetDay));
    });
  }

  Future<void> _clearMeal(MealWithItems meal) async {
    if (meal.meal.id == null || meal.items.isEmpty) return;
    final planId = _selectedPlanId;
    if (planId == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(NutriI18n.t('Vaciar comida')),
        content: Text(_clearMealQuestion(meal.meal.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(NutriI18n.t('Cancelar')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(NutriI18n.t('Vaciar')),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await _execute(() async {
      await _plans.clearMeal(meal.meal.id!);
      await _loadPlan(planId);
      _message(_mealClearedMessage(meal.meal.name));
    });
  }

  Future<void> _copyCurrentDay() async {
    final planId = _selectedPlanId;
    if (planId == null) return;

    final targetDay = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(_copyDayTitle(_selectedDay)),
        children: List.generate(7, (index) {
          if (index == _selectedDay) return const SizedBox.shrink();
          return SimpleDialogOption(
            onPressed: () => Navigator.pop(context, index),
            child: Text(_dayLabel(index)),
          );
        }),
      ),
    );

    if (targetDay == null || !mounted || _selectedPlanId != planId) return;
    final sourceDay = _selectedDay;
    final tr = guideText;
    if (_details?.meals.any((m) => m.meal.dayIndex == targetDay && m.items.isNotEmpty) == true) {
      final day = _dayLabel(targetDay);
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(tr('¿Reemplazar las comidas?', 'Replace meals?', 'Substituir refeições?')),
          content: Text(tr('Se reemplazará el contenido de $day, incluso las comidas que queden vacías.',
              'This replaces the contents of $day, including meals that will become empty.',
              'O conteúdo de $day será substituído, inclusive refeições que ficarão vazias.')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(NutriI18n.t('Cancelar'))),
            FilledButton(onPressed: () => Navigator.pop(dialog, true), child: Text(tr('Reemplazar', 'Replace', 'Substituir'))),
          ],
        ),
      );
      if (confirmed != true || !mounted || _selectedPlanId != planId || _selectedDay != sourceDay) return;
    }

    await _execute(() async {
      await _plans.copyDay(
        planId: planId,
        sourceDayIndex: _selectedDay,
        targetDayIndex: targetDay,
        replaceTarget: true,
      );
      await _loadPlan(planId);
      _message(_copiedDayMessage(_selectedDay, targetDay));
    });
  }

  Future<void> _duplicateCurrentWeek() async {
    final planId = _selectedPlanId;
    final details = _details;
    final patientId = _selectedPatientId;
    if (planId == null || details == null || patientId == null) return;

    await _execute(() async {
      final sourceStart = details.plan.startDate ?? DateTime.now();
      final newStart = sourceStart.add(const Duration(days: 7));
      final newEnd = newStart.add(const Duration(days: 6));
      final name =
          'Semana ${_two(newStart.day)}/${_two(newStart.month)}/${newStart.year}';

      final newPlanId = await _plans.duplicatePlan(
        planId,
        newName: name,
        newStartDate: newStart,
        newEndDate: newEnd,
      );

      final plans = await _plans.listForPatient(patientId);
      if (!mounted) return;
      setState(() {
        _patientPlans = plans;
        _selectedPlanId = newPlanId;
      });
      await _loadPlan(newPlanId);
      _message(NutriI18n.t('Semana duplicada.'));
    });
  }

  Future<void> _removeItem(int itemId) async {
    final planId = _selectedPlanId;
    if (planId == null) return;

    await _execute(() async {
      await _plans.removeMealItem(itemId);
      await _loadPlan(planId);
      _message(NutriI18n.t('Elemento eliminado del plan.'));
    });
  }

  MealWithItems? _mealFor(String name) {
    final details = _details;
    if (details == null) return null;

    for (final meal in details.meals) {
      if (meal.meal.dayIndex == _selectedDay && meal.meal.name == name) {
        return meal;
      }
    }
    return null;
  }

  double _target(String code) {
    for (final target in _targets) {
      if (target.nutrientCode == code) return target.targetValue;
    }
    return 0;
  }

  static String _two(int value) => value.toString().padLeft(2, '0');

  Future<void> _execute(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showOfflineAssistant() async {
    final planId = _selectedPlanId;
    if (planId == null) {
      _message('Crea o selecciona una semana antes de prearmar el plan.');
      return;
    }

    final patientId = _selectedPatientId;
    final patient = patientId == null
        ? null
        : await _patients.getById(patientId);
    final energyTarget = _target(NutrientCodes.energyKcal);
    final proteinTarget = _target(NutrientCodes.protein);
    final carbohydrateTarget = _target(NutrientCodes.carbohydrate);
    final fatTarget = _target(NutrientCodes.fat);
    final applied = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => OfflinePlanAssistantSheet(
        dayLabel: _dayLabel(_selectedDay),
        dayIndex: _selectedDay,
        targetKcal: energyTarget > 0 ? energyTarget : null,
        targetProteinGrams: proteinTarget > 0 ? proteinTarget : null,
        targetCarbohydrateGrams: carbohydrateTarget > 0
            ? carbohydrateTarget
            : null,
        targetFatGrams: fatTarget > 0 ? fatTarget : null,
        patientAllergies: patient?.reportedAllergies,
        patientIntolerances: patient?.reportedIntolerances,
        onApply: _applyOfflineAssistantDraft,
      ),
    );

    if (applied == true && mounted) {
      await _loadPlan(planId);
      _message(
        'Borrador aplicado a ${_dayLabel(_selectedDay)}. Revisa y ajusta antes de entregar.',
      );
    }
  }

  Future<void> _applyOfflineAssistantDraft(OfflinePlanDraft draft) async {
    final planId = _selectedPlanId;
    if (planId == null) {
      throw StateError('No hay una semana seleccionada.');
    }
    if (_busy) {
      throw StateError('El planificador está ocupado. Intenta nuevamente.');
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      for (var mealIndex = 0; mealIndex < draft.meals.length; mealIndex++) {
        final meal = draft.meals[mealIndex];
        final sortOrder = _mealNames.indexOf(meal.name);
        final mealId = await _plans.getOrCreateMeal(
          planId: planId,
          dayIndex: _selectedDay,
          name: meal.name,
          sortOrder: sortOrder < 0 ? mealIndex : sortOrder,
        );
        await _plans.clearMeal(mealId);

        for (var itemIndex = 0; itemIndex < meal.items.length; itemIndex++) {
          final item = meal.items[itemIndex];
          await _placement.addSelectedFoodToMeal(
            mealId: mealId,
            selectedFood: item.food,
            quantityGrams: item.grams,
            notes: null,
            sortOrder: itemIndex,
          );
        }
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
      rethrow;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showShoppingList() async {
    final planId = _selectedPlanId;
    if (planId == null) return;

    List<ShoppingListEntry>? entries;
    await _execute(() async {
      entries = await ShoppingListService().forPlan(planId);
    });
    if (!mounted || entries == null) return;

    final lines = entries!
        .map((entry) {
          final brand = entry.food.isBranded ? ' (${entry.food.brand})' : '';
          return '${entry.food.name}$brand: ${entry.grams.toStringAsFixed(1)} g';
        })
        .join('\n');
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(NutriI18n.t('Lista de compras')),
        content: SizedBox(
          width: 500,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  NutriI18n.t(
                    'Suma de los alimentos y recetas del plan. Revisa cantidades, preparaciones y desperdicio antes de comprar.',
                  ),
                ),
                const SizedBox(height: 16),
                SelectableText(
                  lines.isEmpty
                      ? NutriI18n.t('Aún no hay alimentos en esta semana.')
                      : lines,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(NutriI18n.t('Cerrar')),
          ),
          if (lines.isNotEmpty)
            FilledButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: lines));
                if (context.mounted) Navigator.of(context).pop();
                _message(NutriI18n.t('Lista copiada.'));
              },
              icon: const Icon(Icons.copy_outlined),
              label: Text(NutriI18n.t('Copiar lista')),
            ),
        ],
      ),
    );
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          NutriI18n.t('Planificador semanal'),
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: NutriI18n.t('Actualizar pacientes y planes'),
            onPressed: _busy ? null : () => _refreshFromDatabase(),
            icon: const Icon(Icons.refresh),
          ),
          const Padding(
            padding: EdgeInsets.only(right: 18),
            child: Center(child: Text(NutriBuildInfo.displayLabel)),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_patientList.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              NutriI18n.t(
                'Todavía no hay pacientes. Crea el primero para empezar a planificar.',
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: widget.onCreatePatient,
              icon: const Icon(Icons.person_add_alt_1_outlined),
              label: Text(NutriI18n.t('Crear paciente')),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 48),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1280),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _topBar(),
              if (_error != null) ...[
                const SizedBox(height: 10),
                SelectableText(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 16),
              if (_selectedPlanId == null)
                _emptyPlan()
              else ...[
                _weekOverview(),
                const SizedBox(height: 16),
                _daySelector(),
                const SizedBox(height: 16),
                _composer(),
                const SizedBox(height: 16),
                _mealGrid(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 260,
              child: DropdownButtonFormField<int>(
                key: ValueKey('planner-patient-$_selectedPatientId'),
                value: _selectedPatientId,
                isExpanded: true,
                decoration: InputDecoration(labelText: NutriI18n.t('Paciente')),
                items: _patientList
                    .map(
                      (patient) => DropdownMenuItem(
                        value: patient.id,
                        child: Text(patient.displayName),
                      ),
                    )
                    .toList(),
                onChanged: _busy
                    ? null
                    : (id) {
                        if (id != null) _loadPatient(id);
                      },
              ),
            ),
            SizedBox(
              width: 290,
              child: DropdownButtonFormField<int>(
                key: ValueKey('planner-plan-$_selectedPlanId'),
                value: _selectedPlanId,
                isExpanded: true,
                decoration: InputDecoration(labelText: NutriI18n.t('Semana')),
                items: _patientPlans
                    .map(
                      (plan) => DropdownMenuItem(
                        value: plan.id,
                        child: Text(plan.name),
                      ),
                    )
                    .toList(),
                onChanged: _busy
                    ? null
                    : (id) {
                        if (id != null) _loadPlan(id);
                      },
              ),
            ),
            FilledButton.icon(
              onPressed: _busy ? null : _createWeek,
              icon: const Icon(Icons.calendar_month),
              label: Text(NutriI18n.t('Nueva semana')),
            ),
            FilledButton.tonalIcon(
              onPressed: _busy || _selectedPlanId == null
                  ? null
                  : _showOfflineAssistant,
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Nutri IA · Beta'),
            ),
            OutlinedButton.icon(
              onPressed: _busy || _selectedPlanId == null
                  ? null
                  : _duplicateCurrentWeek,
              icon: const Icon(Icons.copy_all_outlined),
              label: Text(NutriI18n.t('Duplicar semana')),
            ),
            OutlinedButton.icon(
              onPressed: _busy || _selectedPlanId == null
                  ? null
                  : _showShoppingList,
              icon: const Icon(Icons.shopping_basket_outlined),
              label: Text(NutriI18n.t('Lista de compras')),
            ),
            if (_selectedPatientId != null && _selectedPlanId != null)
              OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => widget.onReviewDocument?.call(
                        _selectedPatientId!,
                        _selectedPlanId!,
                      ),
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: Text(NutriI18n.t('Revisar y exportar')),
              ),
          ],
        ),
      ),
    );
  }

  Widget _emptyPlan() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          children: [
            const Icon(Icons.calendar_view_week_outlined, size: 48),
            const SizedBox(height: 12),
            Text(
              NutriI18n.t(
                'Este paciente todavía no tiene una semana de alimentación.',
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _busy ? null : _createWeek,
              child: Text(NutriI18n.t('Crear primera semana')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _weekOverview() {
    final summary = _summary;
    final plannedDays = {
      for (final meal in _details?.meals ?? const <MealWithItems>[])
        if (meal.items.isNotEmpty) meal.meal.dayIndex,
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              NutriI18n.t('Resumen semanal'),
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              NutriI18n.format('Días con comidas: {count} de 7', {
                'count': plannedDays.length,
              }),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: List.generate(7, (index) {
                  final totals = summary?.totalsForDay(index);
                  final kcal = totals?.displayAmount(NutrientCodes.energyKcal, 'kcal', decimals: 0, partialLabel: NutriI18n.t('parcial')) ?? 'N/D';
                  final protein = totals?.displayAmount(NutrientCodes.protein, 'g', partialLabel: NutriI18n.t('parcial')) ?? 'N/D';
                  final selected = index == _selectedDay;
                  final hasContent = plannedDays.contains(index);

                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(() => _selectedDay = index),
                      child: Container(
                        width: 125,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: selected
                              ? Theme.of(context).colorScheme.primaryContainer
                              : Theme.of(
                                  context,
                                ).colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _dayLabel(index),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            if (hasContent) ...[
                              Text(kcal),
                              Text('P $protein'),
                            ] else
                              Text(NutriI18n.t('Pendiente')),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _daySelector() {
    final totals = _summary?.totalsForDay(_selectedDay);
    // The card displays known subtotals but compares only complete values.
    final kcalTarget = _target(NutrientCodes.energyKcal);
    final proteinTarget = _target(NutrientCodes.protein);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List.generate(
                7,
                (index) => ChoiceChip(
                  label: Text(_dayLabel(index)),
                  selected: index == _selectedDay,
                  onSelected: (_) => setState(() => _selectedDay = index),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _copyCurrentDay,
                icon: const Icon(Icons.copy_outlined),
                label: Text(_copyDayButtonLabel(_selectedDay)),
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                _miniMetric('Energía', totals, NutrientCodes.energyKcal, 'kcal', kcalTarget),
                _miniMetric('Proteína', totals, NutrientCodes.protein, 'g', proteinTarget),
                _miniMetric(
                  'Carbohidratos',
                  totals,
                  NutrientCodes.carbohydrate,
                  'g',
                  0,
                ),
                _miniMetric(
                  'Grasas',
                  totals,
                  NutrientCodes.fat,
                  'g',
                  0,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _composer() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _composerTitle(),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: Text(NutriI18n.t('Alimentos')),
                  selected: !_recipeMode,
                  onSelected: _busy ? null : (_) {
                    if (!_recipeMode) return;
                    setState(() {
                      _recipeMode = false;
                      _query.clear();
                    });
                    _search();
                  },
                ),
                ChoiceChip(
                  label: Text(NutriI18n.t('Recetas')),
                  selected: _recipeMode,
                  onSelected: _busy ? null : (_) {
                    if (_recipeMode) return;
                    setState(() {
                      _recipeMode = true;
                      _query.clear();
                    });
                    _search();
                  },
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (!_recipeMode) ...[
              FoodSourceSelector(
                mode: _effectiveFoodCatalogMode,
                onChanged: _changeFoodCatalogMode,
                compact: true,
              ),
              const SizedBox(height: 10),
            ],
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _query,
                    enabled: !_busy,
                    onChanged: _queryChanged,
                    onSubmitted: (_) => _search(),
                    decoration: InputDecoration(
                      labelText: _recipeMode
                          ? NutriI18n.t('Buscar receta')
                          : NutriI18n.t('Buscar alimento'),
                      prefixIcon: const Icon(Icons.search),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton(
                  onPressed: _busy ? null : _search,
                  child: Text(NutriI18n.t('Buscar')),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_searching)
              const LinearProgressIndicator()
            else if (_recipeMode)
              _recipeSearchResults()
            else
              _foodSearchResults(),
            if (_recipeMode && _selectedRecipe != null) _recipePreview(),
            const SizedBox(height: 12),
            if (!_recipeMode && _availablePortions.isNotEmpty) ...[
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(NutriI18n.t('Gramos')),
                    selected: !_usePortion,
                    onSelected: (_) => setState(() => _usePortion = false),
                  ),
                  ChoiceChip(
                    label: Text(NutriI18n.t('Porción doméstica')),
                    selected: _usePortion,
                    onSelected: (_) => setState(() {
                      _usePortion = true;
                      _selectedPortion ??= _availablePortions.first;
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],
            Row(
              children: [
                Expanded(
                  child: _recipeMode
                      ? TextField(
                          controller: _servings,
                          enabled: !_busy,
                          onChanged: (_) => setState(() {}),
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: NutriI18n.t('Porciones'),
                          ),
                        )
                      : _usePortion && _availablePortions.isNotEmpty
                      ? Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _portionAmount,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                decoration: InputDecoration(
                                  labelText: NutriI18n.t('Cantidad'),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 2,
                              child: DropdownButtonFormField<FoodPortion>(
                                value: _selectedPortion,
                                isExpanded: true,
                                decoration: InputDecoration(
                                  labelText: NutriI18n.t('Medida'),
                                ),
                                items: _availablePortions
                                    .map(
                                      (portion) => DropdownMenuItem(
                                        value: portion,
                                        child: Text(
                                          '${portion.measure ?? _portionWord()} · ${portion.gramWeight.toStringAsFixed(0)} g',
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (value) =>
                                    setState(() => _selectedPortion = value),
                              ),
                            ),
                          ],
                        )
                      : TextField(
                          controller: _grams,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: NutriI18n.t('Cantidad en gramos'),
                          ),
                        ),
                ),
                const SizedBox(width: 10),
                FilledButton.icon(
                  onPressed: _busy || _searching ||
                          (_recipeMode && _selectedRecipeNutrition == null)
                      ? null : _addSelected,
                  icon: const Icon(Icons.add),
                  label: Text(NutriI18n.t('Agregar')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _foodSearchResults() {
    final combined = _foodResults.combined.take(8).toList();
    if (combined.isEmpty) {
      return Text(
        NutriI18n.t(
          'Busca un alimento de tu biblioteca o del catálogo oficial.',
        ),
      );
    }

    return Column(
      children: combined.map((food) {
        final selected =
            identical(food, _selectedFood) ||
            (_selectedFood?.sourceName == food.sourceName &&
                _selectedFood?.sourceFoodId == food.sourceFoodId &&
                food.sourceFoodId != null);

        return ListTile(
          dense: true,
          leading: Icon(
            food.sourceType == FoodSourceType.officialDatabase
                ? Icons.verified_outlined
                : Icons.inventory_2_outlined,
          ),
          title: Text(
            PatientDocumentText.foodDisplayName(food, Localizations.localeOf(context).languageCode),
          ),
          subtitle: Text(
            food.sourceType == FoodSourceType.officialDatabase
                ? food.sourceFoodId?.startsWith('latam-') == true ? food.sourceName! : '${NutrikuaaCuratedFoods.contains(food) ? 'Selección Nutrikuaa' : 'USDA'} · FDC ${food.sourceFoodId}'
                : NutriI18n.t('Biblioteca profesional'),
          ),
          trailing: OutlinedButton(
            onPressed: _busy || _searching ? null : () => _selectFood(food),
            child: Text(
              selected ? NutriI18n.t('Elegido') : NutriI18n.t('Elegir'),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _recipeSearchResults() {
    if (_recipeResults.isEmpty) {
      return Text(
        NutriI18n.t(
          'No hay recetas para esta búsqueda. Las recetas guardadas podrán reutilizarse aquí.',
        ),
      );
    }

    return Column(
      children: [
        for (final recipe in _recipeResults.take(_visibleRecipeCount))
          ListTile(
            dense: true,
            selected: recipe.id == _selectedRecipe?.id,
            leading: const Icon(Icons.restaurant_menu),
            title: Text(recipe.name),
            subtitle: Text(
              [
                _recipeBaseServings(recipe.servings),
                if (recipe.description?.trim().isNotEmpty ?? false)
                  recipe.description!,
              ].join('\n'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: OutlinedButton(
              onPressed: _busy ? null : () => _chooseRecipe(recipe),
              child: Text(
                recipe.id == _selectedRecipe?.id
                    ? _chosenRecipeLabel()
                    : NutriI18n.t('Elegir'),
              ),
            ),
          ),
        if (_recipeResults.length > _visibleRecipeCount)
          TextButton(
            onPressed: _busy ? null : () => setState(() => _visibleRecipeCount += 12),
            child: Text(NutriI18n.t('Mostrar más recetas')),
          ),
      ],
    );
  }

  Widget _recipePreview() {
    final recipe = _selectedRecipe!;
    final summary = _selectedRecipeNutrition;
    final servings = _requestedRecipeServings;
    final amountValid = servings.isFinite && servings > 0;
    final totals = summary != null && amountValid
        ? summary.perServing.scaled(servings)
        : null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(recipe.name, style: const TextStyle(fontWeight: FontWeight.w700)),
            if (_recipePreviewFailed)
              Text(NutriI18n.t('No se pudo calcular esta receta. Revisa sus ingredientes.'))
            else if (summary == null)
              const LinearProgressIndicator()
            else if (totals != null) ...[
              Text(NutriI18n.t('Aporte estimado de las porciones elegidas')),
              Text(
                [
                  totals.displayAmount(NutrientCodes.energyKcal, 'kcal', partialLabel: NutriI18n.t('parcial')),
                  'P ${totals.displayAmount(NutrientCodes.protein, 'g', partialLabel: NutriI18n.t('parcial'))}',
                  'C ${totals.displayAmount(NutrientCodes.carbohydrate, 'g', partialLabel: NutriI18n.t('parcial'))}',
                  'G ${totals.displayAmount(NutrientCodes.fat, 'g', partialLabel: NutriI18n.t('parcial'))}',
                ].join(' · '),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _mealGrid() {
    return Column(
      children: _mealNames.map((mealName) {
        final meal = _mealFor(mealName);
        final selected = mealName == _selectedMealName;

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Card(
            color: selected
                ? Theme.of(
                    context,
                  ).colorScheme.primaryContainer.withValues(alpha: 0.45)
                : null,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _mealLabel(mealName),
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Wrap(
                        spacing: 6,
                        children: [
                          if (meal != null && meal.items.isNotEmpty)
                            IconButton(
                              tooltip: NutriI18n.t('Copiar comida a otro día'),
                              onPressed: _busy
                                  ? null
                                  : () => _copyMealToDay(meal),
                              icon: const Icon(Icons.copy_outlined),
                            ),
                          if (meal != null && meal.items.isNotEmpty)
                            IconButton(
                              tooltip: NutriI18n.t('Vaciar comida'),
                              onPressed: _busy ? null : () => _clearMeal(meal),
                              icon: const Icon(
                                Icons.cleaning_services_outlined,
                              ),
                            ),
                          OutlinedButton.icon(
                            onPressed: () =>
                                setState(() => _selectedMealName = mealName),
                            icon: const Icon(Icons.add, size: 18),
                            label: Text(
                              selected
                                  ? NutriI18n.t('Seleccionada')
                                  : NutriI18n.t('Agregar aquí'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (meal == null || meal.items.isEmpty)
                    Text(NutriI18n.t('Sin alimentos ni recetas.'))
                  else
                    ...meal.items.map(_mealItemTile),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _mealItemTile(MealItem item) {
    final label = _itemLabels[item.id] ?? NutriI18n.t('Elemento');
    final visibleNote = PatientDocumentText.patientFacingPortionNote(
      item.notes,
    );
    final detail = item.itemType == MealItemType.food
        ? [
            '${(item.quantityGrams ?? 0).toStringAsFixed(0)} g',
            if (visibleNote != null) visibleNote,
          ].join(' · ')
        : _itemServings(item.servings ?? 0);

    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        item.itemType == MealItemType.food
            ? Icons.lunch_dining_outlined
            : Icons.restaurant_menu,
      ),
      title: Text(NutriI18n.t(label)),
      subtitle: Text(detail),
      trailing: Wrap(
        spacing: 2,
        children: [
          IconButton(
            tooltip: NutriI18n.t('Editar cantidad'),
            onPressed: _busy || item.id == null ? null : () => _editItem(item),
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            tooltip: NutriI18n.t('Eliminar'),
            onPressed: _busy || item.id == null
                ? null
                : () => _removeItem(item.id!),
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
    );
  }

  String _dayLabel(int index) => NutriI18n.day(_days[index]);

  String _mealLabel(String name) => NutriI18n.meal(name);

  String _portionWord() {
    if (NutriI18n.languageCode == 'en') return 'portion';
    if (NutriI18n.languageCode == 'pt') return 'porção';
    return 'porción';
  }

  String _addedMessage() {
    final meal = _mealLabel(_selectedMealName);
    final day = _dayLabel(_selectedDay);
    if (NutriI18n.languageCode == 'en') return 'Added to $meal · $day.';
    if (NutriI18n.languageCode == 'pt') return 'Adicionado a $meal · $day.';
    return 'Agregado a $meal · $day.';
  }

  String _copyMealTitle(String mealName) {
    final meal = _mealLabel(mealName);
    if (NutriI18n.languageCode == 'en') return 'Copy $meal to...';
    if (NutriI18n.languageCode == 'pt') return 'Copiar $meal para...';
    return 'Copiar $meal a...';
  }

  String _copiedMealMessage(String mealName, int targetDay) {
    final meal = _mealLabel(mealName);
    final day = _dayLabel(targetDay);
    if (NutriI18n.languageCode == 'en') return '$meal copied to $day.';
    if (NutriI18n.languageCode == 'pt') return '$meal copiado para $day.';
    return '$meal copiado a $day.';
  }

  String _clearMealQuestion(String mealName) {
    final meal = _mealLabel(mealName);
    if (NutriI18n.languageCode == 'en') return 'Remove all items from $meal?';
    if (NutriI18n.languageCode == 'pt')
      return 'Remover todos os itens de $meal?';
    return '¿Eliminar todos los elementos de $meal?';
  }

  String _mealClearedMessage(String mealName) {
    final meal = _mealLabel(mealName);
    if (NutriI18n.languageCode == 'en') return '$meal cleared.';
    if (NutriI18n.languageCode == 'pt') return '$meal esvaziado.';
    return '$meal vaciado.';
  }

  String _copyDayTitle(int sourceDay) {
    final day = _dayLabel(sourceDay);
    if (NutriI18n.languageCode == 'en') return 'Copy $day to...';
    if (NutriI18n.languageCode == 'pt') return 'Copiar $day para...';
    return 'Copiar $day a...';
  }

  String _copiedDayMessage(int sourceDay, int targetDay) {
    final source = _dayLabel(sourceDay);
    final target = _dayLabel(targetDay);
    if (NutriI18n.languageCode == 'en') return '$source copied to $target.';
    if (NutriI18n.languageCode == 'pt') return '$source copiado para $target.';
    return '$source copiado a $target.';
  }

  String _copyDayButtonLabel(int sourceDay) {
    final day = _dayLabel(sourceDay);
    if (NutriI18n.languageCode == 'en') return 'Copy $day to another day';
    if (NutriI18n.languageCode == 'pt') return 'Copiar $day para outro dia';
    return 'Copiar $day a otro día';
  }

  String _composerTitle() {
    final meal = _mealLabel(_selectedMealName);
    final day = _dayLabel(_selectedDay);
    if (NutriI18n.languageCode == 'en') return 'Add to $meal · $day';
    if (NutriI18n.languageCode == 'pt') return 'Adicionar a $meal · $day';
    return 'Agregar a $meal · $day';
  }

  String _recipeBaseServings(double servings) {
    final value = servings.toStringAsFixed(1);
    if (NutriI18n.languageCode == 'en') return '$value base serving(s)';
    if (NutriI18n.languageCode == 'pt') return '$value porção(ões) base';
    return '$value porción(es) base';
  }

  String _chosenRecipeLabel() {
    if (NutriI18n.languageCode == 'en') return 'Selected';
    if (NutriI18n.languageCode == 'pt') return 'Selecionada';
    return 'Elegida';
  }

  String _itemServings(double servings) {
    final value = servings.toStringAsFixed(1);
    if (NutriI18n.languageCode == 'en') return '$value serving(s)';
    if (NutriI18n.languageCode == 'pt') return '$value porção(ões)';
    return '$value porción(es)';
  }

  String _percentOfTarget(double percent) {
    final value = percent.toStringAsFixed(1);
    if (NutriI18n.languageCode == 'en') return '$value% of target';
    if (NutriI18n.languageCode == 'pt') return '$value% da meta';
    return '$value% de meta';
  }

  Widget _miniMetric(String label, NutritionTotals? totals, String code, String unit, double target) {
    final value = totals?.completeValue(code);
    final percent = target <= 0 || value == null ? null : value / target * 100;
    final amount = totals?.displayAmount(code, unit, partialLabel: NutriI18n.t('parcial')) ?? 'N/D';

    return Container(
      width: 205,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label),
          Text(
            amount,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
          if (percent != null) ...[
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: (percent / 100).clamp(0, 1).toDouble(),
            ),
            const SizedBox(height: 3),
            Text(_percentOfTarget(percent)),
          ],
        ],
      ),
    );
  }
}
