import 'package:flutter/foundation.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

/// Persistent storage for downloaded profile photos, keyed by storage path.
///
/// Avatar paths contain an upload timestamp and are never overwritten, so a
/// cached file for a path is always up to date.
abstract interface class ProfileAvatarPhotoStore {
  Future<Uint8List?> read(String path);
  Future<void> write(String path, Uint8List bytes);
  Future<void> remove(String path);
}

class CacheManagerProfileAvatarPhotoStore implements ProfileAvatarPhotoStore {
  CacheManagerProfileAvatarPhotoStore([CacheManager? manager])
    : _manager = manager ?? _defaultManager;

  static const _maxAge = Duration(days: 365);

  static final CacheManager _defaultManager = CacheManager(
    Config(
      'chronoProfileAvatars',
      stalePeriod: _maxAge,
      maxNrOfCacheObjects: 10,
    ),
  );

  final CacheManager _manager;

  @override
  Future<Uint8List?> read(String path) async {
    final info = await _manager.getFileFromCache(path);
    if (info == null) return null;
    return info.file.readAsBytes();
  }

  @override
  Future<void> write(String path, Uint8List bytes) => _manager.putFile(
    path,
    bytes,
    key: path,
    maxAge: _maxAge,
    fileExtension: 'jpg',
  );

  @override
  Future<void> remove(String path) => _manager.removeFile(path);

  Future<void> clear() => _manager.emptyCache();
}
