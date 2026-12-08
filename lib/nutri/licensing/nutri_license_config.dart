import 'license_models.dart';

class NutriLicenseConfig {
  NutriLicenseConfig._();

  static const String productId = String.fromEnvironment(
    'NUTRI_DODO_PRODUCT_ID',
  );

  static const String checkoutUrl = String.fromEnvironment(
    'NUTRI_DODO_CHECKOUT_URL',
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
