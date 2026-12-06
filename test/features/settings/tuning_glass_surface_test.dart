import 'package:chronoapp/features/settings/presentation/widgets/tuning_glass_surface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('die native iOS-Version aktiviert das Apple-Glas', (
    tester,
  ) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    const nativeChannel = MethodChannel('cupertino_native');
    final createdViews = <Object?>[];
    var versionRequests = 0;
    messenger.setMockMethodCallHandler(nativeChannel, (call) async {
      expect(call.method, 'getMajorOSVersion');
      versionRequests++;
      return 26;
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
      call,
    ) async {
      if (call.method == 'create') createdViews.add(call.arguments);
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(nativeChannel, null);
      messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
      debugDefaultTargetPlatformOverride = null;
    });

    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    const surface = MaterialApp(
      home: Center(
        child: SizedBox.square(
          dimension: 48,
          child: TuningGlassSurface(
            circular: true,
            fallback: BoxDecoration(color: Colors.blue),
          ),
        ),
      ),
    );
    await tester.pumpWidget(surface);
    expect(find.byType(UiKitView), findsNothing);
    expect(versionRequests, 0);

    // Linux hat keinen von der Bibliothek erkennbaren iOS-Versionsstring.
    // Die native Versionsabfrage genügt trotzdem zur Auswahl der Plattformansicht.
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(surface);
    await tester.pumpAndSettle();

    final view = tester.widget<UiKitView>(find.byType(UiKitView));
    expect(view.viewType, 'CupertinoNativeLiquidGlassContainer');
    expect(view.creationParams, containsPair('shape', 'circle'));
    expect(versionRequests, 1);
    expect(
      createdViews.single,
      containsPair('viewType', 'CupertinoNativeLiquidGlassContainer'),
    );

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    debugDefaultTargetPlatformOverride = null;
  });
}
