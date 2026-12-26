import 'package:flutter/foundation.dart' show debugPrint;
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:sqflite/sqflite.dart';

import 'official_food_catalog_manifest.dart';
import 'official_food_catalog_verifier.dart';

class OfficialFoodCatalogInstaller {
  OfficialFoodCatalogInstaller._();
  static Future<OfficialCatalogInstallResult>? _installation;

  static const _assetDirectory = 'assets/data';
  static const _manifestAsset = '$_assetDirectory/food_db_manifest.json';

  static Future<OfficialFoodCatalogManifest> readBundledManifest() async {
    final raw = await rootBundle.loadString(_manifestAsset);
    return OfficialFoodCatalogManifest.fromJson(
      jsonDecode(raw) as Map<String, dynamic>,
    );
  }

  static Future<OfficialCatalogInstallResult> installIfNeeded() async {
    final existing = _installation;
    if (existing != null) return await existing;
    final pending = _installOnce();
    _installation = pending;
    try {
      return await pending;
    } catch (_) {
      if (identical(_installation, pending)) _installation = null;
      rethrow;
    }
  }

  static Future<OfficialCatalogInstallResult> _installOnce() async {
    final bundled = await readBundledManifest();
    if (!bundled.bundled) {
      return OfficialCatalogInstallResult.noCatalogBundled;
    }

    final path = bundled.installedFile;
    final existed =
        await databaseFactory.databaseExists(path) ||
        await databaseFactory.databaseExists(bundled.databaseFile);

    if (await databaseFactory.databaseExists(path) &&
        await _matchesBundledVersion(path, bundled)) {
      return OfficialCatalogInstallResult.alreadyCurrent;
    }

    if (await databaseFactory.databaseExists(path)) {
      await databaseFactory.deleteDatabase(path);
    }

    final assetPath = '$_assetDirectory/${bundled.databaseFile}';
    final data = await rootBundle.load(assetPath);
    final bytes = Uint8List.sublistView(data);
    await OfficialFoodCatalogVerifier.verifyBytes(bytes, bundled);

    try {
      await databaseFactory.writeDatabaseBytes(path, bytes);
      if (!await _matchesBundledVersion(path, bundled)) {
        throw StateError('Installed catalog failed SQLite validation.');
      }
    } catch (_) {
      if (await databaseFactory.databaseExists(path)) {
        await databaseFactory.deleteDatabase(path);
      }
      rethrow;
    }

    return existed
        ? OfficialCatalogInstallResult.updated
        : OfficialCatalogInstallResult.installed;
  }

  static Future<Database?> openReadOnly() async {
    final bundled = await readBundledManifest();
    if (!bundled.bundled) return null;

    await installIfNeeded();

    return openDatabase(bundled.installedFile, singleInstance: true);
  }

  static Future<bool> _matchesBundledVersion(
    String path,
    OfficialFoodCatalogManifest bundled,
  ) async {
    Database? db;
    try {
      // The persistent web worker only supports a single connection.
      // Installation is serialized and finishes before readers open the file.
      db = await openDatabase(path, singleInstance: true);
      await OfficialFoodCatalogVerifier.verifyDatabase(db, bundled);
      return true;
    } catch (error) {
      if (const bool.fromEnvironment('NUTRI_CLINICAL_QA_LOGS') && Uri.base.host == '127.0.0.1') {
        debugPrint('NUTRI_QA catalog validation failed (${error.runtimeType})');
      }
      return false;
    } finally {
      await db?.close();
    }
  }
}
