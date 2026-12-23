import 'package:flutter_test/flutter_test.dart';
import 'package:gps_running/training_goal.dart';
import 'package:gps_running/training_record.dart';

void main() {
  test('supports decimal km in comma or dot notation and whole minutes', () {
    expect(TrainingGoal.fromInput(GoalKind.distance, '12,5')?.target, 12500);
    expect(TrainingGoal.fromInput(GoalKind.distance, '21.1')?.target, 21100);
    expect(TrainingGoal.fromInput(GoalKind.time, '45')?.target, 2700);
  });

  test('rejects malformed, nonpositive and out of bounds inputs', () {
    for (final value in ['0', '-1', '0.01', '201', 'NaN', '1e2', '5.0001', 'abc', '']) {
      expect(TrainingGoal.fromInput(GoalKind.distance, value), isNull, reason: value);
    }
    for (final value in ['0', '1.5', '1441', 'Infinity']) {
      expect(TrainingGoal.fromInput(GoalKind.time, value), isNull, reason: value);
    }
  });

  test('distance progress is bounded and completion requires the full target', () {
    const goal = TrainingGoal(GoalKind.distance, 5000);
    expect(goal.progress(distanceMeters: 2500, durationSeconds: 200), 0.5);
    expect(goal.reached(distanceMeters: 4999.9, durationSeconds: 1800), isFalse);
    expect(goal.reached(distanceMeters: 5000, durationSeconds: 1800), isTrue);
    expect(goal.progress(distanceMeters: 7000, durationSeconds: 2000), 1);
    expect(goal.progress(distanceMeters: double.nan, durationSeconds: 0), 0);
  });

  test('time progress uses active duration and ignores distance', () {
    const goal = TrainingGoal(GoalKind.time, 1800);
    expect(goal.progress(distanceMeters: 10000, durationSeconds: 900), 0.5);
    expect(goal.reached(distanceMeters: 0, durationSeconds: 1800), isTrue);
  });

  test('goal round trips and missing or invalid metadata preserves older records', () {
    final record = TrainingRecord(
      id: 'goal', startTime: DateTime(2026), durationSeconds: 1000,
      distanceMeters: 2500, routePoints: const [],
      goal: const TrainingGoal(GoalKind.distance, 5000),
    );
    final json = record.toJson();
    final restored = TrainingRecord.fromJson(json);
    expect(restored.goal?.target, 5000);
    expect(restored.goal?.kind, GoalKind.distance);
    json['goal'] = {'kind': 'time', 'target': -1};
    expect(TrainingRecord.fromJson(json).goal, isNull);
    json.remove('goal');
    expect(TrainingRecord.fromJson(json).distanceMeters, 2500);
    expect(TrainingRecord.fromJson(json).goal, isNull);
  });
}
