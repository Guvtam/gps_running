import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gps_running/training_progress_screen.dart';

import 'training_history_test.dart' show training;

void main() {
  testWidgets('shows actual weekly totals and recalculates after refresh', (tester) async {
    var calls = 0;
    await tester.pumpWidget(MaterialApp(home: TrainingProgressScreen(
      now: () => DateTime(2026, 12, 23),
      loadTrainings: () async {
        calls++;
        return [
          training('current', DateTime(2026, 12, 21), meters: calls * 3000.0),
          training('last', DateTime(2026, 12, 14), meters: 4000),
        ];
      },
    )));
    await tester.pumpAndSettle();
    String value(String key) =>
      tester.widget<Text>(find.byKey(ValueKey(key))).data!;
    expect(value('progress_current_distance'), '3.00 km');
    expect(value('progress_previous_distance'), '4.00 km');
    await tester.tap(find.byTooltip('Actualizar progreso'));
    await tester.pumpAndSettle();
    expect(value('progress_current_distance'), '6.00 km');
  });

  testWidgets('loading failure can be retried', (tester) async {
    var fail = true;
    await tester.pumpWidget(MaterialApp(home: TrainingProgressScreen(
      loadTrainings: () async {
        if (fail) throw StateError('Unavailable');
        return [];
      },
    )));
    await tester.pumpAndSettle();
    expect(find.text('No se pudo cargar el progreso'), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('Esta semana'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(
      const ValueKey('progress_current_distance'))).data, '0.00 km');
  });
}
