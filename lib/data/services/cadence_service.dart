import 'dart:async';
import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sensors_plus/sensors_plus.dart';

final cadenceServiceProvider = Provider((ref) => CadenceService());

class CadenceService {
  StreamSubscription<AccelerometerEvent>? _subscription;

  final _cadenceController = StreamController<int>.broadcast();
  Stream<int> get cadenceStream => _cadenceController.stream;

  final List<DateTime> _stepTimestamps = [];
  double _lastMagnitude = 0;
  bool _isAboveThreshold = false;
  DateTime? _lastStepTime;

  // Configuración del detector de pasos
  static const double _threshold = 11.5; // Umbral de aceleración para detectar paso
  static const int _minStepInterval = 250; // Mínimo ms entre pasos (evita doble conteo)
  static const int _windowSeconds = 10; // Ventana para calcular cadencia

  void startTracking() {
    _stepTimestamps.clear();
    _lastMagnitude = 0;
    _isAboveThreshold = false;
    _lastStepTime = null;

    _subscription = accelerometerEventStream(
      samplingPeriod: const Duration(milliseconds: 20), // 50Hz
    ).listen(_processAccelerometerEvent);
  }

  void _processAccelerometerEvent(AccelerometerEvent event) {
    // Calcular magnitud de la aceleración
    final magnitude = sqrt(
      event.x * event.x +
      event.y * event.y +
      event.z * event.z
    );

    final now = DateTime.now();

    // Detectar paso: cruce ascendente del umbral
    if (!_isAboveThreshold && magnitude > _threshold) {
      _isAboveThreshold = true;

      // Verificar intervalo mínimo entre pasos
      if (_lastStepTime == null ||
          now.difference(_lastStepTime!).inMilliseconds > _minStepInterval) {
        _lastStepTime = now;
        _stepTimestamps.add(now);

        // Limpiar timestamps viejos
        final cutoff = now.subtract(Duration(seconds: _windowSeconds));
        _stepTimestamps.removeWhere((t) => t.isBefore(cutoff));

        // Calcular cadencia (pasos por minuto)
        if (_stepTimestamps.length >= 2) {
          final duration = _stepTimestamps.last.difference(_stepTimestamps.first);
          if (duration.inSeconds > 0) {
            final stepsPerSecond = (_stepTimestamps.length - 1) / duration.inSeconds;
            final cadence = (stepsPerSecond * 60).round();
            _cadenceController.add(cadence);
          }
        }
      }
    } else if (magnitude < _threshold - 1) {
      // Histéresis para evitar rebotes
      _isAboveThreshold = false;
    }

    _lastMagnitude = magnitude;
  }

  void stopTracking() {
    _subscription?.cancel();
    _subscription = null;
  }

  int get currentCadence {
    if (_stepTimestamps.length < 2) return 0;

    final now = DateTime.now();
    final cutoff = now.subtract(Duration(seconds: _windowSeconds));
    final recentSteps = _stepTimestamps.where((t) => t.isAfter(cutoff)).toList();

    if (recentSteps.length < 2) return 0;

    final duration = recentSteps.last.difference(recentSteps.first);
    if (duration.inSeconds == 0) return 0;

    final stepsPerSecond = (recentSteps.length - 1) / duration.inSeconds;
    return (stepsPerSecond * 60).round();
  }

  void dispose() {
    stopTracking();
    _cadenceController.close();
  }
}
