import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('public entrypoint does not require Firebase authentication', () {
    final mainSource = File('lib/main.dart').readAsStringSync();
    final appSource = File('lib/nutri/ui/nutri_app.dart').readAsStringSync();

    expect(mainSource, isNot(contains('firebase_auth')));
    expect(mainSource, isNot(contains('firebase_core')));
    expect(mainSource, isNot(contains('TesterFirebaseOptions')));
    expect(appSource, isNot(contains('TesterAccessGate')));
    expect(appSource, isNot(contains('TesterFirebaseOptions')));
    expect(appSource, contains('LocalAccessGate'));
  });
}
