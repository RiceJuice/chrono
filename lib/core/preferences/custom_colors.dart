import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _preferencesKey = 'custom_palette_colors';

final customColorsProvider = AsyncNotifierProvider<CustomColors, List<int>>(
  CustomColors.new,
);

/// Device-local palette shared by the app's color pickers.
class CustomColors extends AsyncNotifier<List<int>> {
  Future<void> _pendingWrite = Future.value();

  @override
  Future<List<int>> build() async {
    final preferences = await SharedPreferences.getInstance();
    final stored =
        preferences.getStringList(_preferencesKey) ?? const <String>[];
    final colors = <int>{};
    for (final entry in stored) {
      final color = int.tryParse(entry, radix: 16);
      if (color != null && color >= 0xff000000 && color <= 0xffffffff) {
        colors.add(color);
      }
    }
    return colors.toList(growable: false);
  }

  Future<void> add(Color color) => _update(color.toARGB32(), remove: false);

  Future<void> remove(int color) => _update(color, remove: true);

  Future<void> _update(int color, {required bool remove}) {
    final write = _pendingWrite.then((_) async {
      final next = {...await future};
      final changed = remove ? next.remove(color) : next.add(color);
      if (!changed) return;

      final preferences = await SharedPreferences.getInstance();
      final stored = await preferences.setStringList(_preferencesKey, [
        for (final color in next) color.toRadixString(16),
      ]);
      if (!stored) throw StateError('Could not save the color palette.');
      if (ref.mounted) state = AsyncData(next.toList(growable: false));
    });
    _pendingWrite = write.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return write;
  }
}
