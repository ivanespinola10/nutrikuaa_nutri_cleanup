import 'dart:async';
import '../application/backup_reminder.dart';
import 'package:flutter/material.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'nutri_guide.dart';
import '../application/commercial_access.dart';
import '../application/food_catalog_mode.dart';
import '../config/app_build_info.dart';
import '../localization/nutri_i18n.dart';

import 'document_workspace_page.dart';
import 'library_workspace_page.dart';
import 'patient_workspace_page.dart';
import 'recipe_editor_page.dart';
import 'settings_workspace_page.dart';
import 'weekly_planner_page.dart';
import 'commercial_policy_dialog.dart';

class NutriMainShell extends StatefulWidget {
  const NutriMainShell({
    super.key,
    this.onSignOut,
    this.initialIndex = 0,
    this.access = const CommercialAccess.free(),
    this.onAccessChanged,
  });

  final Future<void> Function()? onSignOut;
  final int initialIndex;
  final CommercialAccess access;
  final ValueChanged<CommercialAccess>? onAccessChanged;

  @override
  State<NutriMainShell> createState() => _NutriMainShellState();
}

class _NutriMainShellState extends State<NutriMainShell> {
  Timer? _reminder;

  @override
  void dispose() {
    _reminder?.cancel();
    super.dispose();
  }

  int _index = 0;
  int _plannerRefreshToken = 0;
  int _patientRefreshToken = 0;
  int _documentRefreshToken = 0;
  int _dataEpoch = 0;
  int? _plannerPatientId;
  int? _plannerPlanId;
  int? _documentPatientId;
  int? _documentPlanId;
  final _foodCatalogModeStore = FoodCatalogModeStore();
  FoodCatalogMode _foodCatalogMode = FoodCatalogMode.both;

  @override
  void initState() {
    super.initState();
    final requested = widget.initialIndex;
    _index = requested < 0 ? 0 : requested > 5 ? 5 : requested;
    _loadFoodCatalogMode();
    BackupReminder.refresh();
    _reminder = Timer.periodic(const Duration(hours: 1), (_) => BackupReminder.refresh());
    WidgetsBinding.instance.addPostFrameCallback((_) => _welcome());
  }

  bool _showingGuide = false;
  static const _guideKey = 'nutri.guide.seen.v1';

