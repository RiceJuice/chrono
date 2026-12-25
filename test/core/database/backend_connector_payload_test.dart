import 'package:chronoapp/core/database/backend_connector.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('normalizeCalendarPayloadForUpload is_trip', () {
    test('0 und 1 werden zu echten JSON-Booleans', () {
      final on = <String, dynamic>{'is_trip': 1};
      final off = <String, dynamic>{'is_trip': 0};
      BackendConnector.normalizeCalendarPayloadForUpload('calendar_events', on);
      BackendConnector.normalizeCalendarPayloadForUpload(
        'calendar_events',
        off,
      );
      expect(on['is_trip'], isA<bool>());
      expect(on['is_trip'], isTrue);
      expect(off['is_trip'], isFalse);
    });

    test('Text und null werden robust behandelt', () {
      final a = <String, dynamic>{'is_trip': 'true'};
      final b = <String, dynamic>{'is_trip': '0'};
      final c = <String, dynamic>{'is_trip': null};
      for (final d in [a, b, c]) {
        BackendConnector.normalizeCalendarPayloadForUpload(
          'calendar_events',
          d,
        );
      }
      expect(a['is_trip'], isTrue);
      expect(b['is_trip'], isFalse);
      expect(c['is_trip'], isFalse);
    });

    test('Patch ohne is_trip bleibt ohne is_trip', () {
      final d = <String, dynamic>{'event_name': 'x'};
      BackendConnector.normalizeCalendarPayloadForUpload('calendar_events', d);
      expect(d.containsKey('is_trip'), isFalse);
    });

    test('andere Tabellen bleiben unberührt', () {
      final d = <String, dynamic>{'is_trip': 1};
      BackendConnector.normalizeCalendarPayloadForUpload('calendar_series', d);
      expect(d['is_trip'], 1);
    });

    test('Chöre bleiben Arrays', () {
      final d = <String, dynamic>{'choir': '["DKM","Giehl"]', 'is_trip': 1};
      BackendConnector.normalizeCalendarPayloadForUpload('calendar_events', d);
      expect(d['choir'], ['DKM', 'Giehl']);
    });
  });
}
