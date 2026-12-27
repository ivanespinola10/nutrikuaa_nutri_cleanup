import 'package:flutter/material.dart';

import '../application/food_catalog_mode.dart';
import '../application/food_library_service.dart';

import '../application/unified_food_search_service.dart';
import '../data/app_settings_repository.dart';
import '../data/nutri_database.dart';
import '../data/official_food_catalog.dart';
import '../data/official_food_catalog_installer.dart';
import '../data/official_food_catalog_manifest.dart';
import '../domain/food.dart';
import '../domain/nutrition/nutrient.dart';

import 'food_import_button.dart';
import '../application/food_exchange.dart';
import '../application/save_food_csv_native.dart'
    if (dart.library.html) '../application/save_food_csv_web.dart';
import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import '../application/official_food_search_aliases.dart';
import '../application/regional_catalog.dart';
import '../application/patient_document_text.dart';

const _nutrientFields = <(String, String, NutrientUnit)>[
  (NutrientCodes.energyKcal, 'Energía (kcal)', NutrientUnit.kilocalorie),
  (NutrientCodes.protein, 'Proteínas (g)', NutrientUnit.gram),
  (NutrientCodes.carbohydrate, 'Carbohidratos (g)', NutrientUnit.gram),
  (NutrientCodes.fat, 'Grasas (g)', NutrientUnit.gram),
  (NutrientCodes.fiber, 'Fibra (g)', NutrientUnit.gram),
  (NutrientCodes.sugars, 'Azúcares (g)', NutrientUnit.gram),
  (NutrientCodes.sodium, 'Sodio (mg)', NutrientUnit.milligram),
  (NutrientCodes.calcium, 'Calcio (mg)', NutrientUnit.milligram),
  (NutrientCodes.iron, 'Hierro (mg)', NutrientUnit.milligram),
  (NutrientCodes.potassium, 'Potasio (mg)', NutrientUnit.milligram),
  (NutrientCodes.vitaminA, 'Vitamina A (µg)', NutrientUnit.microgram),
  (NutrientCodes.vitaminC, 'Vitamina C (mg)', NutrientUnit.milligram),
  (NutrientCodes.vitaminD, 'Vitamina D (µg)', NutrientUnit.microgram),
];

const _allergenLabels = <String, String>{
  'gluten': 'Cereales con gluten',
  'milk': 'Leche',
  'egg': 'Huevo',
  'peanut': 'Maní / cacahuete',
  'tree_nuts': 'Frutos secos',
  'soy': 'Soja',
  'fish': 'Pescado',
  'crustaceans': 'Crustáceos',
  'molluscs': 'Moluscos',
  'sesame': 'Sésamo',
  'celery': 'Apio',
  'mustard': 'Mostaza',
  'lupin': 'Altramuces',
  'sulphites': 'Sulfitos',
};


class NutriCatalogWorkspacePage extends StatefulWidget {
  final Future<void> Function(Food,double)? onPick;
  final String Function()? recipeSummary;
  final bool embedded;
  final bool premium;
  final FoodCatalogMode foodCatalogMode;
  final ValueChanged<FoodCatalogMode>? onFoodCatalogModeChanged;

  const NutriCatalogWorkspacePage({
    super.key,
    this.embedded = false,
    this.onPick, this.recipeSummary,
    this.premium = false,
    this.foodCatalogMode = FoodCatalogMode.both,
    this.onFoodCatalogModeChanged,
  });

  @override
  State<NutriCatalogWorkspacePage> createState() =>
      _NutriCatalogWorkspacePageState();
}

