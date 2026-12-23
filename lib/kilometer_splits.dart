/// Derives the crossing time by linear interpolation between consecutive
/// accepted GPS points. Times are active-session seconds, not wall-clock time.
List<int> kilometerCrossings({
  required double previousMeters,
  required double totalMeters,
  required double previousSeconds,
  required double elapsedSeconds,
}) {
  if (totalMeters <= previousMeters || elapsedSeconds < previousSeconds) {
    return const [];
  }
  final first = previousMeters ~/ 1000 + 1;
  final last = totalMeters ~/ 1000;
  return [
    for (var km = first; km <= last; km++)
      (previousSeconds +
        (elapsedSeconds - previousSeconds) *
        ((km * 1000 - previousMeters) / (totalMeters - previousMeters))).floor(),
  ];
}

/// A missing/invalid timing sequence means the activity cannot reliably
/// provide splits. Do not reconstruct it from average pace.
List<int>? validatedCrossings(
  Object? raw,
  double distanceMeters,
  int durationSeconds,
) {
  if (raw is! List || !distanceMeters.isFinite || distanceMeters < 0 ||
      durationSeconds < 0 || raw.length != distanceMeters ~/ 1000) {
    return null;
  }
  final result = <int>[];
  var previous = 0;
  for (final time in raw) {
    if (time is! int || time < previous || time > durationSeconds) return null;
    result.add(time);
    previous = time;
  }
  return List.unmodifiable(result);
}

class KilometerSplit {
  const KilometerSplit(this.number, this.seconds, this.accumulatedSeconds);

  final int number;
  final int seconds;
  final int accumulatedSeconds;
  double? get paceSecondsPerKm => seconds > 0 ? seconds.toDouble() : null;
}

List<KilometerSplit>? completedSplits(List<int>? crossings) {
  if (crossings == null) return null;
  return [
    for (var i = 0; i < crossings.length; i++)
      KilometerSplit(i + 1, crossings[i] - (i == 0 ? 0 : crossings[i - 1]), crossings[i]),
  ];
}
