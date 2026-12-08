import 'package:shared_preferences/shared_preferences.dart';

import 'commercial_policy.dart';

class CommercialConsentStore {
  static const String _versionKey = 'nutri_commercial_policy_version';

  Future<bool> hasAcceptedCurrentPolicy() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getString(_versionKey) == CommercialPolicy.version;
  }

  Future<void> acceptCurrentPolicy() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_versionKey, CommercialPolicy.version);
  }
}
