import 'dart:async';
import 'dart:math' as math;

import 'package:chronoapp/core/haptics/app_haptics.dart';
import 'package:chronoapp/core/widgets/app_glass_back_button.dart';
import 'package:chronoapp/core/widgets/app_toast.dart';
import 'package:chronoapp/features/settings/domain/tuning_fork_resonance.dart';
import 'package:chronoapp/features/settings/domain/tuning_fork_strike_detector.dart';
import 'package:chronoapp/features/settings/domain/tuning_note.dart';
import 'package:chronoapp/features/settings/domain/tuning_pitch_label.dart';
import 'package:chronoapp/features/settings/presentation/providers/tuning_fork_providers.dart';
import 'package:chronoapp/features/settings/presentation/services/tuning_fork_motion_strikes.dart';
import 'package:chronoapp/features/settings/presentation/services/tuning_pitch_detector.dart';
import 'package:chronoapp/features/settings/presentation/services/tuning_pitch_monitor.dart';
import 'package:chronoapp/features/settings/presentation/services/tuning_reference_tone_player.dart';
import 'package:chronoapp/features/settings/presentation/widgets/tuning_accent.dart';
import 'package:chronoapp/features/settings/presentation/widgets/tuning_accidental_mark.dart';
import 'package:chronoapp/features/settings/presentation/widgets/tuning_fork_effects.dart';
import 'package:chronoapp/features/settings/presentation/widgets/tuning_fork_model.dart';
import 'package:chronoapp/features/settings/presentation/widgets/tuning_pitch_readout.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

const _motionDuration = Duration(milliseconds: 350);
const _motionCurve = Curves.easeOutCubic;

