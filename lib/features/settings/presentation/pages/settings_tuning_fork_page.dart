import 'dart:async';
import 'dart:math' as math;

import 'package:chronoapp/core/widgets/app_glass_back_button.dart';
import 'package:chronoapp/core/widgets/app_toast.dart';
import 'package:chronoapp/features/settings/domain/tuning_fork_resonance.dart';
import 'package:chronoapp/features/settings/domain/tuning_fork_strike_detector.dart';
import 'package:chronoapp/features/settings/domain/tuning_note.dart';
import 'package:chronoapp/features/settings/domain/tuning_pitch_label.dart';
import 'package:chronoapp/features/settings/presentation/providers/tuning_fork_providers.dart';
import 'package:chronoapp/features/settings/presentation/services/tuning_fork_haptics.dart';
import 'package:chronoapp/features/settings/presentation/services/tuning_fork_motion_strikes.dart';
import 'package:chronoapp/features/settings/presentation/services/tuning_pitch_detector.dart';
import 'package:chronoapp/features/settings/presentation/services/tuning_pitch_monitor.dart';
import 'package:chronoapp/features/settings/presentation/services/tuning_reference_tone_player.dart';
import 'package:chronoapp/features/settings/presentation/widgets/tuning_accent.dart';
import 'package:chronoapp/features/settings/presentation/widgets/tuning_fork_effects.dart';
import 'package:chronoapp/features/settings/presentation/widgets/tuning_fork_model.dart';
import 'package:chronoapp/features/settings/presentation/widgets/tuning_frequency_control.dart';
import 'package:chronoapp/features/settings/presentation/widgets/tuning_glass_surface.dart';
import 'package:chronoapp/features/settings/presentation/widgets/tuning_note_selection.dart';
import 'package:chronoapp/features/settings/presentation/widgets/tuning_pitch_readout.dart';
import 'package:cupertino_native_better/cupertino_native_better.dart'
    show CNButton, CNButtonConfig, CNButtonStyle, CNSymbol;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const _motionDuration = Duration(milliseconds: 350);
const _motionCurve = Curves.easeOutCubic;

/// Nach Berührungen ruht die Klopf-Erkennung kurz: Fingertipps und die Haptik
/// danach erzeugen selbst kleine Stöße.
const _touchMotionPause = Duration(milliseconds: 400);

/// So lange spürt der Bewegungssensor vor allem die Vibration des Anschlags.
/// Kürzer als der Abstand zweier schneller Klopfer.
const _strikeVibrationPause = Duration(milliseconds: 200);

/// Bis die Stimmgabel so leise ist, hört das Mikrofon vor allem sie selbst.
/// Beim Singen klingt sie danach rasch aus.
const _voiceAudibleForkLevel = 0.08;

/// Nach dem Verklingen wartet die Gesangsanzeige noch auf Nachhall und die
/// letzten Messblöcke mit der Stimmgabel.
const _listenAfterForkDelay = Duration(milliseconds: 300);

/// Vorgeladen wird erst, wenn die Tonwahl kurz ruht.
const _prepareDelay = Duration(milliseconds: 250);

class SettingsTuningForkPage extends ConsumerStatefulWidget {
  const SettingsTuningForkPage({super.key});

  @override
  ConsumerState<SettingsTuningForkPage> createState() =>
      _SettingsTuningForkPageState();
}