class _NutriCatalogWorkspacePageState extends State<NutriCatalogWorkspacePage> {
  final _foods = FoodLibraryService();
  Timer? _timer;
  int _ticket=0, _page=0, _totalRegional=0, _sort=0;
  bool _more=false;
  String _filter='Todas';
  String? _group;
  List<String> _groups=[];
  Set<String> _stars={};
  static const _starKey='nutri_catalog_stars_v1';
  static const _size=16;
  static const _codes=[NutrientCodes.energyKcal,NutrientCodes.protein,NutrientCodes.carbohydrate,NutrientCodes.fat];
  Future<void> _toggle(Food food) async {
    final id=food.sourceFoodId!;
    setState((){if(!_stars.add(id)) _stars.remove(id);});
    await (await SharedPreferences.getInstance()).setStringList(_starKey,_stars.toList());
    if(mounted && _filter=='Favoritos') await _runSearch();
  }

  final _official = OfficialFoodCatalog();
  final _grams=TextEditingController(text:'100');
  String? _notice;
  bool _picking=false;
  bool _pending=false;
  final _query = TextEditingController();
  final _name = TextEditingController();
  final _brand = TextEditingController();
  final _source = TextEditingController();
  final _serving = TextEditingController();
  final _measure = TextEditingController();
  final _notes = TextEditingController();
  final _values = {
    for (final field in _nutrientFields) field.$1: TextEditingController(),
  };
  final _editorKey = GlobalKey();
  final _selectedAllergens = <String>{};
  FoodSearchResults _results = const FoodSearchResults(
    professional: [],
    official: [],
  );
  Food? _editing;
  Food? _original;
  bool _portionMode=false;
  static const _freeLimit=10;

  void _switchBasis(bool portionMode) {
    if(_portionMode==portionMode)return;
    final grams=_parse(_serving.text);
    final filled=_values.values.where((c)=>c.text.trim().isNotEmpty).toList();
    if(filled.isNotEmpty){
      if(grams==null || !grams.isFinite || grams<=0 || grams>10000){
        _message('Indicá primero el peso de la porción en gramos.');
        return;
      }
      final converted=<TextEditingController,String>{};
      for(final c in filled){
        final value=_parse(c.text);
        if(value==null || !value.isFinite || value<0){
          _message('Revisá los valores antes de cambiar de unidad.');
          return;
        }
        final next=portionMode ? value*grams/100 : value*100/grams;
        if(!next.isFinite){_message('Revisá el peso de la porción.');return;}
        converted[c]=double.parse(next.toStringAsPrecision(12)).toString();
      }
      converted.forEach((c,text)=>c.text=text);
    }
    setState(()=>_portionMode=portionMode);
  }

