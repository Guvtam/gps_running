import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'auto_pause_detector.dart';
import 'gps_filter.dart';
import 'kilometer_splits.dart';
import 'training_record.dart';
import 'training_goal.dart';
import 'training_storage.dart';

abstract class RunningLocation {
  Future<Position> prepare();
  Stream<Position> positions();
}

class PhoneRunningLocation implements RunningLocation {
  @override
  Future<Position> prepare() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw Exception('Activa la ubicación del teléfono');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception('Permiso de ubicación denegado. Revísalo en Ajustes');
    }
    final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.best,
        timeLimit: Duration(seconds: 20),
      ),
    );
    if (!GpsFilter.usable(p, DateTime.now())) {
      throw Exception('Señal GPS débil. Espera al aire libre y vuelve a intentar');
    }
    return p;
  }

  @override
  Stream<Position> positions() {
    final LocationSettings settings;
    if (defaultTargetPlatform == TargetPlatform.android && !kIsWeb) {
      settings = AndroidSettings(
        accuracy: LocationAccuracy.best,
        // Receive stationary fixes too: silence must mean missing data, not rest.
        distanceFilter: 0,
        intervalDuration: const Duration(seconds: 2),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'GPS Running · carrera activa',
          notificationText: 'Registrando tu recorrido con GPS',
          enableWakeLock: true,
          setOngoing: true,
        ),
      );
    } else {
      settings = const LocationSettings(accuracy: LocationAccuracy.best, distanceFilter: 0);
    }
    return Geolocator.getPositionStream(locationSettings: settings);
  }
}

enum RunningOperation { recovering, checkingGps, starting, pausing, saving, discarding, settings }

class RunningController extends ChangeNotifier {
  RunningController({
    RunningLocation? location,
    this.gpsSilenceTimeout = GpsFilter.maxSignalGap,
  }) : _location = location ?? PhoneRunningLocation();

  final Duration gpsSilenceTimeout;

  final RunningLocation _location;
  final Stopwatch _watch = Stopwatch();
  final GpsFilter _filter = GpsFilter();
  final AutoPauseDetector _autoPauseDetector = AutoPauseDetector();
  bool _autoPauseEnabled = false;
  bool _autoPaused = false;
  bool get autoPauseEnabled => _autoPauseEnabled;
  bool get autoPaused => _autoPaused;
  bool get tracking => running || autoPaused;
  TrainingGoal? _goal;
  TrainingGoal? get goal => _goal;
  bool get goalReached => started && (_goal?.reached(
    distanceMeters: distanceMeters, durationSeconds: seconds,
  ) ?? false);

  void setGoal(TrainingGoal? goal) {
    if (!ready || busy || started || _disposed || (goal != null && !goal.isValid)) return;
    _goal = goal;
    _notify();
  }
  final List<LatLng> _points = [];
  final List<int> _segmentStarts = [];
  final ValueNotifier<List<List<LatLng>>> route = ValueNotifier([]);
  StreamSubscription<Position>? _subscription;
  Timer? _timer;
  Timer? _signalTimer;
  Future<void> _stopping = Future<void>.value();
  int _restoredSeconds = 0;
  int _ticks = 0;
  int _generation = 0;
  DateTime? _startTime;
  String? _id;
  double _distance = 0;
  List<int>? _kilometerTimes = [];
  double _anchorElapsedSeconds = 0;
  bool _disposed = false;
  bool _checkpointPending = false;
  bool ready = false;
  RunningOperation? _operation;
  TrainingRecord? _lastSavedTraining;
  bool get busy => _operation != null;
  TrainingRecord? get lastSavedTraining => _lastSavedTraining;
  String get operationLabel => switch (_operation) {
    RunningOperation.recovering => 'Recuperando datos…',
    RunningOperation.checkingGps => 'Comprobando GPS…',
    RunningOperation.starting => 'Esperando una posición GPS precisa…',
    RunningOperation.pausing => 'Pausando carrera…',
    RunningOperation.saving => 'Guardando entrenamiento…',
    RunningOperation.discarding => 'Descartando carrera…',
    RunningOperation.settings => 'Guardando preferencia…',
    null => '',
  };
  String get sessionLabel {
    if (!ready) return 'Recuperación pendiente';
    if (autoPaused) return 'Pausa automática';
    if (running) return 'Grabando recorrido';
    return started ? 'Carrera en pausa' : 'Lista para comenzar';
  }
  String status = 'GPS sin comprobar';
  String? storageError;

