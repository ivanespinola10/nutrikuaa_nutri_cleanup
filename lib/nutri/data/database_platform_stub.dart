import 'dart:io';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> configureDatabasePlatform() async {
  if (Platform.isWindows || Platform.isLinux) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
}

Future<void> recoverDatabasePlatform() async {
  // Native platforms do not need a browser-worker fallback.
}

Future<bool> clinicalVaultExists() async => false;
Future<bool> legacyClinicalDatabaseExists() async => false;
Future<void> configureClinicalVault(String password) async =>
    throw UnsupportedError('The clinical vault is supported only on Web.');
void clearClinicalVaultPassword() {}
Future<Database> openClinicalDatabase({
  required int version,
  required Future<void> Function(Database, int) onCreate,
  required Future<void> Function(Database, int, int) onUpgrade,
}) async => throw UnsupportedError('The clinical vault is supported only on Web.');

const clinicalSlot = 1;
Future<bool> nextVaultExists() async => false;
Future<void> selectLockedSlot(int n, {required bool create}) async =>
    throw UnsupportedError('Web only');
