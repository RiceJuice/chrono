import 'dart:async';

import 'package:sqlite3/common.dart';
// ignore: depend_on_referenced_packages
import 'package:sqlite_async/sqlite_async.dart';

/// Eine aufgezeichnete SQL-Anweisung samt Parametern.
class RecordedSql {
  const RecordedSql(this.sql, this.parameters);

  final String sql;
  final List<Object?> parameters;

  /// Prüft auf ein Textstück, Whitespace wird vorher zusammengezogen.
  bool contains(String fragment) =>
      sql.replaceAll(RegExp(r'\s+'), ' ').contains(fragment);
}

/// Baut ein [ResultSet] aus Spaltennamen und Zeilenwerten.
ResultSet resultSetOf(List<String> columns, List<List<Object?>> rows) =>
    ResultSet(columns, List<String?>.filled(columns.length, null), rows);

/// Baut ein [ResultSet] aus Maps (alle Maps teilen dieselben Schlüssel).
ResultSet resultSetFromMaps(List<Map<String, Object?>> maps) {
  if (maps.isEmpty) return resultSetOf(const [], const []);
  final columns = maps.first.keys.toList();
  return resultSetOf(columns, [
    for (final map in maps) [for (final c in columns) map[c]],
  ]);
}

/// Lokale Datenbank ohne native Bibliothek: liefert vorgegebene Zeilen und
/// schreibt jede Anweisung mit. Das SQL selbst wird nicht ausgeführt.
class FakeSqliteConnection extends SqliteConnection {
  FakeSqliteConnection({this.onQuery});

  /// Antwort auf Lesezugriffe; Standard: leeres Ergebnis.
  ResultSet Function(RecordedSql query)? onQuery;

  final reads = <RecordedSql>[];
  final writes = <RecordedSql>[];
  int transactions = 0;

  ResultSet _answer(RecordedSql query) {
    reads.add(query);
    return onQuery?.call(query) ?? resultSetOf(const [], const []);
  }

  @override
  Future<ResultSet> getAll(
    String sql, [
    List<Object?> parameters = const [],
  ]) async => _answer(RecordedSql(sql, parameters));

  @override
  Future<Row?> getOptional(
    String sql, [
    List<Object?> parameters = const [],
  ]) async {
    final rows = _answer(RecordedSql(sql, parameters));
    return rows.isEmpty ? null : rows.first;
  }

  @override
  Stream<ResultSet> watch(
    String sql, {
    List<Object?> parameters = const [],
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<String>? triggerOnTables,
  }) => Stream.value(_answer(RecordedSql(sql, parameters)));

  @override
  Future<ResultSet> execute(
    String sql, [
    List<Object?> parameters = const [],
  ]) async {
    writes.add(RecordedSql(sql, parameters));
    return resultSetOf(const [], const []);
  }

  @override
  Future<T> writeTransaction<T>(
    Future<T> Function(SqliteWriteContext tx) callback, {
    Duration? lockTimeout,
  }) async {
    transactions++;
    return callback(_FakeWriteContext(this));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(
    'FakeSqliteConnection: ${invocation.memberName}',
  );
}

class _FakeWriteContext implements SqliteWriteContext {
  _FakeWriteContext(this._owner);

  final FakeSqliteConnection _owner;

  @override
  Future<ResultSet> execute(
    String sql, [
    List<Object?> parameters = const [],
  ]) => _owner.execute(sql, parameters);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('FakeWriteContext: ${invocation.memberName}');
}
