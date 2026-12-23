import 'package:flutter/material.dart';

import 'formatters.dart';
import 'training_goal.dart';

String goalLabel(TrainingGoal goal) => goal.kind == GoalKind.distance
    ? '${goal.target % 1000 == 0 ? goal.target ~/ 1000 : goal.target / 1000} km'
    : formatDuration(goal.target);

/// A wrapper distinguishes clearing the goal from dismissing the dialog.
class GoalSelection {
  const GoalSelection(this.goal);
  final TrainingGoal? goal;
}

class TrainingGoalDialog extends StatefulWidget {
  const TrainingGoalDialog({super.key, this.initial});
  final TrainingGoal? initial;

  @override
  State<TrainingGoalDialog> createState() => _TrainingGoalDialogState();
}

class _TrainingGoalDialogState extends State<TrainingGoalDialog> {
  final _form = GlobalKey<FormState>();
  late GoalKind _kind;
  late TextEditingController _input;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _kind = initial?.kind ?? GoalKind.distance;
    _input = TextEditingController(text: initial == null ? '5' :
      _kind == GoalKind.distance ? (initial.target / 1000).toString() :
        (initial.target ~/ 60).toString());
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _choose(GoalKind kind) {
    if (_kind == kind) return;
    setState(() {
      _kind = kind;
      _input.text = kind == GoalKind.distance ? '5' : '30';
    });
  }

  @override
  Widget build(BuildContext context) {
    final distance = _kind == GoalKind.distance;
    return AlertDialog(
      title: const Text('Objetivo de entrenamiento'),
      content: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(spacing: 8, children: [
                ChoiceChip(label: const Text('Distancia'),
                  selected: distance, onSelected: (_) => _choose(GoalKind.distance)),
                ChoiceChip(label: const Text('Tiempo'),
                  selected: !distance, onSelected: (_) => _choose(GoalKind.time)),
              ]),
              const SizedBox(height: 12),
              Wrap(spacing: 8, children: [
                for (final preset in distance ? ['3', '5', '10', '21.1'] : ['15', '30', '45', '60'])
                  ActionChip(
                    label: Text('$preset ${distance ? 'km' : 'min'}'),
                    onPressed: () => _input.text = preset,
                  ),
              ]),
              const SizedBox(height: 12),
              TextFormField(
                key: const ValueKey('goal_input'),
                controller: _input,
                keyboardType: TextInputType.numberWithOptions(decimal: distance),
                decoration: InputDecoration(
                  labelText: distance ? 'Distancia (km)' : 'Tiempo (minutos)',
                  helperText: distance ? '0,1 a 200 km' : '1 a 1440 minutos',
                ),
                validator: (value) => TrainingGoal.fromInput(_kind, value ?? '') == null
                  ? 'Ingresa una meta válida' : null,
              ),
              const SizedBox(height: 12),
              const Text('Al completar la meta podrás seguir registrando tu carrera.'),
            ],
          ),
        ),
      ),
      actions: [
        if (widget.initial != null)
          TextButton(onPressed: () => Navigator.pop(context, const GoalSelection(null)),
            child: const Text('Quitar objetivo')),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          key: const ValueKey('save_goal'),
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            Navigator.pop(context, GoalSelection(TrainingGoal.fromInput(_kind, _input.text)));
          },
          child: const Text('Establecer'),
        ),
      ],
    );
  }
}

class GoalProgressCard extends StatelessWidget {
  const GoalProgressCard({
    super.key,
    required this.goal,
    required this.distanceMeters,
    required this.durationSeconds,
    this.finished = false,
  });

  final TrainingGoal goal;
  final double distanceMeters;
  final int durationSeconds;
  final bool finished;

