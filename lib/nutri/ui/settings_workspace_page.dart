import '../application/backup_reminder.dart';
import 'package:flutter/material.dart';

import '../application/backup_file.dart';
import '../application/commercial_access.dart';
import '../application/nutri_backup_service.dart';
import '../config/app_build_info.dart';
import '../data/app_settings_repository.dart';
import '../domain/app_settings.dart';
import '../localization/nutri_i18n.dart';
import 'license_settings_card.dart';

class SettingsWorkspacePage extends StatefulWidget {
  final Future<void> Function()? onSignOut;
  final VoidCallback onDataRestored;
  final bool showBackupsFirst;
  final VoidCallback onSettingsChanged;
  final CommercialAccess access;
  final ValueChanged<CommercialAccess>? onAccessChanged;

  const SettingsWorkspacePage({
    super.key,
    this.onSignOut,
    required this.onDataRestored,
    this.showBackupsFirst = false,
    required this.onSettingsChanged,
    this.access = const CommercialAccess.free(),
    this.onAccessChanged,
  });

  @override
  State<SettingsWorkspacePage> createState() => _SettingsWorkspacePageState();
}

class _SettingsWorkspacePageState extends State<SettingsWorkspacePage> {
  final AppSettingsRepository _settingsRepository = AppSettingsRepository();
  final NutriBackupService _backupService = NutriBackupService();

  final _country = TextEditingController(text: 'PY');

  String _languageCode = 'es';
  UnitSystem _unitSystem = UnitSystem.metric;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  String _t(String value) => NutriI18n.t(value);

