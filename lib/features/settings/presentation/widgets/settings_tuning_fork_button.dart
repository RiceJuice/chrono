import 'package:chronoapp/features/settings/domain/tuning_fork_resonance.dart';
import 'package:chronoapp/features/settings/presentation/pages/settings_tuning_fork_page.dart';
import 'package:chronoapp/features/settings/presentation/widgets/tuning_fork_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class SettingsTuningForkButton extends StatelessWidget {
  const SettingsTuningForkButton({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Stimmgabel öffnen',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            HapticFeedback.heavyImpact();
            Navigator.of(context).push<void>(
              MaterialPageRoute(
                builder: (context) => const SettingsTuningForkPage(),
              ),
            );
          },
          borderRadius: BorderRadius.circular(16),
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 10, horizontal: 16),
            child: Center(
              child: SizedBox.square(
                dimension: 40,
                child: _RestingTuningFork(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Die Stimmgabel der Stimmgabel-Seite, gerade stehend und ohne Anschlag,
/// also ruhig und ohne Wellen oder Leuchten.
class _RestingTuningFork extends StatefulWidget {
  const _RestingTuningFork();

  @override
  State<_RestingTuningFork> createState() => _RestingTuningForkState();
}

class _RestingTuningForkState extends State<_RestingTuningFork> {
  final _resonance = TuningForkResonance();

  @override
  Widget build(BuildContext context) {
    return TuningForkModel(
      resonance: _resonance,
      time: const AlwaysStoppedAnimation(Duration.zero),
      tilt: 0,
    );
  }
}
