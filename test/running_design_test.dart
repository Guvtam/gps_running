import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gps_running/main.dart';
import 'package:gps_running/running_theme.dart';
import 'package:gps_running/running_controller.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<RunningController> initializedController(WidgetTester tester) async {
    return (await tester.runAsync(() async {
      final controller = RunningController();
      await controller.initialize();
      return controller;
    }))!;
  }

  testWidgets('primary action stays visible while scrolling a narrow dashboard', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = await initializedController(tester);
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
      theme: RunningTheme.dark,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.4)),
        child: child!,
      ),
      home: RunningScreen(controller: controller),
    ));
    await tester.pumpAndSettle();
    final action = find.byKey(const ValueKey('primary_run_action'));
    final before = tester.getRect(action);
    expect(before.bottom, lessThanOrEqualTo(640));
    expect(find.text('00:00:00'), findsOneWidget);
    await tester.drag(find.byKey(const ValueKey('running_dashboard_scroll')), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(tester.getRect(action), before);
    await tester.ensureVisible(find.byKey(const ValueKey('configure_goal')));
    await tester.pumpAndSettle();
    expect(tester.getRect(action), before);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('fixed navigation opens history and progress and returns to recording', (tester) async {
    final controller = await initializedController(tester);
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(theme: RunningTheme.dark,
      home: RunningScreen(controller: controller)));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Mis entrenamientos'));
      await tester.pump();
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pumpAndSettle();
    expect(find.text('Aún no tienes entrenamientos guardados'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Mi progreso'));
      await tester.pump();
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pumpAndSettle();
    expect(find.text('Esta semana'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('primary_run_action')), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