  @override
  Widget build(BuildContext context) {
    final progress = goal.progress(distanceMeters: distanceMeters, durationSeconds: durationSeconds);
    final reached = progress >= 1;
    final actual = goal.kind == GoalKind.distance
        ? '${(distanceMeters / 1000).toStringAsFixed(2)} km'
        : formatDuration(durationSeconds);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(reached ? Icons.check_circle : Icons.flag_outlined,
              color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(child: Text(reached ? 'Objetivo alcanzado' :
              finished ? 'Objetivo no alcanzado' : 'Objetivo de entrenamiento',
              style: const TextStyle(fontWeight: FontWeight.bold))),
            Text('${(progress * 100).floor()}%'),
          ]),
          const SizedBox(height: 8),
          Text('$actual / ${goalLabel(goal)}',
            key: const ValueKey('goal_progress_value')),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            key: const ValueKey('goal_progress_bar'),
            value: progress,
            semanticsLabel: 'Avance del objetivo',
          ),
        ]),
      ),
    );
  }
}
), '').replaceFirst(RegExp(r'\.'
    : formatDuration(goal.target);

/// A wrapper distinguishes clearing the goal from dismissing the dialog.
class GoalSelection {
  const GoalSelection(this.goal);
  final TrainingGoal? goal;
}

class TrainingGoalDialog extends StatefulWidget {
  const TrainingGoalDialog({super.key, this.initial});
  final TrainingGoal? initial;

  @override
  State<TrainingGoalDialog> createState() => _TrainingGoalDialogState();
}

class _TrainingGoalDialogState extends State<TrainingGoalDialog> {
  final _form = GlobalKey<FormState>();
  late GoalKind _kind;
  late TextEditingController _input;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _kind = initial?.kind ?? GoalKind.distance;
    _input = TextEditingController(text: initial == null ? '5' :
      _kind == GoalKind.distance ? (initial.target / 1000).toString() :
        (initial.target ~/ 60).toString());
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _choose(GoalKind kind) {
    if (_kind == kind) return;
    setState(() {
      _kind = kind;
      _input.text = kind == GoalKind.distance ? '5' : '30';
    });
  }

  @override
  Widget build(BuildContext context) {
    final distance = _kind == GoalKind.distance;
    return AlertDialog(
      title: const Text('Objetivo de entrenamiento'),
      content: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(spacing: 8, children: [
                ChoiceChip(label: const Text('Distancia'),
                  selected: distance, onSelected: (_) => _choose(GoalKind.distance)),
                ChoiceChip(label: const Text('Tiempo'),
                  selected: !distance, onSelected: (_) => _choose(GoalKind.time)),
              ]),
              const SizedBox(height: 12),
              Wrap(spacing: 8, children: [
                for (final preset in distance ? ['3', '5', '10', '21.1'] : ['15', '30', '45', '60'])
                  ActionChip(
                    label: Text('$preset ${distance ? 'km' : 'min'}'),
                    onPressed: () => _input.text = preset,
                  ),
              ]),
              const SizedBox(height: 12),
              TextFormField(
                key: const ValueKey('goal_input'),
                controller: _input,
                keyboardType: TextInputType.numberWithOptions(decimal: distance),
                decoration: InputDecoration(
                  labelText: distance ? 'Distancia (km)' : 'Tiempo (minutos)',
                  helperText: distance ? '0,1 a 200 km' : '1 a 1440 minutos',
                ),
                validator: (value) => TrainingGoal.fromInput(_kind, value ?? '') == null
                  ? 'Ingresa una meta válida' : null,
              ),
              const SizedBox(height: 12),
              const Text('Al completar la meta podrás seguir registrando tu carrera.'),
            ],
          ),
        ),
      ),
      actions: [
        if (widget.initial != null)
          TextButton(onPressed: () => Navigator.pop(context, const GoalSelection(null)),
            child: const Text('Quitar objetivo')),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          key: const ValueKey('save_goal'),
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            Navigator.pop(context, GoalSelection(TrainingGoal.fromInput(_kind, _input.text)));
          },
          child: const Text('Establecer'),
        ),
      ],
    );
  }
}

class GoalProgressCard extends StatelessWidget {
  const GoalProgressCard({
    super.key,
    required this.goal,
    required this.distanceMeters,
    required this.durationSeconds,
    this.finished = false,
  });

  final TrainingGoal goal;
  final double distanceMeters;
  final int durationSeconds;
  final bool finished;

  @override
  Widget build(BuildContext context) {
    final progress = goal.progress(distanceMeters: distanceMeters, durationSeconds: durationSeconds);
    final reached = progress >= 1;
    final actual = goal.kind == GoalKind.distance
        ? '${(distanceMeters / 1000).toStringAsFixed(2)} km'
        : formatDuration(durationSeconds);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(reached ? Icons.check_circle : Icons.flag_outlined,
              color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(child: Text(reached ? 'Objetivo alcanzado' :
              finished ? 'Objetivo no alcanzado' : 'Objetivo de entrenamiento',
              style: const TextStyle(fontWeight: FontWeight.bold))),
            Text('${(progress * 100).floor()}%'),
          ]),
          const SizedBox(height: 8),
          Text('$actual / ${goalLabel(goal)}',
            key: const ValueKey('goal_progress_value')),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            key: const ValueKey('goal_progress_bar'),
            value: progress,
            semanticsLabel: 'Avance del objetivo',
          ),
        ]),
      ),
    );
  }
}
), '')} km'
    : formatDuration(goal.target);

