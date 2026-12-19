import 'package:shared_preferences/shared_preferences.dart';

import 'installation_identity_store.dart';
import 'license_entitlement.dart';
import 'nutri_license_config.dart';

class SignedEntitlementStore {
  static const String _tokenKey = 'nutri_signed_entitlement_v1';

  final InstallationIdentityStore identityStore;

  SignedEntitlementStore({InstallationIdentityStore? identityStore})
      : identityStore = identityStore ?? const InstallationIdentityStore();

  LicenseEntitlementVerifier get _verifier => const LicenseEntitlementVerifier(
        expectedProductId: NutriLicenseConfig.productId,
        publicKeyBase64: NutriLicenseConfig.licensePublicKeyBase64,
      );

  Future<LicenseEntitlement?> loadVerified() async {
    if (!_verifier.isConfigured) return null;

    final preferences = await SharedPreferences.getInstance();
    final token = preferences.getString(_tokenKey)?.trim();
    if (token == null || token.isEmpty) return null;

    final installationId = await identityStore.getOrCreate();
    try {
      return await _verifier.verify(
        token: token,
        installationId: installationId,
      );
    } on FormatException {
      await preferences.remove(_tokenKey);
      return null;
    }
  }

  Future<LicenseEntitlement> saveVerified(String token) async {
    final installationId = await identityStore.getOrCreate();
    final entitlement = await _verifier.verify(
      token: token,
      installationId: installationId,
    );
    final preferences = await SharedPreferences.getInstance();
    if (!await preferences.setString(_tokenKey, token)) {
      throw StateError('Could not persist the verified entitlement.');
    }
    return entitlement;
  }

  Future<void> clear() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_tokenKey);
  }
}