  String _copyText(String es, String pt, String en) => switch (NutriI18n.languageCode) {
    'en' => en,
    'pt' => pt,
    _ => es,
  };

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _country.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    try {
      final settings = await _settingsRepository.load();
      if (!mounted) return;
      setState(() {
        _languageCode = settings.languageCode;
        _country.text = settings.countryCode;
        _unitSystem = settings.unitSystem;
        _loading = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _saveSettings() async {
    final country = _country.text.trim().toUpperCase();
    if (country.length != 2) {
      _message(
        _languageCode == 'en'
            ? 'Use a 2-letter ISO country code, for example US, AR or ES.'
            : _languageCode == 'pt'
            ? 'Use um código ISO de país com 2 letras, por exemplo BR, AR ou ES.'
            : 'Usa un código de país ISO de 2 letras, por ejemplo PY, AR o ES.',
      );
      return;
    }

    await _execute(() async {
      await _settingsRepository.save(
        AppSettings(
          languageCode: _languageCode,
          countryCode: country,
          unitSystem: _unitSystem,
        ),
      );
      _country.text = country;
      NutriI18n.setLanguage(_languageCode);
      widget.onSettingsChanged();
      _message(_t('Configuración guardada.'));
    });
  }

  Future<String?> _askNewPassword() async {
    final password = TextEditingController();
    final confirmation = TextEditingController();
    bool obscure = true;

    final result = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(_copyText('Protegé tu copia', 'Proteja sua cópia', 'Protect your backup')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: password,
                obscureText: obscure,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: _copyText('Contraseña de la copia', 'Senha da cópia', 'Backup password'),
                  helperText: _t(
                    'La contraseña debe tener al menos 8 caracteres.',
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: confirmation,
                obscureText: obscure,
                decoration: InputDecoration(
                  labelText: _t('Confirmar contraseña'),
                  suffixIcon: IconButton(
                    tooltip: obscure ? 'Show' : 'Hide',
                    onPressed: () => setDialogState(() => obscure = !obscure),
                    icon: Icon(
                      obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(_t('Cancelar')),
            ),
            FilledButton(
              onPressed: () {
                if (password.text.trim().length < 8) {
                  _message(
                    _t('La contraseña debe tener al menos 8 caracteres.'),
                  );
                  return;
                }
                if (password.text.trim() != confirmation.text.trim()) {
                  _message(_t('Las contraseñas no coinciden.'));
                  return;
                }
                Navigator.pop(context, password.text.trim());
              },
              child: Text(_t('Guardar')),
            ),
          ],
        ),
      ),
    );

    password.dispose();
    confirmation.dispose();
    return result;
  }

  Future<String?> _askExistingPassword() async {
    final password = TextEditingController();
    bool obscure = true;

    final result = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(_copyText('Restaurar copia', 'Restaurar cópia', 'Restore backup')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_copyText('Usá la contraseña que elegiste al guardar esta copia.', 'Use a senha escolhida ao salvar a cópia.', 'Use the password you chose when saving this backup.')),
              const SizedBox(height: 12),
              TextField(
                controller: password,
                obscureText: obscure,
                autofocus: true,
                onSubmitted: (_) {
                  if (password.text.trim().isNotEmpty) {
                    Navigator.pop(context, password.text.trim());
                  }
                },
                decoration: InputDecoration(
                  labelText: _copyText('Contraseña de la copia', 'Senha da cópia', 'Backup password'),
                  suffixIcon: IconButton(
                    onPressed: () => setDialogState(() => obscure = !obscure),
                    icon: Icon(
                      obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(_t('Cancelar')),
            ),
            FilledButton(
              onPressed: () {
                if (password.text.trim().isNotEmpty) {
                  Navigator.pop(context, password.text.trim());
                }
              },
              child: Text(_t('Desbloquear')),
            ),
          ],
        ),
      ),
    );

    password.dispose();
    return result;
  }

  Future<void> _exportBackup() async {
    // Keep the operation exclusive from password entry through download. All
    // new exports must be encrypted, even if a future UI changes its switch.
    await _execute(() async {
      final password = await _askNewPassword();
      if (password == null || !mounted) return;

      final snapshot = await _backupService.exportBackup();
      final bytes = await _backupService.encryptBackup(snapshot, password);

      final now = DateTime.now();
      final fileName =
          'nutrikuaa_backup_${now.year}${_two(now.month)}${_two(now.day)}_'
          '${_two(now.hour)}${_two(now.minute)}_secure.nutrikuaa';

      await saveNutrikuaaBackup(bytes, suggestedName: fileName);
      await BackupReminder.refresh(exported: true);
      if (mounted) _message(_copyText('Copia creada. Verificá que el archivo se haya guardado.', 'Cópia criada. Confira se o arquivo foi salvo.', 'Backup created. Check that the file was saved.'));
    }, failureMessage: _t('No se pudo generar el respaldo cifrado.'));
  }

  Future<void> _restoreBackup() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    bool restoreStarted = false;

    try {
      var bytes = await pickNutrikuaaBackup();
      if (bytes == null || !mounted) return;

      if (_backupService.isEncrypted(bytes)) {
        final password = await _askExistingPassword();
        if (password == null || !mounted) return;
        try {
          bytes = await _backupService.decryptBackup(bytes, password);
        } catch (_) {
          // Do not expose exceptions, password material or backup contents.
          // No local write has occurred at this stage.
          if (mounted) {
            setState(() => _error = _t(
              'No se pudo desbloquear el respaldo. Verifica la contraseña o el archivo. No se modificaron tus datos.',
            ));
          }
          return;
        }
      }

      final summary = await _backupService.inspect(bytes, access: widget.access);
      if (!mounted) return;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(_copyText('Restaurar copia', 'Restaurar cópia', 'Restore backup')),
          content: Text(_restoreSummary(summary)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(_t('Cancelar')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(_t('Restaurar')),
            ),
          ],
        ),
      );

      if (confirmed != true || !mounted) return;

      restoreStarted = true;
      final restored = await _backupService.restoreBackup(bytes, access: widget.access);
      await _loadSettings();
      final settings = await _settingsRepository.load();
      if (!mounted) return;
      NutriI18n.setLanguage(settings.languageCode);
      widget.onDataRestored();
      _message(_restoredMessage(restored));
    } on BackupPatientLimit catch (e) {
      if (mounted) {
        setState(() => _error = 'La copia tiene ${e.active} pacientes activos. Gratis admite ${e.limit}. '
            'Tus datos siguen intactos. Conservá la copia. Archivá pacientes en el espacio original y exportá otra copia, o restaurá en un espacio Premium.');
      }
    } catch (_) {
      if (mounted) {
        // If the transaction / post-restore refresh already started, do not
        // falsely promise that the original data remains unchanged.
        setState(() => _error = _t(restoreStarted
            ? 'No se pudo completar la restauración. Comprueba tus datos antes de volver a intentarlo.'
            : 'No se pudo comprobar el respaldo. No se modificaron tus datos.'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _restoreSummary(BackupResult summary) {
    if (NutriI18n.languageCode == 'en') {
      return 'The file contains:\n\n'
          '• ${summary.patientCount} patient(s)\n'
          '• ${summary.planCount} plan(s)\n'
          '• ${summary.recipeCount} recipe(s)\n'
          '• ${summary.foodCount} local food(s)/snapshots\n\n'
          'Restoring will replace the current local Nutrikuaa Nutri data '
          'on this device/browser.';
    }
    if (NutriI18n.languageCode == 'pt') {
      return 'O arquivo contém:\n\n'
          '• ${summary.patientCount} paciente(s)\n'
          '• ${summary.planCount} plano(s)\n'
          '• ${summary.recipeCount} receita(s)\n'
          '• ${summary.foodCount} alimento(s) local(is)/snapshots\n\n'
          'A restauração substituirá os dados locais atuais do Nutrikuaa Nutri '
          'neste dispositivo/navegador.';
    }
    return 'El archivo contiene:\n\n'
        '• ${summary.patientCount} paciente(s)\n'
        '• ${summary.planCount} plan(es)\n'
        '• ${summary.recipeCount} receta(s)\n'
        '• ${summary.foodCount} alimento(s) locales/snapshots\n\n'
        'La restauración reemplazará los datos locales actuales de '
        'Nutrikuaa Nutri en este dispositivo/navegador.';
  }

  String _restoredMessage(BackupResult restored) {
    if (NutriI18n.languageCode == 'en') {
      return 'Backup restored: ${restored.patientCount} patient(s), '
          '${restored.planCount} plan(s).';
    }
    if (NutriI18n.languageCode == 'pt') {
      return 'Backup restaurado: ${restored.patientCount} paciente(s), '
          '${restored.planCount} plano(s).';
    }
    return 'Copia restaurada: ${restored.patientCount} paciente(s), '
        '${restored.planCount} plan(es).';
  }

  Future<void> _execute(Future<void> Function() action, {String? failureMessage}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => _error = failureMessage ?? error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  String _two(int value) => value.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _t('Configuración'),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 18),
            child: Center(child: Text(NutriBuildInfo.displayLabel)),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 48),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.onSignOut != null)
                        Align(
                          alignment: Alignment.centerRight,
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.lock_outline),
                            label: Text(switch (NutriI18n.languageCode) {
                              'en' => 'Sign out',
                              'pt' => 'Encerrar sessão',
                              _ => 'Cerrar sesión',
                            }),
                            onPressed: _busy ? null : widget.onSignOut,
                          ),
                        ),
                      if (widget.showBackupsFirst) ...[
                        _backupCard(),
                        const SizedBox(height: 14),
                      ],
                      LicenseSettingsCard(
                        access: widget.access,
                        onAccessChanged: widget.onAccessChanged,
                      ),
                      const SizedBox(height: 14),
                      _regionalCard(),
                      if (!widget.showBackupsFirst) ...[
                        const SizedBox(height: 14),
                        _backupCard(),
                      ],
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            _error!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  Widget _regionalCard() {
    final description = NutriI18n.languageCode == 'en'
        ? 'These preferences are stored locally and apply across the professional interface and PDF documents.'
        : NutriI18n.languageCode == 'pt'
        ? 'Estas preferências são armazenadas localmente e se aplicam à interface profissional e aos documentos PDF.'
        : 'Estas preferencias se guardan localmente y se aplican a la interfaz profesional y a los documentos PDF.';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _t('Región y unidades'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(description),
            ValueListenableBuilder<bool>(
              valueListenable: BackupReminder.due,
              builder: (_, due, child) => due
                  ? const ListTile(leading: Icon(Icons.backup_outlined),
                      title: Text('Creá tu respaldo semanal y verificá que se haya descargado.'))
                  : const SizedBox.shrink(),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              value: _languageCode,
              decoration: InputDecoration(labelText: _t('Idioma')),
              items: const [
                DropdownMenuItem(value: 'es', child: Text('Español')),
                DropdownMenuItem(value: 'en', child: Text('English')),
                DropdownMenuItem(value: 'pt', child: Text('Português')),
              ],
              onChanged: _busy
                  ? null
                  : (value) {
                      if (value != null) {
                        setState(() => _languageCode = value);
                      }
                    },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _country,
              textCapitalization: TextCapitalization.characters,
              maxLength: 2,
              decoration: InputDecoration(
                labelText: _t('País (código ISO)'),
                hintText: 'PY',
                helperText: 'PY, AR, BR, ES, US, MX, GB…',
              ),
            ),
            const SizedBox(height: 4),
            DropdownButtonFormField<UnitSystem>(
              value: _unitSystem,
              decoration: InputDecoration(labelText: _t('Sistema de unidades')),
              items: [
                DropdownMenuItem(
                  value: UnitSystem.metric,
                  child: Text(_t('Métrico (g, kg, cm)')),
                ),
                DropdownMenuItem(
                  value: UnitSystem.imperial,
                  child: Text(_t('Imperial (oz, lb, in)')),
                ),
              ],
              onChanged: _busy
                  ? null
                  : (value) {
                      if (value != null) {
                        setState(() => _unitSystem = value);
                      }
                    },
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: _busy ? null : _saveSettings,
                icon: const Icon(Icons.save_outlined),
                label: Text(_t('Guardar configuración')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _backupCard() {

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _copyText('Mis copias de seguridad', 'Minhas cópias de segurança', 'My backups'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(_copyText(
              'Tus datos se guardan acá. Guardá una copia cifrada fuera del equipo y conservá su contraseña por separado. Nutri no puede recuperarla.',
              'Os dados ficam aqui. Guarde uma cópia criptografada fora do dispositivo e a senha separadamente. O Nutri não pode recuperá-la.',
              'Your data stays here. Keep an encrypted backup off this device and its password separately. Nutri cannot recover it.',
            )),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(_copyText('¿Cómo cambio de equipo?', 'Como trocar de dispositivo?', 'How do I switch devices?')),
              children: [
                Text(_copyText(
                  '1. Guardá tu copia .nutrikuaa y pasala al otro equipo.\n'
                  '2. Abrí Nutri allí. Si la copia tiene más de 3 pacientes activos, activá Premium antes de restaurar.\n'
                  '3. En Configuración, elegí Restaurar copia e ingresá la contraseña de la copia. Verificá tus pacientes y planes antes de borrar el original.\n\n'
                  'Los cambios no se sincronizan. Restaurar reemplaza los datos de destino. Si ya hay datos, guardá otra copia primero.',
                  '1. Salve e transfira a cópia .nutrikuaa.\n2. Abra o Nutri no destino. Com mais de 3 pacientes ativos, ative o Premium antes de restaurar.\n3. Em Configurações, restaure a cópia com a senha dela. Confira os pacientes e planos antes de apagar o original.\n\nNão há sincronização. A restauração substitui os dados locais. Salve uma cópia deles antes.',
                  '1. Save and transfer the .nutrikuaa backup.\n2. Open Nutri on the other device. For more than 3 active patients, activate Premium there first.\n3. In Settings, restore the file using its backup password. Check patients and plans before removing the original.\n\nThere is no automatic sync. Restoring replaces destination data. Back it up first.',
                )),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                FilledButton.icon(
                  onPressed: _busy ? null : _exportBackup,
                  icon: const Icon(Icons.lock_outline),
                  label: Text(_copyText('Guardar copia', 'Salvar cópia', 'Save backup')),
                ),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _restoreBackup,
                  icon: const Icon(Icons.restore_outlined),
                  label: Text(_copyText('Restaurar copia', 'Restaurar cópia', 'Restore backup')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
