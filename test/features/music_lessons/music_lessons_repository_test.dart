import 'package:chronoapp/features/music_lessons/data/music_lessons_repository.dart';
import 'package:chronoapp/features/music_lessons/domain/music_lesson_schedule.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_supabase.dart';

const _row = {
  'profile_id': 'u1',
  'starts_on': '2026-02-02',
  'voice_weekday': 2,
  'voice_start_minute': 600,
  'voice_teacher': 'Frau Weiss',
  'voice_additum': true,
  'instrument_weekday': null,
  'instrument_start_minute': null,
  'instrument_teacher': null,
  'instrument_name': null,
  'instrument_double': false,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Cache', () {
    test('cache und loadCached laufen pro Nutzer ueber JSON', () async {
      await MusicLessonsRepository.cache('u1', _row);

      final loaded = await MusicLessonsRepository.loadCached('u1');
      final other = await MusicLessonsRepository.loadCached('u2');

      expect(other, isNull);
      expect(loaded!.startsOn, DateTime.utc(2026, 2, 2));
      expect(loaded.voice!.weekday, 2);
      expect(loaded.voice!.startMinute, 600);
      expect(loaded.voice!.extended, isTrue);
      expect(loaded.voice!.teacher, 'Frau Weiss');
      expect(loaded.instrument, isNull);
    });

    test('cache mit null loescht den Eintrag', () async {
      await MusicLessonsRepository.cache('u1', _row);

      await MusicLessonsRepository.cache('u1', null);

      expect(await MusicLessonsRepository.loadCached('u1'), isNull);
    });
  });

  group('save', () {
    test('ohne Anmeldung wird ein StateError geworfen', () async {
      final fake = FakeSupabase();
      addTearDown(fake.dispose);

      expect(
        () => MusicLessonsRepository(fake.client).save(),
        throwsStateError,
      );
      expect(fake.requests, isEmpty);
    });

    test(
      'schreibt beide Stunden als Spalten, speichert die Antwort im Cache',
      () async {
        final fake = FakeSupabase(
          userId: 'u1',
          respond: (_) => FakeSupabase.jsonResponse(_row),
        );
        addTearDown(fake.dispose);
        final client = await fake.signedIn();

        final schedule = await MusicLessonsRepository(client).save(
          voice: const MusicLesson(
            kind: MusicLessonKind.voice,
            weekday: 2,
            startMinute: 600,
            extended: true,
            teacher: 'Frau Weiss',
          ),
          instrument: const MusicLesson(
            kind: MusicLessonKind.instrument,
            weekday: 4,
            startMinute: 480,
            instrument: 'Cello',
          ),
        );

        final request = fake.requests.single;
        expect(request.method, 'POST');
        expect(request.url.path, '/rest/v1/student_music_lessons');
        final body = request.json as Map<String, dynamic>;
        expect(body['profile_id'], 'u1');
        expect(body['voice_weekday'], 2);
        expect(body['voice_additum'], isTrue);
        expect(body['instrument_weekday'], 4);
        expect(body['instrument_start_minute'], 480);
        expect(body['instrument_name'], 'Cello');
        expect(body['instrument_double'], isFalse);
        expect(schedule.voice!.teacher, 'Frau Weiss');
        expect(
          (await MusicLessonsRepository.loadCached('u1'))!.voice,
          isNotNull,
        );
      },
    );

    test('saveLesson fasst nur die Spalten der gewaehlten Art an', () async {
      final fake = FakeSupabase(
        userId: 'u1',
        respond: (_) => FakeSupabase.jsonResponse(_row),
      );
      addTearDown(fake.dispose);
      final client = await fake.signedIn();

      await MusicLessonsRepository(
        client,
      ).saveLesson(MusicLessonKind.voice, null);

      final body = fake.requests.single.json as Map<String, dynamic>;
      expect(body.keys, containsAll(['profile_id', 'voice_weekday']));
      expect(body.keys.where((k) => k.startsWith('instrument')), isEmpty);
      expect(body['voice_weekday'], isNull);
      expect(body['voice_additum'], isFalse);
    });

    test(
      'Serverfehler wird weitergereicht und der Cache bleibt unveraendert',
      () async {
        final fake = FakeSupabase(
          userId: 'u1',
          respond: (_) => FakeSupabase.jsonResponse({
            'message': 'boom',
            'code': '500',
          }, 500),
        );
        addTearDown(fake.dispose);
        final client = await fake.signedIn();

        await expectLater(
          MusicLessonsRepository(client).save(),
          throwsA(isA<Exception>()),
        );
        expect(await MusicLessonsRepository.loadCached('u1'), isNull);
      },
    );
  });
}
