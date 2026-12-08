import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../application/commercial_consent_store.dart';
import '../application/commercial_policy.dart';
import '../config/app_build_info.dart';
import '../licensing/license_models.dart';
import '../licensing/nutri_license_config.dart';
import 'nutri_main_shell.dart';

class LocalAccessGate extends StatefulWidget {
  const LocalAccessGate({super.key});

  @override
  State<LocalAccessGate> createState() => _LocalAccessGateState();
}

class _LocalAccessGateState extends State<LocalAccessGate> {
  final CommercialConsentStore _consentStore = CommercialConsentStore();

  bool _loading = true;
  bool _accepted = false;
  int _initialWorkspaceIndex = 0;

  @override
  void initState() {
    super.initState();
    _loadConsent();
  }

  Future<void> _loadConsent() async {
    final accepted = await _consentStore.hasAcceptedCurrentPolicy();
    if (!mounted) return;
    setState(() {
      _accepted = accepted;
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
    if (uri == null || !uri.hasScheme) {
      _message('El enlace de compra configurado no es válido.');
      return;
    }

    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      _message('No se pudo abrir el checkout.');
    }
  }

  void _showLicensePending() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Activación Premium'),
        content: const Text(
          'La activación con clave se está integrando con persistencia local '
          'segura. Esta compilación no guardará claves ni habilitará Premium '
          'hasta completar esa protección.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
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
      return NutriMainShell(initialIndex: _initialWorkspaceIndex);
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
                        'Planificación nutricional local-first',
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
                        onPressed: () => _acceptAndOpen(),
                        icon: const Icon(Icons.arrow_forward),
                        label: const Text('Empezar gratis'),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: _openCheckout,
                        icon: const Icon(Icons.workspace_premium_outlined),
                        label: const Text('Comprar Premium — USD 30'),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton(
                        onPressed: _showLicensePending,
                        child: const Text('Ya tengo una licencia'),
                      ),
                      const SizedBox(height: 10),
                      TextButton.icon(
                        onPressed: () =>
                            _acceptAndOpen(initialWorkspaceIndex: 5),
                        icon: const Icon(Icons.restore_outlined),
                        label: const Text('Importar respaldo existente'),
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