/// Nach Berührungen ruht die Klopf-Erkennung kurz: Fingertipps und die Haptik
/// danach erzeugen selbst kleine Stöße.
const _touchMotionPause = Duration(milliseconds: 400);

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
  static const _minOctave = 2;
  static const _maxOctave = 6;
  static const _minFrequency = 60.0;
  static const _maxFrequency = 2100.0;
  static final _frequencyFormat = NumberFormat('0.##', 'de');

  final _resonance = TuningForkResonance();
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
  bool _showFrequencySlider = false;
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

  bool get _motionStrikesEnabled =>
      ref.read(tuningForkMotionStrikeEnabledProvider).value ?? false;

  @override
  void initState() {
    super.initState();
    _now = ref.read(tuningForkClockProvider);
    _frames = createTicker(_onFrame);
    _tonePlayer = ref.read(tuningReferenceTonePlayerFactoryProvider)();

    final samples = ref.read(tuningForkAccelerationSourceProvider);
    if (samples != null) {
      _motionStrikes = TuningForkMotionStrikes(
        samples: samples,
        onStrike: _onMotionStrike,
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
      tuningForkMotionStrikeEnabledProvider,
      (_, _) => _syncMotionStrikes(),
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
    unawaited(HapticFeedback.selectionClick());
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

  void _changeOctave(int step) {
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      _octave += step;
      _customFrequency = null;
    });
    _schedulePrepare();
  }

  void _changeAccidental(TuningAccidental accidental) {
    if (_accidental == accidental && _customFrequency == null) return;
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      _accidental = accidental;
      _customFrequency = null;
    });
    _schedulePrepare();
  }

  void _changeFrequency(double frequency) {
    setState(() => _customFrequency = frequency);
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
    if (!mounted || _activePointers > 0) return;
    unawaited(
      _strikeFork(
        level: tuningForkStrikeLevel(strike.intensity),
        byTouch: false,
      ),
    );
  }

  /// Schlägt die Gabel an, mit voller Stärke oder mit [level] von 0 bis 1.
  ///
  /// Beliebig viele Anschläge dürfen kurz hintereinander folgen: Jeder bringt
  /// neue Schwingungsenergie ein, und der Klang setzt ohne Pause neu ein.
  Future<void> _strikeFork({double level = 1, bool byTouch = true}) async {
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

    // Beim Anschlagen des Handys spürt man den Stoß selbst.
    if (byTouch) AppHaptics.medium();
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

  Future<void> _setMotionStrikes(bool enabled) async {
    unawaited(HapticFeedback.selectionClick());
    try {
      await ref
          .read(tuningForkMotionStrikeEnabledProvider.notifier)
          .setEnabled(enabled);
    } catch (_) {
      if (!mounted) return;
      showAppToast(
        context,
        'Die Einstellung konnte nicht gespeichert werden.',
        kind: AppToastKind.error,
      );
    }
  }

  Future<void> _setSinging(bool enabled) async {
    final monitor = _pitchMonitor;
    if (monitor == null) return;
    unawaited(HapticFeedback.selectionClick());
    if (!enabled) {
      await monitor.disable();
      return;
    }

    final result = await monitor.enable();
    if (!mounted) return;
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
    _syncMotionStrikes();
    unawaited(_pitchMonitor?.setVisible(_isVisible));
    if (_isVisible) {
      _schedulePrepare();
      return;
    }

    _activePointers = 0;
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
    if (_motionStrikesEnabled && _isVisible) {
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
    final motionEnabled = ref
        .watch(tuningForkMotionStrikeEnabledProvider)
        .value;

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
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                excludeFromSemantics: true,
                customBorder: const CircleBorder(),
                onTap: _strikeFork,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: size),
                  duration: duration,
                  curve: _motionCurve,
                  builder: (context, dimension, child) =>
                      SizedBox.square(dimension: dimension, child: child),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          scheme.primary.withValues(alpha: 0.14),
                          scheme.primary.withValues(alpha: 0),
                        ],
                      ),
                    ),
                    child: Stack(
                      // Schallwellen reichen über die Bühne hinaus.
                      clipBehavior: Clip.none,
                      fit: StackFit.expand,
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(10),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: scheme.outlineVariant.withValues(
                                  alpha: 0.35,
                                ),
                              ),
                            ),
                          ),
                        ),
                        TuningForkModel(
                          resonance: _resonance,
                          time: _frameTime,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Tooltip(
            message: _showFrequencySlider
                ? 'Frequenzregler ausblenden'
                : 'Frequenz einstellen',
            child: TextButton(
              onPressed: () =>
                  setState(() => _showFrequencySlider = !_showFrequencySlider),
              child: Text(
                '${_frequencyFormat.format(_frequency)} Hz',
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: scheme.primary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          if (_showFrequencySlider)
            Row(
              children: [
                IconButton(
                  tooltip: 'Ein Hertz tiefer',
                  onPressed: _frequency > _minFrequency
                      ? () => _changeFrequency(
                          math.max(_minFrequency, _frequency - 1),
                        )
                      : null,
                  icon: const Icon(Icons.remove_rounded),
                ),
                Expanded(
                  child: Slider(
                    min: _minFrequency,
                    max: _maxFrequency,
                    divisions: (_maxFrequency - _minFrequency).toInt(),
                    value: _frequency,
                    label: '${_frequencyFormat.format(_frequency)} Hz',
                    semanticFormatterCallback: (value) =>
                        '${_frequencyFormat.format(value)} Hertz',
                    onChanged: _changeFrequency,
                  ),
                ),
                IconButton(
                  tooltip: 'Ein Hertz höher',
                  onPressed: _frequency < _maxFrequency
                      ? () => _changeFrequency(
                          math.min(_maxFrequency, _frequency + 1),
                        )
                      : null,
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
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
    if (monitor == null && _motionStrikes == null) {
      return const SizedBox.shrink();
    }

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
                  label: 'Singen',
                  tooltip: 'Tonhöhe beim Singen anzeigen',
                  selected: _singing,
                  onChanged: _setSinging,
                ),
              if (showMotion)
                _InputToggle(
                  icon: Icons.vibration_rounded,
                  selectedIcon: Icons.vibration_rounded,
                  label: 'Klopfen',
                  tooltip: 'Durch Anschlagen des Handys erklingen lassen',
                  selected: motionEnabled,
                  onChanged: _setMotionStrikes,
                ),
            ],
          );
        }),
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

  Widget _buildNotePanel(BuildContext context, Duration duration) {
    final scheme = Theme.of(context).colorScheme;
    final notes = _choosingNote
        ? TuningNote.values
        : [...TuningNote.values.where((note) => note != _note), _note];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                _choosingNote ? 'Grundton wählen' : 'Gewählter Ton',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            if (!_choosingNote)
              TextButton(
                onPressed: _showNotes,
                child: const Text('Ton wechseln'),
              )
            else
              const SizedBox(height: 48),
          ],
        ),
        SizedBox(
          height: 76,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final tileWidth = (constraints.maxWidth - 6 * 6) / 7;
              return Stack(
                clipBehavior: Clip.none,
                fit: StackFit.expand,
                children: [
                  for (final note in notes)
                    AnimatedAlign(
                      key: ValueKey(note),
                      duration: duration,
                      curve: _motionCurve,
                      alignment: !_choosingNote && note == _note
                          ? const Alignment(0, -0.75)
                          : Alignment((note.index - 3) / 3, 0.6),
                      child: IgnorePointer(
                        ignoring: !_choosingNote && note != _note,
                        child: ExcludeFocus(
                          excluding: !_choosingNote && note != _note,
                          child: ExcludeSemantics(
                            excluding: !_choosingNote && note != _note,
                            child: AnimatedOpacity(
                              duration: duration,
                              curve: _motionCurve,
                              opacity: _choosingNote || note == _note ? 1 : 0,
                              child: _NoteTile(
                                note: note,
                                accidental: _accidental,
                                octave: _octave,
                                selected: note == _note,
                                expanded: !_choosingNote && note == _note,
                                width: _choosingNote || note != _note
                                    ? tileWidth
                                    : 108,
                                duration: duration,
                                onTap: !_choosingNote && note == _note
                                    ? _showNotes
                                    : () => _selectNote(note),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        AnimatedSize(
          duration: duration,
          curve: _motionCurve,
          alignment: Alignment.topCenter,
          child: _choosingNote
              ? const SizedBox(width: double.infinity)
              : Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    _ControlGroup(
                      label: 'Oktave',
                      children: [
                        IconButton(
                          tooltip: 'Tiefere Oktave',
                          onPressed: _octave > _minOctave
                              ? () => _changeOctave(-1)
                              : null,
                          icon: const Icon(Icons.remove_rounded),
                        ),
                        SizedBox(
                          width: 24,
                          child: Text('$_octave', textAlign: TextAlign.center),
                        ),
                        IconButton(
                          tooltip: 'Höhere Oktave',
                          onPressed: _octave < _maxOctave
                              ? () => _changeOctave(1)
                              : null,
                          icon: const Icon(Icons.add_rounded),
                        ),
                      ],
                    ),
                    _ControlGroup(
                      label: 'Vorzeichen',
                      children: [
                        for (final accidental in TuningAccidental.values)
                          IconButton(
                            tooltip: accidental.label,
                            isSelected: _accidental == accidental,
                            style: IconButton.styleFrom(
                              foregroundColor: _accidental == accidental
                                  ? scheme.onPrimaryContainer
                                  : scheme.onSurfaceVariant,
                              backgroundColor: _accidental == accidental
                                  ? scheme.primaryContainer
                                  : Colors.transparent,
                            ),
                            onPressed: () => _changeAccidental(accidental),
                            icon: TuningAccidentalMark(accidental),
                          ),
                      ],
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

/// Schalter für eine Art, die Stimmgabel zu nutzen.
class _InputToggle extends StatelessWidget {
  const _InputToggle({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.tooltip,
    required this.selected,
    required this.onChanged,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final String tooltip;
  final bool selected;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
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

class _NoteTile extends StatelessWidget {
  const _NoteTile({
    required this.note,
    required this.accidental,
    required this.octave,
    required this.selected,
    required this.expanded,
    required this.width,
    required this.duration,
    required this.onTap,
  });

  final TuningNote note;
  final TuningAccidental accidental;
  final int octave;
  final bool selected;
  final bool expanded;
  final double width;
  final Duration duration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const radius = BorderRadius.all(Radius.circular(16));
    final showAccidental = expanded && accidental != TuningAccidental.natural;
    return Semantics(
      button: true,
      selected: selected,
      label: expanded
          ? '${note.label}${showAccidental ? ' ${accidental.label}' : ''}, Oktave $octave, Ton wechseln'
          : note.label,
      child: AnimatedContainer(
        duration: duration,
        curve: _motionCurve,
        width: width,
        height: 54,
        decoration: BoxDecoration(
          color: selected
              ? Color.alphaBlend(
                  scheme.primary.withValues(alpha: 0.17),
                  scheme.surfaceContainerLow,
                )
              : scheme.surfaceContainerLow,
          borderRadius: radius,
          border: Border.all(
            color: selected
                ? scheme.primary
                : scheme.outlineVariant.withValues(alpha: 0.3),
            width: selected ? 1.5 : 1,
          ),
          boxShadow: [
            if (selected)
              BoxShadow(
                color: scheme.primary.withValues(alpha: 0.24),
                blurRadius: 15,
                offset: const Offset(0, 5),
              ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: ExcludeSemantics(
                    child: AnimatedDefaultTextStyle(
                      duration: duration,
                      curve: _motionCurve,
                      style: (theme.textTheme.titleMedium ?? const TextStyle())
                          .copyWith(
                            fontSize: expanded ? 28 : 17,
                            fontWeight: FontWeight.w600,
                            color: scheme.onSurface,
                          ),
                      child: Text.rich(
                        TextSpan(
                          text: note.label,
                          children: [
                            if (showAccidental)
                              WidgetSpan(
                                alignment: PlaceholderAlignment.middle,
                                child: TuningAccidentalMark(
                                  accidental,
                                  color: scheme.onSurface,
                                ),
                              ),
                            if (expanded)
                              TextSpan(
                                text: ' $octave',
                                style: const TextStyle(fontSize: 15),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ControlGroup extends StatelessWidget {
  const _ControlGroup({required this.label, required this.children});

  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: 0.3),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: Row(mainAxisSize: MainAxisSize.min, children: children),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
