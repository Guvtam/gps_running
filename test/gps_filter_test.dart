import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:gps_running/gps_filter.dart';

Position fix(DateTime time, {double latitude = -33, double accuracy = 5, double speed = 0, double speedAccuracy = 0}) => Position(
  latitude: latitude, longitude: -71, timestamp: time, accuracy: accuracy,
  altitude: 0, altitudeAccuracy: 0, heading: 0, headingAccuracy: 0,
  speed: speed, speedAccuracy: speedAccuracy,
);

void main() {
  test('rejects stale, inaccurate and impossible fixes', () {
    final now = DateTime.now();
    final filter = GpsFilter();
    expect(filter.accept(fix(now, accuracy: 30), now), isNull);
    expect(filter.accept(fix(now.subtract(const Duration(seconds: 20))), now), isNull);
    expect(filter.accept(fix(now, latitude: double.nan), now), isNull);
    expect(filter.accept(fix(now), now), 0);
    expect(filter.accept(fix(now.add(const Duration(seconds: 2)), latitude: -32), now), isNull);
  });

  test('ignores jitter but accumulates slow walking against the last anchor', () {
    final now = DateTime.now();
    final filter = GpsFilter();
    expect(filter.accept(fix(now), now), 0);
    expect(filter.accept(fix(now.add(const Duration(seconds: 2)), latitude: -32.99999), now), isNull);
    final moved = filter.accept(fix(now.add(const Duration(seconds: 4)), latitude: -32.99994), now);
    expect(moved, closeTo(6.67, 0.2));
  });

  test('pause and signal gaps start a segment with no connecting distance', () {
    final now = DateTime.now();
    final filter = GpsFilter();
    filter.accept(fix(now), now);
    final later = now.add(const Duration(seconds: 40));
    expect(filter.accept(fix(later, latitude: -32.99), later), 0);
    filter.reset();
    expect(filter.accept(fix(later, latitude: -32.98), later), 0);
  });

  test('stationary reliable fixes do not break the route after 30 seconds', () {
    final start = DateTime.now();
    final filter = GpsFilter();
    expect(filter.accept(fix(start), start), 0);

    for (var i = 1; i <= 10; i++) {
      final time = start.add(Duration(seconds: i * 5));
      expect(filter.accept(fix(time), time), isNull);
      expect(filter.lastReliableTimestamp, time);
    }
    final moved = start.add(const Duration(seconds: 55));
    expect(filter.accept(fix(moved, latitude: -32.99994), moved),
        closeTo(6.67, 0.2));
  });

  test('an old stationary anchor cannot allow a sudden implausible jump', () {
    final start = DateTime.now();
    final filter = GpsFilter();
    filter.accept(fix(start), start);
    final resting = start.add(const Duration(seconds: 25));
    filter.accept(fix(resting), resting);
    final jump = resting.add(const Duration(seconds: 1));
    expect(filter.accept(fix(jump, latitude: -32.999), jump), isNull);
    expect(filter.lastReliableTimestamp, resting);
    final recovered = resting.add(const Duration(seconds: 3));
    expect(filter.accept(fix(recovered, latitude: -32.99994), recovered),
        closeTo(6.67, 0.2));
  });

  test('bad fixes never renew the reliable timestamp or hide a signal gap', () {
    final start = DateTime.now();
    final filter = GpsFilter();
    filter.accept(fix(start), start);
    final later = start.add(const Duration(seconds: 20));
    expect(filter.accept(fix(later, accuracy: 40), later), isNull);
    expect(filter.accept(fix(start), later), isNull);
    expect(filter.lastReliableTimestamp, start);
    final recovered = start.add(const Duration(seconds: 35));
    expect(filter.accept(fix(recovered, latitude: -32.99), recovered), 0);
    expect(filter.lastReliableTimestamp, recovered);
    filter.reset();
    expect(filter.lastReliableTimestamp, isNull);
  });
}
