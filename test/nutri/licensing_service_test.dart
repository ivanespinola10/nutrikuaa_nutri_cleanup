import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:nutrikuaa_app/nutri/licensing/dodo_license_provider.dart';
import 'package:nutrikuaa_app/nutri/licensing/license_models.dart';
import 'package:nutrikuaa_app/nutri/licensing/license_provider.dart';
import 'package:nutrikuaa_app/nutri/licensing/licensing_service.dart';

void main() {
  const product = LicenseProductConfig(
    productId: 'pdt_nutri',
    productName: 'Nutrikuaa Nutri',
    priceUsd: 30,
    maxActivations: 3,
  );

  group('LicensingService', () {
    test('returns a grant only for the configured product', () async {
      final provider = _FakeProvider(
        activation: const LicenseActivation(
          instanceId: 'lki_1',
          licenseKeyId: 'lic_1',
          productId: 'pdt_nutri',
          productName: 'Nutrikuaa Nutri',
        ),
      );

      final service = LicensingService(
        provider: provider,
        product: product,
        clock: () => DateTime.utc(2026, 12, 8),
      );

      final grant = await service.activate(
        licenseKey: 'valid-key',
        instanceName: 'Nutrikuaa-Nutri-installation-1',
      );

      expect(grant.productId, 'pdt_nutri');
      expect(grant.instanceId, 'lki_1');
      expect(grant.activatedAt, DateTime.utc(2026, 12, 8));
      expect(provider.deactivatedInstanceIds, isEmpty);
    });

    test('releases an activation belonging to another product', () async {
      final provider = _FakeProvider(
        activation: const LicenseActivation(
          instanceId: 'lki_wrong',
          licenseKeyId: 'lic_wrong',
          productId: 'pdt_pro',
          productName: 'Nutrikuaa Pro',
        ),
      );

      final service = LicensingService(provider: provider, product: product);

      await expectLater(
        service.activate(
          licenseKey: 'pro-key',
          instanceName: 'Nutrikuaa-Nutri-installation-1',
        ),
        throwsA(
          isA<LicenseProductMismatchException>()
              .having((error) => error.actualProductId, 'product', 'pdt_pro')
              .having(
                (error) => error.activationReleased,
                'activationReleased',
                isTrue,
              ),
        ),
      );

      expect(provider.deactivatedInstanceIds, ['lki_wrong']);
    });
  });

  group('DodoLicenseProvider', () {
    test('parses activation product information without an API key', () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/licenses/activate');
        expect(request.headers['authorization'], isNull);
        expect(
          jsonDecode(request.body),
          {
            'license_key': 'valid-key',
            'name': 'Nutrikuaa-Nutri-installation-1',
          },
        );

        return http.Response(
          jsonEncode({
            'id': 'lki_123',
            'license_key_id': 'lic_123',
            'product': {
              'product_id': 'pdt_nutri',
              'name': 'Nutrikuaa Nutri',
            },
          }),
          201,
          headers: {'content-type': 'application/json'},
        );
      });

      final provider = DodoLicenseProvider(
        client: client,
        baseUri: Uri.parse('https://test.dodopayments.com'),
      );

      final activation = await provider.activate(
        licenseKey: 'valid-key',
        instanceName: 'Nutrikuaa-Nutri-installation-1',
      );

      expect(activation.instanceId, 'lki_123');
      expect(activation.licenseKeyId, 'lic_123');
      expect(activation.productId, 'pdt_nutri');
    });

    test('validates the specific activated instance', () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/licenses/validate');
        expect(
          jsonDecode(request.body),
          {
            'license_key': 'valid-key',
            'license_key_instance_id': 'lki_123',
          },
        );
        return http.Response('{"valid":true}', 200);
      });

      final provider = DodoLicenseProvider(
        client: client,
        baseUri: Uri.parse('https://test.dodopayments.com'),
      );

      expect(
        await provider.validate(
          licenseKey: 'valid-key',
          instanceId: 'lki_123',
        ),
        isTrue,
      );
    });
  });
}

class _FakeProvider implements LicenseProvider {
  final LicenseActivation activation;
  final List<String> deactivatedInstanceIds = <String>[];

  _FakeProvider({required this.activation});

  @override
  Future<LicenseActivation> activate({
    required String licenseKey,
    required String instanceName,
  }) async =>
      activation;

  @override
  Future<void> deactivate({
    required String licenseKey,
    required String instanceId,
  }) async {
    deactivatedInstanceIds.add(instanceId);
  }

  @override
  Future<bool> validate({
    required String licenseKey,
    String? instanceId,
  }) async =>
      true;
}
