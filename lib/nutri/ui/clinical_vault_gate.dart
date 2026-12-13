import 'package:flutter/material.dart';

import '../data/app_settings_repository.dart';
import '../data/database_platform.dart';
import '../data/nutri_database.dart';
import '../localization/nutri_i18n.dart';
import 'local_access_gate.dart';

class ClinicalVaultGate extends StatefulWidget {
  const ClinicalVaultGate({super.key});

  @override
  State<ClinicalVaultGate> createState() => _ClinicalVaultGateState();
}

class _ClinicalVaultGateState extends State<ClinicalVaultGate> {
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _loading = true;
  bool _exists = false;
  bool _legacy = false;
  bool _unlocked = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _inspect();
  }

  Future<void> _inspect() async {
    try {
      final exists = await clinicalVaultExists();
      final legacy = await legacyClinicalDatabaseExists();
      if (!mounted) return;
      setState(() { _exists = exists; _legacy = legacy; _loading = false; });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudo verificar el almacenamiento local. No se abrirán expedientes.';
      });
    }
  }

  Future<void> _unlock() async {
    if (_busy) return;
    final password = _password.text;
    if (password.length < 12 || password.length > 256 ||
        (!_exists && password != _confirmation.text)) {
      setState(() => _error = 'Utiliza entre 12 y 256 caracteres y confirma la contraseña al crear la base.');
      return;
    }
    setState(() { _busy = true; _error = null; });
    try {
      await configureClinicalVault(password);
      final settings = await AppSettingsRepository().load();
      NutriI18n.setLanguage(settings.languageCode);
      _password.clear();
      _confirmation.clear();
      if (mounted) setState(() => _unlocked = true);
    } catch (_) {
      await NutriDatabase.instance.close();
      clearClinicalVaultPassword();
      // A first attempt might have created a file before a subsequent failure.
      // Never offer to overwrite it or fall back to plaintext.
      try { _exists = await clinicalVaultExists(); } catch (_) {}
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
    if (_unlocked) return const LocalAccessGate();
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
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
