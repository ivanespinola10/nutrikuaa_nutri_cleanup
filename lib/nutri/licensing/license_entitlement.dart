import 'dart:convert';

import 'package:cryptography/cryptography.dart';

class LicenseEntitlement {
  final String productId;
  final String licenseKeyId;
  final String instanceId;
  final String installationId;
  final DateTime issuedAt;

  const LicenseEntitlement({
    required this.productId,
    required this.licenseKeyId,
    required this.instanceId,
    required this.installationId,
    required this.issuedAt,
  });
}

class LicenseEntitlementVerifier {
  final String expectedProductId;
  final String publicKeyBase64;

  const LicenseEntitlementVerifier({
    required this.expectedProductId,
    required this.publicKeyBase64,
  });

  bool get isConfigured =>
      expectedProductId.trim().isNotEmpty && publicKeyBase64.trim().isNotEmpty;

  Future<LicenseEntitlement> verify({
    required String token,
    required String installationId,
  }) async {
    if (!isConfigured) {
      throw StateError('License entitlement verification is not configured.');
    }

    final parts = token.trim().split('.');
    if (parts.length != 2) {
      throw const FormatException('Invalid license entitlement token.');
    }

    final publicKeyBytes = _decodeBase64(publicKeyBase64);
    if (publicKeyBytes.length != 32) {
      throw const FormatException('Invalid Ed25519 public key.');
    }

    final signatureBytes = _decodeBase64Url(parts[1]);
    if (signatureBytes.length != 64) {
      throw const FormatException('Invalid Ed25519 signature length.');
    }
    final publicKey = SimplePublicKey(
      publicKeyBytes,
      type: KeyPairType.ed25519,
    );
    final valid = await Ed25519().verify(
      utf8.encode(parts[0]),
      signature: Signature(signatureBytes, publicKey: publicKey),
    );
    if (!valid) {
      throw const FormatException('License entitlement signature is invalid.');
    }

    final payloadBytes = _decodeBase64Url(parts[0]);
    final decoded = jsonDecode(utf8.decode(payloadBytes));
    if (decoded is! Map) {
      throw const FormatException('License entitlement payload is invalid.');
    }
    final payload = Map<String, Object?>.from(decoded);

    final version = payload['v'];
    final issuer = payload['iss'];
    final tier = payload['tier'];
    final productId = payload['product_id'];
    final licenseKeyId = payload['license_key_id'];
    final instanceId = payload['instance_id'];
    final tokenInstallationId = payload['installation_id'];
    final issuedAtText = payload['issued_at'];

    if (version != 1 ||
        issuer != 'nutrikuaa-solutions' ||
        tier != 'premium' ||
        productId is! String ||
        licenseKeyId is! String ||
        instanceId is! String ||
        tokenInstallationId is! String ||
        issuedAtText is! String) {
      throw const FormatException('License entitlement claims are invalid.');
    }
    if (productId != expectedProductId) {
      throw const FormatException(
        'License entitlement belongs to another product.',
      );
    }
    if (tokenInstallationId != installationId) {
      throw const FormatException(
        'License entitlement belongs to another installation.',
      );
    }

    final issuedAt = DateTime.tryParse(issuedAtText);
    if (issuedAt == null) {
      throw const FormatException('License entitlement issue date is invalid.');
    }

    return LicenseEntitlement(
      productId: productId,
      licenseKeyId: licenseKeyId,
      instanceId: instanceId,
      installationId: tokenInstallationId,
      issuedAt: issuedAt.toUtc(),
    );
  }

  List<int> _decodeBase64(String value) {
    try {
      return base64Decode(_withPadding(value.trim()));
    } on FormatException {
      throw const FormatException('Invalid Base64 license key material.');
    }
  }

  List<int> _decodeBase64Url(String value) {
    try {
      return base64Url.decode(_withPadding(value.trim()));
    } on FormatException {
      throw const FormatException('Invalid Base64URL entitlement data.');
    }
  }

  String _withPadding(String value) {
    final remainder = value.length % 4;
    if (remainder == 0) return value;
    return value.padRight(value.length + (4 - remainder), '=');
  }
}
