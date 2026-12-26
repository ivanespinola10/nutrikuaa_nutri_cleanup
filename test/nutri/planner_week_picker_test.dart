import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../../lib/nutri/ui/planner_week_picker.dart';

void main() {
  test('Sunday and Monday align across year and leap day boundaries', () {
    expect(weekMonday(DateTime(2027, 1, 3)), DateTime(2026, 12, 28));
    expect(weekMonday(DateTime(2027, 1, 4)), DateTime(2027, 1, 4));
    expect(weekOffset(weekMonday(DateTime(2024, 2, 29)), 6), DateTime(2024, 3, 3));
  });

  testWidgets('Change months, select another row and reopen an existing week', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: PlannerWeekPicker(
      initialDate: DateTime(2026, 12, 21),
      existing: {DateTime(2027, 1, 11)},
    ))));
    expect(find.text('21/12/2026 – 27/12/2026'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.chevron_right));
    await tester.pumpAndSettle();
    expect(find.text('04/01/2027 – 10/01/2027'), findsOneWidget);
    await tester.tap(find.text('14'));
    await tester.pumpAndSettle();
    expect(find.text('11/01/2027 – 17/01/2027'), findsOneWidget);
    expect(find.text('Abrir semana'), findsOneWidget);
  });
}