  Future<void> _export() async {
    if(!widget.premium || _busy || !_privateReady)return;
    final accepted=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Exportar alimentos'),
      content:const Text('El CSV incluye valores por 100 g, marcas, fuentes, porciones y alérgenos de tus alimentos propios e importados. Se guarda sin cifrar. Se excluyen notas, pacientes y catálogos oficiales.'),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancelar')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Exportar CSV')),
      ],
    ));
    if(!mounted || accepted!=true || !widget.premium)return;
    setState(()=>_busy=true);
    try{
      final foods=<Food>[];
      while(true){
        final page=await NutriDatabase.instance.editablePage('',foods.length,100);
        foods.addAll(page);
        if(page.length<100)break;
      }
      if(!mounted || !widget.premium)return;
      if(foods.isEmpty){_message('Todavía no hay alimentos propios o importados.');return;}
      if(await saveFoodCsv(FoodExchange.encode(foods)) && mounted){
        _message('CSV preparado con ${foods.length} alimentos.');
      }
    }catch(_){
      if(mounted)_message('No se pudo exportar la biblioteca.');
    }finally{if(mounted)setState(()=>_busy=false);}
  }

  OfficialFoodCatalogManifest? _manifest;
  String? _error;
  bool _loading = true;
  bool _busy = false;
  bool _privateReady = false;
  bool _catalogReady = false;
  bool _showEditor = false;
  int _officialCount = 0;
  int _ownCount = 0;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  @override
  void didUpdateWidget(covariant NutriCatalogWorkspacePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.foodCatalogMode != widget.foodCatalogMode && _privateReady) {
      _runSearch();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final controller in [
      _grams, _query,
      _name,
      _brand,
      _source,
      _serving,
      _measure,
      _notes,
      ..._values.values,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _initialize() async {
    try {
      await NutriDatabase.instance.database.timeout(
        const Duration(seconds: 12),
      );
      _privateReady = true;
      _ownCount = await NutriDatabase.instance.countManual();
    } catch (error) {
      _error = 'Base profesional: $error';
    }
    try {
      _manifest = await OfficialFoodCatalogInstaller.readBundledManifest();
      _catalogReady =
          await OfficialFoodCatalogInstaller.installIfNeeded() !=
          OfficialCatalogInstallResult.noCatalogBundled;
      if (_catalogReady) _officialCount = await _official.count();
    } catch (error) {
      _error = 'Catálogo: $error';
    }
    try {
      final rows=await RegionalCatalog.shared.rows;
      _totalRegional=rows.length;
      _groups=rows.map<String>((r)=>r[3] as String).toSet().toList()..sort();
      _stars=(await SharedPreferences.getInstance()).getStringList(_starKey)?.toSet() ?? <String>{};
    } catch (_) { _error='No se pudo abrir el catálogo regional.'; }
    if (mounted && _privateReady) await _runSearch();
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _runSearch({int page=0}) async {
    if(!_privateReady || !mounted) return;
    _timer?.cancel();
    setState(()=>_pending=true);
    final ticket=++_ticket;
    final q=_query.text.trim();
    final offset=page*_size;
    final all=_filter=='Todas', stars=_filter=='Favoritos';
    final en=OfficialFoodSearchAliases.forOfficialCatalog(q);
    try {
      final own=all || _filter=='Mis alimentos'
        ? await NutriDatabase.instance.editablePage(q,offset,_size+1) : <Food>[];
      final local=all || _filter=='LATAM' || stars
        ? await RegionalCatalog.shared.search(q,_size+1,offset:offset,group:_group,favorites:stars?_stars:null)
        : <Food>[];
      final usda=stars
        ? (await _official.searchBySourceFoodIds(en,_stars.where((v)=>!v.startsWith('latam-')).toSet(),limit:offset+_size+1)).skip(offset).toList()
        : all || _filter=='USDA' ? await _official.browse(en,limit:_size+1,offset:offset) : <Food>[];
      if(!mounted || ticket!=_ticket) return;
      setState((){
        _page=page;
        _more=own.length>_size || local.length>_size || usda.length>_size;
        _results=FoodSearchResults(professional:own.take(_size).toList(),
          curated:local.take(_size).toList(), official:usda.take(_size).toList());
      });
    } catch(e){if(mounted && ticket==_ticket) setState(()=>_error='Búsqueda: $e');}
    finally{if(mounted && ticket==_ticket)setState(()=>_pending=false);}
  }

  void _select(String filter) {
    setState((){_filter=filter; _group=null;});
    _runSearch();
  }

  Widget _pages()=>Row(mainAxisAlignment:MainAxisAlignment.center,children:[
    IconButton(tooltip:'Anterior',onPressed:_page==0?null:()=>_runSearch(page:_page-1),icon:const Icon(Icons.chevron_left)),
    Text('Página ${_page+1}'),
    IconButton(tooltip:'Siguiente',onPressed:_more?()=>_runSearch(page:_page+1):null,icon:const Icon(Icons.chevron_right)),
  ]);

  void _openEditor([Food? food]) {
    if((food==null || food.isOfficial) && !widget.premium && _ownCount>=_freeLimit){
      _message('Gratis incluye 10 alimentos propios. Podés editar los existentes o activar Premium.');
      return;
    }
    _portionMode=false;
    _original=food?.isOfficial==true ? food : null;
    _editing=_original==null ? food : null;
    _name.text = _original!=null ? '${PatientDocumentText.foodDisplayName(_original!,"es")} (copia)' : food?.name ?? '';
    _brand.text = food?.brand ?? '';
    _source.text = _original!=null ? 'Copia de ${food?.sourceName} · ${food?.sourceFoodId} · ${food?.sourceRelease ?? ""}' : food?.sourceName ?? '';
    _serving.text = food?.servingQuantity?.toString() ?? '';
    _measure.text = food?.householdMeasure ?? '';
    _notes.text = food?.notes ?? '';
    for (final field in _nutrientFields) {
      _values[field.$1]!.text =
          food?.nutrient(field.$1)?.valuePer100g.toString() ?? '';
    }
    _selectedAllergens
      ..clear()
      ..addAll(food?.allergens ?? const []);
    setState(() => _showEditor = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _editorKey.currentContext;
      if (target != null) {
        Scrollable.ensureVisible(
          target,
          duration: const Duration(milliseconds: 280),
          alignment: 0.04,
        );
      }
    });
  }

  void _closeEditor() => setState(() {
    _editing = null;
    _showEditor = false;
  });

  double? _parse(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));

  Future<void> _saveFood() async {
    if (_busy) return;
    final name = _name.text.trim();
    if (name.isEmpty) {
      _message('Escribe el nombre del alimento.');
      return;
    }
    if (_source.text.trim().isEmpty) {
      _message('Indica la fuente o referencia de los valores.');
      return;
    }
    final portionText = _serving.text.trim();
    final portion = portionText.isEmpty ? null : _parse(portionText);
    if (portionText.isNotEmpty &&
        (portion == null ||
            !portion.isFinite ||
            portion <= 0 ||
            portion > 10000)) {
      _message('La porción debe ser un peso en gramos mayor que cero.');
      return;
    }
    if(_portionMode && portion==null){
      _message('Ingresá el peso de la porción en gramos.');
      return;
    }
    final nutrients = <NutrientValue>[];
    for (final field in _nutrientFields) {
      final raw = _values[field.$1]!.text.trim();
      if (raw.isEmpty) {
        if (_nutrientFields.take(4).any((basic) => basic.$1 == field.$1)) {
          _message(
            'Completa energía, proteínas, carbohidratos y grasas.',
          );
          return;
        }
        continue;
      }
      final input = _parse(raw);
      double? value=input;
      if(_portionMode && input!=null){
        try{value=perHundred(input,portion!);}
        on ArgumentError{_message('Revisá la cantidad por porción.');return;}
      }
      final max = field.$1 == NutrientCodes.energyKcal
          ? 1000.0
          : field.$3 == NutrientUnit.gram
          ? 100.0
          : null;
      if (value == null ||
          !value.isFinite ||
          value < 0 ||
          (max != null && value > max)) {
        _message('Revisa ' + field.$2 + ': usa un valor válido por 100 g.');
        return;
      }
      nutrients.add(
        NutrientValue(code: field.$1, valuePer100g: value, unit: field.$3),
      );
    }
    setState(() => _busy = true);
    try {
      final current = _editing;
      final brand = _brand.text.trim();
      final source = _source.text.trim();
      final measure = _measure.text.trim();
      final notes = _notes.text.trim();
      final allergens = _selectedAllergens.toList()..sort();
      int id;
      if (current != null) {
        id = await _foods.update(
          Food(
            id: current.id,
            name: name,
            brand: brand.isEmpty ? null : brand,
            countryCode: current.countryCode,
            sourceType: current.sourceType,
            sourceName: source.isEmpty ? null : source,
            sourceFoodId: current.sourceFoodId,
            sourceRelease: current.sourceRelease,
            servingQuantity: portion,
            servingUnit: portion == null ? null : 'g',
            householdMeasure: measure.isEmpty ? null : measure,
            notes: notes.isEmpty ? null : notes,
            isArchived: current.isArchived,
            createdAt: current.createdAt,
            nutrients: [
              ...current.nutrients.where(
                (item) => !_values.containsKey(item.code),
              ),
              ...nutrients,
            ],
            portions: current.portions,
            allergens: allergens,
          ),
        );
      } else {
        final original=_original;
        id=await NutriDatabase.instance.insertLibraryFood(Food(
          name:name, brand:brand.isEmpty?null:brand, sourceName:source,
          countryCode:original?.countryCode,
          sourceType:brand.isEmpty?FoodSourceType.professionalCustom:FoodSourceType.brandLabel,
          sourceFoodId:original?.sourceFoodId, sourceRelease:original?.sourceRelease,
          servingQuantity:portion, servingUnit:portion==null?null:'g',
          householdMeasure:measure.isEmpty?null:measure, notes:notes.isEmpty?null:notes,
          nutrients:[...nutrients,if(original!=null)...original.nutrients.where((n)=>!_values.containsKey(n.code))],
          portions:original?.portions??const [], allergens:allergens,
        ),manualLimit:widget.premium?null:_freeLimit);
      }
      if(!mounted)return;
      _filter='Mis alimentos'; _group=null; _query.text=name;
      _ownCount = await NutriDatabase.instance.countManual();
      if(!mounted)return;
      _closeEditor();
      await _runSearch();
      _message(
        current != null && current.id != id
            ? 'Nueva versión guardada. Los planes anteriores conservan sus valores.'
            : 'Alimento guardado en tu biblioteca.',
      );
    } catch (error) {
      if (mounted) setState(() => _error = 'Guardado: $error');
      _message('No se pudo guardar el alimento.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _showDetails(Food food) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: FractionallySizedBox(
          heightFactor: 0.78,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                PatientDocumentText.foodDisplayName(food,'es'),
                style: Theme.of(sheetContext).textTheme.headlineSmall,
              ),
              if(food.isOfficial && widget.onPick==null) ...[
                Text(food.name),
                FilledButton.tonalIcon(onPressed:_busy?null:(){
                  Navigator.pop(sheetContext);
                  _openEditor(food);
                },icon:const Icon(Icons.copy),label:const Text('Duplicar y personalizar')),
              ],
              if(food.householdMeasure!=null || food.servingQuantity!=null)
                Text([if(food.householdMeasure!=null) food.householdMeasure!,
                      if(food.servingQuantity!=null) '${food.servingQuantity} ${food.servingUnit??"g"}'].join(' · ')),
              if(food.notes!=null && food.sourceFoodId?.startsWith('latam-')==true) Text(food.notes!),
              for(final p in food.portions.take(6))
                Text('${p.amount ?? 1} ${p.measure ?? ''} ${p.modifier ?? ''} · ${p.gramWeight} g'),
              const SizedBox(height: 12),
              Text('Fuente: ' + (food.sourceName ?? 'No declarada')),
              if (food.sourceFoodId != null) Text('ID: ' + food.sourceFoodId!),
              if (food.sourceRelease != null)
                Text('Versión: ' + food.sourceRelease!),
              const SizedBox(height: 18),
              Text(
                'Valores por 100 g',
                style: Theme.of(sheetContext).textTheme.titleMedium,
              ),
              for (final nutrient in food.nutrients)
                ListTile(
                  dense: true,
                  title: Text(
                    _nutrientFields
                            .where((f) => f.$1 == nutrient.code)
                            .map((f) => f.$2)
                            .firstOrNull ??
                        nutrient.code,
                  ),
                  trailing: Text(
                    nutrient.valuePer100g.toString() +
                        ' ' +
                        _unit(nutrient.unit),
                  ),
                ),
              const Divider(),
              Text(
                'Alérgenos declarados',
                style: Theme.of(sheetContext).textTheme.titleMedium,
              ),
              Text(
                food.allergens.isEmpty
                    ? 'Sin información declarada. No implica ausencia de alérgenos.'
                    : food.allergens
                          .map((code) => _allergenLabels[code] ?? code)
                          .join(', '),
              ),
              if (food.notes?.isNotEmpty == true) ...[
                const SizedBox(height: 12),
                Text('Notas: ' + food.notes!),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _unit(NutrientUnit unit) => switch (unit) {
    NutrientUnit.kilocalorie => 'kcal',
    NutrientUnit.gram => 'g',
    NutrientUnit.milligram => 'mg',
    NutrientUnit.microgram => 'µg',
    NutrientUnit.internationalUnit => 'UI',
  };

  Future<void> _pick(Food food) async {
    if(_picking || _pending || widget.onPick==null)return;
    final grams=_parse(_grams.text);
    if(grams==null || !grams.isFinite || grams<=0 || grams>1000000){
      setState(()=>_notice='Indicá un peso válido en gramos.');
      return;
    }
    setState(()=>_picking=true);
    try{
      await widget.onPick!(food,grams);
      if(mounted)setState(()=>_notice='Agregado · ${PatientDocumentText.foodDisplayName(food,"es")} · $grams g');
    }catch(_){
      if(mounted)setState(()=>_notice='No se pudo agregar el alimento. Revisá la receta.');
    }finally{if(mounted)setState(()=>_picking=false);}
  }

  Widget _picker() => PopScope(
    canPop:!_picking,
    child:Column(children:[
      Padding(padding:const EdgeInsets.fromLTRB(16,10,12,4),child:Row(children:[
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('Ingredientes',style:Theme.of(context).textTheme.titleLarge),
          Text(widget.recipeSummary?.call()??''),
        ])),
        SizedBox(width:98,child:TextField(controller:_grams,keyboardType:const TextInputType.numberWithOptions(decimal:true),
          decoration:const InputDecoration(labelText:'Gramos',isDense:true))),
        const SizedBox(width:8),
        FilledButton(onPressed:_picking?null:()=>Navigator.pop(context),child:const Text('Listo')),
      ])),
      if(_notice!=null) Padding(padding:const EdgeInsets.symmetric(horizontal:14),
        child:Text(_notice!,maxLines:1,overflow:TextOverflow.ellipsis)),
      if(_error!=null) Text(_error!,maxLines:2),
      Expanded(child:_loading?const Center(child:CircularProgressIndicator()):
        SingleChildScrollView(child:_searchCard())),
    ]),
  );

  @override
  Widget build(BuildContext context) {
    if(widget.onPick!=null)return _picker();
    final body = _loading
        ? const Center(child: CircularProgressIndicator())
        : ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1150),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _overview(),
                      const SizedBox(height: 12),
                      if (_showEditor) ...[
                        Container(key: _editorKey, child: _editor()),
                        const SizedBox(height: 12),
                      ],
                      _searchCard(),
                    ],
                  ),
                ),
              ),
            ],
          );

    if (widget.embedded) return body;
    return Scaffold(
      appBar: AppBar(title: const Text('Biblioteca de alimentos')),
      body: body,
    );
  }

  Widget _overview() => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Catálogo y biblioteca profesional',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Chip(
                label: Text(
                  _privateReady
                      ? 'Propios · $_ownCount${widget.premium ? '' : ' de 10'}'
                      : 'Biblioteca no disponible',
                ),
              ),
              if(_totalRegional>0) Chip(label: Text('LATAM · $_totalRegional alimentos')),
              Chip(
                label: Text(
                  _catalogReady
                      ? 'USDA · ' + _officialCount.toString() + ' alimentos'
                      : 'Catálogo no disponible',
                ),
              ),
            ],
          ),
          if (_manifest != null)
            Text(
              _manifest!.sourceRelease + ' · offline · versionado',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          if (_error != null)
            SelectableText(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: _busy || !_privateReady ? null : () => _openEditor(),
                icon: const Icon(Icons.add),
                label: const Text('Nuevo alimento'),
              ),
              if(widget.premium && !_busy && _privateReady) ...[
              OutlinedButton.icon(onPressed:_export,icon:const Icon(Icons.download),label:const Text('Exportar CSV')),
              FoodImportButton(
                onImported: () async {
                  _ownCount = await NutriDatabase.instance.countManual();
                  await _runSearch();
                  if (mounted) setState(() {});
                },
              ),
              ] else if(!widget.premium)
                const Chip(label:Text('Premium · Importar y exportar CSV')),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _editor() => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _editing == null ? 'Nuevo alimento' : 'Editar alimento',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          Text(_original!=null?'Editá la copia. El alimento original se conserva.':'Los cambios conservan las versiones usadas en recetas y planes.'),
          const SizedBox(height: 12),
          _field(_name, 'Nombre del alimento'),
          _field(_brand, 'Marca (opcional)'),
          _field(_source, 'Fuente / referencia (obligatoria)'),
          const SizedBox(height: 12),
          Wrap(spacing:8,children:[
            ChoiceChip(label:const Text('Por 100 g'),selected:!_portionMode,onSelected:(_)=>_switchBasis(false)),
            ChoiceChip(label:const Text('Por porción'),selected:_portionMode,onSelected:(_)=>_switchBasis(true)),
          ]),
          const SizedBox(height:12),
          _field(_serving, _portionMode?'Peso de la porción en gramos (obligatorio)':'Porción habitual en gramos', numeric:true),
          _field(_measure,'Medida casera (ej.: 1 taza)'),
          if(_portionMode) const Text('Copiá los datos de una porción. Al guardar se convierten a 100 g.'),
          Text(
            _portionMode?'Energía y macronutrientes · por porción':'Energía y macronutrientes · por 100 g',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          _numberGrid(_nutrientFields.take(4).toList()),
          ExpansionTile(
            title: const Text('Fibra, azúcares y micronutrientes'),
            subtitle: const Text(
              'Opcionales; deja vacío si no hay dato confiable',
            ),
            children: [_numberGrid(_nutrientFields.skip(4).toList())],
          ),
          ExpansionTile(
            title: const Text('Alérgenos declarados'),
            subtitle: const Text(
              'Sin selección significa información desconocida',
            ),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 6,
                  children: [
                    for (final entry in _allergenLabels.entries)
                      FilterChip(
                        label: Text(entry.value),
                        selected: _selectedAllergens.contains(entry.key),
                        onSelected: (selected) => setState(() {
                          if (selected) {
                            _selectedAllergens.add(entry.key);
                          } else {
                            _selectedAllergens.remove(entry.key);
                          }
                        }),
                      ),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.all(8),
                child: Text(
                  'Verifica la etiqueta y la contaminación cruzada. '
                  'Estos datos no se infieren del nombre del alimento.',
                ),
              ),
            ],
          ),
          ExpansionTile(
            title: const Text('Notas'),
            children: [

              _field(_notes, 'Notas del profesional'),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              FilledButton.icon(
                onPressed: _busy ? null : _saveFood,
                icon: const Icon(Icons.save_outlined),
                label: const Text('Guardar alimento'),
              ),
              TextButton(
                onPressed: _busy ? null : _closeEditor,
                child: const Text('Cancelar'),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _numberGrid(List<(String, String, NutrientUnit)> fields) =>
      LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth >= 520
              ? (constraints.maxWidth - 12) / 2
              : constraints.maxWidth;
          return Wrap(
            spacing: 12,
            children: [
              for (final field in fields)
                SizedBox(
                  width: width,
                  child: _field(_values[field.$1]!, field.$2, numeric: true),
                ),
            ],
          );
        },
      );

  Widget _field(
    TextEditingController controller,
    String label, {
    bool numeric = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextField(
      controller: controller,
      keyboardType: numeric
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      decoration: InputDecoration(labelText: label),
    ),
  );

  Widget _searchCard() {
    final foods=_results.combined;
    if(_sort==1) foods.sort((a,b)=>RegionalCatalog.fold(a.name).compareTo(RegionalCatalog.fold(b.name)));
    if(_sort==2) foods.sort((a,b)=>(b.nutrient(NutrientCodes.protein)?.valuePer100g ?? -1).compareTo(a.nutrient(NutrientCodes.protein)?.valuePer100g ?? -1));
    return Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(
      crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        TextField(controller:_query,autofocus:widget.onPick!=null,onSubmitted:(_)=>_runSearch(),onChanged:(_){
          _timer?.cancel(); _ticket++; setState(()=>_pending=true);
          _timer=Timer(const Duration(milliseconds:300),()=>_runSearch());
        },decoration:InputDecoration(labelText:'Buscar alimentos',hintText:'Mandioca, avena, pechuga de pollo…',
          prefixIcon:const Icon(Icons.search),suffixIcon:IconButton(tooltip:'Limpiar',icon:const Icon(Icons.clear),onPressed:(){_query.clear();_runSearch();}))),
        const SizedBox(height:10),
        Wrap(spacing:8,runSpacing:4,children:[
          for(final label in ['Todas','LATAM','USDA','Mis alimentos','Favoritos'])
            ChoiceChip(label:Text(label),selected:_filter==label,onSelected:(_)=>_select(label)),
        ]),
        if(_filter=='LATAM') Wrap(spacing:6,children:[
          for(final g in _groups) FilterChip(label:Text(g),selected:_group==g,onSelected:(v){
            setState(()=>_group=v?g:null);_runSearch();
          }),
        ]),
        Wrap(spacing:16,crossAxisAlignment:WrapCrossAlignment.center,children:[
          const Text('Por 100 g · — indica dato ausente'),
          DropdownButton<int>(value:_sort,items:[
            for(final entry in ['Orden original','A–Z en esta página','Más proteína en esta página'].asMap().entries)
              DropdownMenuItem(value:entry.key,child:Text(entry.value))
          ],onChanged:(v)=>setState(()=>_sort=v??0)),
          _pages(),
        ]),
        if(_pending) const LinearProgressIndicator(),
        if(!_pending && foods.isEmpty) Padding(padding:const EdgeInsets.all(16),child:Text(_filter=='Favoritos'?'Marcá la estrella de un alimento del catálogo o cambiá la búsqueda.':'Sin resultados. Probá otra fuente o palabra.')),
        for(final food in foods) _foodTile(food),
        if(foods.length>5) _pages(),
      ])));
  }

  Widget _foodTile(Food food) {
    final id=food.sourceFoodId;
    final regional=id?.startsWith('latam-')==true;
    final numbers=[for(final c in _codes) food.nutrient(c)?.valuePer100g.toStringAsFixed(c==_codes.first?0:1) ?? '—'];
    const labels=['kcal','Prot. g','Carb. g','Grasa g'];
    return LayoutBuilder(builder:(context,box){
      final wide=box.maxWidth>=850;
      return Column(children:[ListTile(contentPadding:EdgeInsets.zero,onTap:()=>_showDetails(food),
        title:Text(PatientDocumentText.foodDisplayName(food,'es')),
        subtitle:Text([
          if(regional) food.sourceName ?? 'LATAM'
          else if(food.isOfficial) 'USDA · FDC $id'
          else food.sourceName ?? 'Mi biblioteca',
          if(!wide) [for(int i=0;i<4;i++) '${numbers[i]} ${labels[i]}'].join(' · '),
        ].join(' · ')),
        trailing:Row(mainAxisSize:MainAxisSize.min,children:[
          if(wide) for(int i=0;i<4;i++) SizedBox(width:75,child:Text('${numbers[i]}\n${labels[i]}',textAlign:TextAlign.end)),
          if(food.isOfficial && id!=null) IconButton(tooltip:'Favorito',onPressed:()=>_toggle(food),icon:Icon(_stars.contains(id)?Icons.star:Icons.star_border)),
          if(widget.onPick==null && food.isUserEditable) IconButton(tooltip:'Editar alimento',onPressed:_busy?null:()=>_openEditor(food),icon:const Icon(Icons.edit_outlined)),
          if(widget.onPick!=null)
            IconButton.filled(tooltip:'Agregar a la receta',onPressed:_pending || _picking?null:()=>_pick(food),icon:const Icon(Icons.add)),
          if(widget.onPick==null || box.maxWidth>=530) IconButton(tooltip:'Ver ficha',onPressed:()=>_showDetails(food),icon:const Icon(Icons.info_outline)),
        ])),const Divider(height:1)]);
    });
  }
}
