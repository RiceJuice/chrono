import 'package:chronoapp/core/widgets/main_tab_reselect.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reselect emits a new event for repeated taps on the same tab', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final events = <MainTabReselectEvent?>[];
    container.listen(
      mainTabReselectProvider,
      (_, next) => events.add(next),
      fireImmediately: false,
    );

    container.read(mainTabReselectProvider.notifier).reselect(MainTab.settings);
    container.read(mainTabReselectProvider.notifier).reselect(MainTab.settings);

    expect(events, hasLength(2));
    expect(events.every((e) => e?.tab == MainTab.settings), isTrue);
    expect(events[0]!.sequence, isNot(events[1]!.sequence));
  });

  testWidgets('resetMainTabToRoot pops pushed sub pages', (tester) async {
    late BuildContext rootContext;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            rootContext = context;
            return const Text('root');
          },
        ),
      ),
    );

    Navigator.of(
      rootContext,
    ).push(MaterialPageRoute<void>(builder: (_) => const Text('sub 1')));
    await tester.pumpAndSettle();
    Navigator.of(
      rootContext,
    ).push(MaterialPageRoute<void>(builder: (_) => const Text('sub 2')));
    await tester.pumpAndSettle();
    expect(find.text('sub 2'), findsOneWidget);

    resetMainTabToRoot(rootContext);
    await tester.pumpAndSettle();

    expect(find.text('root'), findsOneWidget);
    expect(find.text('sub 1'), findsNothing);
    expect(find.text('sub 2'), findsNothing);
  });

  testWidgets('resetMainTabToRoot scrolls to the top on the root page', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    late BuildContext rootContext;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            rootContext = context;
            return ListView.builder(
              controller: controller,
              itemCount: 100,
              itemBuilder: (_, i) => SizedBox(height: 50, child: Text('$i')),
            );
          },
        ),
      ),
    );
    controller.jumpTo(1000);
    await tester.pump();

    resetMainTabToRoot(rootContext, scrollController: controller);
    await tester.pumpAndSettle();

    expect(controller.offset, 0);
  });
}
