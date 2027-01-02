import '../config/app_build_info.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../application/commercial_access.dart';
import '../licensing/license_activation_service.dart';
import '../licensing/license_models.dart';
import '../licensing/nutri_license_config.dart';

class LicenseSettingsCard extends StatefulWidget {
  final CommercialAccess access;
  final ValueChanged<CommercialAccess>? onAccessChanged;

  const LicenseSettingsCard({
    super.key,
    required this.access,
    this.onAccessChanged,
  });

  @override
  State<LicenseSettingsCard> createState() => _LicenseSettingsCardState();
}

class _LicenseSettingsCardState extends State<LicenseSettingsCard> {
  final LicenseActivationService _service = LicenseActivationService();

  bool _busy = false;
  String? _error;

  Future<String?> _promptLicenseKey(String title) async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          decoration: const InputDecoration(
            labelText: 'Clave de licencia',
            hintText: 'Pega la clave entregada por Dodo Payments',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
    controller.dispose();
    return value?.trim();
  }

  Future<void> _activate() async {
    if (!NutriLicenseConfig.isActivationConfigured) {
      _message('La activación no está configurada en esta compilación.');
      return;
    }
    final key = await _promptLicenseKey('Activar Nutrikuaa Nutri Premium');
    if (key == null || key.isEmpty) return;

    await _execute(() async {
      await _service.activate(key);
      widget.onAccessChanged?.call(const CommercialAccess.premium());
      _message('Premium activado. El permiso firmado queda disponible offline.');
    });
  }

  Future<void> _validate() async {
    final key = await _promptLicenseKey('Validar licencia Premium');
    if (key == null || key.isEmpty) return;

    await _execute(() async {
      final valid = await _service.validate(key);
      widget.onAccessChanged?.call(
        valid
            ? const CommercialAccess.premium()
            : const CommercialAccess.free(),
      );
      _message(
        valid
            ? 'La licencia sigue siendo válida.'
            : 'La licencia ya no es válida. Tus datos locales no fueron eliminados.',
      );
    });
  }

  Future<void> _deactivate() async {
    final key = await _promptLicenseKey('Desactivar esta instalación');
    if (key == null || key.isEmpty || !mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Desactivar Premium'),
        content: const Text(
          'Se liberará esta activación. Tus pacientes, planes y backups '
          'permanecerán intactos en el dispositivo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Desactivar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await _execute(() async {
      await _service.deactivate(key);
      widget.onAccessChanged?.call(const CommercialAccess.free());
      _message('Esta instalación fue desactivada.');
    });
  }

  Future<void> _openCheckout() async {
    final rawUrl = NutriLicenseConfig.checkoutUrl.trim();
    if (rawUrl.isEmpty) {
      _message('El checkout todavía no está configurado en esta compilación.');
      return;
    }
    if (NutriLicenseConfig.environment == LicensingEnvironment.live &&
        !NutriLicenseConfig.allowLiveEnvironment) {
      _message('Los pagos reales continúan bloqueados.');
      return;
    }

    final uri = Uri.tryParse(rawUrl);
    if (uri == null || !NutriLicenseConfig.isSecureEndpoint(rawUrl)) {
      _message('El enlace de compra configurado no es válido.');
      return;
    }
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      _message('No se pudo abrir el checkout.');
    }
  }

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

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(value)));
  }

  @override
  Widget build(BuildContext context) {
    if (NutriBuildInfo.premiumPreview) {
      return const Card(child: ListTile(
        leading: Icon(Icons.workspace_premium_outlined),
        title: Text('Premium de prueba'),
        subtitle: Text('Pacientes ilimitados y PDF personalizado. No se ha activado una licencia ni se realizarán cobros.'),
      ));
    }
    final premium = widget.access.isPremium;
    final activationReady = NutriLicenseConfig.isActivationConfigured;
    final canBuy = !premium && NutriLicenseConfig.checkoutUrl.isNotEmpty;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Licencia',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                ),
                Chip(
                  avatar: Icon(
                    premium
                        ? Icons.verified_outlined
                        : Icons.workspace_premium_outlined,
                    size: 18,
                  ),
                  label: Text(premium ? 'Premium' : 'Gratis'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              premium
                  ? 'Premium activo. Podés trabajar sin conexión en este perfil.'
                  : 'Gratis hasta 3 pacientes activos. Con Premium podés gestionar '
                    'pacientes ilimitados y personalizar tus planes en PDF.',
            ),
            if (NutriLicenseConfig.localPilot)
              const Text('Piloto privado · Solo datos ficticios. Desactivá esta instalación al terminar.'),
            if (canBuy) ...[
              const SizedBox(height: 8),
              const Text('Una licencia, hasta 3 activaciones. Elegí dónde trabajás habitualmente. '
                  'Activar en dos navegadores del mismo equipo usa dos activaciones. '
                  'Recibirás la clave por correo.'),
              if (NutriLicenseConfig.isLoopbackQa)
                const Text('Modo de prueba · Sin cobros reales.'),
            ] else if (!premium && !activationReady)
              const Text('Esta demo permite probar la versión gratuita.'),
            if (premium && activationReady)
              const Text('Para cambiar de equipo, primero guardá una copia. '
                  'Desactivar instalación libera un lugar y conserva tus datos aquí. '
                  'La copia no transfiere la licencia.'),
            if (_error != null) ...[
              const SizedBox(height: 8),
              SelectableText(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                if (canBuy)
                  FilledButton.icon(
                    onPressed: _busy ? null : _openCheckout,
                    icon: const Icon(Icons.shopping_cart_outlined),
                    label: const Text('Comprar Premium — USD 39,90'),
                  ),
                if (!premium && activationReady)
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _activate,
                    icon: const Icon(Icons.key_outlined),
                    label: const Text('Ya tengo una clave · Activar Premium'),
                  ),
                if (premium && activationReady)
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _validate,
                    icon: const Icon(Icons.verified_user_outlined),
                    label: const Text('Validar licencia'),
                  ),
                if (premium && activationReady)
                  TextButton.icon(
                    onPressed: _busy ? null : _deactivate,
                    icon: const Icon(Icons.link_off_outlined),
                    label: const Text('Desactivar instalación'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
