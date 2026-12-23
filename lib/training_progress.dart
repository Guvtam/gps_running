import 'training_history.dart';
import 'training_record.dart';

/// Weekly volume is grouped by local calendar dates, not 168-hour intervals
/// (which can be incorrect during daylight-saving time changes).
class TrainingWeek {
  const TrainingWeek(this.start, this.summary);

  final DateTime start;
  final TrainingSummary summary;

  DateTime get end => DateTime(start.year, start.month, start.day + 6);
}

class TrainingProgress {
  const TrainingProgress._({
    required this.weeks,
    required this.longest,
    required this.fastestAverage,
  });

  final List<TrainingWeek> weeks;
  final TrainingRecord? longest;
  final TrainingRecord? fastestAverage;

  TrainingWeek get currentWeek => weeks.last;
  TrainingWeek get previousWeek => weeks[weeks.length - 2];

  factory TrainingProgress.fromTrainings(
    Iterable<TrainingRecord> trainings,
    DateTime now,
  ) {
    final local = now.toLocal();
    final monday = DateTime(local.year, local.month, local.day - local.weekday + 1);
    final starts = List.generate(8, (i) =>
      DateTime(monday.year, monday.month, monday.day - (7 - i) * 7));
    final buckets = List.generate(8, (_) => <TrainingRecord>[]);
    TrainingRecord? longest;
    TrainingRecord? fastest;

    for (final record in trainings) {
      if (!record.distanceMeters.isFinite ||
          record.distanceMeters < 0 ||
          record.durationSeconds <= 0 ||
          record.startTime.isAfter(now)) {
        continue;
      }
      final date = record.startTime.toLocal();
      for (var i = starts.length - 1; i >= 0; i--) {
        if (!date.isBefore(starts[i])) {
          buckets[i].add(record);
          break;
        }
      }
      if (record.distanceMeters > 0 &&
          (longest == null || record.distanceMeters > longest.distanceMeters ||
            (record.distanceMeters == longest.distanceMeters &&
             record.startTime.isBefore(longest.startTime)))) {
        longest = record;
      }
      // This is the average over an entire activity, not a timed 1 km split.
      if (record.distanceMeters >= 1000 &&
          (fastest == null ||
           record.averagePaceSecondsPerKm < fastest.averagePaceSecondsPerKm ||
           (record.averagePaceSecondsPerKm == fastest.averagePaceSecondsPerKm &&
            record.startTime.isBefore(fastest.startTime)))) {
        fastest = record;
      }
    }

    return TrainingProgress._(
      weeks: List.unmodifiable([
        for (var i = 0; i < starts.length; i++)
          TrainingWeek(starts[i], TrainingSummary.fromTrainings(buckets[i])),
      ]),
      longest: longest,
      fastestAverage: fastest,
    );
  }
}