/// A wrapper distinguishes clearing the goal from dismissing the dialog.
class GoalSelection {
  const GoalSelection(this.goal);
  final TrainingGoal? goal;
}

class TrainingGoalDialog extends StatefulWidget {
  const TrainingGoalDialog({super.key, this.initial});
  final TrainingGoal? initial;

  @override
  State<TrainingGoalDialog> createState() => _TrainingGoalDialogState();
}

class _TrainingGoalDialogState extends State<TrainingGoalDialog> {
  final _form = GlobalKey<FormState>();
  late GoalKind _kind;
  late TextEditingController _input;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _kind = initial?.kind ?? GoalKind.distance;
    _input = TextEditingController(text: initial == null ? '5' :
      _kind == GoalKind.distance ? (initial.target / 1000).toString() :
        (initial.target ~/ 60).toString());
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _choose(GoalKind kind) {
    if (_kind == kind) return;
    setState(() {
      _kind = kind;
      _input.text = kind == GoalKind.distance ? '5' : '30';
    });
  }

  @override
  Widget build(BuildContext context) {
    final distance = _kind == GoalKind.distance;
    return AlertDialog(
      title: const Text('Objetivo de entrenamiento'),
      content: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(spacing: 8, children: [
                ChoiceChip(label: const Text('Distancia'),
                  selected: distance, onSelected: (_) => _choose(GoalKind.distance)),
                ChoiceChip(label: const Text('Tiempo'),
                  selected: !distance, onSelected: (_) => _choose(GoalKind.time)),
              ]),
              const SizedBox(height: 12),
              Wrap(spacing: 8, children: [
                for (final preset in distance ? ['3', '5', '10', '21.1'] : ['15', '30', '45', '60'])
                  ActionChip(
                    label: Text('$preset ${distance ? 'km' : 'min'}'),
                    onPressed: () => _input.text = preset,
                  ),
              ]),
              const SizedBox(height: 12),
              TextFormField(
                key: const ValueKey('goal_input'),
                controller: _input,
                keyboardType: TextInputType.numberWithOptions(decimal: distance),
                decoration: InputDecoration(
                  labelText: distance ? 'Distancia (km)' : 'Tiempo (minutos)',
                  helperText: distance ? '0,1 a 200 km' : '1 a 1440 minutos',
                ),
                validator: (value) => TrainingGoal.fromInput(_kind, value ?? '') == null
                  ? 'Ingresa una meta válida' : null,
              ),
              const SizedBox(height: 12),
              const Text('Al completar la meta podrás seguir registrando tu carrera.'),
            ],
          ),
        ),
      ),
      actions: [
        if (widget.initial != null)
          TextButton(onPressed: () => Navigator.pop(context, const GoalSelection(null)),
            child: const Text('Quitar objetivo')),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          key: const ValueKey('save_goal'),
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            Navigator.pop(context, GoalSelection(TrainingGoal.fromInput(_kind, _input.text)));
          },
          child: const Text('Establecer'),
        ),
      ],
    );
  }
}

class GoalProgressCard extends StatelessWidget {
  const GoalProgressCard({
    super.key,
    required this.goal,
    required this.distanceMeters,
    required this.durationSeconds,
    this.finished = false,
  });

  final TrainingGoal goal;
  final double distanceMeters;
  final int durationSeconds;
  final bool finished;

  @override
  Widget build(BuildContext context) {
    final progress = goal.progress(distanceMeters: distanceMeters, durationSeconds: durationSeconds);
    final reached = progress >= 1;
    final actual = goal.kind == GoalKind.distance
        ? '${(distanceMeters / 1000).toStringAsFixed(2)} km'
        : formatDuration(durationSeconds);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(reached ? Icons.check_circle : Icons.flag_outlined,
              color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(child: Text(reached ? 'Objetivo alcanzado' :
              finished ? 'Objetivo no alcanzado' : 'Objetivo de entrenamiento',
              style: const TextStyle(fontWeight: FontWeight.bold))),
            Text('${(progress * 100).floor()}%'),
          ]),
          const SizedBox(height: 8),
          Text('$actual / ${goalLabel(goal)}',
            key: const ValueKey('goal_progress_value')),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            key: const ValueKey('goal_progress_bar'),
            value: progress,
            semanticsLabel: 'Avance del objetivo',
          ),
        ]),
      ),
    );
  }
}
