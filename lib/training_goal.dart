enum GoalKind { distance, time }

/// The target is stored in metres or active seconds, never in display units.
class TrainingGoal {
  const TrainingGoal(this.kind, this.target);

  final GoalKind kind;
  final int target;

  bool get isValid => switch (kind) {
    GoalKind.distance => target >= 100 && target <= 200000,
    GoalKind.time => target >= 60 && target <= 86400,
  };

  double value({required double distanceMeters, required int durationSeconds}) =>
      kind == GoalKind.distance ? distanceMeters : durationSeconds.toDouble();

  double progress({required double distanceMeters, required int durationSeconds}) {
    final actual = value(distanceMeters: distanceMeters, durationSeconds: durationSeconds);
    if (!isValid || !actual.isFinite || actual <= 0) return 0;
    return (actual / target).clamp(0.0, 1.0).toDouble();
  }

  bool reached({required double distanceMeters, required int durationSeconds}) =>
      progress(distanceMeters: distanceMeters, durationSeconds: durationSeconds) >= 1;

  Map<String, dynamic> toJson() => {'kind': kind.name, 'target': target};

  static TrainingGoal? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final kind = switch (raw['kind']) {
      'distance' => GoalKind.distance,
      'time' => GoalKind.time,
      _ => null,
    };
    final target = raw['target'];
    if (kind == null || target is! int) return null;
    final goal = TrainingGoal(kind, target);
    return goal.isValid ? goal : null;
  }

  /// UI accepts decimal kilometres (comma/dot) or whole minutes.
  static TrainingGoal? fromInput(GoalKind kind, String input) {
    final normalized = input.trim().replaceAll(',', '.');
    final valid = kind == GoalKind.distance
        ? RegExp(r'^\d+(\.\d{1,3})?$').hasMatch(normalized)
        : RegExp(r'^\d+$').hasMatch(normalized);
    if (!valid) return null;
    final value = double.tryParse(normalized);
    if (value == null || !value.isFinite ||
        value > (kind == GoalKind.distance ? 200 : 1440)) {
      return null;
    }
    final goal = TrainingGoal(
      kind, (value * (kind == GoalKind.distance ? 1000 : 60)).round(),
    );
    return goal.isValid ? goal : null;
  }
}
