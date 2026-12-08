import 'dart:async';

import 'package:chronoapp/features/settings/domain/tuning_pitch_reading.dart';
import 'package:chronoapp/features/settings/domain/tuning_pitch_stabilizer.dart';
import 'package:chronoapp/features/settings/presentation/services/tuning_pitch_detector.dart';
import 'package:flutter/foundation.dart';

/// Zustand des Mikrofons beim Singen.
enum TuningPitchMonitorStatus { off, starting, listening }

/// Hört beim Singen zu und hält die erkannte Tonhöhe bereit.
///
/// Solange die Stimmgabel laut klingt, hört das Mikrofon vor allem sie selbst.
/// Dann pausiert die Anzeige und beginnt danach mit frischen Messungen.
class TuningPitchMonitor extends ChangeNotifier {
  TuningPitchMonitor({
    required TuningPitchDetector Function() createDetector,
    TuningPitchStabilizer? stabilizer,
  }) : _createDetector = createDetector,
       _stabilizer = stabilizer ?? TuningPitchStabilizer();

  final TuningPitchDetector Function() _createDetector;
  final TuningPitchStabilizer _stabilizer;

  TuningPitchDetector? _detector;
  StreamSubscription<double?>? _subscription;
  Timer? _drownOutTimer;
  Future<void> _pending = Future.value();
  TuningMicrophoneStart _lastStart = TuningMicrophoneStart.started;

  TuningPitchMonitorStatus _status = TuningPitchMonitorStatus.off;
  TuningPitchReading? _reading;
  bool _enabled = false;
  bool _visible = true;
  bool _drownedOut = false;
  bool _disposed = false;

  TuningPitchMonitorStatus get status => _status;

  /// Zuletzt erkannte Tonhöhe; `null`, solange niemand singt.
  TuningPitchReading? get reading => _reading;

  /// Ob das Zuhören gewünscht ist, auch während die App verdeckt ist.
  bool get isEnabled => _enabled;

  /// Ob die Stimmgabel gerade lauter klingt als eine Stimme.
  bool get isDrownedOut => _drownedOut;

  /// Schaltet das Zuhören ein. Beim ersten Mal fragt das System nach dem
  /// Mikrofon; wird es abgelehnt oder fehlt es, bleibt das Zuhören aus.
  Future<TuningMicrophoneStart> enable() async {
    if (_disposed) return TuningMicrophoneStart.failed;
    _enabled = true;
    _lastStart = TuningMicrophoneStart.started;
    _notify();
    await _sync();
    return _lastStart;
  }

  Future<void> disable() async {
    _enabled = false;
    _notify();
    await _sync();
  }

  /// Ohne sichtbare App bleibt das Mikrofon aus und startet danach wieder.
  Future<void> setVisible(bool visible) async {
    if (_visible == visible) return;
    _visible = visible;
    await _sync();
  }

  /// Blendet die Messung aus, solange die Stimmgabel klingt: Das Mikrofon
  /// hört dann vor allem sie selbst.
  void drownOut() {
    _drownOutTimer?.cancel();
    _drownOutTimer = null;
    if (_drownedOut && _reading == null) return;
    _drownedOut = true;
    _reading = null;
    _notify();
  }

  /// Hört nach [delay] wieder auf die Stimme, etwa wenn die Stimmgabel
  /// verklungen ist und ihr Nachhall abgeklungen sein soll.
  void endDrownOut({Duration delay = Duration.zero}) {
    _drownOutTimer?.cancel();
    _drownOutTimer = null;
    if (delay <= Duration.zero) {
      _finishDrownOut();
    } else {
      _drownOutTimer = Timer(delay, _finishDrownOut);
    }
  }

  void _finishDrownOut() {
    _drownOutTimer = null;
    if (!_drownedOut) return;
    _drownedOut = false;
    // Die Messungen der letzten Zeit stammen von der Stimmgabel.
    _stabilizer.reset();
    _detector?.resetSmoothing();
    _notify();
  }

  Future<void> _sync() => _serialized(() async {
    final shouldListen = _enabled && _visible && !_disposed;
    final isListening = _subscription != null;
    if (shouldListen && !isListening) {
      await _start();
    } else if (!shouldListen && isListening) {
      await _stop();
    } else if (!shouldListen) {
      _setStatus(TuningPitchMonitorStatus.off);
    }
  });

  Future<void> _start() async {
    _setStatus(TuningPitchMonitorStatus.starting);
    final detector = _detector ??= _createDetector();
    final result = await detector.start();
    _lastStart = result;
    if (_disposed) return;

    if (result != TuningMicrophoneStart.started) {
      _enabled = false;
      _setStatus(TuningPitchMonitorStatus.off);
      return;
    }
    _stabilizer.reset();
    _subscription = detector.frequencyStream.listen(_onFrequency);
    _setStatus(TuningPitchMonitorStatus.listening);
  }

  Future<void> _stop() async {
    final subscription = _subscription;
    _subscription = null;
    // Abmelden genügt; auf den Abschluss muss niemand warten.
    unawaited(subscription?.cancel());
    await _detector?.stop();
    _stabilizer.reset();
    _reading = null;
    _status = TuningPitchMonitorStatus.off;
    _notify();
  }

  void _onFrequency(double? frequency) {
    if (_drownedOut || _disposed) return;
    _reading = _stabilizer.readingForFrequency(frequency);
    _notify();
  }

  void _setStatus(TuningPitchMonitorStatus status) {
    if (_status == status) return;
    _status = status;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> _serialized(Future<void> Function() operation) {
    final result = _pending.then((_) => operation());
    _pending = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  @override
  void dispose() {
    _disposed = true;
    _drownOutTimer?.cancel();
    final subscription = _subscription;
    _subscription = null;
    unawaited(subscription?.cancel());
    final detector = _detector;
    _detector = null;
    if (detector != null) {
      // Erst nach einem laufenden Start oder Stopp freigeben.
      unawaited(_pending.then((_) => detector.dispose()));
    }
    super.dispose();
  }
}
