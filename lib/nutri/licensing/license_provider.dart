import 'license_models.dart';

abstract interface class LicenseProvider {
  Future<LicenseActivation> activate({
    required String licenseKey,
    required String instanceName,
  });

  Future<bool> validate({
    required String licenseKey,
    String? instanceId,
  });

  Future<void> deactivate({
    required String licenseKey,
    required String instanceId,
  });
}