class _SettingsTuningForkPageState extends ConsumerState<SettingsTuningForkPage>
    with SingleTickerProviderStateMixin {
  final _resonance = TuningForkResonance();
  final _haptics = TuningForkHaptics();
  final _frameTime = ValueNotifier<Duration>(Duration.zero);
  late final Duration Function() _now;
  late final Ticker _frames;
  late final AppLifecycleListener _lifecycle;
  late final TuningReferenceTonePlayer _tonePlayer;
  TuningForkMotionStrikes? _motionStrikes;
  TuningPitchMonitor? _pitchMonitor;
  Timer? _prepareTimer;
  Timer? _tailFadeTimer;

  TuningNote _note = TuningNote.a;
  TuningAccidental _accidental = TuningAccidental.natural;
  int _octave = 4;
  double? _customFrequency;
  bool _choosingNote = true;
  bool _playing = false;
  int _strikeCount = 0;

  /// Bis dahin ist an der Gabel noch Bewegung zu sehen.
  Duration _visibleUntil = Duration.zero;
  bool _singing = false;
  bool _appVisible = true;
  bool _routeVisible = false;
  int _activePointers = 0;

  TuningPitchName get _presetPitch =>
      TuningPitchName(_note, _accidental, _octave);

  TuningPitchName get _pitchName => _customFrequency == null
      ? _presetPitch
      : TuningPitchName.fromMidi(
          tuningMidiFloatForFrequency(_frequency).round(),
          preferred: _presetPitch,
        );

  double get _frequency =>
      _customFrequency ?? tuningTemperedFrequencyHzForMidi(_presetPitch.midi);

  bool get _isVisible => _appVisible && _routeVisible;

  TuningForkInputMode? get _inputMode =>
      ref.read(tuningForkInputModeProvider).value;

  bool get _canListenForStrikes =>
      _inputMode == TuningForkInputMode.knocking &&
      !_singing &&
      (_pitchMonitor?.status ?? TuningPitchMonitorStatus.off) ==
          TuningPitchMonitorStatus.off;

  @override
  void initState() {
    super.initState();
    _now = ref.read(tuningForkClockProvider);
    _frames = createTicker(_onFrame);
    _tonePlayer = ref.read(tuningReferenceTonePlayerFactoryProvider)();
    unawaited(_haptics.prepare());

    final samples = ref.read(tuningForkAccelerationSourceProvider);
    if (samples != null) {
      _motionStrikes = TuningForkMotionStrikes(
        samples: samples,
        onStrike: _onMotionStrike,
        clock: _now,
      );
    }
    final createDetector = ref.read(tuningPitchDetectorFactoryProvider);
    if (createDetector != null) {
      _pitchMonitor = TuningPitchMonitor(createDetector: createDetector)
        ..addListener(_onPitchMonitorChanged);
    }

    _lifecycle = AppLifecycleListener(onStateChange: _onLifecycleChanged);
    final lifecycleState = SchedulerBinding.instance.lifecycleState;
    if (lifecycleState != null) {
      _appVisible = _isForeground(lifecycleState);
    }
    ref.listenManual(
      tuningForkInputModeProvider,
      (_, _) => _syncInputMode(),
      fireImmediately: true,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Beim Tabwechsel behält der Shell-Navigator die Seite im Speicher.
    final tabVisible = TickerMode.valuesOf(context).enabled;
    final routeCurrent = ModalRoute.isCurrentOf(context) ?? true;
    final visible = tabVisible && routeCurrent;
    if (visible == _routeVisible) return;
    _routeVisible = visible;
    _syncVisibility();
  }

  void _selectNote(TuningNote note) {
    _haptics.noteSelected();
    setState(() {
      _note = note;
      _choosingNote = false;
      _customFrequency = null;
    });
    _schedulePrepare();
  }

  void _showNotes() {
    unawaited(HapticFeedback.selectionClick());
    setState(() => _choosingNote = true);
  }

  void _changePreset(TuningPitchName pitch) {
    if (_choosingNote || pitch.note != _note) return;
    if (pitch == _presetPitch && _customFrequency == null) return;
    _haptics.pitchChanged(octaveChanged: pitch.octave != _octave);
    setState(() {
      _octave = pitch.octave;
      _accidental = pitch.accidental;
      _customFrequency = null;
    });
    _schedulePrepare();
  }

  void _changeFrequency(double frequency) {
    final preset = tuningForkPresetAt(frequency, preferred: _presetPitch);
    _haptics.frequencyStep(frequency, onPreset: preset != null);
    setState(() {
      _customFrequency = frequency;
      if (preset != null) {
        _note = preset.note;
        _accidental = preset.accidental;
        _octave = preset.octave;
        _choosingNote = false;
      }
    });
    _schedulePrepare();
  }

  /// Lädt den Ton vor, damit auch der erste Anschlag sofort klingt.
  void _schedulePrepare() {
    _prepareTimer?.cancel();
    if (!_isVisible) return;
    _prepareTimer = Timer(_prepareDelay, () {
      unawaited(_tonePlayer.prepare(_frequency));
    });
  }

  void _onMotionStrike(TuningForkStrike strike) {
    // Wer gerade das Display berührt, schlägt das Handy nicht an.
    if (!mounted || !_canListenForStrikes || _activePointers > 0) return;
    unawaited(_strikeFork(level: tuningForkStrikeLevel(strike.intensity)));
  }

  /// Schlägt die Gabel an, mit voller Stärke oder mit [level] von 0 bis 1.
  ///
  /// Beliebig viele Anschläge dürfen kurz hintereinander folgen: Jeder bringt
  /// neue Schwingungsenergie ein, und der Klang setzt ohne Pause neu ein.
  Future<void> _strikeFork({double level = 1}) async {
    if (!_isVisible) return;
    final frequency = _frequency;
    final now = _now();
    final volume = _resonance.strike(
      frequency: frequency,
      level: level,
      at: now,
    );
    // Ein deutlich schwächerer Stoß geht im Klang der Gabel unter.
    if (volume == null) return;

    // Das ganze Handy vibriert mit der Gabel. Der erste, stärkste Stoß der
    // Vibration darf keinen weiteren Anschlag auslösen; schwächere danach gehen
    // im lauten Klang der Gabel unter.
    _haptics.strike(
      level: level,
      decaySeconds: tuningForkDecaySeconds(frequency),
    );
    _motionStrikes?.suppress(_strikeVibrationPause);
    _pitchMonitor?.drownOut();
    _tailFadeTimer?.cancel();
    _tailFadeTimer = Timer(
      _resonance.audibleAbove(_voiceAudibleForkLevel, now),
      _fadeOutTailWhileListening,
    );
    _startFrames(now);
    final strikeId = ++_strikeCount;
    setState(() => _playing = true);

    try {
      await _tonePlayer.play(
        frequency,
        volume: volume,
        onComplete: () {
          // Ein inzwischen neuer Anschlag klingt weiter.
          if (strikeId != _strikeCount) return;
          _resonance.silence();
          _stopFrames();
          _pitchMonitor?.endDrownOut(delay: _listenAfterForkDelay);
          if (!mounted) return;
          setState(() => _playing = false);
          _schedulePrepare();
        },
      );
    } catch (_) {
      // Ein neuerer Anschlag hat die Gabel längst wieder übernommen.
      if (strikeId != _strikeCount || !mounted) return;
      _resonance.silence();
      _stopFrames();
      _tailFadeTimer?.cancel();
      _pitchMonitor?.endDrownOut();
      setState(() => _playing = false);
      showAppToast(
        context,
        'Der Ton konnte nicht abgespielt werden.',
        kind: AppToastKind.error,
      );
    }
  }

  /// Hält die Animation in Gang, solange an der Gabel etwas zu sehen ist.
  void _startFrames(Duration now) {
    // Wer Bewegung reduziert, sieht die Gabel nur hören, nicht schwingen.
    if (MediaQuery.disableAnimationsOf(context)) return;
    _visibleUntil =
        now +
        _resonance.audibleAbove(tuningForkVisibleLevel, now) +
        tuningForkAfterglow;
    _frameTime.value = now;
    if (!_frames.isActive) unawaited(_frames.start());
  }

  void _onFrame(Duration _) {
    final now = _now();
    _frameTime.value = now;
    if (now >= _visibleUntil) _frames.stop();
  }

  /// Die Gabel ruht: Die Animation endet und zeigt sie in Ruhe.
  void _stopFrames() {
    if (_frames.isActive) _frames.stop();
    _frameTime.value = _now();
  }

  Future<void> _selectInputMode(TuningForkInputMode mode) async {
    unawaited(HapticFeedback.selectionClick());
    if (_inputMode == mode) {
      _syncInputMode();
      return;
    }
    try {
      await ref.read(tuningForkInputModeProvider.notifier).setMode(mode);
    } catch (_) {
      if (!mounted) return;
      showAppToast(
        context,
        'Die Einstellung konnte nicht gespeichert werden.',
        kind: AppToastKind.error,
      );
    }
  }

  void _syncInputMode() {
    _syncMotionStrikes();
    final monitor = _pitchMonitor;
    if (monitor == null) return;
    final shouldSing = _isVisible && _inputMode == TuningForkInputMode.singing;
    if (shouldSing == monitor.isEnabled) return;
    if (shouldSing) {
      unawaited(_startSinging(monitor));
    } else {
      unawaited(monitor.disable());
    }
  }

  Future<void> _startSinging(TuningPitchMonitor monitor) async {
    final result = await monitor.enable();
    if (!mounted || !_isVisible || _inputMode != TuningForkInputMode.singing) {
      return;
    }
    _fadeOutTailWhileListening();
    final message = switch (result) {
      TuningMicrophoneStart.started => null,
      TuningMicrophoneStart.permissionDenied =>
        'Erlaube Chrono in den Einstellungen den Zugriff auf das Mikrofon, '
            'um die Tonhöhe zu messen.',
      TuningMicrophoneStart.failed =>
        'Das Mikrofon konnte nicht gestartet werden.',
    };
    if (message != null) {
      showAppToast(context, message, kind: AppToastKind.error);
    }
  }

  /// Ist die Gabel schon leise genug und hört das Mikrofon zu, klingt ihr
  /// Rest rasch aus, damit er nicht als gesungener Ton erscheint. Die
  /// Gesangsanzeige hört wieder zu, sobald der Ton verklungen ist.
  void _fadeOutTailWhileListening() {
    // Solange der Timer läuft, ist die Gabel noch lauter als eine Stimme.
    if (_tailFadeTimer?.isActive ?? false) return;
    if (!_playing ||
        _pitchMonitor?.status != TuningPitchMonitorStatus.listening) {
      return;
    }
    unawaited(_tonePlayer.fadeOut());
  }

  void _onPitchMonitorChanged() {
    final monitor = _pitchMonitor;
    if (monitor == null || !mounted) return;
    if (_singing != monitor.isEnabled) {
      setState(() => _singing = monitor.isEnabled);
    }
    _syncMotionStrikes();
  }

  bool _isForeground(AppLifecycleState state) {
    // Auch kurz verdeckt (Kontrollzentrum, Systemdialog) bleibt die Seite
    // sichtbar; Sensor und Mikrofon ruhen erst im Hintergrund.
    return state == AppLifecycleState.resumed ||
        state == AppLifecycleState.inactive;
  }

  void _onLifecycleChanged(AppLifecycleState state) {
    final visible = _isForeground(state);
    if (visible == _appVisible) return;
    setState(() {
      _appVisible = visible;
      _syncVisibility();
    });
  }

  void _syncVisibility() {
    _syncInputMode();
    if (_isVisible) {
      _schedulePrepare();
      return;
    }

    _activePointers = 0;
    _haptics.stop();
    _prepareTimer?.cancel();
    _tailFadeTimer?.cancel();
    if (!_playing) return;
    _playing = false;
    _strikeCount++;
    _resonance.silence();
    _stopFrames();
    _pitchMonitor?.endDrownOut();
    _tonePlayer.stop().ignore();
  }

  void _syncMotionStrikes() {
    final motionStrikes = _motionStrikes;
    if (motionStrikes == null) return;
    final shouldListen = _isVisible && _canListenForStrikes;
    if (shouldListen == motionStrikes.isListening) return;
    if (shouldListen) {
      motionStrikes.start();
    } else {
      unawaited(motionStrikes.stop());
    }
  }

  void _onPointerDown(PointerDownEvent event) => _activePointers++;

  void _onPointerUp(PointerEvent event) {
    if (_activePointers > 0) _activePointers--;
    _motionStrikes?.suppress(_touchMotionPause);
  }

  @override
  void dispose() {
    _haptics.stop();
    _prepareTimer?.cancel();
    _tailFadeTimer?.cancel();
    _lifecycle.dispose();
    _frames.dispose();
    _frameTime.dispose();
    _pitchMonitor
      ?..removeListener(_onPitchMonitorChanged)
      ..dispose();
    unawaited(_motionStrikes?.dispose());
    unawaited(_tonePlayer.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final background = theme.scaffoldBackgroundColor;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : _motionDuration;
    final inputMode = ref.watch(tuningForkInputModeProvider).value;
    final motionEnabled = inputMode == null
        ? null
        : inputMode == TuningForkInputMode.knocking;

    return Listener(
      onPointerDown: _onPointerDown,
      onPointerUp: _onPointerUp,
      onPointerCancel: _onPointerUp,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 48,
          backgroundColor: background,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          leadingWidth: 56,
          leading: const Padding(
            padding: EdgeInsets.only(left: 8),
            child: AppGlassBackButton(),
          ),
          title: const Text('Stimmgabel'),
          centerTitle: true,
        ),
        body: SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: 12),
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Beim Singen braucht die Anzeige der Stimme Platz.
              final stageSize = math.min(
                (constraints.maxHeight * (_singing ? 0.35 : 0.48)).clamp(
                  150.0,
                  400.0,
                ),
                math.min(constraints.maxWidth, 480.0) - 32,
              );
              // Das Instrument steht mittig über der Notenwahl; reicht der
              // Platz nicht, scrollt die Seite.
              return SingleChildScrollView(
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: 480,
                      minHeight: constraints.maxHeight,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const SizedBox.shrink(),
                          _buildInstrument(
                            context,
                            size: stageSize,
                            duration: duration,
                            motionEnabled: motionEnabled,
                          ),
                          _buildNotePanel(context, duration),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildInstrument(
    BuildContext context, {
    required double size,
    required Duration duration,
    required bool? motionEnabled,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            button: true,
            label: 'Stimmgabel anschlagen',
            onTap: _strikeFork,
            // Die Gabel steht frei, ohne Kreis und ohne Tipp-Welle dahinter.
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: _strikeFork,
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: size),
                duration: duration,
                curve: _motionCurve,
                builder: (context, dimension, child) =>
                    SizedBox.square(dimension: dimension, child: child),
                child: TuningForkModel(resonance: _resonance, time: _frameTime),
              ),
            ),
          ),
          TuningFrequencyControl(
            frequency: _frequency,
            onChanged: _changeFrequency,
          ),
          const SizedBox(height: 3),
          _withSensorState((sensorState) {
            // Aufs Klopfen hinweisen, sobald der Sensor nachweislich liefert.
            final hint = _playing
                ? 'Klingt aus'
                : motionEnabled == true &&
                      sensorState == TuningForkSensorState.available
                ? 'Antippen oder Handy ans Knie klopfen'
                : 'Zum Anschlagen antippen';
            return AnimatedSwitcher(
              duration: duration,
              child: Text(
                hint,
                key: ValueKey(hint),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            );
          }),
          const SizedBox(height: 14),
          _buildInputs(
            context,
            duration: duration,
            motionEnabled: motionEnabled,
          ),
        ],
      ),
    );
  }

  /// Baut neu, sobald sich zeigt, ob der Bewegungssensor Messwerte liefert.
  Widget _withSensorState(
    Widget Function(TuningForkSensorState state) builder,
  ) {
    final motionStrikes = _motionStrikes;
    if (motionStrikes == null) {
      return builder(TuningForkSensorState.unavailable);
    }
    return ValueListenableBuilder<TuningForkSensorState>(
      valueListenable: motionStrikes.sensorState,
      builder: (context, state, _) => builder(state),
    );
  }

  Widget _buildInputs(
    BuildContext context, {
    required Duration duration,
    required bool? motionEnabled,
  }) {
    final monitor = _pitchMonitor;
    final changeNote = _buildChangeNote(context, duration);
    if (monitor == null && _motionStrikes == null) return changeNote;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _withSensorState((sensorState) {
          // Fehlt der Sensor nachweislich, fehlt auch der Schalter.
          final showMotion =
              motionEnabled != null &&
              sensorState != TuningForkSensorState.unavailable;
          return Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: [
              if (monitor != null)
                _InputToggle(
                  icon: Icons.mic_none_rounded,
                  selectedIcon: Icons.mic_rounded,
                  symbol: 'mic',
                  selectedSymbol: 'mic.fill',
                  label: 'Singen',
                  tooltip: 'Tonhöhe beim Singen anzeigen',
                  selected: _singing,
                  onChanged: (enabled) => _selectInputMode(
                    enabled
                        ? TuningForkInputMode.singing
                        : TuningForkInputMode.off,
                  ),
                ),
              if (showMotion)
                _InputToggle(
                  icon: Icons.vibration_rounded,
                  selectedIcon: Icons.vibration_rounded,
                  symbol: 'iphone.radiowaves.left.and.right',
                  selectedSymbol: 'iphone.radiowaves.left.and.right',
                  label: 'Klopfen',
                  tooltip: 'Durch Anschlagen des Handys erklingen lassen',
                  selected: motionEnabled,
                  onChanged: (enabled) => _selectInputMode(
                    enabled
                        ? TuningForkInputMode.knocking
                        : TuningForkInputMode.off,
                  ),
                ),
            ],
          );
        }),
        // Unter den beiden Schaltern, mittig wie eine umgedrehte Pyramide.
        changeNote,
        if (monitor != null)
          AnimatedSize(
            duration: duration,
            curve: _motionCurve,
            alignment: Alignment.topCenter,
            child: _singing
                ? Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: ListenableBuilder(
                      listenable: monitor,
                      builder: (context, _) => TuningPitchReadout(
                        status: monitor.status,
                        reading: monitor.reading,
                        isDrownedOut: monitor.isDrownedOut,
                        target: _pitchName,
                      ),
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
      ],
    );
  }

  /// Öffnet wieder die Stammtöne; nur sichtbar, solange ein Ton gewählt ist.
  Widget _buildChangeNote(BuildContext context, Duration duration) {
    final scheme = Theme.of(context).colorScheme;
    final Widget button;
    if (_choosingNote) {
      button = const SizedBox(width: double.infinity);
    } else if (tuningUsesNativeGlass) {
      button = Padding(
        padding: const EdgeInsets.only(top: 10),
        child: CNButton(
          label: 'Ton wechseln',
          tint: scheme.primary,
          onPressed: _showNotes,
          config: CNButtonConfig(
            shrinkWrap: true,
            minHeight: 40,
            labelColor: scheme.onSurface,
            labelFontWeight: FontWeight.w600,
          ),
        ),
      );
    } else {
      button = Padding(
        padding: const EdgeInsets.only(top: 6),
        child: TextButton(
          onPressed: _showNotes,
          child: const Text('Ton wechseln'),
        ),
      );
    }
    return AnimatedSize(
      duration: duration,
      curve: _motionCurve,
      alignment: Alignment.topCenter,
      child: button,
    );
  }

  Widget _buildNotePanel(BuildContext context, Duration duration) {
    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: _motionCurve,
      child: _choosingNote
          ? TuningNotePicker(
              selected: _note,
              onSelected: _selectNote,
              onHover: (_) => _haptics.noteHover(),
            )
          : TuningPitchCarousel(
              key: ValueKey(_note),
              pitch: _presetPitch,
              onSelected: _changePreset,
            ),
    );
  }
}

