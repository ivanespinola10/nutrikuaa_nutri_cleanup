import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

class InstallationIdentityStore {
  const InstallationIdentityStore();

  static const String _key = 'nutri_installation_id_v1';

  Future<String> getOrCreate() async {
    final preferences = await SharedPreferences.getInstance();
    final existing = preferences.getString(_key)?.trim();
    if (existing != null && existing.length >= 16) {
      return existing;
    }

    final random = Random.secure();
    final bytes = List<int>.generate(24, (_) => random.nextInt(256));
    final created = base64UrlEncode(bytes).replaceAll('=', '');
    await preferences.setString(_key, created);
    return created;
  }
}