  Future<void> _welcome() async {
    if (widget.initialIndex != 0) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted || prefs.getBool(_guideKey) == true || _index != 0 ||
          ModalRoute.of(context)?.isCurrent != true) return;
      await _guide();
    } catch (_) {
      // Help remains available from the header without local preferences.
    }
  }

  Future<void> _guide() async {
    if (_showingGuide || !mounted) return;
    _showingGuide = true;
    try {
      final page = await showNutriGuide(context, _index);
      if (!mounted) return;
      if (page != null && page != _index) _selectPage(page);
      try {
        await (await SharedPreferences.getInstance()).setBool(_guideKey, true);
      } catch (_) {
        // A preference write must never block the planner.
      }
    } finally {
      _showingGuide = false;
    }
  }

  Future<void> _loadFoodCatalogMode() async {
    final mode = await _foodCatalogModeStore.load();
    if (mounted) setState(() => _foodCatalogMode = mode);
  }

  void _changeFoodCatalogMode(FoodCatalogMode mode) {
    if (_foodCatalogMode == mode) return;
    setState(() => _foodCatalogMode = mode);
    _foodCatalogModeStore.save(mode);
  }

  void _planForPatient(int patientId) {
    _plannerPatientId = patientId;
    _plannerPlanId = null;
    _selectPage(0);
  }

  void _editDocumentPlan(int patientId, int planId) {
    _plannerPatientId = patientId;
    _plannerPlanId = planId;
    _selectPage(0);
  }

  void _reviewDocument(int patientId, int planId) {
    _documentPatientId = patientId;
    _documentPlanId = planId;
    _selectPage(3);
  }

  void _selectPage(int value) {
    setState(() {
      _index = value;
      if (value == 0) {
        _plannerRefreshToken++;
      }
      if (value == 1) {
        _patientRefreshToken++;
      }
      if (value == 3) {
        _documentRefreshToken++;
      }
    });
  }

  void _handleDataRestored() {
    setState(() {
      _dataEpoch++;
      _plannerRefreshToken++;
      _patientRefreshToken++;
      _documentRefreshToken++;
    });
  }

  void _handleSettingsChanged() {
    setState(() {
      _dataEpoch++;
      _documentRefreshToken++;
    });
  }

  void _showMore(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.inventory_2_outlined),
              title: Text(NutriI18n.t('Biblioteca')),
              onTap: () {
                Navigator.pop(sheetContext);
                _selectPage(4);
              },
            ),
            ListTile(
              leading: const Icon(Icons.policy_outlined),
              title: const Text('Privacidad y condiciones'),
              onTap: () {
                Navigator.pop(sheetContext);
                showCommercialPolicy(context);
              },
            ),
            if (widget.onSignOut != null)
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('Cerrar sesión'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  widget.onSignOut!();
                },
              ),
            ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: Text(NutriI18n.t('Configuración')),
              onTap: () {
                Navigator.pop(sheetContext);
                _selectPage(5);
              },
            ),
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget _clinicalWarning() {
    final tr = guideText;
    final compact = MediaQuery.sizeOf(context).width < 600;
    final guide = tr('Guía', 'Guide', 'Guia');
    final feedback = tr('Sugerencias', 'Feedback', 'Sugestões');
    return AppBar(
      automaticallyImplyLeading: false,
      toolbarHeight: 48,
      backgroundColor: Theme.of(context).colorScheme.tertiaryContainer,
      title: Text(NutriBuildInfo.isProduction ? 'Nutrikuaa Nutri' :
        '${NutriBuildInfo.premiumPreview ? "Premium · " : ""}${tr("Solo datos ficticios", "Test data only", "Apenas dados fictícios")}',
        style: Theme.of(context).textTheme.bodyMedium, maxLines: 2),
      actions: [
        ValueListenableBuilder<bool>(
          valueListenable: BackupReminder.due,
          builder: (_, due, child) {
            if (!due) return const SizedBox.shrink();
            final label = tr('Crear respaldo', 'Create backup', 'Criar backup');
            return compact
                ? IconButton(tooltip: label, icon: const Icon(Icons.backup_outlined),
                    onPressed: () => _selectPage(5))
                : TextButton.icon(onPressed: () => _selectPage(5),
                    icon: const Icon(Icons.backup_outlined), label: Text(label));
          },
        ),
        if (compact) ...[
          IconButton(tooltip: guide, onPressed: _guide, icon: const Icon(Icons.help_outline)),
          IconButton(tooltip: feedback, onPressed: () => showNutriFeedback(context), icon: const Icon(Icons.feedback_outlined)),
        ] else ...[
          TextButton.icon(onPressed: _guide, icon: const Icon(Icons.help_outline), label: Text(guide)),
          TextButton.icon(onPressed: () => showNutriFeedback(context), icon: const Icon(Icons.feedback_outlined), label: Text(feedback)),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 900;

        if (desktop) {
          return Scaffold(
            appBar: _clinicalWarning(),
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: _index,
                  onDestinationSelected: _selectPage,
                  labelType: NavigationRailLabelType.all,
                  leading: const Padding(
                    padding: EdgeInsets.only(top: 14, bottom: 18),
                    child: Column(
                      children: [
                        Icon(Icons.eco_outlined, size: 30),
                        SizedBox(height: 6),
                        Text(
                          'Nutrikuaa',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                  trailing: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Privacidad y condiciones',
                        icon: const Icon(Icons.policy_outlined),
                        onPressed: () => showCommercialPolicy(context),
                      ),
                      if (widget.onSignOut != null)
                        IconButton(
                          tooltip: 'Bloquear expedientes',
                          icon: const Icon(Icons.logout),
                          onPressed: () => widget.onSignOut!(),
                        ),
                    ],
                  ),
                  destinations: [
                    NavigationRailDestination(
                      icon: const Icon(Icons.calendar_view_week_outlined),
                      selectedIcon: const Icon(Icons.calendar_view_week),
                      label: Text(NutriI18n.t('Planificador')),
                    ),
                    NavigationRailDestination(
                      icon: const Icon(Icons.people_outline),
                      selectedIcon: const Icon(Icons.people),
                      label: Text(NutriI18n.t('Pacientes')),
                    ),
                    NavigationRailDestination(
                      icon: const Icon(Icons.restaurant_menu_outlined),
                      selectedIcon: const Icon(Icons.restaurant_menu),
                      label: Text(NutriI18n.t('Recetas')),
                    ),
                    NavigationRailDestination(
                      icon: const Icon(Icons.picture_as_pdf_outlined),
                      selectedIcon: const Icon(Icons.picture_as_pdf),
                      label: Text(NutriI18n.t('Documentos')),
                    ),
                    NavigationRailDestination(
                      icon: const Icon(Icons.inventory_2_outlined),
                      selectedIcon: const Icon(Icons.inventory_2),
                      label: Text(NutriI18n.t('Biblioteca')),
                    ),
                    NavigationRailDestination(
                      icon: const Icon(Icons.settings_outlined),
                      selectedIcon: const Icon(Icons.settings),
                      label: Text(NutriI18n.t('Configuración')),
                    ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(
                  child: IndexedStack(
                    index: _index,
                    children: [
                      WeeklyPlannerPage(
                        key: ValueKey('planner-$_dataEpoch'),
                        foodCatalogMode: _foodCatalogMode,
                        onFoodCatalogModeChanged: _changeFoodCatalogMode,
                        refreshToken: _plannerRefreshToken,
                        preferredPatientId: _plannerPatientId,
                        preferredPlanId: _plannerPlanId,
                        onCreatePatient: () => _selectPage(1),
                        onReviewDocument: _reviewDocument,
                      ),
                      PatientWorkspacePage(
                        key: ValueKey('patients-$_dataEpoch'),
                        refreshToken: _patientRefreshToken,
                        onPlanForPatient: _planForPatient,
                        onAccessChanged: widget.onAccessChanged,
                        access: widget.access,
                      ),
                      RecipeEditorPage(
                        key: ValueKey('recipes-$_dataEpoch'),
                        foodCatalogMode: _foodCatalogMode,
                        onFoodCatalogModeChanged: _changeFoodCatalogMode,
                      ),
                      DocumentWorkspacePage(
                        key: ValueKey('documents-$_dataEpoch'),
                        refreshToken: _documentRefreshToken,
                        preferredPatientId: _documentPatientId,
                        preferredPlanId: _documentPlanId,
                        onEditPlan: _editDocumentPlan,
                        access: widget.access,
                      ),
                      LibraryWorkspacePage(premium: widget.access.isPremium,
                        key: ValueKey('library-$_dataEpoch'),
                        foodCatalogMode: _foodCatalogMode,
                        onFoodCatalogModeChanged: _changeFoodCatalogMode,
                      ),
                      SettingsWorkspacePage(
                        showBackupsFirst: widget.initialIndex == 5,
                        onSignOut: widget.onSignOut,
                        onDataRestored: _handleDataRestored,
                        onSettingsChanged: _handleSettingsChanged,
                        access: widget.access,
                        onAccessChanged: widget.onAccessChanged,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        return Scaffold(
          appBar: _clinicalWarning(),
          body: IndexedStack(
            index: _index,
            children: [
              WeeklyPlannerPage(
                key: ValueKey('planner-$_dataEpoch'),
                foodCatalogMode: _foodCatalogMode,
                onFoodCatalogModeChanged: _changeFoodCatalogMode,
                refreshToken: _plannerRefreshToken,
                preferredPatientId: _plannerPatientId,
                preferredPlanId: _plannerPlanId,
                onCreatePatient: () => _selectPage(1),
                onReviewDocument: _reviewDocument,
              ),
              PatientWorkspacePage(
                key: ValueKey('patients-$_dataEpoch'),
                refreshToken: _patientRefreshToken,
                onPlanForPatient: _planForPatient,
                onAccessChanged: widget.onAccessChanged,
                access: widget.access,
              ),
              RecipeEditorPage(
                key: ValueKey('recipes-$_dataEpoch'),
                foodCatalogMode: _foodCatalogMode,
                onFoodCatalogModeChanged: _changeFoodCatalogMode,
              ),
              DocumentWorkspacePage(
                key: ValueKey('documents-$_dataEpoch'),
                refreshToken: _documentRefreshToken,
                preferredPatientId: _documentPatientId,
                preferredPlanId: _documentPlanId,
                onEditPlan: _editDocumentPlan,
                access: widget.access,
              ),
              LibraryWorkspacePage(premium: widget.access.isPremium,
                key: ValueKey('library-$_dataEpoch'),
                foodCatalogMode: _foodCatalogMode,
                onFoodCatalogModeChanged: _changeFoodCatalogMode,
              ),
              SettingsWorkspacePage(
                showBackupsFirst: widget.initialIndex == 5,
                onSignOut: widget.onSignOut,
                onDataRestored: _handleDataRestored,
                onSettingsChanged: _handleSettingsChanged,
                access: widget.access,
                onAccessChanged: widget.onAccessChanged,
              ),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index < 4 ? _index : 4,
            onDestinationSelected: (value) =>
                value == 4 ? _showMore(context) : _selectPage(value),
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.calendar_view_week_outlined),
                selectedIcon: const Icon(Icons.calendar_view_week),
                label: constraints.maxWidth < 480 ? 'Plan' : NutriI18n.t('Planificador'),
                tooltip: NutriI18n.t('Planificador'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.people_outline),
                selectedIcon: const Icon(Icons.people),
                label: NutriI18n.t('Pacientes'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.restaurant_menu_outlined),
                selectedIcon: const Icon(Icons.restaurant_menu),
                label: NutriI18n.t('Recetas'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.picture_as_pdf_outlined),
                selectedIcon: const Icon(Icons.picture_as_pdf),
                label: 'PDF',
                tooltip: NutriI18n.t('Documentos'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.more_horiz_outlined),
                selectedIcon: const Icon(Icons.more_horiz),
                label: NutriI18n.t('Más'),
              ),
            ],
          ),
        );
      },
    );
  }
}