/// Schalter für eine Art, die Stimmgabel zu nutzen.
class _InputToggle extends StatelessWidget {
  const _InputToggle({
    required this.icon,
    required this.selectedIcon,
    required this.symbol,
    required this.selectedSymbol,
    required this.label,
    required this.tooltip,
    required this.selected,
    required this.onChanged,
  });

  final IconData icon;
  final IconData selectedIcon;

  /// SF-Symbol-Namen für das native Glas auf Apple-Geräten.
  final String symbol;
  final String selectedSymbol;
  final String label;
  final String tooltip;
  final bool selected;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (tuningUsesNativeGlass) {
      final foreground = selected ? tuningOnAccent(scheme) : scheme.onSurface;
      return Tooltip(
        message: tooltip,
        child: Semantics(
          toggled: selected,
          child: CNButton(
            // Beim Stilwechsel verwirft das Plugin die Schriftfarbe; ein
            // neu angelegter Button zeigt sie wieder wie beim Öffnen.
            key: ValueKey(selected),
            // Das Plugin verwirft den Bildabstand beim Anlegen des nativen
            // Buttons; ein fester Halbgeviert-Leerraum trennt Icon und Text.
            label: '\u2002$label',
            icon: CNSymbol(
              selected ? selectedSymbol : symbol,
              size: 15,
              color: foreground,
            ),
            tint: scheme.primary,
            onPressed: () => onChanged(!selected),
            config: CNButtonConfig(
              style: selected
                  ? CNButtonStyle.prominentGlass
                  : CNButtonStyle.glass,
              shrinkWrap: true,
              minHeight: 40,
              labelColor: foreground,
              labelFontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }

    final foreground = selected
        ? tuningOnAccent(scheme)
        : scheme.onSurfaceVariant;
    return FilterChip(
      selected: selected,
      showCheckmark: false,
      tooltip: tooltip,
      avatar: Icon(selected ? selectedIcon : icon, size: 18, color: foreground),
      label: Text(label),
      labelStyle: TextStyle(color: foreground, fontWeight: FontWeight.w600),
      onSelected: onChanged,
    );
  }
}
