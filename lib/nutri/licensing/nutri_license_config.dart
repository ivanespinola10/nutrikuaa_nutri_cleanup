import 'license_models.dart';

class NutriLicenseConfig {
  NutriLicenseConfig._();

  static const String productId = String.fromEnvironment(
    'NUTRI_DODO_PRODUCT_ID',
  );

  static const String checkoutUrl = String.fromEnvironment(
    'NUTRI_DODO_CHECKOUT_URL',
  );

  static const String licenseServiceUrl = String.fromEnvironment(
    'NUTRI_LICENSE_SERVICE_URL',
  );

  static const String licensePublicKeyBase64 = String.fromEnvironment(
    'NUTRI_LICENSE_PUBLIC_KEY_BASE64',
  );

  static const String environmentName = String.fromEnvironment(
    'NUTRI_DODO_ENVIRONMENT',
    defaultValue: 'test',
  );

  static const bool allowLiveEnvironment = bool.fromEnvironment(
    'NUTRI_ALLOW_LIVE_DODO',
    defaultValue: false,
  );

  static const LicenseProductConfig product = LicenseProductConfig(
    productId: productId,
    productName: 'Nutrikuaa Nutri',
    priceUsd: 30,
    maxActivations: 3,
  );

  static bool get isActivationConfigured =>
      productId.trim().isNotEmpty &&
      isSecureEndpoint(licenseServiceUrl) &&
      licensePublicKeyBase64.trim().isNotEmpty &&
      (environment == LicensingEnvironment.test || allowLiveEnvironment);

  static bool isSecureEndpoint(String value) {
    final uri = Uri.tryParse(value.trim());
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty &&
        uri.userInfo.isEmpty;
  }

  static LicensingEnvironment get environment {
    switch (environmentName.trim().toLowerCase()) {
      case 'live':
      case 'production':
        return LicensingEnvironment.live;
      case 'test':
      case 'sandbox':
        return LicensingEnvironment.test;
      default:
        throw StateError(
          'Unsupported NUTRI_DODO_ENVIRONMENT: $environmentName',
        );
    }
  }

  static Uri get dodoBaseUri {
    final selected = environment;
    if (selected == LicensingEnvironment.live && !allowLiveEnvironment) {
      throw StateError(
        'Live Dodo environment is disabled. '
        'Set NUTRI_ALLOW_LIVE_DODO=true only after commercial approval.',
      );
    }

    return Uri.parse(
      selected == LicensingEnvironment.live
          ? 'https://live.dodopayments.com'
          : 'https://test.dodopayments.com',
    );
  }
}
