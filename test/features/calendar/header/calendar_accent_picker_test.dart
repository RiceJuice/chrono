import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/accent_picker_colors.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_accent_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

String colorLabel(Color color) =>
    '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('custom swatch stays beside the last preset when wrapping', (
    tester,
  ) async {
    const color = Color(0xFF123456);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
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
      ),
    );

    final lastPreset = find.byWidgetPredicate(
      (widget) =>
          widget is Container &&
          widget.decoration is BoxDecoration &&
          (widget.decoration as BoxDecoration).color ==
              kCalendarAccentPickerColors.last,
    );
    final customSwatch = find.byTooltip('Eigene Farbe hinzufügen');
    final distance =
        tester.getCenter(customSwatch) - tester.getCenter(lastPreset);
    expect(distance, const Offset(38, 0));
  });

  testWidgets(
    'custom colors can be added, reused, deleted and reloaded',
    (tester) async {
      final preset = kCalendarAccentPickerColors.first;
      var selectedColor = preset;
      final changes = <Color>[];

      Future<void> mountPalette() async {
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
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
          ),
        );
        await tester.pumpAndSettle();
      }

      await mountPalette();

      final swatch = find.byTooltip('Eigene Farbe hinzufügen');
      final wheel = find.byType(ColorPickerArea);
      expect(find.text('Eigene Farben'), findsNothing);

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
      expect(find.text('Eigene Farben'), findsNothing);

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

      await tester.tap(find.text('Hinzufügen'));
      await tester.pumpAndSettle();
      expect(changes, [expectedColor]);
      final first = find.byTooltip('Eigene Farbe ${colorLabel(expectedColor)}');
      expect(first, findsOneWidget);

      await tester.tap(swatch);
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getCenter(wheel) + const Offset(-65, 20));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hinzufügen'));
      await tester.pumpAndSettle();
      final secondColor = changes.last;
      final second = find.byTooltip('Eigene Farbe ${colorLabel(secondColor)}');
      expect(first, findsOneWidget);
      expect(second, findsOneWidget);

      await tester.tap(swatch);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hinzufügen'));
      await tester.pumpAndSettle();
      expect(second, findsOneWidget);

      await tester.tap(first);
      await tester.pumpAndSettle();
      expect(selectedColor.toARGB32(), expectedColor.toARGB32());

      await tester.tap(find.text('Bearbeiten'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byTooltip('Farbe ${colorLabel(expectedColor)} löschen'),
      );
      await tester.pumpAndSettle();
      expect(selectedColor.toARGB32(), expectedColor.toARGB32());
      await tester.tap(find.text('Fertig'));
      await tester.pumpAndSettle();
      expect(first, findsNothing);
      expect(second, findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await mountPalette();
      expect(second, findsOneWidget);
      expect(first, findsNothing);
    },
    variant: const TargetPlatformVariant({TargetPlatform.linux}),
  );
}
