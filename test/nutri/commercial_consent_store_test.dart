import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrikuaa_app/nutri/application/commercial_consent_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('commercial consent is local and versioned', () async {
    SharedPreferences.setMockInitialValues({});
    final store = CommercialConsentStore();

    expect(await store.hasAcceptedCurrentPolicy(), isFalse);

    await store.acceptCurrentPolicy();

    expect(await store.hasAcceptedCurrentPolicy(), isTrue);
  });
}
