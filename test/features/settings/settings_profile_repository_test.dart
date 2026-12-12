import 'package:chronoapp/features/settings/data/models/profile_snapshot.dart';
import 'package:chronoapp/features/settings/data/settings_profile_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/common.dart';

import '../../support/fake_sqlite_connection.dart';
import '../../support/fake_supabase.dart';

Map<String, Object?> _profile({
  String? first,
  String? last,
  String? className,
  String? voice,
  String? updatedAt,
}) => {
  'first_name': first,
  'last_name': last,
  'class_name': className,
  'schooltrack': null,
  'arts_subject': null,
  'language_subject': null,
  'timetable_subject_choices': null,
  'voice': voice,
  'role': null,
  'choir': null,
  'diet': null,
  'updated_at': updatedAt,
};

ResultSet _local(List<Map<String, Object?>> rows) => resultSetFromMaps(rows);

Future<ProfileSnapshot?> _watch({
  required List<Map<String, Object?>> local,
  Map<String, Object?>? remote,
  int remoteStatus = 200,
}) async {
  final fake = FakeSupabase(
    respond: (_) => remote == null
        ? FakeSupabase.jsonResponse({
            'code': 'PGRST116',
            'message': 'no rows',
          }, 406)
        : FakeSupabase.jsonResponse(remote, remoteStatus),
  );
  final repo = SettingsProfileRepository(
    FakeSqliteConnection(onQuery: (_) => _local(local)),
    supabase: fake.client,
  );
  final snapshot = await repo.watchProfileByUserId('u1').first;
  fake.dispose();
  return snapshot;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('watchProfileByUserId', () {
    test('nur lokales Profil: Felder werden getrimmt uebernommen', () async {
      final snapshot = await _watch(
        local: [_profile(first: ' Anna ', last: 'Roth', className: '7a')],
        remote: null,
      );

      expect(snapshot!.firstName, 'Anna');
      expect(snapshot.lastName, 'Roth');
      expect(snapshot.className, '7a');
      expect(snapshot.voice, isNull);
    });

    test('leeres lokales Profil und kein Remote-Profil ergibt null', () async {
      final snapshot = await _watch(local: [_profile()], remote: null);

      expect(snapshot, isNull);
    });

    test('Remote-Profil fuellt ein leeres lokales Profil', () async {
      final snapshot = await _watch(
        local: const [],
        remote: _profile(first: 'Ben', className: '8b', voice: 'Tenor'),
      );

      expect(snapshot!.firstName, 'Ben');
      expect(snapshot.className, '8b');
      expect(snapshot.voice, 'Tenor');
    });

    test('neueres Remote-Profil ersetzt das lokale vollstaendig', () async {
      final snapshot = await _watch(
        local: [
          _profile(
            first: 'Alt',
            voice: 'Bass',
            updatedAt: '2026-03-01T10:00:00Z',
          ),
        ],
        remote: _profile(first: 'Neu', updatedAt: '2026-03-02T10:00:00Z'),
      );

      expect(snapshot!.firstName, 'Neu');
      expect(snapshot.voice, isNull);
    });

    test(
      'neueres lokales Profil gewinnt, Luecken fuellt das Remote-Profil',
      () async {
        final snapshot = await _watch(
          local: [_profile(first: 'Lokal', updatedAt: '2026-03-02T10:00:00Z')],
          remote: _profile(
            first: 'Remote',
            last: 'Meier',
            voice: 'Alt',
            updatedAt: '2026-03-01T10:00:00Z',
          ),
        );

        expect(snapshot!.firstName, 'Lokal');
        expect(snapshot.lastName, 'Meier');
        expect(snapshot.voice, 'Alt');
      },
    );

    test('Serverfehler: das lokale Profil bleibt erhalten', () async {
      final snapshot = await _watch(
        local: [_profile(first: 'Anna')],
        remote: {'message': 'boom'},
        remoteStatus: 500,
      );

      expect(snapshot!.firstName, 'Anna');
    });

    test('Zeitwahl und Faecher werden aus JSON-Text dekodiert', () async {
      final row = _profile(first: 'Anna', className: '7a')
        ..['timetable_subject_choices'] = '{"k":{"selected":"Musik"}}'
        ..['arts_subject'] = 'Musik';

      final snapshot = await _watch(local: [row], remote: null);

      expect(snapshot!.artsSubject, 'Musik');
      expect(snapshot.timetableChoices['k'], {'selected': 'Musik'});
    });
  });

  group('updateLinkedChildCalendarDefaults', () {
    SettingsProfileRepository repoFor(FakeSupabase fake) =>
        SettingsProfileRepository(
          FakeSqliteConnection(),
          supabase: fake.client,
        );

    test('leere Kind-ID wirft, ohne Anfrage', () async {
      final fake = FakeSupabase();
      addTearDown(fake.dispose);

      await expectLater(
        repoFor(
          fake,
        ).updateLinkedChildCalendarDefaults(childId: '  ', className: '7a'),
        throwsA(isA<SettingsProfileRepositoryException>()),
      );
      expect(fake.requests, isEmpty);
    });

    test('ohne Aenderungen wird nichts gesendet', () async {
      final fake = FakeSupabase();
      addTearDown(fake.dispose);

      await repoFor(fake).updateLinkedChildCalendarDefaults(childId: 'c1');

      expect(fake.requests, isEmpty);
    });

    test('sendet nur die gesetzten Spalten an das Profil des Kindes', () async {
      final fake = FakeSupabase(
        respond: (_) => FakeSupabase.jsonResponse([
          {'id': 'c1'},
        ]),
      );
      addTearDown(fake.dispose);

      await repoFor(fake).updateLinkedChildCalendarDefaults(
        childId: 'c1',
        className: '8b',
        voice: 'Alt',
      );

      final request = fake.requests.single;
      expect(request.method, 'PATCH');
      expect(request.url.queryParameters['id'], 'eq.c1');
      expect(request.json, {'class_name': '8b', 'voice': 'Alt'});
    });

    test('Kunst-Wahl aktualisiert die passende Stundenplan-Auswahl', () async {
      final existing = {
        'class_name': '7a',
        'schooltrack': 'ntg',
        'timetable_subject_choices': {
          'k1': {
            'class_name': '7a',
            'schooltrack': 'ntg',
            'subjects': ['Kunst', 'Musik'],
            'selected': 'Kunst',
          },
          'k2': {
            'class_name': '9c',
            'schooltrack': 'ntg',
            'subjects': ['Kunst', 'Musik'],
            'selected': 'Kunst',
          },
        },
      };
      final fake = FakeSupabase(
        respond: (request) => request.method == 'GET'
            ? FakeSupabase.jsonResponse(existing)
            : FakeSupabase.jsonResponse([
                {'id': 'c1'},
              ]),
      );
      addTearDown(fake.dispose);

      await repoFor(
        fake,
      ).updateLinkedChildCalendarDefaults(childId: 'c1', artsSubject: 'Musik');

      expect(fake.requests.map((r) => r.method), ['GET', 'PATCH']);
      final body = fake.requests.last.json as Map<String, dynamic>;
      expect(body['arts_subject'], 'Musik');
      final choices = body['timetable_subject_choices'] as Map<String, dynamic>;
      expect(choices['k1']['selected'], 'Musik');
      expect(choices['k2']['selected'], 'Kunst');
    });

    test(
      'keine aktualisierte Zeile ergibt eine verstaendliche Fehlermeldung',
      () async {
        final fake = FakeSupabase(
          respond: (_) => FakeSupabase.jsonResponse([]),
        );
        addTearDown(fake.dispose);

        await expectLater(
          repoFor(
            fake,
          ).updateLinkedChildCalendarDefaults(childId: 'c1', diet: 'vegan'),
          throwsA(
            isA<SettingsProfileRepositoryException>().having(
              (e) => e.message,
              'message',
              contains('nicht gespeichert'),
            ),
          ),
        );
      },
    );

    test('Serverfehler wird in die Repository-Exception uebersetzt', () async {
      final fake = FakeSupabase(
        respond: (_) => FakeSupabase.jsonResponse({'message': 'boom'}, 500),
      );
      addTearDown(fake.dispose);

      await expectLater(
        repoFor(
          fake,
        ).updateLinkedChildCalendarDefaults(childId: 'c1', choir: 'Giehl'),
        throwsA(isA<SettingsProfileRepositoryException>()),
      );
    });
  });
}
