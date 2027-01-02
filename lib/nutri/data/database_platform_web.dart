import 'dart:convert';
import 'dart:js_interop';

import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'package:web/web.dart' as web;

import 'vault_lock_exception.dart';

@JS('nutriVaultInUse')
external JSBoolean _vaultInUse();

@JS('nutriAcquireVaultLock')
external JSPromise<JSBoolean> _acquireVaultLock();

const _clinicalQaLogs = bool.fromEnvironment('NUTRI_CLINICAL_QA_LOGS');
void _qa(String phase) { if (_clinicalQaLogs && Uri.base.host == "127.0.0.1") print('NUTRI_QA sqlite $phase'); }

const _vaultName = 'nutrikuaa_clinical_v1.db';
final _cipherOptions = SqfliteFfiWebOptions(
  sqlite3WasmUri: Uri.parse('sqlite3mc.wasm'),
  sharedWorkerUri: Uri.parse('sqflite_sw.js?wasm=sqlite3mc'),
  // OPFS uses synchronous file writes in a dedicated worker. IndexedDB VFS
  // acknowledges SQLite writes before its asynchronous persistence finishes;
  // the prior RC lost a saved synthetic patient when its tab closed. Never
  // silently fall back to IndexedDB or another clinical storage location.
  opfs: true,
);
final _clinicalFactory = createDatabaseFactoryFfiWeb(options: _cipherOptions);
// Persist only an opaque slot number. Never move, replace or delete a vault.
// The selected path stays fixed for the lifetime of the worker.
const _slotKey = 'nutrikuaa.vault.slot';
final clinicalSlot = _readSlot();
int _readSlot() {
  final n = int.parse(web.window.localStorage.getItem(_slotKey) ?? '1');
  if (n < 1 || n > 999999) throw StateError('Invalid vault slot');
  return n;
}

String _pathFor(int n) => sqfliteFfiWebEncryptedDatabasePath(
  n == 1 ? _vaultName : 'nutrikuaa_clinical_slot_$n.db',
  options: _cipherOptions,
);
final _clinicalPath = _pathFor(clinicalSlot);

Future<bool> nextVaultExists() async {
  await _requireClinicalLock();
  return _clinicalFactory.databaseExists(_pathFor(clinicalSlot + 1));
}

Future<void> selectLockedSlot(int n, {required bool create}) async {
  await _requireClinicalLock();
  if (_password != null || n < 1 || n > 999999 ||
      (clinicalSlot - n).abs() != 1 || _readSlot() != clinicalSlot ||
      (create && (n <= clinicalSlot || !await clinicalVaultExists())) ||
      await _clinicalFactory.databaseExists(_pathFor(n)) == create) {
    throw StateError('Cannot select this vault');
  }
  web.window.localStorage.setItem(_slotKey, n.toString());
}
String? _password;
Future<bool>? _opfsAvailability;

Future<void> configureDatabasePlatform() async {
  // The USDA catalog is public and remains on the ordinary SQLite factory.
  databaseFactory = databaseFactoryFfiWeb;
}

Future<void> recoverDatabasePlatform() async {
  databaseFactory = databaseFactoryFfiWebBasicWebWorker;
}

Future<void> _requireClinicalLock() async {
  if (!(await _acquireVaultLock().toDart).toDart) {
    if (_vaultInUse().toDart) throw const VaultInUseException();
    throw StateError('Local workspace lock unavailable.');
  }
}

Future<bool> clinicalVaultExists() async {
  // Acquire the document lock before even inspecting OPFS. Never create a
  // second clinical worker or offer an empty substitute database on failure.
  await _requireClinicalLock();
  final supported = await (_opfsAvailability ??=
      sqfliteFfiWebOpfsSupported(options: _cipherOptions));
  if (!supported) {
    throw StateError('Durable local storage is unavailable in this browser.');
  }
  return _clinicalFactory.databaseExists(_clinicalPath);
}

Future<bool> legacyClinicalDatabaseExists() async {
  // Detect the plaintext beta and the earlier IndexedDB encrypted RC by name
  // only; never open, migrate, overwrite or delete either from this release.
  return await databaseFactory.databaseExists('nutrikuaa_nutri.db') ||
      await databaseFactory.databaseExists(_vaultName);
}

Future<void> configureClinicalVault(String password) async {
  if (password.length < 12 || password.length > 256) {
    throw const FormatException('Local password must contain 12 to 256 characters.');
  }
  await _requireClinicalLock();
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
  await _requireClinicalLock();
  bool authenticated = false;
  _qa('open-start');
  final db = await _clinicalFactory.openDatabase(
    _clinicalPath,
    options: OpenDatabaseOptions(
      version: version,
      // Persistent sqflite Web connections must be single-instance. The
      // dedicated worker and page lock prevent cross-tab reuse of an open key.
      singleInstance: true,
      onConfigure: (db) async {
        _qa('configure-start');
        try {
          await db.execute("PRAGMA key = '$password'");
          _qa('key-applied');
          if ((await db.rawQuery('PRAGMA cipher')).isEmpty) {
            throw StateError('Clinical encryption is unavailable.');
          }
          // Force authentication of an existing file before schema callbacks.
          await db.rawQuery('SELECT count(*) FROM sqlite_master');
          // OPFS xSync flushes its synchronous file handle. Use the rollback
          // journal supported by the VFS and require full SQLite synchronization.
          final journal = await db.rawQuery('PRAGMA journal_mode = DELETE');
          if (journal.isEmpty || journal.first.values.first.toString().toLowerCase() != 'delete') {
            throw StateError('Clinical rollback journal is unavailable.');
          }
          await db.execute('PRAGMA synchronous = FULL');
          final sync = await db.rawQuery('PRAGMA synchronous');
          if (sync.isEmpty || sync.first.values.first != 2) {
            throw StateError('Clinical durable synchronization is unavailable.');
          }
          await db.execute('PRAGMA foreign_keys = ON');
          authenticated = true;
          _qa('configure-complete');
        } catch (_) {
          // sqflite can log failures during onConfigure. Never let an SQL
          // exception containing the encoded password escape this callback.
          _qa('configure-failed');
          throw StateError('Clinical database authentication failed.');
        }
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
    // A cached connection would skip onConfigure; fail closed even if one
    // unexpectedly exists instead of treating it as newly authenticated.
    if (!authenticated) throw StateError('Clinical database was not authenticated.');
    await db.rawQuery('SELECT count(*) FROM sqlite_master');
    _qa('open-complete');
    return db;
  } catch (_) {
    await db.close();
    rethrow;
  }
}
