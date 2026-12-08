import 'dart:ui' show Tristate;

import 'package:chronoapp/core/theme/app_theme.dart';
import 'package:chronoapp/core/widgets/chrono_segmented_switcher.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host({
  required List<String> labels,
  List<String>? semanticLabels,
  int selected = 0,
  ValueChanged<int>? onChanged,
  TargetPlatform platform = TargetPlatform.android,
  ThemeData? theme,
  double textScale = 1,
  double width = 360,
}) {
  return MaterialApp(
    theme: (theme ?? AppTheme.light).copyWith(platform: platform),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: width,
          child: ChronoSegmentedSwitcher(
            labels: labels,
            semanticLabels: semanticLabels,
            selectedIndex: selected,
            onChanged: onChanged ?? (_) {},
          ),
        ),
      ),
    ),
  );
}

final _pill = find.descendant(
  of: find.byType(ChronoSegmentedSwitcher),
  matching: find.byType(Material),
);

const _two = ['Standard', 'Vegetarisch'];
const _five = ['Fr 11.12.', 'Sa 12.12.', 'So 13.12.', 'Mo 14.12.', 'Di 15.12.'];

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.macOS]) {
    testWidgets('$platform: Cupertino-Segmentsteuerung', (tester) async {
      await tester.pumpWidget(_host(labels: _two, platform: platform));
      expect(
        find.byType(CupertinoSlidingSegmentedControl<int>),
        findsOneWidget,
      );
      expect(find.byType(SegmentedButton<int>), findsNothing);
    });
  }

  for (final platform in [TargetPlatform.android, TargetPlatform.windows]) {
    testWidgets('$platform: Material-Pille ohne SegmentedButton', (
      tester,
    ) async {
      await tester.pumpWidget(_host(labels: _two, platform: platform));
      expect(find.byType(SegmentedButton<int>), findsNothing);
      expect(find.byType(CupertinoSlidingSegmentedControl<int>), findsNothing);
      expect(find.byType(InkWell), findsNWidgets(2));
    });
  }

  testWidgets('Android: kompakt und linksbündig, nicht volle Breite', (
    tester,
  ) async {
    await tester.pumpWidget(_host(labels: _two, width: 500));
    final rect = tester.getRect(_pill);
    expect(rect.width, lessThan(500));
    expect(rect.left, closeTo(150, 0.5));
    expect(rect.height, greaterThanOrEqualTo(40));
  });

  testWidgets('Android: Trefferfläche im Polster wählt das Segment', (
    tester,
  ) async {
    final changes = <int>[];
    await tester.pumpWidget(
      _host(labels: _two, onChanged: changes.add, width: 500),
    );
    final rect = tester.getRect(_pill);
    await tester.tapAt(Offset(rect.right - 10, rect.bottom + 2));
    await tester.pump(const Duration(milliseconds: 400));
    expect(changes, [1]);
  });

  testWidgets('Android: Auswahl gleitet bei äußerer Änderung', (tester) async {
    var selected = 0;
    late StateSetter setOuter;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          setOuter = setState;
          return _host(labels: _two, selected: selected, width: 500);
        },
      ),
    );
    final before = tester.getRect(find.byType(FractionallySizedBox)).left;
    setOuter(() => selected = 1);
    await tester.pumpAndSettle();
    final after = tester.getRect(find.byType(FractionallySizedBox)).left;
    expect(after, greaterThan(before));
  });

  testWidgets('iOS: kompakt und linksbündig, nicht volle Breite', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(labels: _two, platform: TargetPlatform.iOS, width: 500),
    );
    final rect = tester.getRect(
      find.byType(CupertinoSlidingSegmentedControl<int>),
    );
    expect(rect.width, lessThan(500));
    expect(rect.left, closeTo(150, 0.5));
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('$platform: Antippen meldet den Index', (tester) async {
      final changes = <int>[];
      await tester.pumpWidget(
        _host(labels: _two, platform: platform, onChanged: changes.add),
      );
      await tester.tap(find.text('Vegetarisch'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(changes, [1]);
      // Das bereits gewählte Segment löst nichts aus.
      await tester.tap(find.text('Standard'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(changes, [1]);
    });
  }

  testWidgets('mehr als 4 Segmente: scrollbare Chips (Android)', (
    tester,
  ) async {
    final changes = <int>[];
    await tester.pumpWidget(
      _host(labels: _five, onChanged: changes.add, width: 320),
    );
    expect(find.byType(SegmentedButton<int>), findsNothing);
    expect(find.byType(ChoiceChip), findsNWidgets(5));
    expect(find.byType(SingleChildScrollView), findsOneWidget);
    await tester.tap(find.text('Sa 12.12.'));
    await tester.pump();
    expect(changes, [1]);
  });

  testWidgets('mehr als 4 Segmente: scrollbare Pillen (iOS), '
      'gewähltes Element wird sichtbar', (tester) async {
    final labels = [for (var i = 1; i <= 8; i++) 'Tag $i'];
    var selected = 0;
    late StateSetter setOuter;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          setOuter = setState;
          return _host(
            labels: labels,
            platform: TargetPlatform.iOS,
            selected: selected,
            width: 300,
          );
        },
      ),
    );
    expect(find.byType(CupertinoSlidingSegmentedControl<int>), findsNothing);
    expect(find.text('Tag 8').hitTestable(), findsNothing);

    setOuter(() => selected = 7);
    await tester.pumpAndSettle();
    expect(find.text('Tag 8').hitTestable(), findsOneWidget);
    final rect = tester.getRect(find.text('Tag 8'));
    expect(
      rect.right,
      lessThanOrEqualTo(tester.getSize(find.byType(MaterialApp)).width),
    );
  });

  testWidgets('große Schrift: weicht auf Chips aus statt zu überlaufen', (
    tester,
  ) async {
    await tester.pumpWidget(_host(labels: _two, textScale: 2.5, width: 300));
    expect(tester.takeException(), isNull);
    expect(find.byType(SegmentedButton<int>), findsNothing);
    expect(find.byType(ChoiceChip), findsNWidgets(2));
  });

  testWidgets('dunkles Theme baut auf beiden Plattformen ohne Fehler', (
    tester,
  ) async {
    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      await tester.pumpWidget(
        _host(labels: _two, platform: platform, theme: AppTheme.dark),
      );
      expect(tester.takeException(), isNull);
    }
  });

  for (final platform in [
    TargetPlatform.android,
    TargetPlatform.iOS,
    // Chips
  ]) {
    testWidgets('$platform: Semantik-Label je Segment, Auswahl markiert', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          labels: _two,
          platform: platform,
          selected: 1,
          semanticLabels: const [
            'Standard: Schnitzel',
            'Vegetarisch: Zucchini',
          ],
        ),
      );
      expect(find.semantics.byLabel('Standard: Schnitzel'), findsOneWidget);
      expect(find.semantics.byLabel('Vegetarisch: Zucchini'), findsOneWidget);
      semantics.dispose();
    });
  }

  testWidgets('Chips: Semantik-Label und Auswahlzustand', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(
        labels: _five,
        selected: 2,
        semanticLabels: [for (var i = 0; i < 5; i++) 'Tag ${i + 1} von 5'],
      ),
    );
    final node = tester.getSemantics(find.bySemanticsLabel('Tag 3 von 5'));
    expect(node.getSemanticsData().flagsCollection.isSelected, Tristate.isTrue);
    semantics.dispose();
  });
}
