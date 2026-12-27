import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutrikuaa_app/nutri/application/commercial_access.dart';
import 'package:nutrikuaa_app/nutri/ui/license_settings_card.dart';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:nutrikuaa_app/nutri/ui/local_access_gate.dart';

void main() {
  testWidgets('free welcome offers only available actions', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(home: LocalAccessGate()));
    await tester.pumpAndSettle();
    expect(find.text('Empezar gratis'), findsOneWidget);
    expect(find.text('Importar respaldo existente'), findsOneWidget);
    expect(find.textContaining('Comprar Premium'), findsNothing);
    expect(find.text('Ya tengo una licencia'), findsNothing);
  });

  testWidgets('an unconfigured demo cannot sell or activate', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: LicenseSettingsCard(access: CommercialAccess.free())),
    ));
    expect(find.textContaining('3 pacientes activos'), findsOneWidget);
    expect(find.textContaining('Comprar Premium'), findsNothing);
    expect(find.textContaining('Activar Premium'), findsNothing);
  });

  testWidgets('Premium never asks for another purchase', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: LicenseSettingsCard(access: CommercialAccess.premium())),
    ));
    expect(find.text('Premium'), findsOneWidget);
    expect(find.textContaining('Comprar Premium'), findsNothing);
  });
}
