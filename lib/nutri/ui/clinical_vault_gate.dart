import '../config/app_build_info.dart';
import 'package:flutter/material.dart';

import '../data/app_settings_repository.dart';
import '../data/database_platform.dart';
import '../data/vault_lock_exception.dart';
import '../data/nutri_database.dart';
import '../localization/nutri_i18n.dart';
import 'local_access_gate.dart';
import 'session_restart_stub.dart'
    if (dart.library.js_interop) 'session_restart_web.dart';
import 'storage_persistence_stub.dart'
    if (dart.library.js_interop) 'storage_persistence_web.dart';

const _clinicalQaLogs = bool.fromEnvironment('NUTRI_CLINICAL_QA_LOGS');
void _qa(String phase) { if (_clinicalQaLogs && Uri.base.host == "127.0.0.1") debugPrint('NUTRI_QA vault $phase'); }

class ClinicalVaultGate extends StatefulWidget {
  const ClinicalVaultGate({super.key});

  @override
  State<ClinicalVaultGate> createState() => _ClinicalVaultGateState();
}

class _ClinicalVaultGateState extends State<ClinicalVaultGate> {
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _loading = true;
  bool _otherTab = false;
  bool _inspectionFailed = false;
  bool _hasNext = false;
  bool _exists = false;
  bool _legacy = false;
  bool _unlocked = false;
  bool _busy = false;
  String? _error;
  bool? _persisted;
  bool _checkingStorage = true;

  Future<void> _checkStorage({bool request = false}) async {
    if (request) setState(() => _checkingStorage = true);
    bool? result;
    try {
      result = await storagePersistence(request).timeout(
        const Duration(seconds: 10),
      );
    } catch (_) {
      result = null;
    }
    if (!mounted) return;
    setState(() {
      _persisted = result;
      _checkingStorage = false;
    });
  }

  @override
  void initState() {
    super.initState();
    _inspect();
    _checkStorage();
  }

