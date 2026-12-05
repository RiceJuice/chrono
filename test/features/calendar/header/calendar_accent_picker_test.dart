import 'package:chronoapp/core/widgets/app_custom_color_swatch.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/accent_picker_colors.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_accent_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('custom swatch stays beside the last preset when wrapping', (
    tester,
  ) async {
    const color = Color(0xFF123456);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 380,
              child: CalendarAccentPicker(
                currentColor: color,
                onColorChanged: (_) {},
              ),
            ),
          ),
        ),
      ),
    );

    final lastPreset = find.byWidgetPredicate(
      (widget) =>
          widget is Container &&
          widget.decoration is BoxDecoration &&
          (widget.decoration as BoxDecoration).color ==
              kCalendarAccentPickerColors.last,
    );
    final customSwatch = find.byType(AppCustomColorSwatch);
    final distance =
        tester.getCenter(customSwatch) - tester.getCenter(lastPreset);
    expect(distance, const Offset(38, 0));
    expect(tester.widget<AppCustomColorSwatch>(customSwatch).selected, isTrue);
  });

  testWidgets(
    'wheel previews drafts and only applies a confirmed color',
    (tester) async {
      final preset = kCalendarAccentPickerColors.first;
      var selectedColor = preset;
      final changes = <Color>[];

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => CalendarAccentPicker(
                currentColor: selectedColor,
                onColorChanged: (color) {
                  changes.add(color);
                  setState(() => selectedColor = color);
                },
              ),
            ),
          ),
        ),
      );

      final swatch = find.byType(AppCustomColorSwatch);
      final wheel = find.byType(ColorPickerArea);
      expect(tester.widget<AppCustomColorSwatch>(swatch).selected, isFalse);

      await tester.tap(swatch);
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getCenter(wheel) + const Offset(-65, 20));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Slider>(find.byType(Slider)).value,
        closeTo(0.94, 0.01),
      );
      expect(changes, isEmpty);

      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();
      expect(changes, isEmpty);

      await tester.tap(swatch);
      await tester.pumpAndSettle();
      await tester.dragFrom(tester.getCenter(wheel), const Offset(65, -20));
      await tester.pumpAndSettle();
      final slider = find.byType(Slider);
      await tester.tapAt(tester.getCenter(slider));
      await tester.pumpAndSettle();

      final brightness = tester.widget<Slider>(slider).value;
      final draft = tester.widget<ColorPickerArea>(wheel).hsvColor;
      expect(draft.saturation, greaterThan(0.5));
      expect(brightness, closeTo(0.5, 0.05));
      final expectedColor = draft.withValue(brightness).toColor();
      expect(changes, isEmpty);

      await tester.tap(find.text('Übernehmen'));
      await tester.pumpAndSettle();
      expect(changes, [expectedColor]);
      expect(tester.widget<AppCustomColorSwatch>(swatch).selected, isTrue);
      expect(
        tester.widget<AppCustomColorSwatch>(swatch).initialColor,
        expectedColor,
      );
    },
    variant: const TargetPlatformVariant({TargetPlatform.linux}),
  );
}
