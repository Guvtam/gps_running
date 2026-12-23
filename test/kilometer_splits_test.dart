import 'package:flutter_test/flutter_test.dart';
import 'package:gps_running/kilometer_splits.dart';
import 'package:gps_running/training_record.dart';

void main() {
  test('interpolates the crossing instead of using the next GPS fix time', () {
    expect(kilometerCrossings(previousMeters: 990, totalMeters: 1010,
      previousSeconds: 299, elapsedSeconds: 303), [301]);
  });
  test('handles more than one crossing and exact boundaries', () {
    expect(kilometerCrossings(previousMeters: 500, totalMeters: 3000,
      previousSeconds: 150, elapsedSeconds: 900), [300, 600, 900]);
    expect(kilometerCrossings(previousMeters: 3000, totalMeters: 3010,
      previousSeconds: 900, elapsedSeconds: 905), isEmpty);
    expect(kilometerCrossings(previousMeters: 3010, totalMeters: 3010,
      previousSeconds: 905, elapsedSeconds: 920), isEmpty);
  });
  test('computes individual pace from cumulative crossing times', () {
    final splits = completedSplits([360, 690, 990])!;
    expect(splits.map((s) => s.seconds), [360, 330, 300]);
    expect(splits.last.accumulatedSeconds, 990);
    expect(splits.last.paceSecondsPerKm, 300);
  });
  test('invalid and missing metadata never invent splits', () {
    expect(validatedCrossings(null, 2000, 600), isNull);
    expect(validatedCrossings([300], 2000, 600), isNull);
    expect(validatedCrossings([300, 200], 2000, 600), isNull);
    expect(validatedCrossings([300, 601], 2000, 600), isNull);
    expect(validatedCrossings([300, '600'], 2000, 600), isNull);
    expect(completedSplits([0])!.single.paceSecondsPerKm, isNull);
  });
  test('serialization preserves new timing and reads legacy history', () {
    final record = TrainingRecord(id: 'id', startTime: DateTime(2026),
      durationSeconds: 700, distanceMeters: 2200, routePoints: const [],
      kilometerTimes: const [320, 640]);
    final json = record.toJson();
    expect(TrainingRecord.fromJson(json).splits!.map((s) => s.seconds), [320, 320]);
    json.remove('kilometerTimes');
    final legacy = TrainingRecord.fromJson(json);
    expect(legacy.splits, isNull);
    expect(legacy.distanceMeters, 2200);
  });
}