  bool get running => _watch.isRunning;
  bool get started => _id != null;
  double get _elapsedSeconds => _restoredSeconds + _watch.elapsedMicroseconds / 1000000;
  int get seconds => _elapsedSeconds.floor();
  double get distanceMeters => _distance;
  TrainingRecord get current => TrainingRecord(
    id: _id ?? '', startTime: _startTime ?? DateTime.now(),
    durationSeconds: seconds, distanceMeters: _distance,
    routePoints: List.of(_points), segmentStarts: List.of(_segmentStarts),
    kilometerTimes: _kilometerTimes == null ? null : List.of(_kilometerTimes!),
    goal: _goal,
  );

  void _notify() { if (!_disposed) notifyListeners(); }

  Future<void> initialize() async {
    if (ready || busy || _disposed) return;
    _operation = RunningOperation.recovering;
    _notify();
    try {
      final active = await TrainingStorage.getActiveTraining();
      try {
        _autoPauseEnabled = await TrainingStorage.getAutoPauseEnabled();
      } catch (_) {
        _autoPauseEnabled = false;
      }
      if (_disposed) return;
      if (active != null) {
        _id = active.id;
        _startTime = active.startTime;
        _restoredSeconds = active.durationSeconds;
        _distance = active.distanceMeters;
        _goal = active.goal;
        // Older checkpoints lack crossing times; preserve the run but do not invent splits.
        _kilometerTimes = active.kilometerTimes == null ? null : List.of(active.kilometerTimes!);
        _anchorElapsedSeconds = _elapsedSeconds;
        _points.addAll(active.routePoints);
        _segmentStarts.addAll(active.segmentStarts);
        _publishRoute();
        status = 'Carrera recuperada en pausa. Puedes reanudarla o finalizarla';
      }
      ready = true;
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (running) {
          _notify();
          if (++_ticks % 5 == 0) unawaited(checkpoint());
        }
      });
    } catch (error) {
      status = 'No se pudo recuperar la carrera: $error';
      // Do not overwrite an unread checkpoint with a new session.
    } finally {
      _operation = null;
      _notify();
    }
  }

  void _publishRoute() {
    if (!_disposed) route.value = current.routeSegments;
  }

  Future<void> checkpoint() async {
    if (!started || busy || _disposed || _checkpointPending) return;
    _checkpointPending = true;
    try {
      await TrainingStorage.saveActiveTraining(current);
      storageError = null;
    } catch (error) {
      storageError = 'No se pudo respaldar la carrera: $error';
    } finally {
      _checkpointPending = false;
      _notify();
    }
  }

  Future<void> setAutoPauseEnabled(bool enabled) async {
    // Only change the policy before a run, never mid-session.
    if (!ready || busy || started || _disposed || enabled == autoPauseEnabled) return;
    _operation = RunningOperation.settings;
    _notify();
    try {
      await TrainingStorage.setAutoPauseEnabled(enabled);
      _autoPauseEnabled = enabled;
      storageError = null;
    } catch (error) {
      storageError = 'No se pudo guardar la preferencia: $error';
    } finally {
      _operation = null;
      _notify();
    }
  }

  Future<void> checkGps() async {
    if (busy || tracking || _disposed) return;
    _operation = RunningOperation.checkingGps;
    _notify();
    try {
      final p = await _location.prepare();
      status = 'GPS conectado · precisión ${p.accuracy.toStringAsFixed(1)} m';
    } catch (error) {
      status = '$error';
    } finally { _operation = null; _notify(); }
  }

  void _armSignalTimeout() {
    _signalTimer?.cancel();
    final generation = _generation;
    _signalTimer = Timer(gpsSilenceTimeout, () {
      if (!tracking || _disposed || generation != _generation) return;
      _gpsInterrupted('Sin posiciones GPS fiables durante '
          '${gpsSilenceTimeout.inSeconds} segundos', generation);
    });
  }

  void _accept(Position p) {
    if (!tracking || _disposed) return;
    final previous = _filter.lastReliableTimestamp;
    final metres = _filter.accept(p, DateTime.now());
    if (_filter.lastReliableTimestamp == previous) {
      _autoPauseDetector.reset();
      status = 'Señal GPS débil · esperando una posición fiable';
      _notify();
      return;
    }

    // Stationary but reliable fixes keep the session alive without
    // adding metres or introducing artificial breaks in the route.
    _armSignalTimeout();
    if (metres == 0) {
      _autoPauseDetector.reset();
      if (autoPaused) {
        _gpsInterrupted('Se perdió continuidad de la señal GPS', _generation);
        return;
      }
    }

    if (autoPauseEnabled && metres != 0) {
      final decision = _autoPauseDetector.observe(
        timestamp: p.timestamp, accuracy: p.accuracy,
        speed: p.speed, speedAccuracy: p.speedAccuracy,
        acceptedMeters: metres, paused: autoPaused,
      );
      if (decision == AutoPauseDecision.pause) {
        _watch.stop();
        _autoPaused = true;
        status = 'Pausa automática · esperando movimiento';
        _queueTransitionCheckpoint();
        _notify();
        return;
      }
      if (autoPaused) {
        if (decision == AutoPauseDecision.resume) {
          _autoPaused = false;
          // Do not count unconfirmed motion or draw a straight line across the pause.
          _append(p, 0);
          _watch.start();
          _publishRoute();
          _queueTransitionCheckpoint();
        } else {
          status = 'Pausa automática · esperando movimiento';
        }
        _notify();
        return;
      }
    }
    if (metres == null) {
      status = 'GPS conectado · precisión ${p.accuracy.toStringAsFixed(1)} m';
      _notify();
      return;
    }
    _append(p, metres);
    _publishRoute();
    _notify();
    unawaited(checkpoint());
  }

  void _append(Position p, double metres) {
    if (metres == 0) _segmentStarts.add(_points.length);
    _points.add(LatLng(p.latitude, p.longitude));
    final elapsed = _elapsedSeconds;
    if (metres > 0) {
      _kilometerTimes?.addAll(kilometerCrossings(
        previousMeters: _distance,
        totalMeters: _distance + metres,
        previousSeconds: _anchorElapsedSeconds,
        elapsedSeconds: elapsed,
      ));
    }
    // A zero-distance point starts a new segment after a pause or signal gap.
    // Never interpolate across that gap or across time spent paused.
    _anchorElapsedSeconds = elapsed;
    _distance += metres;
    status = 'GPS conectado · precisión ${p.accuracy.toStringAsFixed(1)} m';
  }

  Future<void> _stop() async {
    _watch.stop();
    _autoPaused = false;
    _autoPauseDetector.reset();
    _signalTimer?.cancel();
    _signalTimer = null;
    _generation++;
    final subscription = _subscription;
    _subscription = null;
    _filter.reset();
    _stopping = subscription?.cancel() ?? _stopping;
    await _stopping;
  }

  void _gpsInterrupted(Object error, int generation) {
    if (_disposed || generation != _generation) return;
    // Stop immediately, including when another button operation is awaiting I/O.
    unawaited(_stop().catchError((Object _) {}));
    status = 'Seguimiento en pausa: $error. Reanuda cuando vuelva la señal';
    // Queue a final snapshot immediately, even if a periodic checkpoint
    // is pending. TrainingStorage serializes writes, so a later finish
    // or discard cannot be overwritten by this interrupted session.
    _queueTransitionCheckpoint();
    _notify();
  }

  void _queueTransitionCheckpoint() {
    if (started && !_disposed) {
      final interruptedGeneration = _generation;
      unawaited(TrainingStorage.saveActiveTraining(current).then<void>(
        (_) {},
        onError: (Object error, StackTrace stack) {
          if (!_disposed && interruptedGeneration == _generation) {
            storageError = 'No se pudo respaldar la carrera: $error';
            _notify();
          }
        },
      ));
    }
  }

  Future<void> startPause() async {
    if (busy || !ready || _disposed) return;
    _operation = tracking ? RunningOperation.pausing : RunningOperation.starting;
    _notify();
    try {
      if (tracking) {
        await _stop();
        status = 'Carrera en pausa';
        await TrainingStorage.saveActiveTraining(current);
      } else {
        // Permission, service and first accurate fix must all succeed first.
        await _stopping;
        if (_disposed) return;
        final p = await _location.prepare();
        if (_disposed) return;
        _filter.reset();
        _autoPauseDetector.reset();
        if (_filter.accept(p, DateTime.now()) == null) {
          throw Exception('Posición inicial GPS no válida');
        }
        final generation = ++_generation;
        _subscription = _location.positions().listen(
          (position) { if (generation == _generation) _accept(position); },
          onError: (Object error) => _gpsInterrupted(error, generation),
          onDone: () => _gpsInterrupted('Se cerró la conexión GPS', generation),
        );
        _startTime ??= DateTime.now();
        _id ??= _startTime!.microsecondsSinceEpoch.toString();
        _append(p, 0);
        // Persist before the clock starts; failure leaves the session paused.
        await TrainingStorage.saveActiveTraining(current);
        if (_disposed || generation != _generation) return;
        _watch.start();
        _armSignalTimeout();
        _publishRoute();
      }
      storageError = null;
    } catch (error) {
      await _stop();
      status = 'Carrera en pausa: $error';
      _publishRoute();
    } finally { _operation = null; _notify(); }
  }

  Future<bool> finish() async {
    if (busy || !started || _disposed) return false;
    _operation = RunningOperation.saving;
    _notify();
    try {
      await _stop();
      await TrainingStorage.saveActiveTraining(current);
      final saved = current;
      await TrainingStorage.saveTraining(saved);
      await TrainingStorage.clearActiveTraining();
      _lastSavedTraining = saved;
      _resetSession();
      status = 'Entrenamiento guardado';
      storageError = null;
      return true;
    } catch (error) {
      status = 'No se pudo finalizar: $error. La carrera sigue en pausa';
      return false;
    } finally { _operation = null; _notify(); }
  }

  /// Clears only the active session; saved history is never removed.
  Future<bool> discard() async {
    if (busy || !ready || !started || _disposed) return false;
    _operation = RunningOperation.discarding;
    _notify();
    try {
      await _stop();
      await TrainingStorage.clearActiveTraining();
      _resetSession();
      status = 'Carrera descartada';
      storageError = null;
      return true;
    } catch (error) {
      status = 'No se pudo descartar: $error. La carrera sigue en pausa';
      return false;
    } finally {
      _operation = null;
      _notify();
    }
  }

  void _resetSession() {
    _watch.reset();
    _restoredSeconds = 0;
    _ticks = 0;
    _id = null;
    _goal = null;
    _startTime = null;
    _distance = 0;
    _kilometerTimes = [];
    _anchorElapsedSeconds = 0;
    _points.clear();
    _segmentStarts.clear();
    _filter.reset();
    _autoPaused = false;
    _autoPauseDetector.reset();
    _publishRoute();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _watch.stop();
    _timer?.cancel();
    _signalTimer?.cancel();
    unawaited(_subscription?.cancel());
    route.dispose();
    super.dispose();
  }
}
