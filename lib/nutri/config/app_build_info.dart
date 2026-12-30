import 'package:flutter/foundation.dart' show kIsWeb;

class NutriBuildInfo {
  NutriBuildInfo._();

  static const version = '1.0.0';
  static const stage = 'RC';
  // Only the verified web vault supports releases. Authentication and OPFS
  // checks still run on every open. Native, debug fixtures and pilots stay RC.
  static const clinicalStorageEncrypted = kIsWeb &&
      bool.fromEnvironment('NUTRI_VAULT_VERIFIED') &&
      !bool.fromEnvironment('NUTRI_CLINICAL_QA_LOGS') &&
      !bool.fromEnvironment('NUTRI_PREMIUM_PREVIEW') &&
      !bool.fromEnvironment('NUTRI_LIVE_PILOT') &&
      !bool.fromEnvironment('NUTRI_DODO_LOOPBACK_QA');
  static const isProduction = clinicalStorageEncrypted &&
      bool.fromEnvironment('NUTRI_PRODUCTION', defaultValue: false);

  // Private functional fixture. Never persist a simulated entitlement.
  static const previewRequested = bool.fromEnvironment('NUTRI_PREMIUM_PREVIEW');
  static bool get premiumPreview =>
      previewRequested &&
      !const bool.fromEnvironment('NUTRI_PRODUCTION') &&
      !const bool.fromEnvironment('NUTRI_ALLOW_LIVE_DODO') &&
      const String.fromEnvironment('NUTRI_LICENSE_SERVICE_URL') == '' &&
      const String.fromEnvironment('NUTRI_DODO_CHECKOUT_URL') == '' &&
      (Uri.base.origin == 'http://127.0.0.1:18764' ||
          Uri.base.origin == 'https://nutrikuaa-nutri-ipad-qa-ivm.espinolaivan10.chatgpt.site');

  static const displayLabel = isProduction ? version : '$stage · $version';
}
