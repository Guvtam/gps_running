import 'package:flutter_test/flutter_test.dart';
import 'package:gps_running/auto_pause_detector.dart';

void main() {
  final start = DateTime(2026);
  AutoPauseDecision observe(AutoPauseDetector detector, int second, {
    double accuracy = 5, double speed = 0, double speedAccuracy = 0.2,
    double? meters, bool paused = false,
  }) => detector.observe(
    timestamp: start.add(Duration(seconds: second)), accuracy: accuracy,
    speed: speed, speedAccuracy: speedAccuracy, acceptedMeters: meters,
    paused: paused,
  );

  test('ten seconds of consecutive reliable stationary fixes trigger pause', () {
    final detector = AutoPauseDetector();
    for (var second = 0; second < 10; second += 2) {
      expect(observe(detector, second), AutoPauseDecision.none);
    }
    expect(observe(detector, 10), AutoPauseDecision.pause);
  });

  test('slow motion and unreliable speed never prove stationary', () {
    final detector = AutoPauseDetector();
    for (var second = 0; second <= 20; second += 2) {
      expect(observe(detector, second, speed: 0.9), AutoPauseDecision.none);
      expect(observe(detector, second + 1, speedAccuracy: 0), AutoPauseDecision.none);
    }
  });

  test('signal gap invalidates the stationary window', () {
    final detector = AutoPauseDetector();
    expect(observe(detector, 0), AutoPauseDecision.none);
    expect(observe(detector, 2), AutoPauseDecision.none);
    expect(observe(detector, 14), AutoPauseDecision.none);
    expect(observe(detector, 16), AutoPauseDecision.none);
    expect(observe(detector, 18), AutoPauseDecision.none);
  });

  test('resume needs displacement and movement evidence', () {
    final detector = AutoPauseDetector();
    expect(observe(detector, 0, paused: true, speed: 2), AutoPauseDecision.none);
    expect(observe(detector, 2, paused: true, meters: 6, speed: 2),
      AutoPauseDecision.resume);
  });

  test('resume with uncertain speed requires two good displacements', () {
    final detector = AutoPauseDetector();
    expect(observe(detector, 0, paused: true, meters: 6, speedAccuracy: 0),
      AutoPauseDecision.none);
    expect(observe(detector, 2, paused: true, meters: 6, accuracy: 12, speedAccuracy: 0),
      AutoPauseDecision.none);
    expect(observe(detector, 4, paused: true, meters: 6, speedAccuracy: 0),
      AutoPauseDecision.none);
    expect(observe(detector, 6, paused: true, meters: 6, speedAccuracy: 0),
      AutoPauseDecision.resume);
  });
}
