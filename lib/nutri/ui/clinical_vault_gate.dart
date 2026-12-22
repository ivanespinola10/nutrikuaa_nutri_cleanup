import 'package:flutter/material.dart';

import '../data/app_settings_repository.dart';
import '../data/database_platform.dart';
import '../data/nutri_database.dart';
import '../localization/nutri_i18n.dart';
import 'local_access_gate.dart';
import 'session_restart_stub.dart'
    if (dart.library.js_interop) 'session_restart_web.dart';
import 'storage_persistence_stub.dart'
    if (dart.library.js_interop) 'storage_persistence_web.dart';

const _clinicalQaLogs = bool.fromEnvironment('NUTRI_CLINICAL_QA_LOGS');
void _qa(String phase) { if (_clinicalQaLogs) debugPrint('NUTRI_QA vault $phase'); }

class ClinicalVaultGate extends StatefulWidget {
  const ClinicalVaultGate({super.key});

  @override
  State<ClinicalVaultGate> createState() => _ClinicalVaultGateState();
}

class _ClinicalVaultGateState extends State<ClinicalVaultGate> {
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _loading = true;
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
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudo verificar el almacenamiento local. Cierra otras pestañas de Nutrikuaa Nutri y utiliza Chrome o Edge en un perfil normal compatible con almacenamiento persistente. No se abrirán expedientes.';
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
          'La contraseña local no se puede recuperar. El espacio actual seguirá cifrado y solo podrás abrirlo con su contraseña original. No borres los datos del sitio.\\n\\n'
          '${_hasNext ? "Pasá al espacio siguiente hasta llegar al último para crear uno nuevo." : "Podés empezar de cero en un espacio vacío con una contraseña nueva."}\\n\\n'
          '¿Tenés un respaldo .nutrikuaa? En el espacio nuevo, entrá en Configuración y elegí Restaurar backup. Necesitarás la contraseña del respaldo.',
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
      setState(() => _error = 'Utiliza entre 12 y 256 caracteres y confirma la contraseña al crear la base.');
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
      if (mounted) setState(() => _unlocked = true);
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
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.lock_outline, size: 52),
                const SizedBox(height: 16),
                Text('Nutrikuaa Nutri', textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 12),
                Text(_exists ? 'Desbloquear datos locales' : 'Crear protección local',
                    textAlign: TextAlign.center),
                const SizedBox(height: 12),
                const Text('Sin cuenta ni conexión obligatoria. La contraseña no se guarda ni puede recuperarse. Conserva un respaldo cifrado externo. RC: utiliza solo datos ficticios.'),
                const SizedBox(height: 12),
                const Text(
                  'Si borras los datos del sitio o eliminas este perfil del navegador, perderás los registros locales incluso con almacenamiento persistente. Usa un perfil normal y guarda el respaldo fuera del navegador.',
                ),
                const SizedBox(height: 8),
                Semantics(
                  liveRegion: true,
                  child: Text(_checkingStorage
                      ? 'Comprobando almacenamiento…'
                      : switch (_persisted) {
                          true => 'Almacenamiento persistente confirmado.',
                          false => 'El navegador no ha concedido almacenamiento persistente.',
                          null => 'No se pudo verificar la persistencia del almacenamiento.',
                        }),
                ),
                if (!_checkingStorage && _persisted != true && !_inspectionFailed)
                  TextButton(
                    onPressed: _busy ? null : () => _checkStorage(request: true),
                    child: const Text('Solicitar almacenamiento persistente'),
                  ),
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
                  const Text('Cierra y vuelve a abrir esta página para volver a comprobar el almacenamiento.'),
                ] else ...[
                  const SizedBox(height: 16),
                  TextField(controller: _password, obscureText: true,
                    autocorrect: false, enableSuggestions: false, enabled: !_busy,
                    decoration: const InputDecoration(labelText: 'Contraseña local')),
                  if (!_exists) ...[
                    const SizedBox(height: 12),
                    TextField(controller: _confirmation, obscureText: true,
                      autocorrect: false, enableSuggestions: false, enabled: !_busy,
                      decoration: const InputDecoration(labelText: 'Confirmar contraseña local')),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(onPressed: _busy ? null : _unlock,
                    child: Text(_busy ? 'Abriendo...' : _exists ? 'Desbloquear' : 'Crear y continuar')),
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}
