import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gps_running/training_detail_screen.dart';
import 'package:gps_running/training_record.dart';

void main() {
  TrainingRecord record(List<int>? times) => TrainingRecord(
    id: 'test', startTime: DateTime(2026), durationSeconds: 700,
    distanceMeters: 2100, routePoints: const [], kilometerTimes: times,
  );

  testWidgets('detail shows individual km pace', (tester) async {
    await tester.pumpWidget(MaterialApp(home: TrainingDetailScreen(
      training: record([360, 690]),
    )));
    await tester.scrollUntilVisible(find.byKey(const ValueKey('split_pace_2')), 250);
    expect(tester.widget<Text>(find.byKey(const ValueKey('split_pace_2'))).data, '5:30 min/km');
  });

  testWidgets('legacy detail explains missing split times', (tester) async {
    await tester.pumpWidget(MaterialApp(home: TrainingDetailScreen(training: record(null))));
    final label = find.text('Este entrenamiento no dispone de tiempos por kilómetro.');
    await tester.scrollUntilVisible(label, 250);
    expect(label, findsOneWidget);
  });
}
