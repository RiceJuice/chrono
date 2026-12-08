import 'dart:typed_data';

import 'package:chronoapp/features/settings/data/profile_avatar_photo_store.dart';
import 'package:chronoapp/features/settings/data/profile_avatar_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const userId = 'user-1';
const photoPath = '$userId/1.jpg';

class _Files extends Fake implements StorageFileApi {
  int downloads = 0;
  Uint8List bytes = Uint8List.fromList([1, 2, 3]);

  @override
  Future<Uint8List> download(
    String path, {
    TransformOptions? transform,
    Map<String, String>? queryParams,
  }) async {
    downloads++;
    return bytes;
  }
}

class _Storage extends Fake implements SupabaseStorageClient {
  _Storage(this.files);
  final _Files files;

  @override
  StorageFileApi from(String id) => files;
}

class _Auth extends Fake implements GoTrueClient {
  @override
  User? get currentUser => const User(
    id: userId,
    appMetadata: {},
    userMetadata: {},
    aud: 'authenticated',
    createdAt: '',
  );
}

class _Client extends Fake implements SupabaseClient {
  _Client(this.files);
  final _Files files;

  @override
  GoTrueClient get auth => _Auth();

  @override
  SupabaseStorageClient get storage => _Storage(files);
}

class _MemoryStore implements ProfileAvatarPhotoStore {
  final Map<String, Uint8List> entries = {};
  bool failReads = false;

  @override
  Future<Uint8List?> read(String path) async {
    if (failReads) throw StateError('corrupt');
    return entries[path];
  }

  @override
  Future<void> write(String path, Uint8List bytes) async {
    entries[path] = bytes;
  }

  @override
  Future<void> remove(String path) async {
    entries.remove(path);
  }
}

void main() {
  test('downloads a photo once and serves repeats from memory', () async {
    final files = _Files();
    final store = _MemoryStore();
    final repository = ProfileAvatarRepository(
      _Client(files),
      photoStore: store,
    );

    expect(await repository.download(photoPath), files.bytes);
    expect(await repository.download(photoPath), files.bytes);

    expect(files.downloads, 1);
    expect(store.entries[photoPath], files.bytes);
  });

  test('a new app session reads the photo from the disk cache', () async {
    final files = _Files();
    final store = _MemoryStore()
      ..entries[photoPath] = Uint8List.fromList([9, 9]);
    final repository = ProfileAvatarRepository(
      _Client(files),
      photoStore: store,
    );

    expect(await repository.download(photoPath), [9, 9]);
    expect(files.downloads, 0);
  });

  test('a failing cache falls back to the network', () async {
    final files = _Files();
    final store = _MemoryStore()..failReads = true;
    final repository = ProfileAvatarRepository(
      _Client(files),
      photoStore: store,
    );

    expect(await repository.download(photoPath), files.bytes);
    expect(files.downloads, 1);
  });

  test('foreign paths are neither downloaded nor read from cache', () async {
    final files = _Files();
    final store = _MemoryStore()
      ..entries['other/1.jpg'] = Uint8List.fromList([7]);
    final repository = ProfileAvatarRepository(
      _Client(files),
      photoStore: store,
    );

    expect(await repository.download('other/1.jpg'), isNull);
    expect(files.downloads, 0);
  });
}
