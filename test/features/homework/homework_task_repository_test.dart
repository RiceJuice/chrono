import 'dart:convert';

import 'package:chronoapp/features/homework/data/homework_task_repository.dart';
import 'package:chronoapp/features/homework/domain/models/homework_fragment.dart';
import 'package:chronoapp/features/homework/domain/models/homework_task.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_sqlite_connection.dart';

Map<String, Object?> _row(
  String id, {
  String title = 'Aufgabe',
  int completed = 0,
  String created = '2026-03-01T10:00:00.000Z',
  String? due,
  String? dueSource,
  Object? fragments,
  String? plainText,
}) => {
  'id': id,
  'title': title,
  'fragments': fragments,
  'plain_text': plainText,
  'subject_id': null,
  'is_completed': completed,
  'created_at': created,
  'completed_at': null,
  'due_at': due,
  'due_source': dueSource,
  'contribution_id': null,
  'updated_at': null,
};

void main() {
  group('watchTasks', () {
    test(
      'mappt Zeilen und sortiert offene vor erledigten nach Faelligkeit',
      () async {
        final db = FakeSqliteConnection(
          onQuery: (_) => resultSetFromMaps([
            _row('erledigt', completed: 1, due: '2026-03-02T10:00:00Z'),
            _row('spaet', due: '2026-03-09T10:00:00Z'),
            _row('ohne-datum'),
            _row(
              'frueh',
              due: '2026-03-03T10:00:00Z',
              dueSource: 'next_lesson',
              plainText: 'S. 12',
            ),
          ]),
        );

        final tasks = await HomeworkTaskRepository(db).watchTasks('p1').first;

        expect(tasks.map((t) => t.id), [
          'frueh',
          'spaet',
          'ohne-datum',
          'erledigt',
        ]);
        expect(db.reads.single.parameters, ['p1']);
        expect(tasks.first.dueSource, HomeworkDueSource.nextLesson);
        expect(tasks.first.plainText, 'S. 12');
        expect(tasks.first.dueAt?.toUtc(), DateTime.utc(2026, 3, 3, 10));
        expect(tasks.last.isCompleted, isTrue);
      },
    );

    test('liest Fragmente aus JSON-Text und ignoriert kaputtes JSON', () async {
      final fragments = encodeFragmentsJson(const [
        HomeworkFragment(
          kind: HomeworkFragmentKind.book,
          canonicalKey: 'book:12',
          displayText: 'Buch S. 12',
        ),
      ]);
      final db = FakeSqliteConnection(
        onQuery: (_) => resultSetFromMaps([
          _row('mit', fragments: fragments),
          _row('kaputt', fragments: '{nicht json'),
        ]),
      );

      final tasks = await HomeworkTaskRepository(db).watchTasks('p1').first;

      final byId = {for (final t in tasks) t.id: t};
      expect(byId['mit']!.fragments.single.displayText, 'Buch S. 12');
      expect(byId['kaputt']!.fragments, isEmpty);
    });
  });

  group('countTasks', () {
    test('liefert die Anzahl, bei leerem Ergebnis 0', () async {
      final counting = FakeSqliteConnection(
        onQuery: (_) => resultSetOf(
          ['c'],
          [
            [3],
          ],
        ),
      );
      final empty = FakeSqliteConnection();

      expect(await HomeworkTaskRepository(counting).countTasks('p1'), 3);
      expect(counting.reads.single.parameters, ['p1']);
      expect(await HomeworkTaskRepository(empty).countTasks('p1'), 0);
    });
  });

  group('insertTask', () {
    test('schreibt bereinigte Werte in UTC in einer Transaktion', () async {
      final db = FakeSqliteConnection();
      final due = DateTime(2026, 3, 10, 12);
      const fragments = [
        HomeworkFragment(
          kind: HomeworkFragmentKind.freeText,
          canonicalKey: 'free',
          displayText: 'Lesen',
        ),
      ];

      final before = DateTime.now().toUtc();
      final id = await HomeworkTaskRepository(db).insertTask(
        profileId: 'p1',
        title: '  Lesen  ',
        description: '  Kapitel 3  ',
        fragments: fragments,
        subjectId: 'sub-1',
        dueAt: due,
        dueSource: HomeworkDueSource.customDate,
        contributionId: 'c-1',
      );
      final after = DateTime.now().toUtc();

      expect(db.transactions, 1);
      final p = db.writes.single.parameters;
      expect(db.writes.single.contains('INSERT INTO'), isTrue);
      expect(p[0], id);
      expect(p[1], 'p1');
      expect(p[2], 'Lesen');
      expect(jsonDecode(p[3] as String), [fragments.single.toJson()]);
      expect(p[4], 'Kapitel 3');
      expect(p[5], 'sub-1');
      expect(p[6], 0);
      expect(p[7], due.toUtc().toIso8601String());
      expect(p[8], 'custom_date');
      expect(p[9], 'c-1');
      final created = DateTime.parse(p[10] as String);
      expect(created.isUtc, isTrue);
      expect(created.isBefore(before), isFalse);
      expect(created.isAfter(after), isFalse);
      expect(p[11], p[10]);
    });

    test(
      'leere Beschreibung und fehlende Faelligkeit werden zu NULL',
      () async {
        final db = FakeSqliteConnection();

        await HomeworkTaskRepository(db).insertTask(
          profileId: 'p1',
          title: 'Lesen',
          description: '   ',
          fragments: const [],
        );

        final p = db.writes.single.parameters;
        expect(p[4], isNull);
        expect(p[7], isNull);
        expect(p[8], isNull);
      },
    );

    test('vergibt unterschiedliche IDs', () async {
      final repo = HomeworkTaskRepository(FakeSqliteConnection());

      final a = await repo.insertTask(
        profileId: 'p',
        title: 'a',
        fragments: const [],
      );
      final b = await repo.insertTask(
        profileId: 'p',
        title: 'b',
        fragments: const [],
      );

      expect(a, isNot(b));
    });
  });

  group('updateTask, deleteTask, toggleCompleted', () {
    test('updateTask begrenzt auf Aufgabe und Profil', () async {
      final db = FakeSqliteConnection();

      await HomeworkTaskRepository(db).updateTask(
        profileId: 'p1',
        taskId: 't1',
        title: '  Neu ',
        description: 'Text',
        dueAt: DateTime.utc(2026, 3, 10, 12),
        dueSource: HomeworkDueSource.nextLesson,
      );

      final w = db.writes.single;
      expect(w.contains('UPDATE'), isTrue);
      expect(w.contains('WHERE id = ? AND profile_id = ?'), isTrue);
      expect(w.parameters[0], 'Neu');
      expect(w.parameters[1], 'Text');
      expect(w.parameters[2], isNull);
      expect(w.parameters[3], '2026-03-10T12:00:00.000Z');
      expect(w.parameters[4], 'next_lesson');
      expect(w.parameters.sublist(6), ['t1', 'p1']);
    });

    test('deleteTask loescht genau die Aufgabe', () async {
      final db = FakeSqliteConnection();

      await HomeworkTaskRepository(db).deleteTask(taskId: 't1');

      expect(db.writes.single.contains('DELETE FROM'), isTrue);
      expect(db.writes.single.parameters, ['t1']);
    });

    test('toggleCompleted setzt Zeitstempel nur beim Erledigen', () async {
      final db = FakeSqliteConnection();
      final repo = HomeworkTaskRepository(db);

      await repo.toggleCompleted(taskId: 't1', isCompleted: true);
      await repo.toggleCompleted(taskId: 't1', isCompleted: false);

      final done = db.writes[0].parameters;
      final undone = db.writes[1].parameters;
      expect(done[0], 1);
      expect(DateTime.parse(done[1] as String).isUtc, isTrue);
      expect(done[2], done[1]);
      expect(done[3], 't1');
      expect(undone[0], 0);
      expect(undone[1], isNull);
      expect(undone[2], isNotNull);
    });
  });
}
