import 'package:chronoapp/core/theme/app_theme.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_view_toggle_style.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  for (final entry in {
    'hell': () => AppTheme.light,
    'dunkel': () => AppTheme.dark,
  }.entries) {
    testWidgets('Umschalter hat 3:1 Kontrast im Thema ${entry.key}', (
      tester,
    ) async {
      late CalendarViewToggleStyle style;
      await tester.pumpWidget(
        MaterialApp(
          theme: entry.value(),
          home: Builder(
            builder: (context) {
              style = CalendarViewToggleStyle.of(context);
              return const SizedBox();
            },
          ),
        ),
      );

      expect(_contrast(style.track, style.surround), greaterThanOrEqualTo(3));
      expect(_contrast(style.thumb, style.track), greaterThanOrEqualTo(3));
      expect(
        _contrast(style.selectedTileBorder, style.surround),
        greaterThanOrEqualTo(3),
      );
      expect(
        _contrast(style.selectedTileBorder, style.selectedTileFill),
        greaterThanOrEqualTo(3),
      );
      // Lesbarkeit der Beschriftung (Text: 4,5:1).
      expect(
        _contrast(style.selectedForeground, style.thumb),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(style.unselectedForeground, style.track),
        greaterThanOrEqualTo(4.5),
      );
    });
  }
}
