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

  testWidgets('saved swatches follow presets in the same wrap', (tester) async {
    const color = Color(0xFF123456);
    SharedPreferences.setMockInitialValues({
      'custom_palette_colors': ['ff123456', 'ffaabbcc'],
    });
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
                  onSelectedColorRemoved: () async {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final lastPreset = find.byWidgetPredicate(
      (widget) =>
          widget is Container &&
          widget.decoration is BoxDecoration &&
          (widget.decoration as BoxDecoration).color ==
              kCalendarAccentPickerColors.last,
    );
    final first = find.byTooltip('Eigene Farbe #123456');
    final second = find.byTooltip('Eigene Farbe #AABBCC');
    final add = find.byTooltip('Eigene Farbe hinzufügen');
    const swatchSpacing = Offset(38, 0);
    expect(
      tester.getCenter(first) - tester.getCenter(lastPreset),
      swatchSpacing,
    );
    expect(tester.getCenter(second) - tester.getCenter(first), swatchSpacing);
    expect(tester.getCenter(add) - tester.getCenter(second), swatchSpacing);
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
                    onSelectedColorRemoved: () async =>
                        setState(() => selectedColor = preset),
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

      await tester.longPress(first);
      await tester.pumpAndSettle();
      expect(find.text('Eigene Farbe löschen?'), findsOneWidget);
      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();
      expect(selectedColor.toARGB32(), expectedColor.toARGB32());
      expect(first, findsOneWidget);

      await tester.tap(first);
      await tester.pumpAndSettle();
      final remove = find.byTooltip(
        'Farbe ${colorLabel(expectedColor)} löschen',
      );
      expect(
        find.descendant(
          of: remove,
          matching: find.byIcon(Icons.delete_outline_rounded),
        ),
        findsOneWidget,
      );
      await tester.tap(remove);
      await tester.pumpAndSettle();
      expect(selectedColor, preset);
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