  Future<void> _inspect() async {
    if (mounted) setState(() { _loading = true; _inspectionFailed = false; _error = null; });
    try {
      final exists = await clinicalVaultExists();
      _hasNext = await nextVaultExists();
      final legacy = await legacyClinicalDatabaseExists();
      if (!mounted) return;
      setState(() { _exists = exists; _legacy = legacy; _loading = false; });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _otherTab = error is VaultInUseException;
        _error = _otherTab
            ? 'Volvé a la otra pestaña de Nutri o guardá tu trabajo y cerrala. Después, reintentá acá. Podés dejar abiertas las demás páginas.'
            : 'No se pudo verificar el almacenamiento local. Usá una ventana normal y evitá borrar los datos del sitio. No se abrirán expedientes.';
        _inspectionFailed = true;
        _loading = false;
      });
    }
  }

  Future<void> _switch(int slot, {bool create = false}) async {
    if (_busy || _unlocked || _inspectionFailed) return;
    setState(() { _busy = true; _loading = true; });
    _password.clear();
    _confirmation.clear();
    try {
      await selectLockedSlot(slot, create: create);
      restartLockedSession();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _inspectionFailed = true;
        _error = 'No se pudo cambiar de espacio. No se eliminó ningún registro.';
      });
    }
  }

  Future<void> _forgot() async {
    if (_busy || !_exists) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: const Text('¿Olvidaste tu contraseña?'),
        content: Text(
          'No podemos recuperar la contraseña. No borres los datos del navegador. Tu espacio actual seguirá cifrado y podrás volver a él si recordás la contraseña.\\n\\n'
          '${_hasNext ? "Pasá al espacio siguiente hasta llegar al último para crear uno nuevo." : "Podés empezar de cero en un espacio vacío con una contraseña nueva."}\\n\\n'
          'Para recuperar datos de una copia, creá otro espacio y elegí Restaurar backup en Configuración. Seleccioná tu archivo .nutrikuaa e ingresá la contraseña del respaldo. Solo recuperarás lo guardado en esa copia. Sin respaldo, el nuevo espacio estará vacío.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(dialog, true),
            child: Text(_hasNext ? 'Ir al siguiente' : 'Crear espacio nuevo')),
        ],
      ),
    );
    if (mounted && confirmed == true) {
      await _switch(clinicalSlot + 1, create: !_hasNext);
    }
  }

  bool _signingOut = false;

  Future<void> _signOut() async {
    if (!_unlocked || _signingOut) return;
    _signingOut = true;
    final language = NutriI18n.languageCode;
    String tr(String es, String en, String pt) =>
        language == 'en' ? en : language == 'pt' ? pt : es;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(tr('¿Cerrar sesión?', 'Sign out?', 'Encerrar sessão?')),
        content: Text(tr(
          'Para volver a entrar necesitarás tu contraseña local. Los datos guardados y tu licencia se conservarán. Se perderán los cambios sin guardar.',
          'You will need your local password to return. Saved data and your license will remain. Unsaved edits will be lost.',
          'Você precisará da senha local para voltar. Os dados salvos e a licença serão mantidos. Alterações não salvas serão perdidas.',
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(tr('Cancelar', 'Cancel', 'Cancelar')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(tr('Cerrar y bloquear', 'Sign out and lock', 'Sair e bloquear')),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) {
      _signingOut = false;
      return;
    }
    ScaffoldMessenger.of(context).clearSnackBars();
    setState(() {
      _unlocked = false;
      _loading = true;
      _exists = true;
    });
    clearClinicalVaultPassword();
    try {
      await NutriDatabase.instance.close().timeout(const Duration(seconds: 8));
    } catch (_) {
      // Remain locked. A full reload also discards the dedicated worker.
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _inspectionFailed = true;
    });
    restartLockedSession();
  }

  Future<void> _unlock() async {
    if (_busy || _inspectionFailed || _loading) return;
    final password = _password.text;
    if (password.length < 12 || password.length > 256 ||
        (!_exists && password != _confirmation.text)) {
      _qa('input-rejected');
      setState(() => _error = 'Usá entre 12 y 256 caracteres. Si estás creando tu espacio, ambas contraseñas deben coincidir.');
      return;
    }
    setState(() { _busy = true; _error = null; });
    String phase = 'lock';
    try {
      _qa('lock-start');
      await configureClinicalVault(password);
      phase = 'open-settings';
      _qa('open-settings-start');
      final settings = await AppSettingsRepository().load();
      phase = 'apply-settings';
      _qa('open-settings-complete');
      NutriI18n.setLanguage(settings.languageCode);
      _password.clear();
      _confirmation.clear();
      if (mounted) {
        startIdleLock();
        setState(() => _unlocked = true);
      }
    } catch (error) {
      // Never log exception messages: database failures may contain SQL or keys.
      _qa('$phase-failed (${error.runtimeType})');
      try {
        await NutriDatabase.instance.close();
      } catch (_) {
        // Keep the vault inaccessible until a full page reload.
        _inspectionFailed = true;
      } finally {
        clearClinicalVaultPassword();
      }
      // A first attempt might have created a file before a subsequent failure.
      // Never offer to overwrite it or fall back to plaintext.
      try { _exists = await clinicalVaultExists(); } catch (_) { _inspectionFailed = true; }
      _password.clear();
      _confirmation.clear();
      if (mounted) setState(() => _error =
          'No se pudo desbloquear. Verifica la contraseña y cierra otras pestañas de Nutrikuaa Nutri. Tus datos no se eliminaron.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_unlocked) return LocalAccessGate(onSignOut: _signOut);
    const green = Color(0xff125c4e);
    const ink = Color(0xff122f36);
    final first = !_exists && !_loading && !_inspectionFailed;
    final theme = Theme.of(context).textTheme;
    Widget benefit(IconData icon, String label) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(children: [
        Icon(icon, size: 20, color: green),
        const SizedBox(width: 10),
        Expanded(child: Text(label, style: theme.bodyLarge)),
      ]),
    );
    final intro = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.asset('web/icons/Icon-192.png', width: 54, height: 54,
              excludeFromSemantics: true),
          ),
          const SizedBox(width: 12),
          const Expanded(child: Text('Nutrikuaa Nutri',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: ink))),
        ]),
        if (first) ...[
          const SizedBox(height: 22),
          const Text('Tu consulta nutricional, bajo tu control.',
            style: TextStyle(fontSize: 32, height: 1.15, fontWeight: FontWeight.w700,
              letterSpacing: -0.8, color: green)),
          const SizedBox(height: 10),
          benefit(Icons.wifi_off_rounded, 'Trabajá sin conexión después de la primera carga.'),
          benefit(Icons.devices_outlined, 'Tus datos quedan en este navegador.'),
          benefit(Icons.person_outline, 'Sin registro ni suscripción obligatoria.'),
        ],
        const SizedBox(height: 18),
        const Text(NutriBuildInfo.isProduction
            ? 'Guardá un respaldo cifrado fuera de este dispositivo.'
            : 'Demo gratuita · Usá solo datos ficticios.',
          style: TextStyle(color: green, fontWeight: FontWeight.w600)),
      ],
    );
    Widget passwordField(bool confirm) {
      final next = !_exists && !confirm;
      return TextField(
        controller: confirm ? _confirmation : _password,
        obscureText: true, autocorrect: false, enableSuggestions: false, enabled: !_busy,
        textInputAction: next ? TextInputAction.next : TextInputAction.done,
        onSubmitted: next ? null : (_) => _unlock(),
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.lock_outline_rounded, size: 19),
          labelText: confirm ? 'Confirmá tu contraseña' : _exists ? 'Contraseña local' : 'Creá una contraseña',
          helperText: next ? 'Entre 12 y 256 caracteres' : null,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    }
    final form = Container(
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 480 ? 16 : 28),
      decoration: BoxDecoration(
        color: Colors.white, borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xffd8e7e2)),
        boxShadow: const [BoxShadow(color: Color(0x0c103e35), blurRadius: 28, offset: Offset(0, 8))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(_loading ? 'Preparando tu espacio…' : _otherTab ? 'Nutri ya está abierto en otra pestaña' : _inspectionFailed ? 'Revisá el almacenamiento'
          : _exists ? 'Bienvenido de nuevo' : 'Creá tu espacio de trabajo',
          style: theme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, color: ink)),
        if (!_loading && !_inspectionFailed) ...[
          const SizedBox(height: 8),
          Text(_exists ? 'Ingresá tu contraseña para abrir los datos de este navegador.'
              : 'Esta contraseña protege tus datos en este dispositivo. No podemos recuperarla.'),
        ],
                if (_legacy) ...[
                  const SizedBox(height: 12),
                  const Text('Se detectó una base anterior. No se ha modificado ni eliminado. Exporta un respaldo cifrado desde la versión anterior y restáuralo en esta versión. Los expedientes anteriores no aparecen automáticamente.'),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ],
                if (_loading) ...[
                  const SizedBox(height: 16),
                  const LinearProgressIndicator(),
                ] else if (_inspectionFailed) ...[
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () => restartLockedSession(),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Reintentar'),
                  ),
                ] else ...[
                  const SizedBox(height: 16),

                  passwordField(false),
                  if (!_exists) ...[
                    const SizedBox(height: 12),
                    passwordField(true),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 48),
                      backgroundColor: green, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                    onPressed: _busy ? null : _unlock,
                    child: Text(_busy ? 'Abriendo…' : _exists ? 'Ingresar a mi espacio' : 'Comenzar gratis')),
                  if (_exists)
                    TextButton(onPressed: _busy ? null : _forgot,
                      child: const Text('Olvidé mi contraseña')),
                  if (clinicalSlot > 1 || _hasNext) ...[
                    Text('Espacio local $clinicalSlot', textAlign: TextAlign.center),
                    if (!_exists)
                      const Text('Creá una contraseña nueva. Para recuperar una copia, entrá en Configuración y elegí Restaurar backup.'),
                    if (clinicalSlot > 1)
                      TextButton(onPressed: _busy ? null : () => _switch(clinicalSlot - 1),
                        child: const Text('Volver al espacio anterior')),
                    if (_hasNext)
                      TextButton(onPressed: _busy ? null : () => _switch(clinicalSlot + 1),
                        child: const Text('Espacio siguiente')),
                  ],
                ],

        const SizedBox(height: 12),
        if (!_inspectionFailed) ...[
          Semantics(liveRegion: true, child: Text(_checkingStorage
            ? 'Comprobando almacenamiento…'
            : switch (_persisted) {
              true => 'Almacenamiento persistente confirmado.',
              false => 'El navegador podría liberar espacio y borrar tus datos.',
              null => 'No pudimos verificar si el navegador conservará tus datos.',
            }, style: theme.bodyMedium)),
          if (!_checkingStorage && _persisted != true)
            Align(alignment: Alignment.centerLeft, child: TextButton.icon(
              onPressed: _busy ? null : () => _checkStorage(request: true),
              icon: const Icon(Icons.shield_outlined, size: 18),
              label: const Text('Pedir al navegador que conserve mis datos'),
            )),
        ],
        const Text('Guardá un respaldo cifrado fuera del navegador. El espacio se bloquea tras 15 minutos sin interacción. Los cambios sin guardar se pierden.'),
        const ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: EdgeInsets.only(bottom: 8),
          title: Text('¿Cómo protejo mis datos?', style: TextStyle(fontSize: 14, color: green)),
          children: [
            Text('El permiso reduce el riesgo de borrado automático. Si borrás los datos del sitio o eliminás el perfil, perderás los registros incluso con almacenamiento persistente. Evitá el modo privado.'),
            SizedBox(height: 8),
            Text('En Configuración, creá un respaldo .nutrikuaa y guardalo en un lugar seguro. Para restaurarlo necesitás la contraseña del respaldo.'),
          ],
        ),
      ]),
    );
    return Scaffold(body: Container(
      decoration: const BoxDecoration(gradient: LinearGradient(
        begin: Alignment.topLeft, end: Alignment.bottomRight,
        colors: [Color(0xffe3f5ee), Color(0xfff7faf9), Color(0xffedf3fa)])),
      child: SafeArea(child: LayoutBuilder(builder: (context, constraints) {
        final wide = constraints.maxWidth >= 860 && first;
        return Center(child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          child: ConstrainedBox(constraints: BoxConstraints(maxWidth: wide ? 960 : 480),
            child: wide
              ? Row(children: [Expanded(flex: 4, child: intro), const SizedBox(width: 42),
                  Expanded(flex: 5, child: form)])
              : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [intro, const SizedBox(height: 20), form])),
        ));
      })),
    ));
  }
}
