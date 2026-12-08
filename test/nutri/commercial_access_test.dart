import 'package:flutter_test/flutter_test.dart';

import 'package:nutrikuaa_app/nutri/application/commercial_access.dart';

void main() {
  test('free tier allows at most three active patients', () {
    const access = CommercialAccess.free();

    expect(access.canActivateAdditionalPatient(0), isTrue);
    expect(access.canActivateAdditionalPatient(2), isTrue);
    expect(access.canActivateAdditionalPatient(3), isFalse);
    expect(access.maxActivePatients, 3);
    expect(access.canCustomizeDocuments, isFalse);
  });

  test('premium tier removes patient and document restrictions', () {
    const access = CommercialAccess.premium();

    expect(access.canActivateAdditionalPatient(300), isTrue);
    expect(access.maxActivePatients, isNull);
    expect(access.canCustomizeDocuments, isTrue);
  });
}
