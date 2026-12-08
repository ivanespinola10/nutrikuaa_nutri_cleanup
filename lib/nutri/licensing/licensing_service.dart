import 'license_models.dart';
import 'license_provider.dart';

class LicensingService {
  final LicenseProvider provider;
  final LicenseProductConfig product;
  final DateTime Function() clock;

  LicensingService({
    required this.provider,
    required this.product,
    DateTime Function()? clock,
  }) : clock = clock ?? DateTime.now;

  Future<LicenseGrant> activate({
    required String licenseKey,
    required String instanceName,
  }) async {
    if (!product.isConfigured) {
      throw StateError(
        'License product is not configured. '
        'Provide the expected Dodo product ID at build time.',
      );
    }

    final activation = await provider.activate(
      licenseKey: licenseKey,
      instanceName: instanceName,
    );

    if (activation.productId != product.productId) {
      var released = false;
      try {
        await provider.deactivate(
          licenseKey: licenseKey,
          instanceId: activation.instanceId,
        );
        released = true;
      } catch (_) {
        // Preserve the product mismatch as the primary failure. The caller can
        // surface activationReleased=false and offer a recovery path.
      }

      throw LicenseProductMismatchException(
        expectedProductId: product.productId,
        actualProductId: activation.productId,
        activationReleased: released,
      );
    }

    return LicenseGrant(
      instanceId: activation.instanceId,
      licenseKeyId: activation.licenseKeyId,
      productId: product.productId,
      productName: activation.productName?.trim().isNotEmpty == true
          ? activation.productName!.trim()
          : product.productName,
      activatedAt: clock().toUtc(),
    );
  }

  Future<bool> validate({
    required String licenseKey,
    required LicenseGrant grant,
  }) {
    if (grant.productId != product.productId) {
      return Future<bool>.value(false);
    }

    return provider.validate(
      licenseKey: licenseKey,
      instanceId: grant.instanceId,
    );
  }

  Future<void> deactivate({
    required String licenseKey,
    required LicenseGrant grant,
  }) {
    if (grant.productId != product.productId) {
      throw StateError('Cannot deactivate a grant for another product.');
    }

    return provider.deactivate(
      licenseKey: licenseKey,
      instanceId: grant.instanceId,
    );
  }
}
