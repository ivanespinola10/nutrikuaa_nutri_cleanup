import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrikuaa_app/nutri/licensing/installation_identity_store.dart';
import 'package:nutrikuaa_app/nutri/licensing/license_entitlement.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('installation identity is random, stable and non-invasive', () async {
    SharedPreferences.setMockInitialValues({});
    final store = InstallationIdentityStore();

    final first = await store.getOrCreate();
    final second = await store.getOrCreate();

    expect(first, second);
    expect(first.length, greaterThanOrEqualTo(16));
    expect(RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(first), isTrue);
  });

  test('signed Premium entitlement verifies for product and installation', () async {
    final algorithm = Ed25519();
    final keyPair = await algorithm.newKeyPair();
    final extractedPublicKey = await keyPair.extractPublicKey();
    final publicKey = extractedPublicKey as SimplePublicKey;

    const installationId = 'installation_1234567890';
    const productId = 'pdt_nutri';
    final payload = <String, Object?>{
      'v': 1,
      'iss': 'nutrikuaa-solutions',
      'product_id': productId,
      'tier': 'premium',
      'license_key_id': 'lic_123',
      'instance_id': 'lki_123',
      'installation_id': installationId,
      'issued_at': '2026-12-08T12:00:00.000Z',
    };
    final payloadSegment = base64UrlEncode(
      utf8.encode(jsonEncode(payload)),
    ).replaceAll('=', '');
    final signature = await algorithm.sign(
      utf8.encode(payloadSegment),
      keyPair: keyPair,
    );
    final token =
        '$payloadSegment.${base64UrlEncode(signature.bytes).replaceAll('=', '')}';

    final verifier = LicenseEntitlementVerifier(
      expectedProductId: productId,
      publicKeyBase64: base64Encode(publicKey.bytes),
    );

    final entitlement = await verifier.verify(
      token: token,
      installationId: installationId,
    );

    expect(entitlement.productId, productId);
    expect(entitlement.instanceId, 'lki_123');

    await expectLater(
      verifier.verify(
        token: token,
        installationId: 'another_installation_123',
      ),
      throwsA(isA<FormatException>()),
    );
  });

  test('tampered entitlement is rejected', () async {
    final algorithm = Ed25519();
    final keyPair = await algorithm.newKeyPair();
    final extractedPublicKey = await keyPair.extractPublicKey();
    final publicKey = extractedPublicKey as SimplePublicKey;

    const installationId = 'installation_1234567890';
    final payload = <String, Object?>{
      'v': 1,
      'iss': 'nutrikuaa-solutions',
      'product_id': 'pdt_nutri',
      'tier': 'premium',
      'license_key_id': 'lic_123',
      'instance_id': 'lki_123',
      'installation_id': installationId,
      'issued_at': '2026-12-08T12:00:00.000Z',
    };
    final payloadSegment = base64UrlEncode(
      utf8.encode(jsonEncode(payload)),
    ).replaceAll('=', '');
    final signature = await algorithm.sign(
      utf8.encode(payloadSegment),
      keyPair: keyPair,
    );
    final token =
        '$payloadSegment.${base64UrlEncode(signature.bytes).replaceAll('=', '')}';

    final verifier = LicenseEntitlementVerifier(
      expectedProductId: 'pdt_nutri',
      publicKeyBase64: base64Encode(publicKey.bytes),
    );

    final tamperedPayload = Map<String, Object?>.from(payload)
      ..['product_id'] = 'pdt_pro';
    final tamperedSegment = base64UrlEncode(
      utf8.encode(jsonEncode(tamperedPayload)),
    ).replaceAll('=', '');
    final tamperedToken = '$tamperedSegment.${token.split('.').last}';

    await expectLater(
      verifier.verify(
        token: tamperedToken,
        installationId: installationId,
      ),
      throwsA(isA<FormatException>()),
    );
  });
}
