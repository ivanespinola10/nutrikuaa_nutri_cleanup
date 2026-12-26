import 'package:flutter_test/flutter_test.dart';
import 'package:nutrikuaa_app/nutri/application/commercial_access.dart';

void main() {
  test('Free and Premium active patient boundaries and document access', () {
    const free = CommercialAccess.free();
    const premium = CommercialAccess.premium();
    for (final count in [0, 1, 2, 3, 4, 100]) {
      expect(free.canActivateAdditionalPatient(count), count < 3);
      expect(premium.canActivateAdditionalPatient(count), isTrue);
    }
    expect(free.canCustomizeDocuments, isFalse);
    expect(premium.canCustomizeDocuments, isTrue);
  });
}
