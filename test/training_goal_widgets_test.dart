import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gps_running/training_goal.dart';
import 'package:gps_running/training_goal_widgets.dart';

void main() {
  testWidgets('dialog validates custom distance and saves a time preset', (tester) async {
    GoalSelection? result;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(
      builder: (context) => TextButton(
        onPressed: () async {
          result = await showDialog<GoalSelection>(context: context,
            builder: (_) => const TrainingGoalDialog());
        },
        child: const Text('Open'),
      ),
    ))));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('goal_input')), '0');
    await tester.tap(find.byKey(const ValueKey('save_goal')));
    await tester.pumpAndSettle();
    expect(find.text('Ingresa una meta válida'), findsOneWidget);
    await tester.tap(find.text('Tiempo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('45 min'));
    await tester.tap(find.byKey(const ValueKey('save_goal')));
    await tester.pumpAndSettle();
    expect(result?.goal?.kind, GoalKind.time);
    expect(result?.goal?.target, 2700);
  });

  testWidgets('goal card shows correct progress and reached state', (tester) async {
    Future<void> show(double meters) => tester.pumpWidget(MaterialApp(home: Scaffold(
      body: GoalProgressCard(
        goal: const TrainingGoal(GoalKind.distance, 5000),
        distanceMeters: meters, durationSeconds: 600,
      ),
    )));
    await show(2500);
    expect(find.text('50%'), findsOneWidget);
    expect(tester.widget<LinearProgressIndicator>(
      find.byKey(const ValueKey('goal_progress_bar'))).value, 0.5);
    await show(5100);
    expect(find.text('100%'), findsOneWidget);
    expect(find.text('Objetivo alcanzado'), findsOneWidget);
  });
}
