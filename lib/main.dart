import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import 'nutri/data/app_settings_repository.dart';
import 'nutri/data/database_platform.dart';
import 'nutri/localization/nutri_i18n.dart';
import 'nutri/ui/nutri_app.dart';

// Retain semantics for keyboard and assistive technology on the web.
SemanticsHandle? _webSemantics;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await configureDatabasePlatform();
  if (kIsWeb) {
    _webSemantics = SemanticsBinding.instance.ensureSemantics();
  } else {
    final settings = await AppSettingsRepository().load();
    NutriI18n.setLanguage(settings.languageCode);
  }
  // Never open the clinical web database before local unlock.
  runApp(const NutrikuaaNutriApp());
}
