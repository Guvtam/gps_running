/// Conservative GPS-only pause detector. Poor or missing speed accuracy does
/// not prove that the runner stopped. All durations use GPS fix timestamps.
enum AutoPauseDecision { none, pause, resume }

class AutoPauseDetector {
  static const stationaryDuration = Duration(seconds: 10);
  static const maxObservationGap = Duration(seconds: 6);
  static const resumeWindow = Duration(seconds: 12);

  DateTime? _last;
  DateTime? _stationarySince;
  int _stationaryCount = 0;
  DateTime? _firstMovement;

  void reset() {
    _last = null;
    _stationarySince = null;
    _stationaryCount = 0;
    _firstMovement = null;
  }

  AutoPauseDecision observe({
    required DateTime timestamp,
    required double accuracy,
    required double speed,
    required double speedAccuracy,
    required double? acceptedMeters,
    required bool paused,
  }) {
    final previous = _last;
    if (previous != null &&
        (timestamp.difference(previous) <= Duration.zero ||
         timestamp.difference(previous) > maxObservationGap)) {
      reset();
    }
    _last = timestamp;

    final accurate = accuracy.isFinite && accuracy > 0 && accuracy <= 10;
    final trustedSpeed = speed.isFinite && speed >= 0 &&
        speedAccuracy.isFinite && speedAccuracy > 0 && speedAccuracy <= 0.5;
    final stationary = accurate && trustedSpeed &&
        speed + speedAccuracy <= 0.8 && acceptedMeters == null;

    if (paused) {
      // Resume only with measurable displacement. If velocity is uncertain,
      // require two accepted movements within a short observation window.
      if (!accurate || stationary) {
        _firstMovement = null;
      } else if (acceptedMeters != null && acceptedMeters > 0) {
        if ((trustedSpeed && speed - speedAccuracy >= 0.5) ||
            (_firstMovement != null &&
             timestamp.difference(_firstMovement!) <= resumeWindow)) {
          reset();
          return AutoPauseDecision.resume;
        }
        _firstMovement = timestamp;
      }
      return AutoPauseDecision.none;
    }

    if (!stationary) {
      _stationarySince = null;
      _stationaryCount = 0;
      return AutoPauseDecision.none;
    }
    _stationarySince ??= timestamp;
    _stationaryCount++;
    if (_stationaryCount >= 3 &&
        timestamp.difference(_stationarySince!) >= stationaryDuration) {
      reset();
      return AutoPauseDecision.pause;
    }
    return AutoPauseDecision.none;
  }
}
