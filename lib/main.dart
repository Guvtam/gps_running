
import 'dart:async';

import 'package:flutter/material.dart';

import 'running_controller.dart';
import 'training_history_screen.dart';
import 'training_progress_screen.dart';
import 'training_goal_widgets.dart';
import 'training_detail_screen.dart';
import 'route_map_screen.dart';
import 'formatters.dart';
import 'running_theme.dart';

void main() {
  runApp(const GPSRunningApp());
}

class GPSRunningApp extends StatelessWidget {
  const GPSRunningApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GPS Running',
      debugShowCheckedModeBanner: false,
      theme: RunningTheme.dark,
      home: const RunningScreen(),
    );
  }
}

class RunningScreen extends StatefulWidget {
  const RunningScreen({super.key, this.controller});

  final RunningController? controller;

  @override
  State<RunningScreen> createState() =>
      _RunningScreenState();
}

class _RunningScreenState extends State<RunningScreen>
    with WidgetsBindingObserver {
  late final RunningController _controller;
  bool _confirming = false;
  String? _announcedGoalId;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? RunningController();
    WidgetsBinding.instance.addObserver(this);
    _controller.addListener(_refresh);
    unawaited(_controller.initialize());
  }

  void _refresh() {
    if (!mounted) return;
    setState(() {});
    if (!_controller.goalReached) return;
    final id = _controller.current.id;
    if (_announcedGoalId == id) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _announcedGoalId == id || !_controller.goalReached ||
          _controller.current.id != id || ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      _announcedGoalId = id;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('¡Objetivo alcanzado! Puedes seguir entrenando.')),
      );
    });
  }

  Future<void> _configureGoal() async {
    final selection = await showDialog<GoalSelection>(
      context: context, builder: (_) => TrainingGoalDialog(initial: _controller.goal),
    );
    if (!mounted || selection == null) return;
    _controller.setGoal(selection.goal);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      unawaited(_controller.checkpoint());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_refresh);
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  Future<bool> _confirmEnd({required bool discard}) async {
    if (_confirming || _controller.busy || !_controller.started) return false;
    setState(() => _confirming = true);
    final snapshot = _controller.current;
    try {
      return await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(discard ? '¿Descartar esta carrera?' : '¿Finalizar y guardar?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${snapshot.distanceKm.toStringAsFixed(2)} km · '
                  '${formatDuration(snapshot.durationSeconds)}'),
              const SizedBox(height: 12),
              Text(discard
                  ? 'Esta carrera no se guardará. Tus entrenamientos anteriores se conservarán.'
                  : 'Se detendrá el registro y se guardará el entrenamiento en tu historial.'),
              if (_controller.tracking) ...[
                const SizedBox(height: 12),
                Text(_controller.autoPaused
                    ? 'La detección de movimiento continúa hasta que confirmes.'
                    : 'El registro continúa hasta que confirmes.'),
              ],
            ],
          ),
          actions: [
            TextButton(
              key: const ValueKey('end_cancel'),
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Volver'),
            ),
            FilledButton(
              key: ValueKey(discard ? 'discard_confirm' : 'save_confirm'),
              style: discard ? FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
              ) : null,
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(discard ? 'Descartar carrera' : 'Guardar entrenamiento'),
            ),
          ],
        ),
      ) ?? false;
    } finally {
      if (mounted) setState(() => _confirming = false);
    }
  }

  Future<void> _finish() async {
    if (!await _confirmEnd(discard: false) || !mounted) return;
    final success = await _controller.finish();
    if (!mounted || !success) return;
    final saved = _controller.lastSavedTraining;
    if (saved != null) {
      await Navigator.push(context, MaterialPageRoute(
        builder: (_) => TrainingDetailScreen(training: saved),
      ));
    }
  }

  Future<void> _discard() async {
    if (!await _confirmEnd(discard: true) || !mounted) return;
    final success = await _controller.discard();
    if (!mounted || !success) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Carrera descartada')),
    );
  }

  void _openRouteMap() {
    Navigator.push(context, MaterialPageRoute(builder: (_) => RouteMapScreen(
      routePoints: _controller.current.routePoints,
      routeSegments: _controller.current.routeSegments,
      liveSegments: _controller.route,
    )));
  }

  void _openTrainingHistory() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            const TrainingHistoryScreen(),
      ),
    );
  }

  void _openProgress() {
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => const TrainingProgressScreen(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final current = _controller.current;
    final splits = current.splits;
    final lastSplit = splits == null || splits.isEmpty ? null : splits.last;
    final disabled = _controller.busy || !_controller.ready || _confirming;
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('GPS Running'),
        actions: [
          if (_controller.started) ...[
            IconButton(
              tooltip: 'Mis entrenamientos',
              onPressed: _openTrainingHistory,
              icon: const Icon(Icons.calendar_today_outlined),
            ),
            IconButton(
              tooltip: 'Mi progreso',
              onPressed: _openProgress,
              icon: const Icon(Icons.insights),
            ),
          ],
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          key: const ValueKey('running_dashboard_scroll'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _distanceCard(current.distanceKm),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(child: _metric(
                      'TIEMPO ACTIVO', formatDuration(_controller.seconds), Icons.timer_outlined,
                    )),
                    const SizedBox(width: 10),
                    Expanded(child: _metric(
                      'RITMO PROMEDIO', '${formatPace(current)} min/km', Icons.speed,
                    )),
                  ]),
                  if (lastSplit != null && _controller.started) ...[
                    const SizedBox(height: 12),
                    Text(
                      'KM ${lastSplit.number} · ${formatPaceSeconds(lastSplit.paceSecondsPerKm)} min/km',
                      textAlign: TextAlign.center,
                      key: const ValueKey('last_kilometer'),
                      style: TextStyle(color: colors.primary, fontWeight: FontWeight.w600),
                    ),
                  ],
                  if (current.goal != null) ...[
                    const SizedBox(height: 12),
                    GoalProgressCard(
                      goal: current.goal!,
                      distanceMeters: current.distanceMeters,
                      durationSeconds: current.durationSeconds,
                    ),
                  ],
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Icon(Icons.gps_fixed, color: colors.primary, size: 22),
                            const SizedBox(width: 10),
                            Expanded(child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Seguimiento GPS', style: TextStyle(fontWeight: FontWeight.w600)),
                                const SizedBox(height: 4),
                                Text(_controller.status, style: TextStyle(color: colors.onSurfaceVariant)),
                              ],
                            )),
                          ]),
                          const SizedBox(height: 10),
                          Wrap(spacing: 8, runSpacing: 8, children: [
                            OutlinedButton.icon(
                              onPressed: disabled || _controller.tracking ? null : _controller.checkGps,
                              icon: const Icon(Icons.gps_fixed, size: 18),
                              label: const Text('Comprobar GPS'),
                            ),
                            OutlinedButton.icon(
                              onPressed: disabled ? null : _openRouteMap,
                              icon: const Icon(Icons.map_outlined, size: 18),
                              label: const Text('Ver recorrido'),
                            ),
                          ]),
                        ],
                      ),
                    ),
                  ),
                  if (_controller.storageError != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(_controller.storageError!, style: const TextStyle(color: RunningTheme.warning)),
                    ),
                  if (!_controller.ready && !_controller.busy)
                    TextButton(onPressed: _controller.initialize,
                      child: const Text('Reintentar recuperación')),
                  if (_controller.busy) ...[
                    const SizedBox(height: 12),
                    Text(_controller.operationLabel, textAlign: TextAlign.center),
                    const SizedBox(height: 8),
                    const LinearProgressIndicator(),
                  ],
                  if (!_controller.started) ...[
                    const SizedBox(height: 20),
                    Text('Preparar carrera', style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 8),
                    Card(
                      child: Column(
                        children: [
                          ListTile(
                            key: const ValueKey('configure_goal'),
                            enabled: !disabled,
                            onTap: disabled ? null : _configureGoal,
                            leading: Icon(Icons.flag_outlined, color: colors.primary),
                            title: Text(current.goal == null ? 'Configurar objetivo' : 'Cambiar objetivo'),
                            trailing: const Icon(Icons.chevron_right),
                          ),
                          const Divider(height: 1, indent: 16, endIndent: 16),
                          SwitchListTile(
                            key: const ValueKey('auto_pause_switch'),
                            title: const Text('Pausa automática'),
                            subtitle: const Text('Detectar reposo con GPS fiable'),
                            value: _controller.autoPauseEnabled,
                            onChanged: disabled ? null : _controller.setAutoPauseEnabled,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Para registrar con la pantalla bloqueada, mantén habilitada la '
                      'notificación de GPS Running y desactiva las restricciones de batería.',
                      style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: _runControls(disabled),
    );
  }

  Widget _distanceCard(double distanceKm) {
    final colors = Theme.of(context).colorScheme;
    final statusColor = _controller.autoPaused ? RunningTheme.warning :
        (_controller.tracking ? colors.primary : colors.onSurfaceVariant);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              liveRegion: true,
              child: Container(
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(32),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(
                    _controller.running ? Icons.fiber_manual_record : Icons.pause_circle_outline,
                    size: 16, color: statusColor,
                  ),
                  const SizedBox(width: 8),
                  Flexible(child: Text(_controller.sessionLabel,
                    style: TextStyle(color: statusColor, fontWeight: FontWeight.w600))),
                ]),
              ),
            ),
            const SizedBox(height: 22),
            Text('DISTANCIA', style: TextStyle(
              color: colors.onSurfaceVariant, letterSpacing: 1.6,
              fontSize: 12, fontWeight: FontWeight.w600,
            )),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
              child: Text('${distanceKm.toStringAsFixed(2)} km',
                key: const ValueKey('running_distance'),
                style: TextStyle(
                  color: colors.primary, fontSize: 57, height: 1.08,
                  fontWeight: FontWeight.w700, fontFeatures: RunningTheme.metricNumbers,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metric(String label, String value, IconData icon) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: colors.primary, size: 22),
            const SizedBox(height: 10),
            Text(label, style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11,
              fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
              child: Text(value, style: const TextStyle(
                fontSize: 24, fontWeight: FontWeight.w700,
                fontFeatures: RunningTheme.metricNumbers,
              ))),
          ],
        ),
      ),
    );
  }

  Widget _runControls(bool disabled) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Column(
          key: const ValueKey('running_fixed_controls'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ElevatedButton.icon(
              key: const ValueKey('primary_run_action'),
              style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
              onPressed: disabled ? null : _controller.startPause,
              icon: Icon(_controller.tracking ? Icons.pause : Icons.play_arrow),
              label: Text(_controller.tracking ? 'Pausar carrera' :
                _controller.started ? 'Reanudar carrera' : 'Iniciar carrera'),
            ),
            const SizedBox(height: 6),
            if (_controller.started)
              Row(children: [
                Expanded(child: OutlinedButton(
                  key: const ValueKey('finish_run'),
                  onPressed: disabled ? null : _finish,
                  child: const Text('Finalizar carrera', textAlign: TextAlign.center),
                )),
                const SizedBox(width: 8),
                Expanded(child: TextButton(
                  key: const ValueKey('discard_run'),
                  onPressed: disabled ? null : _discard,
                  child: Text('Descartar carrera', textAlign: TextAlign.center,
                    style: TextStyle(color: disabled ? colors.onSurfaceVariant : colors.error)),
                )),
              ])
            else
              Row(children: [
                Expanded(child: _navButton(
                  'Mis entrenamientos', Icons.calendar_today_outlined, _openTrainingHistory)),
                Expanded(child: _navButton('Mi progreso', Icons.insights, _openProgress)),
              ]),
          ],
        ),
      ),
    );
  }

  Widget _navButton(String label, IconData icon, VoidCallback onPressed) => TextButton(
    onPressed: onPressed,
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 20),
      const SizedBox(height: 4),
      Text(label, textAlign: TextAlign.center),
    ]),
  );
}
