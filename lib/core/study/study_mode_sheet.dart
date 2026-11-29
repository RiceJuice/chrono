import 'package:chronoapp/core/study/study_variants.dart';
import 'package:chronoapp/core/widgets/app_modal_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Öffnet das Menü „Studienmodus“.
Future<void> showStudyModeSheet(BuildContext context) {
  return AppModalSheet.show<void>(
    context: context,
    showDragHandle: true,
    builder: (_) => const StudyModeSheet(),
  );
}

class StudyModeSheet extends ConsumerWidget {
  const StudyModeSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final variants = ref.watch(studyVariantsProvider);
    final controller = ref.read(studyVariantsProvider.notifier);
    final theme = Theme.of(context);

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Studienmodus', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            for (final feature in StudyFeature.values) ...[
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 4),
                child: Text(feature.label, style: theme.textTheme.titleSmall),
              ),
              RadioGroup<String>(
                groupValue: variants[feature] ?? feature.defaultValue,
                onChanged: (value) {
                  if (value != null) controller.set(feature, value);
                },
                child: Column(
                  children: [
                    for (final option in feature.variants)
                      RadioListTile<String>(
                        value: option.value,
                        title: Text(option.label),
                        contentPadding: EdgeInsets.zero,
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: controller.resetAll,
              child: const Text('Alle auf bisher'),
            ),
          ],
        ),
      ),
    );
  }
}
