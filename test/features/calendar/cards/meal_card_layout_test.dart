import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/core/theme/app_theme.dart';
import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/providers/meal_images_preference_provider.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/meal_card.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/widgets/calendar_entry_cached_image.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/widgets/calendar_meal_card_image_strip.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/widgets/calendar_meal_period_label.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/types/meal_bottom_modal.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/bottom_modal_images.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _title = 'Gemüselasagne mit Salat und Joghurtdressing';

CalendarEntry _meal({List<String>? imageUrls}) => CalendarEntry(
  id: 'meal-1',
  eventName: _title,
  description: 'Dazu Obst',
  startTime: DateTime(2030, 1, 7, 12, 30),
  endTime: DateTime(2030, 1, 7, 13, 15),
  accentColor: Colors.orange,
  type: CalendarEntryType.meal,
  imageUrls: imageUrls,
);

Future<void> _pumpCard(
  WidgetTester tester,
  CalendarEntry entry, {
  required bool showImages,
}) {
  return tester.pumpWidget(
    ProviderScope(
      overrides: [showMealImagesProvider.overrideWithValue(showImages)],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: 360, child: MealCard(entry: entry)),
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('MealCard ohne Bildanzeige (B01)', () {
    testWidgets('reserviert keinen Bildplatz', (tester) async {
      await _pumpCard(tester, _meal(), showImages: false);
      final sizeWithoutImages = tester.getSize(find.byType(MealCard));

      await _pumpCard(
        tester,
        _meal(imageUrls: const ['https://example.invalid/a.jpg']),
        showImages: false,
      );

      expect(find.byType(CalendarMealCardImageStrip), findsNothing);
      expect(tester.getSize(find.byType(MealCard)), sizeWithoutImages);
    });
  });

  group('MealCard mit Bildanzeige (B01)', () {
    testWidgets('Bildstreifen hat vor dem Laden mindestens die Grundgröße', (
      tester,
    ) async {
      await _pumpCard(
        tester,
        _meal(imageUrls: const ['https://example.invalid/a.jpg']),
        showImages: true,
      );

      final strip = find.byType(CalendarEntryCachedImage);
      expect(strip, findsOneWidget);
      // Bei langen Gerichtnamen wächst die Karte und das Bild mit ihr.
      final size = tester.getSize(strip);
      expect(size.width, AppDimensions.eventCardImageWidth);
      expect(
        size.height,
        greaterThanOrEqualTo(AppDimensions.eventCardImageHeight),
      );
    });

    testWidgets('fehlendes Bild nutzt den ruhigen Platzhalter', (tester) async {
      await _pumpCard(
        tester,
        _meal(imageUrls: const ['https://example.invalid/a.jpg']),
        showImages: true,
      );

      final image = tester.widget<CalendarEntryCachedImage>(
        find.byType(CalendarEntryCachedImage),
      );
      expect(image.errorPlaceholder, isA<CalendarMealImagePlaceholder>());
    });
  });

  testWidgets('Platzhalter zeigt kein Fehlersymbol', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Center(
          child: SizedBox(
            width: 120,
            height: 96,
            child: CalendarMealImagePlaceholder(backgroundColor: Colors.grey),
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.restaurant_outlined), findsOneWidget);
    expect(find.byIcon(Icons.broken_image), findsNothing);
    expect(find.bySemanticsLabel('Kein Bild verfügbar'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('Detail ohne Bild zeigt keine leere Bildfläche', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [showMealImagesProvider.overrideWithValue(true)],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(body: MealBottomModal(entry: _meal())),
        ),
      ),
    );
    expect(find.byType(BottomModalImages), findsNothing);
    expect(find.text('Kein Bild vorhanden.'), findsNothing);
  });

  group('Etikett Mittag/Abendessen (B02)', () {
    for (final width in [320.0, 360.0, 430.0]) {
      testWidgets('überdeckt ohne Bild den Titel nicht bei $width dp', (
        tester,
      ) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [showMealImagesProvider.overrideWithValue(false)],
            child: MaterialApp(
              theme: AppTheme.light,
              home: Scaffold(
                body: Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: width,
                    child: MealCard(entry: _meal()),
                  ),
                ),
              ),
            ),
          ),
        );
        final title = tester.getRect(find.text(_title));
        final chip = tester.getRect(find.byType(CalendarMealPeriodLabel));
        expect(title.overlaps(chip), isFalse);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('MealCard außer Haus', () {
    CalendarEntry away() => CalendarEntry(
      id: 'meal-away',
      eventName: 'Geschnetzeltes/Karottengemüse mit Spätzle',
      description: 'Für die Konzertbesetzung',
      location: 'Schulaula St. Wolfgang',
      startTime: DateTime(2025, 12, 19, 18),
      endTime: DateTime(2025, 12, 19, 18, 45),
      accentColor: Colors.orange,
      type: CalendarEntryType.meal,
      choirs: const [BackendChoir.giehl],
    );

    for (final dark in [false, true]) {
      // Die Testschrift hat quadratische Glyphen und ist breiter als echte
      // Schrift; deshalb 430 dp und Skala 1.3 statt Geräteprüfung bei 2.0.
      for (final scale in [1.0, 1.3]) {
        testWidgets(
          'zeigt Ort statt Beschreibung (dunkel: $dark, Skala $scale)',
          (tester) async {
            await tester.pumpWidget(
              ProviderScope(
                overrides: [showMealImagesProvider.overrideWithValue(false)],
                child: MaterialApp(
                  theme: dark ? AppTheme.dark : AppTheme.light,
                  home: MediaQuery(
                    data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                    child: Scaffold(
                      body: Align(
                        alignment: Alignment.topLeft,
                        child: SizedBox(
                          width: 430,
                          child: MealCard(entry: away()),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
            expect(
              find.text('Außer Haus: Schulaula St. Wolfgang'),
              findsOneWidget,
            );
            expect(find.text('Für die Konzertbesetzung'), findsNothing);
            expect(find.byIcon(Icons.place_outlined), findsOneWidget);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  });
}
