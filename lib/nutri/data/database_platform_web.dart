import 'dart:convert';
import 'dart:js_interop';

import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

@JS('nutriAcquireVaultLock')
external JSPromise<JSBoolean> _acquireVaultLock();

const _clinicalQaLogs = bool.fromEnvironment('NUTRI_CLINICAL_QA_LOGS');
void _qa(String phase) { if (_clinicalQaLogs) print('NUTRI_QA sqlite $phase'); }

const _vaultName = 'nutrikuaa_clinical_v1.db';
final _cipherOptions = SqfliteFfiWebOptions(
  sqlite3WasmUri: Uri.parse('sqlite3mc.wasm'),
  sharedWorkerUri: Uri.parse('sqflite_sw.js?wasm=sqlite3mc'),
);
final _clinicalFactory = createDatabaseFactoryFfiWeb(options: _cipherOptions);
final _clinicalPath = sqfliteFfiWebEncryptedDatabasePath(
  _vaultName, options: _cipherOptions,
);
String? _password;

Future<void> configureDatabasePlatform() async {
  // The USDA catalog is public and remains on the ordinary SQLite factory.
  databaseFactory = databaseFactoryFfiWeb;
}

Future<void> recoverDatabasePlatform() async {
  databaseFactory = databaseFactoryFfiWebBasicWebWorker;
}

Future<bool> clinicalVaultExists() => _clinicalFactory.databaseExists(_clinicalPath);

Future<bool> legacyClinicalDatabaseExists() =>
    databaseFactory.databaseExists('nutrikuaa_nutri.db');

Future<void> configureClinicalVault(String password) async {
  if (password.length < 12 || password.length > 256) {
    throw const FormatException('Local password must contain 12 to 256 characters.');
  }
  if (!(await _acquireVaultLock().toDart).toDart) {
    throw StateError('Close other Nutrikuaa Nutri tabs before unlocking.');
  }
  // Base64url is only SQL-safe encoding, not encryption. SQLite's cipher
  // derives the database key from this passphrase. Never persist it.
  _password = base64UrlEncode(utf8.encode(password));
}

void clearClinicalVaultPassword() => _password = null;

Future<Database> openClinicalDatabase({
  required int version,
  required Future<void> Function(Database, int) onCreate,
  required Future<void> Function(Database, int, int) onUpgrade,
}) async {
  final password = _password;
  if (password == null) throw StateError('Clinical vault is locked.');
  _qa('open-start');
  final db = await _clinicalFactory.openDatabase(
    _clinicalPath,
    options: OpenDatabaseOptions(
      version: version,
      singleInstance: false,
      onConfigure: (db) async {
        _qa('configure-start');
        await db.execute("PRAGMA key = '$password'");
        _qa('key-applied');
        if ((await db.rawQuery('PRAGMA cipher')).isEmpty) {
          throw StateError('Clinical encryption is unavailable.');
        }
        // Force authentication of an existing file before schema callbacks.
        await db.rawQuery('SELECT count(*) FROM sqlite_master');
        await db.execute('PRAGMA foreign_keys = ON');
        _qa('configure-complete');
      },
      onCreate: (db, version) async {
        _qa('schema-create-start');
        await onCreate(db, version);
        _qa('schema-create-complete');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        _qa('schema-upgrade-start');
        await onUpgrade(db, oldVersion, newVersion);
        _qa('schema-upgrade-complete');
      },
    ),
  );
  try {
    await db.rawQuery('SELECT count(*) FROM sqlite_master');
    _qa('open-complete');
    return db;
  } catch (_) {
    await db.close();
    rethrow;
  }
}
