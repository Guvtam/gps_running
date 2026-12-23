import 'package:flutter/material.dart';

import 'formatters.dart';
import 'running_theme.dart';
import 'training_progress.dart';
import 'training_record.dart';
import 'training_storage.dart';

class TrainingProgressScreen extends StatefulWidget {
  const TrainingProgressScreen({super.key, this.loadTrainings, this.now});

  final Future<List<TrainingRecord>> Function()? loadTrainings;
  final DateTime Function()? now;

  @override
  State<TrainingProgressScreen> createState() => _TrainingProgressScreenState();
}

class _TrainingProgressScreenState extends State<TrainingProgressScreen> {
  late Future<List<TrainingRecord>> _future;

  Future<List<TrainingRecord>> _load() =>
      Future.sync(widget.loadTrainings ?? TrainingStorage.getTrainings);

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<void> _refresh() async {
    final next = _load();
    setState(() { _future = next; });
    try {
      await next;
    } catch (_) {
      // FutureBuilder displays the error and retry action.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mi progreso'),
        actions: [
          IconButton(
            tooltip: 'Actualizar progreso',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: FutureBuilder<List<TrainingRecord>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  const Text('No se pudo cargar el progreso',
                    textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _refresh, child: const Text('Reintentar')),
                ],
              );
            }
            final records = snapshot.data ?? [];
            final progress = TrainingProgress.fromTrainings(
              records, (widget.now ?? DateTime.now)(),
            );
            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  _weekSummary(progress),
                  const SizedBox(height: 16),
                  _weeklyChart(context, progress),
                  const SizedBox(height: 20),
                  Text('Récords personales',
                    style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  _recordCard(
                    'Mayor distancia',
                    progress.longest,
                    (r) => '${r.distanceKm.toStringAsFixed(2)} km',
                    Icons.route,
                  ),
                  _recordCard(
                    'Mejor ritmo promedio',
                    progress.fastestAverage,
                    (r) => '${formatPace(r)} min/km',
                    Icons.speed,
                    minimum: 'En actividades de al menos 1 km.',
                  ),
                  if (records.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text('Guarda tu primer entrenamiento para ver tu evolución.'),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _weekSummary(TrainingProgress progress) {
    final current = progress.currentWeek.summary;
    final previous = progress.previousWeek.summary;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Esta semana'),
            Text('${current.distanceKm.toStringAsFixed(2)} km',
              key: const ValueKey('progress_current_distance'),
              style: const TextStyle(fontSize: 38, fontWeight: FontWeight.bold,
                fontFeatures: RunningTheme.metricNumbers, color: RunningTheme.accent)),
            const SizedBox(height: 8),
            Text('${current.count} entrenamientos · ${formatDuration(current.durationSeconds)}'),
            Text('Ritmo global: ${formatPaceSeconds(current.paceSecondsPerKm)} min/km'),
            const Divider(height: 28),
            const Text('Semana anterior (completa)'),
            Text('${previous.distanceKm.toStringAsFixed(2)} km',
              key: const ValueKey('progress_previous_distance'),
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
            Text('${previous.count} entrenamientos · ${formatDuration(previous.durationSeconds)}'),
          ],
        ),
      ),
    );
  }

  Widget _weeklyChart(BuildContext context, TrainingProgress progress) {
    final peak = progress.weeks.fold<double>(0, (max, week) =>
      week.summary.distanceMeters > max ? week.summary.distanceMeters : max);
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Distancia por semana', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            const Text('Últimas 8 semanas · lunes a domingo'),
            const SizedBox(height: 12),
            for (final week in progress.weeks)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  children: [
                    Row(children: [
                      Expanded(child: Text(
                        week == progress.currentWeek ? 'En curso' :
                          '${week.start.day}/${week.start.month} – ${week.end.day}/${week.end.month}',
                      )),
                      Text('${week.summary.distanceKm.toStringAsFixed(2)} km'),
                    ]),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: peak == 0 ? 0 : week.summary.distanceMeters / peak,
                        minHeight: 10,
                        color: week == progress.currentWeek ? colors.primary : colors.primary.withValues(alpha: 0.45),
                        backgroundColor: colors.surfaceContainerHighest,
                        semanticsLabel: 'Proporción respecto de la semana de mayor distancia',
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _recordCard(
    String title,
    TrainingRecord? record,
    String Function(TrainingRecord) value,
    IconData icon, {
    String? minimum,
  }) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const RunningTheme.accent),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title),
                Text(record == null ? 'Sin registro' : value(record),
                  style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold,
                    fontFeatures: RunningTheme.metricNumbers)),
                if (record != null)
                  Text(formatDate(record.startTime.toLocal())),
                if (minimum != null)
                  Text(minimum, style: const TextStyle(fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
