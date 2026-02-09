import 'package:sqlite3/sqlite3.dart' as sqlite;
import '../adapter.dart';

/// SQLite database adapter.
class SqliteAdapter extends DatabaseAdapter {
  final String path;

  sqlite.Database? _db;

  SqliteAdapter({required this.path});

  @override
  String get driver => 'sqlite';

  @override
  bool get isConnected => _db != null;

  @override
  String escapeId(String identifier) => '"${identifier.replaceAll('"', '')}"';

  @override
  String placeholder(int index) => '?';

  @override
  Future<void> connect() async {
    _db = sqlite.sqlite3.open(path);
  }

  @override
  Future<void> close() async {
    _db?.dispose();
    _db = null;
  }

  @override
  Future<QueryResult> query(String sql, [List<dynamic>? params]) async {
    _ensureConnected();
    final result = _db!.select(sql, params ?? []);
    final rows = result.map((r) => Map<String, dynamic>.from(r)).toList();
    return QueryResult(
      rows: rows,
      affectedRows: _db!.updatedRows,
    );
  }

  @override
  Future<int> insert(String table, Map<String, dynamic> values) async {
    _ensureConnected();
    final columns = values.keys.toList();
    final sql = buildInsert(table, columns);
    _db!.execute(sql, values.values.toList());
    return _db!.lastInsertRowId;
  }

  @override
  Future<int> update(
    String table,
    Map<String, dynamic> values,
    String where, [
    List<dynamic>? params,
  ]) async {
    _ensureConnected();
    final columns = values.keys.toList();
    final sql = buildUpdate(table, columns, where);
    final allParams = [...values.values, ...?params];
    _db!.execute(sql, allParams);
    return _db!.updatedRows;
  }

  @override
  Future<int> delete(String table, String where, [List<dynamic>? params]) async {
    _ensureConnected();
    final sql = 'DELETE FROM ${escapeId(table)} WHERE $where';
    _db!.execute(sql, params ?? []);
    return _db!.updatedRows;
  }

  @override
  Future<Transaction> beginTransaction() async {
    _ensureConnected();
    _db!.execute('BEGIN TRANSACTION');
    return _SqliteTransaction(_db!);
  }

  void _ensureConnected() {
    if (_db == null) {
      throw StateError('Database not connected. Call connect() first.');
    }
  }
}

class _SqliteTransaction implements Transaction {
  final sqlite.Database _db;
  bool _committed = false;
  bool _rolledBack = false;

  _SqliteTransaction(this._db);

  @override
  Future<QueryResult> query(String sql, [List<dynamic>? params]) async {
    _ensureActive();
    final result = _db.select(sql, params ?? []);
    final rows = result.map((r) => Map<String, dynamic>.from(r)).toList();
    return QueryResult(rows: rows);
  }

  @override
  Future<void> commit() async {
    _ensureActive();
    _db.execute('COMMIT');
    _committed = true;
  }

  @override
  Future<void> rollback() async {
    _ensureActive();
    _db.execute('ROLLBACK');
    _rolledBack = true;
  }

  void _ensureActive() {
    if (_committed) throw StateError('Transaction already committed');
    if (_rolledBack) throw StateError('Transaction already rolled back');
  }
}
