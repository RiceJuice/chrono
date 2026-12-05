import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

/// Studienversion R00b: Die App fragt die Zeit an genau einer Stelle
/// (`AppClock`). `DateTime.now()` ist nur an den Echtzeit-Stellen erlaubt,
/// die in `docs/study/uhr-inventar.md` stehen. Dieser Test schlägt fehl,
/// sobald eine Datei in `lib/` mehr oder weniger Aufrufe enthält als dort
/// eingetragen.
const _inventoryPath = 'docs/study/uhr-inventar.md';

void main() {
  test('DateTime.now() nur an den erlaubten Stellen', () {
    final allowed = readDateTimeNowAllowlist(File(_inventoryPath));
    final found = countDateTimeNowCalls(Directory('lib'));

    final problems = <String>[
      for (final entry in found.entries)
        if (entry.value != (allowed[entry.key] ?? 0))
          '${entry.key}: ${entry.value} Aufrufe, erlaubt '
              '${allowed[entry.key] ?? 0}',
      for (final entry in allowed.entries)
        if (!found.containsKey(entry.key))
          '${entry.key}: keine Aufrufe mehr, erlaubt ${entry.value} '
              '(Liste anpassen)',
    ];

    expect(
      problems,
      isEmpty,
      reason:
          'Fachzeit („heute“, „jetzt“, „vergangen“) liest AppClock.now(). '
          'Echte Echtzeit-Stellen mit Begründung in $_inventoryPath '
          'eintragen.',
    );
  });

  test('die erlaubte Liste ist lesbar und nicht leer', () {
    final allowed = readDateTimeNowAllowlist(File(_inventoryPath));
    expect(allowed['lib/core/time/app_clock.dart'], 1);
    expect(allowed.length, greaterThan(10));
  });

  group('Zählung', () {
    test('zählt Aufrufe im Code, nicht in Kommentaren', () {
      const source = '''
/// Beispiel: DateTime.now() in einer Doku.
final a = DateTime.now(); // DateTime.now() im Kommentar
/* DateTime.now()
   /* verschachtelt DateTime.now() */ */
final b = DateTime.timestamp();
final url = 'https://example.invalid/DateTime'; final c = DateTime . now ();
final d = '\${DateTime.now().year} // kein Kommentar';
final e = r'C:\\pfad'; final f = DateTime.now();
''';
      expect(countDateTimeNowCallsInSource(source), 5);
    });

    test('erkennt einen neuen Aufruf in einer Datei', () {
      final directory = Directory.systemTemp.createTempSync('uhr_guard');
      addTearDown(() => directory.deleteSync(recursive: true));
      File(
        '${directory.path}/a.dart',
      ).writeAsStringSync('final now = DateTime.now();\n');
      File(
        '${directory.path}/b.dart',
      ).writeAsStringSync('// DateTime.now() nur erwähnt\n');

      final counts = countDateTimeNowCalls(directory);
      expect(counts.values, [1]);
      expect(counts.keys.single, endsWith('a.dart'));
    });
  });
}

/// Liest die Tabelle zwischen den Markierungen `datetime-now-allowlist` aus
/// dem Inventar: Dateipfad und erlaubte Anzahl.
Map<String, int> readDateTimeNowAllowlist(File inventory) {
  final text = inventory.readAsStringSync();
  const startMarker = '<!-- datetime-now-allowlist:start -->';
  const endMarker = '<!-- datetime-now-allowlist:end -->';
  final start = text.indexOf(startMarker);
  final end = text.indexOf(endMarker);
  if (start < 0 || end < start) {
    throw StateError('Erlaubte Liste in ${inventory.path} nicht gefunden');
  }
  final row = RegExp(r'^\|\s*`([^`]+)`\s*\|\s*(\d+)\s*\|', multiLine: true);
  return {
    for (final match in row.allMatches(text.substring(start, end)))
      match.group(1)!: int.parse(match.group(2)!),
  };
}

/// Zählt `DateTime.now()` und `DateTime.timestamp()` je Datei unter
/// [directory]; Dateien ohne Aufruf fehlen in der Rückgabe.
Map<String, int> countDateTimeNowCalls(Directory directory) {
  final counts = <String, int>{};
  final files =
      directory
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  for (final file in files) {
    final count = countDateTimeNowCallsInSource(file.readAsStringSync());
    if (count > 0) counts[file.path.replaceAll(r'\', '/')] = count;
  }
  return counts;
}

final _dateTimeNowCall = RegExp(r'\bDateTime\s*\.\s*(now|timestamp)\s*\(');

int countDateTimeNowCallsInSource(String source) {
  return _dateTimeNowCall.allMatches(_stripComments(source)).length;
}

/// Entfernt Dart-Kommentare; Zeichenketten bleiben erhalten, damit `//` in
/// einer URL nicht als Kommentar gilt.
String _stripComments(String source) {
  final out = StringBuffer();
  _scanCode(source, 0, out, untilClosingBrace: false);
  return out.toString();
}

int _scanCode(
  String s,
  int index,
  StringBuffer out, {
  required bool untilClosingBrace,
}) {
  var i = index;
  var depth = 0;
  while (i < s.length) {
    if (s.startsWith('//', i)) {
      while (i < s.length && s[i] != '\n') {
        i++;
      }
      continue;
    }
    if (s.startsWith('/*', i)) {
      i = _skipBlockComment(s, i);
      continue;
    }
    final char = s[i];
    if (char == "'" || char == '"') {
      i = _scanString(s, i, out);
      continue;
    }
    if (untilClosingBrace) {
      if (char == '{') depth++;
      if (char == '}') {
        if (depth == 0) {
          out.write(char);
          return i + 1;
        }
        depth--;
      }
    }
    out.write(char);
    i++;
  }
  return i;
}

int _skipBlockComment(String s, int index) {
  var i = index + 2;
  var depth = 1;
  while (i < s.length && depth > 0) {
    if (s.startsWith('/*', i)) {
      depth++;
      i += 2;
    } else if (s.startsWith('*/', i)) {
      depth--;
      i += 2;
    } else {
      i++;
    }
  }
  return i;
}

int _scanString(String s, int index, StringBuffer out) {
  final raw = index > 0 && (s[index - 1] == 'r' || s[index - 1] == 'R');
  final quoteChar = s[index];
  final triple = s.startsWith(quoteChar * 3, index);
  final quote = triple ? quoteChar * 3 : quoteChar;
  out.write(quote);
  var i = index + quote.length;
  while (i < s.length) {
    if (s.startsWith(quote, i)) {
      out.write(quote);
      return i + quote.length;
    }
    final char = s[i];
    if (!raw && char == r'\') {
      out.write(s.substring(i, math.min(i + 2, s.length)));
      i += 2;
      continue;
    }
    if (!raw && s.startsWith(r'${', i)) {
      out.write(r'${');
      i = _scanCode(s, i + 2, out, untilClosingBrace: true);
      continue;
    }
    if (!triple && char == '\n') {
      // Nicht abgeschlossene Zeichenkette: ab hier wieder Code.
      out.write(char);
      return i + 1;
    }
    out.write(char);
    i++;
  }
  return i;
}
