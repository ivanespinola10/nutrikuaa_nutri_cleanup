import 'license_models.dart';

class NutriLicenseConfig {
  NutriLicenseConfig._();

  static const String productId = String.fromEnvironment(
    'NUTRI_DODO_PRODUCT_ID',
  );

  static const String _checkoutUrl = String.fromEnvironment(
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
    priceUsd: 39.90,
    maxActivations: 3,
  );

  // Only an explicitly compiled local Dodo TEST build may use HTTP.
  static const bool loopbackQaRequested =
      bool.fromEnvironment('NUTRI_DODO_LOOPBACK_QA');
  static const String qaServiceUrl =
      'http://127.0.0.1:5001/demo-nutri-dodo/us-central1/nutriLicense';
  static const String qaProductId = 'pdt_0NuwT0xNsZkAGtbRvBZPU';
  static const String qaCheckoutUrl =
      'https://test.checkout.dodopayments.com/buy/pdt_0NuwT0xNsZkAGtbRvBZPU?quantity=1';

  static bool get isLoopbackQa =>
      loopbackQaRequested &&
      !const bool.fromEnvironment('NUTRI_PRODUCTION') &&
      !allowLiveEnvironment &&
      environment == LicensingEnvironment.test &&
      Uri.base.scheme == 'http' &&
      Uri.base.host == '127.0.0.1' &&
      Uri.base.port == 18765 &&
      productId == qaProductId &&
      licenseServiceUrl == qaServiceUrl &&
      _checkoutUrl == qaCheckoutUrl;

  static String get checkoutUrl =>
      loopbackQaRequested && !isLoopbackQa ? '' : _checkoutUrl;

  static bool get isActivationConfigured =>
      productId.trim().isNotEmpty &&
      licensePublicKeyBase64.trim().isNotEmpty &&
      (loopbackQaRequested
          ? isLoopbackQa
          : isSecureEndpoint(licenseServiceUrl) &&
              (environment == LicensingEnvironment.test || allowLiveEnvironment));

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
