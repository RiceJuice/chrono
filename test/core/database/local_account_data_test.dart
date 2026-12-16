import 'dart:io';

import 'package:chronoapp/core/database/local_account_data.dart';
import 'package:chronoapp/core/database/powersync_schema.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:powersync/powersync.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Läuft gegen eine echte PowerSync-Datenbank, weil genau das Verhalten von
/// `disconnect` und `disconnectAndClear` geprüft werden soll.
void main() {
  late Directory directory;
  late PowerSyncDatabase db;
  late LocalAccountData accountData;
  late int fileCacheClears;

  Future<int> profileCount() async =>
      (await db.getAll('SELECT id FROM $kProfilesTable')).length;

  Future<int> pendingCount() async => (await db.getUploadQueueStats()).count;

  Future<String?> owner() async => (await SharedPreferences.getInstance())
      .getString(LocalAccountData.ownerPreferenceKey);

  Future<void> insertProfile(String id) => db.execute(
    'INSERT INTO $kProfilesTable(id, first_name) VALUES(?, ?)',
    [id, 'Anna'],
  );

  /// Wie nach abgeschlossenem Upload: Daten liegen lokal, nichts steht aus.
  Future<void> completeUploads() async {
    while (true) {
      final transaction = await db.getNextCrudTransaction();
      if (transaction == null) return;
      await transaction.complete();
    }
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'homework_tasks_anna': '[]',
      'profile_school_subject_choices_anna': '{}',
      'student_music_lessons_anna': '{}',
      'homework_flags_anna': <String>['task-1'],
      'app_theme_mode': 'dark',
    });
    directory = await Directory.systemTemp.createTemp('local_account_data');
    db = PowerSyncDatabase(
      schema: powersyncSchema,
      path: '${directory.path}/test.db',
    );
    await db.initialize();
    fileCacheClears = 0;
    accountData = LocalAccountData(
      db,
      clearFileCaches: () async => fileCacheClears++,
    );
  });

  tearDown(() async {
    await db.close();
    await directory.delete(recursive: true);
  });

  test(
    'sign-out removes synced rows, profile copies and file caches',
    () async {
      await accountData.claimFor('anna');
      await insertProfile('anna');
      await completeUploads();

      await accountData.releaseAfterSignOut(discardPending: false);

      expect(await profileCount(), 0);
      expect(fileCacheClears, 1);
      expect(await owner(), isNull);
      final keys = (await SharedPreferences.getInstance()).getKeys();
      expect(keys, {'homework_flags_anna', 'app_theme_mode'});
    },
  );

  test('confirmed sign-out also discards changes not yet uploaded', () async {
    await accountData.claimFor('anna');
    await insertProfile('anna');
    expect(await pendingCount(), 1);

    await accountData.releaseAfterSignOut(discardPending: true);

    expect(await profileCount(), 0);
    expect(await pendingCount(), 0);
  });

  test('expired session keeps pending changes for the same account', () async {
    await accountData.claimFor('anna');
    await insertProfile('anna');

    await accountData.releaseAfterSignOut(discardPending: false);
    await accountData.claimFor('anna');

    expect(await profileCount(), 1);
    expect(await pendingCount(), 1);
    expect(fileCacheClears, 1);
  });

  test('another account never inherits rows or pending changes', () async {
    await accountData.claimFor('anna');
    await insertProfile('anna');
    await accountData.releaseAfterSignOut(discardPending: false);

    await accountData.claimFor('ben');

    expect(await profileCount(), 0);
    expect(await pendingCount(), 0);
    expect(await owner(), 'ben');
  });

  test(
    'start without session clears leftovers of older app versions',
    () async {
      await insertProfile('anna');

      await accountData.releaseAfterSignOut(discardPending: false);

      expect(await profileCount(), 0);
      expect(await pendingCount(), 0);
    },
  );

  test(
    'first start after the update keeps data of the active session',
    () async {
      await insertProfile('anna');

      await accountData.claimFor('anna');

      expect(await profileCount(), 1);
      expect(await pendingCount(), 1);
      expect(await owner(), 'anna');
    },
  );

  test('open queries are notified when the data is cleared', () async {
    await accountData.claimFor('anna');
    await insertProfile('anna');
    final counts = db
        .watch('SELECT id FROM $kProfilesTable')
        .map((rows) => rows.length);
    final expectation = expectLater(counts, emitsInOrder([1, 0]));
    await Future<void>.delayed(const Duration(milliseconds: 100));

    await accountData.releaseAfterSignOut(discardPending: true);

    await expectation;
  });
}
