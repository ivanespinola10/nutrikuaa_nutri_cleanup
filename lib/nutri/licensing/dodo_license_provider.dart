import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'license_models.dart';
import 'license_provider.dart';

class DodoLicenseProvider implements LicenseProvider {
  final http.Client client;
  final Uri baseUri;
  final Duration timeout;

  DodoLicenseProvider({
    required this.client,
    required this.baseUri,
    this.timeout = const Duration(seconds: 15),
  });

  @override
  Future<LicenseActivation> activate({
    required String licenseKey,
    required String instanceName,
  }) async {
    final json = await _post(
      '/licenses/activate',
      <String, Object?>{
        'license_key': licenseKey.trim(),
        'name': instanceName.trim(),
      },
      expectedStatus: 201,
    );

    final product = json['product'];
    final productMap = product is Map<String, dynamic>
        ? product
        : product is Map
            ? product.cast<String, dynamic>()
            : null;

    final instanceId = json['id'];
    final licenseKeyId = json['license_key_id'];

    if (instanceId is! String ||
        instanceId.isEmpty ||
        licenseKeyId is! String ||
        licenseKeyId.isEmpty) {
      throw const LicenseProviderException(
        code: 'INVALID_PROVIDER_RESPONSE',
        message: 'Dodo activation response is missing required identifiers.',
      );
    }

    return LicenseActivation(
      instanceId: instanceId,
      licenseKeyId: licenseKeyId,
      productId: productMap?['product_id'] as String?,
      productName: productMap?['name'] as String?,
    );
  }

  @override
  Future<bool> validate({
    required String licenseKey,
    String? instanceId,
  }) async {
    final json = await _post(
      '/licenses/validate',
      <String, Object?>{
        'license_key': licenseKey.trim(),
        if (instanceId != null && instanceId.trim().isNotEmpty)
          'license_key_instance_id': instanceId.trim(),
      },
      expectedStatus: 200,
    );

    final valid = json['valid'];
    if (valid is! bool) {
      throw const LicenseProviderException(
        code: 'INVALID_PROVIDER_RESPONSE',
        message: 'Dodo validation response does not contain a boolean result.',
      );
    }
    return valid;
  }

  @override
  Future<void> deactivate({
    required String licenseKey,
    required String instanceId,
  }) async {
    await _post(
      '/licenses/deactivate',
      <String, Object?>{
        'license_key': licenseKey.trim(),
        'license_key_instance_id': instanceId.trim(),
      },
      expectedStatus: 200,
      allowEmptyBody: true,
    );
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, Object?> payload, {
    required int expectedStatus,
    bool allowEmptyBody = false,
  }) async {
    final uri = baseUri.resolve(path);
    http.Response response;

    try {
      response = await client
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const LicenseProviderException(
        code: 'NETWORK_TIMEOUT',
        message: 'License service request timed out.',
      );
    } on http.ClientException catch (error) {
      throw LicenseProviderException(
        code: 'NETWORK_ERROR',
        message: error.message,
      );
    }

    if (response.statusCode != expectedStatus) {
      final error = _tryDecode(response.body);
      throw LicenseProviderException(
        statusCode: response.statusCode,
        code: error?['code']?.toString() ?? 'HTTP_${response.statusCode}',
        message:
            error?['message']?.toString() ?? 'License service request failed.',
      );
    }

    if (allowEmptyBody && response.body.trim().isEmpty) {
      return const <String, dynamic>{};
    }

    final decoded = _tryDecode(response.body);
    if (decoded == null) {
      throw const LicenseProviderException(
        code: 'INVALID_PROVIDER_RESPONSE',
        message: 'License service returned invalid JSON.',
      );
    }
    return decoded;
  }

  Map<String, dynamic>? _tryDecode(String body) {
    if (body.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return decoded.cast<String, dynamic>();
      return null;
    } on FormatException {
      return null;
    }
  }
}
