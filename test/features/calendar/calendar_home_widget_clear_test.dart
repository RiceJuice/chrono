import 'package:chronoapp/features/calendar/home_widget/data/calendar_home_widget_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'clearWidget removes every rendered image and reloads the widget',
    () async {
      const channel = MethodChannel('home_widget');
      final calls = <MethodCall>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return call.method == 'getWidgetData' ? null : true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      await CalendarHomeWidgetService.clearWidget();

      final saved = {
        for (final call in calls.where((c) => c.method == 'saveWidgetData'))
          (call.arguments as Map)['id']: (call.arguments as Map)['data'],
      };
      expect(saved, {
        for (final size in ['medium', 'large', 'android'])
          for (final theme in ['light', 'dark'])
            'calendar_widget_${size}_$theme': null,
      });
      expect(calls.last.method, 'updateWidget');
    },
  );
}
