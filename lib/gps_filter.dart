import 'dart:math' as math;

import 'package:geolocator/geolocator.dart';

/// Filters GPS fixes while keeping signal quality separate from movement.
class GpsFilter {
  static const maxSignalGap = Duration(seconds: 30);
  static const double maxRunningSpeed = 8.0;

  Position? _anchor;
  Position? _lastReliableFix;

  /// Updates even when a reliable fix shows no measurable movement.
  DateTime? get lastReliableTimestamp => _lastReliableFix?.timestamp;

  void reset() {
    _anchor = null;
    _lastReliableFix = null;
  }

  static bool usable(Position p, DateTime now) {
    final age = now.difference(p.timestamp);
    return p.latitude.isFinite && p.longitude.isFinite &&
        p.latitude.abs() <= 90 && p.longitude.abs() <= 180 &&
        p.accuracy.isFinite && p.accuracy > 0 && p.accuracy <= 15 &&
        age >= const Duration(seconds: -5) &&
        age <= const Duration(seconds: 15);
  }

  double _distance(Position a, Position b) => Geolocator.distanceBetween(
    a.latitude, a.longitude, b.latitude, b.longitude,
  );

  /// Null: no movement to record or rejected fix.
  /// Zero: first point or a new segment after signal loss.
  /// Positive: distance to accumulate.
  double? accept(Position p, DateTime now) {
    if (!usable(p, now)) return null;
    final last = _lastReliableFix;
    final anchor = _anchor;
    if (last == null || anchor == null) {
      _lastReliableFix = p;
      _anchor = p;
      return 0;
    }

    final interval = p.timestamp.difference(last.timestamp);
    if (interval <= Duration.zero) return null;
    if (interval > maxSignalGap) {
      // Never connect or count the missing portion of a route.
      _lastReliableFix = p;
      _anchor = p;
      return 0;
    }

    final seconds = interval.inMicroseconds / 1000000;
    final step = _distance(last, p);
    final metres = _distance(anchor, p);
    if (!step.isFinite || !metres.isFinite) return null;

    // Check against the most recent reliable fix, not an old stationary
    // anchor whose elapsed time would permit an unrealistic jump.
    if (step / seconds > maxRunningSpeed) return null;

    _lastReliableFix = p;
    final minimum = math.max(
      5.0, math.max(anchor.accuracy, p.accuracy) * 0.6,
    );
    if (metres < minimum) return null;

    // Accumulate slow walking relative to the last recorded route point.
    _anchor = p;
    return metres;
  }
}
