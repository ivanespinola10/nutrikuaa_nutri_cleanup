import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../application/commercial_access.dart';
import '../application/commercial_consent_store.dart';
import '../application/commercial_policy.dart';
import '../config/app_build_info.dart';
import '../licensing/license_activation_service.dart';
import '../licensing/license_models.dart';
import '../licensing/nutri_license_config.dart';
import '../licensing/signed_entitlement_store.dart';
import 'nutri_main_shell.dart';

class LocalAccessGate extends StatefulWidget {
  const LocalAccessGate({super.key, this.onSignOut});
  final Future<void> Function()? onSignOut;

  @override
  State<LocalAccessGate> createState() => _LocalAccessGateState();
}

class _LocalAccessGateState extends State<LocalAccessGate> {
  final CommercialConsentStore _consentStore = CommercialConsentStore();
  late final SignedEntitlementStore _entitlementStore;
  late final LicenseActivationService _licenseService;

  bool _loading = true;
  bool _accepted = false;
  bool _licensingBusy = false;
  int _initialWorkspaceIndex = 0;
  CommercialAccess _access = const CommercialAccess.free();

  @override
  void initState() {
    super.initState();
    _entitlementStore = SignedEntitlementStore();
    _licenseService = LicenseActivationService(
      entitlementStore: _entitlementStore,
    );
    _loadLocalState();
  }

  Future<void> _loadLocalState() async {
    final accepted = await _consentStore.hasAcceptedCurrentPolicy();
    final entitlement = await _entitlementStore.loadVerified();
    if (!mounted) return;
    setState(() {
      _accepted = accepted;
      _access = entitlement == null
          ? const CommercialAccess.free()
          : const CommercialAccess.premium();
      _loading = false;
    });
  }

  Future<void> _acceptAndOpen({int initialWorkspaceIndex = 0}) async {
    final accepted = await _confirmPolicy();
    if (!accepted) return;

    await _consentStore.acceptCurrentPolicy();
    if (!mounted) return;
    setState(() {
      _accepted = true;
      _initialWorkspaceIndex = initialWorkspaceIndex;
    });
  }

  Future<bool> _confirmPolicy() async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(CommercialPolicy.title),
        content: const SizedBox(
          width: 680,
          child: SingleChildScrollView(
            child: SelectableText(
              '${CommercialPolicy.privacy}\n\n${CommercialPolicy.terms}',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Aceptar y continuar'),
          ),
        ],
      ),
    );
    return accepted == true;
  }

  Future<void> _openCheckout() async {
    final rawUrl = NutriLicenseConfig.checkoutUrl.trim();
    if (rawUrl.isEmpty) {
      _message(
        'La compra Premium todavía no está habilitada en esta compilación.',
      );
      return;
    }

    if (NutriLicenseConfig.environment == LicensingEnvironment.live &&
        !NutriLicenseConfig.allowLiveEnvironment) {
      _message(
        'Los pagos reales están bloqueados hasta completar la aprobación comercial.',
      );
      return;
    }

    final uri = Uri.tryParse(rawUrl);
    if (uri == null || !NutriLicenseConfig.isSecureEndpoint(rawUrl)) {
      _message('El enlace de compra configurado no es válido.');
      return;
    }

    if (!await _confirmPolicy() || !mounted) return;
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      _message('No se pudo abrir el checkout.');
    }
  }

  Future<void> _activateExistingLicense() async {
    if (!NutriLicenseConfig.isActivationConfigured) {
      _message(
        'La activación Premium todavía no está configurada en esta compilación.',
      );
      return;
    }

    final policyAccepted = await _confirmPolicy();
    if (!policyAccepted || !mounted) return;

    final controller = TextEditingController();
    final licenseKey = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Activar Premium'),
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
            child: const Text('Activar'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (licenseKey == null || licenseKey.trim().isEmpty || !mounted) return;

    setState(() => _licensingBusy = true);
    try {
      await _licenseService.activate(licenseKey);
      await _consentStore.acceptCurrentPolicy();
      if (!mounted) return;
      setState(() {
        _access = const CommercialAccess.premium();
        _accepted = true;
      });
    } catch (error) {
      if (mounted) _message('No se pudo activar Premium: $error');
    } finally {
      if (mounted) setState(() => _licensingBusy = false);
    }
  }

  void _handleAccessChanged(CommercialAccess access) {
    if (!mounted) return;
    setState(() => _access = access);
  }

  void _showPolicy() {
    showDialog<void>(
      context: context,
      builder: (context) => const AlertDialog(
        title: Text(CommercialPolicy.title),
        content: SizedBox(
          width: 680,
          child: SingleChildScrollView(
            child: SelectableText(
              '${CommercialPolicy.privacy}\n\n${CommercialPolicy.terms}',
            ),
          ),
        ),
      ),
    );
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(value)),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_accepted) {
      return NutriMainShell(
        onSignOut: widget.onSignOut,
        initialIndex: _initialWorkspaceIndex,
        access: NutriBuildInfo.premiumPreview ? const CommercialAccess.premium() : _access,
        onAccessChanged: _handleAccessChanged,
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(30),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(
                        Icons.eco_outlined,
                        size: 54,
                        color: Color(0xFF176B57),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Nutrikuaa Nutri',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Volvé a abrir Nutri en este mismo navegador para encontrar tus pacientes. Si cambiás de equipo, llevá una copia de seguridad.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                      const SizedBox(height: 24),
                      if (!NutriBuildInfo.isProduction) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .secondaryContainer,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            'Versión de prueba: utiliza únicamente pacientes ficticios.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(height: 18),
                      ],
                      FilledButton.icon(
                        onPressed: _licensingBusy ? null : () => _acceptAndOpen(),
                        icon: const Icon(Icons.arrow_forward),
                        label: Text(NutriBuildInfo.premiumPreview ? 'Probar Premium' : (_access.isPremium ? 'Continuar con Premium' : 'Empezar gratis')),
                      ),
                      const SizedBox(height: 10),
                      if (!NutriBuildInfo.premiumPreview &&
                          NutriLicenseConfig.checkoutUrl.isNotEmpty &&
                          !_access.isPremium) ...[
                        OutlinedButton.icon(
                          onPressed: _licensingBusy ? null : _openCheckout,
                          icon: const Icon(Icons.workspace_premium_outlined),
                          label: const Text('Comprar Premium — USD 39,90'),
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (!NutriBuildInfo.premiumPreview &&
                          NutriLicenseConfig.isActivationConfigured &&
                          !_access.isPremium) ...[
                        OutlinedButton(
                          onPressed:
                              _licensingBusy ? null : _activateExistingLicense,
                          child: Text(
                            _licensingBusy
                                ? 'Activando…'
                                : 'Ya tengo una licencia',
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      TextButton.icon(
                        onPressed: _licensingBusy ? null : () =>
                            _acceptAndOpen(initialWorkspaceIndex: 5),
                        icon: const Icon(Icons.restore_outlined),
                        label: const Text('Ya tengo una copia de Nutri'),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 6,
                        children: [
                          TextButton(
                            onPressed: _showPolicy,
                            child: const Text('Política de privacidad'),
                          ),
                          TextButton(
                            onPressed: _showPolicy,
                            child: const Text('Términos y condiciones'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Sin suscripción · Sin publicidad · Datos locales',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
