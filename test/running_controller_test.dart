import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gps_running/running_controller.dart';
import 'package:gps_running/training_storage.dart';
import 'package:gps_running/training_record.dart';
import 'package:gps_running/training_goal.dart';

import 'gps_filter_test.dart' show fix;

class FakeLocation implements RunningLocation {
  final updates = StreamController<Position>.broadcast();
  Future<Position> Function()? prepareOverride;
  Position? next;
  int calls = 0;
  Stream<Position> Function()? streamOverride;
  @override
  Future<Position> prepare() async {
    calls++;
    return prepareOverride != null ? await prepareOverride!() : next ?? fix(DateTime.now());
  }
  @override
  Stream<Position> positions() => streamOverride?.call() ?? updates.stream;
}

Future<void> flush() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('denied GPS does not start the clock or create a run', () async {
    final gps = FakeLocation()..prepareOverride = () async => throw Exception('Permiso denegado');
    final controller = RunningController(location: gps);
    await controller.initialize();
    await controller.startPause();
    expect(controller.running, isFalse);
    expect(controller.started, isFalse);
    expect(await TrainingStorage.getActiveTraining(), isNull);
    controller.dispose();
    await gps.updates.close();
  });

  test('repeated taps cannot overlap GPS startup', () async {
    final ready = Completer<Position>();
    final gps = FakeLocation()..prepareOverride = () => ready.future;
    final controller = RunningController(location: gps);
    await controller.initialize();
    final start = controller.startPause();
    await controller.startPause();
    await Future<void>.delayed(Duration.zero);
    expect(gps.calls, 1);
    expect(controller.running, isFalse);
    ready.complete(fix(DateTime.now()));
    await start;
    expect(controller.running, isTrue);
    expect(controller.route.value.single.length, 1);
    await controller.startPause();
    controller.dispose();
    await gps.updates.close();
  });

  test('live route updates and paused movement is neither drawn nor counted', () async {
    final now = DateTime.now();
    final gps = FakeLocation()..next = fix(now);
    final controller = RunningController(location: gps);
    await controller.initialize();
    await controller.startPause();
    gps.updates.add(fix(now.add(const Duration(seconds: 2)), latitude: -32.9999));
    await flush();
    expect(controller.route.value.single.length, 2);
    final distance = controller.distanceMeters;
    expect(distance, greaterThan(10));
    await controller.startPause();
    gps.next = fix(DateTime.now(), latitude: -32.99);
    await controller.startPause();
    expect(controller.route.value.map((s) => s.length), [2, 1]);
    expect(controller.distanceMeters, distance);
    final beforeSave = controller.current;
    expect(await controller.finish(), isTrue);
    expect(controller.lastSavedTraining!.id, beforeSave.id);
    expect(controller.lastSavedTraining!.distanceMeters, distance);
    final saved = (await TrainingStorage.getTrainings()).single;
    expect(saved.routeSegments.map((s) => s.length), [2, 1]);
    expect(await TrainingStorage.getActiveTraining(), isNull);
    controller.dispose();
    await gps.updates.close();
  });

  test('stream failure pauses an active run and allows retry', () async {
    final gps = FakeLocation();
    final controller = RunningController(location: gps);
    await controller.initialize();
    await controller.startPause();
    gps.updates.addError(Exception('GPS desconectado'));
    await flush();
    expect(controller.running, isFalse);
    expect(controller.started, isTrue);
    await controller.startPause();
    expect(controller.running, isTrue);
    await controller.startPause();
    controller.dispose();
    await gps.updates.close();
  });

  test('a stream that fails during startup cannot start the clock', () async {
    final gps = FakeLocation()
      ..streamOverride = () => Stream<Position>.error(Exception('Sin GPS'));
    final controller = RunningController(location: gps);
    await controller.initialize();
    await controller.startPause();
    await flush();
    expect(controller.running, isFalse);
    controller.dispose();
    await gps.updates.close();
  });

  test('restores checkpoint paused without counting time while closed', () async {
    final gps = FakeLocation();
    final first = RunningController(location: gps);
    await first.initialize();
    await first.startPause();
    await first.startPause();
    final snapshot = first.current;
    first.dispose();
    final restored = RunningController(location: gps);
    await restored.initialize();
    expect(restored.started, isTrue);
    expect(restored.running, isFalse);
    expect(restored.seconds, snapshot.durationSeconds);
    expect(restored.current.id, snapshot.id);
    expect(restored.current.routePoints.length, snapshot.routePoints.length);
    restored.dispose();
    await gps.updates.close();
  });
  test('discard removes the checkpoint and preserves previously saved history', () async {
    final gps = FakeLocation();
    final controller = RunningController(location: gps);
    await controller.initialize();
    await controller.startPause();
    expect(await controller.finish(), isTrue);
    final savedId = controller.lastSavedTraining!.id;
    await controller.startPause();
    final inFlightCheckpoint = controller.checkpoint();
    final discard = controller.discard();
    // Lifecycle changes must not queue a new backup after the discard.
    await controller.checkpoint();
    await inFlightCheckpoint;
    expect(await discard, isTrue);
    expect(controller.started, isFalse);
    expect(controller.running, isFalse);
    expect(controller.distanceMeters, 0);
    expect(controller.seconds, 0);
    expect(controller.route.value, isEmpty);
    expect(await TrainingStorage.getActiveTraining(), isNull);
    expect((await TrainingStorage.getTrainings()).single.id, savedId);
    expect(await controller.discard(), isFalse);
    controller.dispose();
    await gps.updates.close();
  });

  test('a new GPS check cannot compete with an active recorder', () async {
    final gps = FakeLocation();
    final controller = RunningController(location: gps);
    await controller.initialize();
    await controller.startPause();
    final calls = gps.calls;
    await controller.checkGps();
    expect(gps.calls, calls);
    expect(controller.running, isTrue);
    await controller.startPause();
    controller.dispose();
    await gps.updates.close();
  });


  test('GPS silence pauses the session and preserves the recoverable run', () async {
    final gps = FakeLocation();
    final controller = RunningController(
      location: gps, gpsSilenceTimeout: const Duration(milliseconds: 50),
    );
    addTearDown(() async {
      controller.dispose();
      await gps.updates.close();
    });
    await controller.initialize();
    final paused = Completer<void>();
    controller.addListener(() {
      if (!paused.isCompleted && controller.status.contains('Sin posiciones GPS fiables')) {
        paused.complete();
      }
    });
    await controller.startPause();
    expect(controller.running, isTrue);
    final id = controller.current.id;
    await paused.future.timeout(const Duration(seconds: 5));
    expect(controller.running, isFalse);
    expect(controller.started, isTrue);
    final backup = await TrainingStorage.getActiveTraining();
    expect(backup!.id, id);
    expect(backup.distanceMeters, 0);

    await controller.startPause();
    expect(controller.running, isTrue);
    expect(controller.route.value.length, 2);
    expect(controller.distanceMeters, 0);
    await controller.startPause();
    expect(controller.running, isFalse);
  });

  test('inaccurate fixes do not keep a silent GPS session running', () async {
    final gps = FakeLocation();
    final controller = RunningController(
      location: gps, gpsSilenceTimeout: const Duration(milliseconds: 80),
    );
    addTearDown(() async {
      controller.dispose();
      await gps.updates.close();
    });
    await controller.initialize();
    final paused = Completer<void>();
    controller.addListener(() {
      if (!paused.isCompleted && controller.status.contains('Sin posiciones GPS fiables')) {
        paused.complete();
      }
    });
    await controller.startPause();
    gps.updates.add(fix(DateTime.now(), accuracy: 40));
    await flush();
    await paused.future.timeout(const Duration(seconds: 5));
    expect(controller.running, isFalse);
    expect(controller.distanceMeters, 0);
    expect(controller.route.value.single.length, 1);
    expect(await controller.finish(), isTrue);
    expect(await TrainingStorage.getActiveTraining(), isNull);
  });

  test('resumed timed checkpoint tracks a kilometer and persists its split', () async {
    await TrainingStorage.saveActiveTraining(TrainingRecord(
      id: 'resumed', startTime: DateTime.now(), durationSeconds: 300,
      distanceMeters: 990, routePoints: const [], kilometerTimes: const [],
    ));
    final now = DateTime.now();
    final gps = FakeLocation()..next = fix(now);
    final controller = RunningController(location: gps);
    addTearDown(() async {
      controller.dispose();
      await gps.updates.close();
    });
    await controller.initialize();
    await controller.startPause();
    gps.updates.add(fix(now.add(const Duration(seconds: 2)), latitude: -32.9999));
    await flush();
    expect(controller.distanceMeters, greaterThan(1000));
    expect(controller.current.splits!.single.seconds, greaterThanOrEqualTo(300));
    await controller.startPause();
    expect(await controller.finish(), isTrue);
    final saved = (await TrainingStorage.getTrainings()).single;
    expect(saved.splits!.length, 1);
    expect(saved.splits!.single.seconds, controller.lastSavedTraining!.splits!.single.seconds);
  });

  Future<(RunningController, FakeLocation, DateTime)> autoPauseFixture() async {
    final now = DateTime.now();
    final start = now.subtract(const Duration(seconds: 12));
    final gps = FakeLocation()..next = fix(start, speedAccuracy: 0.2);
    final controller = RunningController(location: gps);
    addTearDown(() async {
      controller.dispose();
      await gps.updates.close();
    });
    await controller.initialize();
    expect(controller.autoPauseEnabled, isFalse);
    await controller.setAutoPauseEnabled(true);
    expect(await TrainingStorage.getAutoPauseEnabled(), isTrue);
    await controller.startPause();
    for (var second = 2; second <= 12; second += 2) {
      gps.updates.add(fix(start.add(Duration(seconds: second)), speedAccuracy: 0.2));
    }
    await flush();
    expect(controller.autoPaused, isTrue);
    expect(controller.running, isFalse);
    expect(controller.tracking, isTrue);
    return (controller, gps, now);
  }

  test('automatic pause retains stream and resumes with a separate segment', () async {
    final (controller, gps, now) = await autoPauseFixture();
    final pausedTime = controller.seconds;
    expect((await TrainingStorage.getActiveTraining())!.durationSeconds, pausedTime);
    gps.updates.add(fix(now.add(const Duration(seconds: 2)), latitude: -32.9999,
      speed: 3, speedAccuracy: 0.2));
    await flush();
    expect(controller.running, isTrue);
    expect(controller.autoPaused, isFalse);
    expect(controller.distanceMeters, 0);
    expect(controller.route.value.length, 2);
    gps.updates.add(fix(now.add(const Duration(seconds: 4)), latitude: -32.9998,
      speed: 3, speedAccuracy: 0.2));
    await flush();
    expect(controller.distanceMeters, greaterThan(10));
    expect(await controller.finish(), isTrue);
  });

  test('manual pause overrides auto pause and cannot resume from movement', () async {
    final (controller, gps, now) = await autoPauseFixture();
    await controller.startPause();
    expect(controller.tracking, isFalse);
    gps.updates.add(fix(now.add(const Duration(seconds: 2)), latitude: -32.9999,
      speed: 3, speedAccuracy: 0.2));
    await flush();
    expect(controller.running, isFalse);
    expect(controller.autoPaused, isFalse);
    expect(controller.started, isTrue);
    expect(await controller.finish(), isTrue);
  });

  test('GPS error during auto pause requires manual resume', () async {
    final (controller, gps, _) = await autoPauseFixture();
    gps.updates.addError(Exception('Sin GPS'));
    await flush();
    expect(controller.autoPaused, isFalse);
    expect(controller.tracking, isFalse);
    expect(controller.started, isTrue);
    expect(controller.status, contains('Reanuda cuando vuelva la señal'));
  });

  test('auto pause preference persists and defaults to off', () async {
    final firstGps = FakeLocation();
    final first = RunningController(location: firstGps);
    await first.initialize();
    expect(first.autoPauseEnabled, isFalse);
    await first.setAutoPauseEnabled(true);
    first.dispose();
    await firstGps.updates.close();
    final secondGps = FakeLocation();
    final second = RunningController(location: secondGps);
    addTearDown(() async {
      second.dispose();
      await secondGps.updates.close();
    });
    await second.initialize();
    expect(second.autoPauseEnabled, isTrue);
    await second.setAutoPauseEnabled(false);
    expect(await TrainingStorage.getAutoPauseEnabled(), isFalse);
  });

  test('goal persists with checkpoint, cannot change during a run and clears on finish', () async {
    final gps = FakeLocation();
    final controller = RunningController(location: gps);
    addTearDown(() async {
      controller.dispose();
      await gps.updates.close();
    });
    await controller.initialize();
    controller.setGoal(const TrainingGoal(GoalKind.distance, 5000));
    await controller.startPause();
    expect((await TrainingStorage.getActiveTraining())!.goal?.target, 5000);
    controller.setGoal(const TrainingGoal(GoalKind.time, 1800));
    expect(controller.goal?.target, 5000);
    expect(await controller.finish(), isTrue);
    expect(controller.goal, isNull);
    expect((await TrainingStorage.getTrainings()).single.goal?.target, 5000);
  });

  test('restored goal is reached without automatically stopping the run', () async {
    await TrainingStorage.saveActiveTraining(TrainingRecord(
      id: 'goal-restored', startTime: DateTime.now(), durationSeconds: 60,
      distanceMeters: 95, routePoints: const [],
      goal: const TrainingGoal(GoalKind.distance, 100),
    ));
    final now = DateTime.now();
    final gps = FakeLocation()..next = fix(now);
    final controller = RunningController(location: gps);
    addTearDown(() async {
      controller.dispose();
      await gps.updates.close();
    });
    await controller.initialize();
    expect(controller.goal?.target, 100);
    expect(controller.goalReached, isFalse);
    await controller.startPause();
    gps.updates.add(fix(now.add(const Duration(seconds: 2)), latitude: -32.9999));
    await flush();
    expect(controller.goalReached, isTrue);
    expect(controller.running, isTrue);
    await controller.startPause();
    expect(controller.goalReached, isTrue);
    expect(await controller.discard(), isTrue);
    expect(controller.goal, isNull);
    expect(await TrainingStorage.getTrainings(), isEmpty);
  });
}
