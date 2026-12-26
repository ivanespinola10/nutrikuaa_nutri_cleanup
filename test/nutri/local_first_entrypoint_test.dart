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

  test('web clinical storage opens only through the local vault', () {
    final database = File('lib/nutri/data/nutri_database.dart').readAsStringSync();
    final platform = File('lib/nutri/data/database_platform_web.dart').readAsStringSync();
    final app = File('lib/nutri/ui/nutri_app.dart').readAsStringSync();
    expect(app, contains('ClinicalVaultGate'));
    expect(database, contains('return await pending'));
    expect(platform, contains('Clinical vault is locked.'));
    expect(platform, contains('PRAGMA key'));
    expect(platform, contains('sqlite3mc.wasm'));
    expect(platform, contains('nutrikuaa_clinical_v1.db'));
    expect(platform, contains('singleInstance: true'));
    expect(platform, isNot(contains('singleInstance: false')));
    expect(platform, contains('opfs: true'));
    expect(platform, contains('sqfliteFfiWebOpfsSupported'));
    expect(platform, contains('PRAGMA synchronous = FULL'));
    expect(platform, contains('PRAGMA journal_mode = DELETE'));
    expect(platform, contains('await _requireClinicalLock();'));
    expect(platform, contains('if (!authenticated)'));
    expect(platform, contains('Clinical database authentication failed.'));
    // Source guard only; the browser integration test must prove real behavior.
  });
}
