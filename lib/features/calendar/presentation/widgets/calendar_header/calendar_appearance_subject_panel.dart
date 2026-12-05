import 'package:chronoapp/features/calendar/domain/preview/calendar_appearance_config.dart';
import 'package:chronoapp/features/calendar/presentation/providers/subjects_providers.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_accent_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Fach-Akzentfarbe (nur Color-Picker) — eingebettet oder im Erscheinungsbild-Sheet.
class CalendarAppearanceSubjectPanel extends ConsumerStatefulWidget {
  const CalendarAppearanceSubjectPanel({required this.config, super.key});

  final CalendarAppearanceBySubject config;

  @override
  ConsumerState<CalendarAppearanceSubjectPanel> createState() =>
      CalendarAppearanceSubjectPanelState();
}

class CalendarAppearanceSubjectPanelState
    extends ConsumerState<CalendarAppearanceSubjectPanel> {
  Color? _subjectAccentAtOpen;
  bool _hadSubjectOverrideAtOpen = false;

  @override
  void initState() {
    super.initState();
    final overrides =
        ref.read(subjectAccentOverridesProvider).value ??
        const <String, Color>{};
    _subjectAccentAtOpen = overrides[widget.config.subjectId];
    _hadSubjectOverrideAtOpen = _subjectAccentAtOpen != null;
  }

  Future<void> discardChanges() async {
    HapticFeedback.mediumImpact();
    await _restoreSubjectAccentAtOpen();
  }

  void confirmChanges() {
    HapticFeedback.mediumImpact();
  }

  Future<void> _restoreSubjectAccentAtOpen() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return;

    final repo = ref.read(profileCalendarPreferencesRepositoryProvider);
    if (!_hadSubjectOverrideAtOpen) {
      await repo.clearSubjectAccent(
        userId: userId,
        subjectId: widget.config.subjectId,
      );
    } else {
      await repo.setSubjectAccent(
        userId: userId,
        subjectId: widget.config.subjectId,
        color: _subjectAccentAtOpen!,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final subjectOverrides =
        ref.watch(subjectAccentOverridesProvider).value ??
        const <String, Color>{};
    final baseEntry = widget.config.previewEntry;
    final currentColor =
        subjectOverrides[widget.config.subjectId] ?? baseEntry.accentColor;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: SubjectAccentColorPickerSection(
        subjectId: widget.config.subjectId,
        currentColor: currentColor,
      ),
    );
  }
}

class SubjectAccentColorPickerSection extends ConsumerWidget {
  const SubjectAccentColorPickerSection({
    required this.subjectId,
    required this.currentColor,
    super.key,
  });

  final String subjectId;
  final Color currentColor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CalendarAccentPicker(
      currentColor: currentColor,
      onColorChanged: (color) => _setColor(ref, color),
      onSelectedColorRemoved: () => _setColor(ref, null),
    );
  }

  Future<void> _setColor(WidgetRef ref, Color? color) {
    HapticFeedback.selectionClick();
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return Future.value();
    final repo = ref.read(profileCalendarPreferencesRepositoryProvider);
    return color == null
        ? repo.clearSubjectAccent(userId: userId, subjectId: subjectId)
        : repo.setSubjectAccent(
            userId: userId,
            subjectId: subjectId,
            color: color,
          );
  }
}
