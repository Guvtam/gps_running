import 'package:flutter_test/flutter_test.dart';
import 'package:gps_running/training_progress.dart';

import 'training_history_test.dart' show training;

void main() {
  final now = DateTime(2026, 12, 23, 12);

  test('eight weeks include empty weeks and respect Monday boundaries', () {
    final progress = TrainingProgress.fromTrainings([
      training('outside', DateTime(2026, 11, 1, 23, 59), meters: 4000),
      training('first', DateTime(2026, 11, 2), meters: 1000),
      training('sunday', DateTime(2026, 12, 20, 23, 59), meters: 2000),
      training('monday', DateTime(2026, 12, 21), meters: 3000),
      training('today', now, meters: 4000),
      training('future', DateTime(2026, 12, 24), meters: 5000),
    ], now);
    expect(progress.weeks.length, 8);
    expect(progress.weeks.first.start, DateTime(2026, 11, 2));
    expect(progress.weeks.first.summary.distanceKm, 1);
    expect(progress.weeks[1].summary.count, 0);
    expect(progress.previousWeek.summary.distanceKm, 2);
    expect(progress.currentWeek.summary.distanceKm, 7);
    expect(progress.currentWeek.summary.count, 2);
    expect(progress.currentWeek.end, DateTime(2026, 12, 27));
  });

  test('records use all dates and fastest average requires one kilometer', () {
    final progress = TrainingProgress.fromTrainings([
      training('longest', DateTime(2025), meters: 12000, seconds: 4800),
      training('fastest', DateTime(2026, 12, 18), meters: 5000, seconds: 1500),
      training('too-short', DateTime(2026, 12, 20), meters: 500, seconds: 40),
      training('invalid', DateTime(2026, 12, 20), meters: 99999, seconds: 0),
    ], now);
    expect(progress.longest?.id, 'longest');
    expect(progress.fastestAverage?.id, 'fastest');
    expect(progress.fastestAverage?.averagePaceSecondsPerKm, 300);
  });

  test('invalid data and empty history do not generate records', () {
    final progress = TrainingProgress.fromTrainings([
      training('negative', now, meters: -100),
      training('nan', now, meters: double.nan),
      training('zero-duration', now, meters: 1000, seconds: 0),
    ], now);
    expect(progress.longest, isNull);
    expect(progress.fastestAverage, isNull);
    expect(progress.currentWeek.summary.count, 0);
    expect(progress.weeks.every((w) => w.summary.distanceMeters == 0), isTrue);
  });

  test('identical instants in local and UTC count in same calendar week', () {
    final date = DateTime(2026, 12, 21);
    final progress = TrainingProgress.fromTrainings([
      training('local', date),
      training('utc', date.toUtc()),
    ], now);
    expect(progress.currentWeek.summary.count, 2);
  });

  test('record ties use earliest activity independent of input order', () {
    final progress = TrainingProgress.fromTrainings([
      training('later', DateTime(2026, 12, 22)),
      training('earlier', DateTime(2026, 12, 21)),
    ], now);
    expect(progress.longest?.id, 'earlier');
    expect(progress.fastestAverage?.id, 'earlier');
  });
}
