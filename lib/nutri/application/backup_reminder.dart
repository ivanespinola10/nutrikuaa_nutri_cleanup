import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/database_platform.dart';

class BackupReminder {
  static final due = ValueNotifier<bool>(false);
  static String get _key => 'nutri.backup.reminder.v1.$clinicalSlot';
  static const interval = Duration(days: 7);

  static bool isDue(int? start, int now) =>
      start == null || now < start || now - start >= interval.inMilliseconds;

  static Future<void> refresh({bool exported = false}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now().millisecondsSinceEpoch;
      if (exported || !prefs.containsKey(_key)) {
        await prefs.setInt(_key, now);
      }
      due.value = isDue(prefs.getInt(_key), now);
    } catch (_) {
      due.value = true;
    }
  }
}
