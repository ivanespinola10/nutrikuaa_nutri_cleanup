enum LicensingEnvironment { test, live }

class LicenseProductConfig {
  final String productId;
  final String productName;
  final double priceUsd;
  final int maxActivations;

  const LicenseProductConfig({
    required this.productId,
    required this.productName,
    required this.priceUsd,
    required this.maxActivations,
  });

  bool get isConfigured => productId.trim().isNotEmpty;
}

/// Result returned by the remote provider after consuming one activation.
///
/// This object is not an offline entitlement by itself. A later persistence
/// layer must store a tamper-evident authorization before Premium features are
/// unlocked without a network connection.
class LicenseActivation {
  final String instanceId;
  final String licenseKeyId;
  final String? productId;
  final String? productName;

  const LicenseActivation({
    required this.instanceId,
    required this.licenseKeyId,
    this.productId,
    this.productName,
  });
}

class LicenseGrant {
  final String instanceId;
  final String licenseKeyId;
  final String productId;
  final String productName;
  final DateTime activatedAt;

  const LicenseGrant({
    required this.instanceId,
    required this.licenseKeyId,
    required this.productId,
    required this.productName,
    required this.activatedAt,
  });
}

class LicenseProviderException implements Exception {
  final int? statusCode;
  final String code;
  final String message;

  const LicenseProviderException({
    required this.code,
    required this.message,
    this.statusCode,
  });

  @override
  String toString() => 'LicenseProviderException($code): $message';
}

class LicenseProductMismatchException implements Exception {
  final String expectedProductId;
  final String? actualProductId;
  final bool activationReleased;

  const LicenseProductMismatchException({
    required this.expectedProductId,
    required this.actualProductId,
    required this.activationReleased,
  });

  @override
  String toString() =>
      'LicenseProductMismatchException(expected: $expectedProductId, '
      'actual: $actualProductId, activationReleased: $activationReleased)';
}
