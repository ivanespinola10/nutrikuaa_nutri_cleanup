import 'dart:convert';

import 'package:http/http.dart' as http;

import 'installation_identity_store.dart';
import 'license_entitlement.dart';
import 'nutri_license_config.dart';
import 'signed_entitlement_store.dart';

class LicenseActivationService {
  final http.Client client;
  final InstallationIdentityStore identityStore;
  final SignedEntitlementStore entitlementStore;

  LicenseActivationService({
    http.Client? client,
    InstallationIdentityStore? identityStore,
    SignedEntitlementStore? entitlementStore,
  })  : client = client ?? http.Client(),
        identityStore = identityStore ?? const InstallationIdentityStore(),
        entitlementStore = entitlementStore ?? SignedEntitlementStore();

  Future<LicenseEntitlement> activate(String licenseKey) async {
    final json = await _request('activate', licenseKey);
    final token = json['token'];
    if (token is! String || token.trim().isEmpty) {
      throw const FormatException(
        'License service did not return an entitlement.',
      );
    }
    return entitlementStore.saveVerified(token);
  }

  Future<bool> validate(String licenseKey) async {
    final json = await _request('validate', licenseKey);
    if (json['valid'] is! bool) {
      throw const FormatException('License service did not confirm validity.');
    }
    final valid = json['valid'] == true;
    if (!valid) {
      await entitlementStore.clear();
      return false;
    }

    final token = json['token'];
    if (token is! String || token.trim().isEmpty) {
      throw const FormatException('License service did not return a signed entitlement.');
    }
    await entitlementStore.saveVerified(token);
    return true;
  }

  Future<void> deactivate(String licenseKey) async {
    final json = await _request('deactivate', licenseKey);
    if (json['deactivated'] != true) {
      throw const FormatException(
        'License service did not confirm deactivation.',
      );
    }
    await entitlementStore.clear();
  }

  Future<Map<String, dynamic>> _request(
    String action,
    String licenseKey,
  ) async {
    if (!NutriLicenseConfig.isActivationConfigured) {
      throw StateError(
        'Premium activation is not configured in this build.',
      );
    }

    final normalizedKey = licenseKey.trim();
    if (normalizedKey.length < 4) {
      throw ArgumentError('Enter a valid license key.');
    }

    final installationId = await identityStore.getOrCreate();
    final response = await client
        .post(
          Uri.parse(NutriLicenseConfig.licenseServiceUrl),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'action': action,
            'license_key': normalizedKey,
            'installation_id': installationId,
          }),
        )
        .timeout(const Duration(seconds: 20));

    Map<String, dynamic> json;
    try {
      final decoded = jsonDecode(response.body);
      json = decoded is Map<String, dynamic>
          ? decoded
          : Map<String, dynamic>.from(decoded as Map);
    } catch (_) {
      throw StateError(
        'License service returned an unreadable response (${response.statusCode}).',
      );
    }

    if (response.statusCode != 200) {
      final code = json['code']?.toString() ?? 'HTTP_${response.statusCode}';
      final message =
          json['message']?.toString() ?? 'License service rejected the request.';
      throw StateError('$code: $message');
    }

    return json;
  }
}
