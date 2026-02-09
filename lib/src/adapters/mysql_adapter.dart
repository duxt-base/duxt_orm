import 'package:mysql_client/mysql_client.dart';
import '../adapter.dart';

/// MySQL database adapter.
class MySqlAdapter extends DatabaseAdapter {
  final String host;
  final int port;
  final String database;
  final String username;
  final String password;
  final bool ssl;

  MySQLConnection? _connection;

  MySqlAdapter({
    required this.host,
    required this.port,
    required this.database,
    required this.username,
    required this.password,
    this.ssl = false,
  });

  @override
  String get driver => 'mysql';

  @override
  bool get isConnected => _connection != null;

  @override
  String escapeId(String identifier) => '`${identifier.replaceAll('`', '')}`';

  @override
  String placeholder(int index) => ':p$index';

  @override
  Future<void> connect() async {
    _connection = await MySQLConnection.createConnection(
      host: host,
      port: port,
      userName: username,
      password: password,
      databaseName: database,
      secure: ssl,
    );
    await _connection!.connect();
  }

  @override
  Future<void> close() async {
    await _connection?.close();
    _connection = null;
  }

  @override
  Future<QueryResult> query(String sql, [List<dynamic>? params]) async {
    _ensureConnected();
    final result = await _connection!.execute(sql, _toNamedParams(params));
    final rows = <Map<String, dynamic>>[];
    for (final row in result.rows) {
      rows.add(row.assoc());
    }
    return QueryResult(
      rows: rows,
      affectedRows: result.affectedRows.toInt(),
      insertId: result.lastInsertID.toInt(),
    );
  }

  @override
  Future<int> insert(String table, Map<String, dynamic> values) async {
    _ensureConnected();
    final columns = values.keys.toList();
    final sql = buildInsert(table, columns);
    final result = await _connection!.execute(
      sql,
      _toNamedParams(values.values.toList()),
    );
    return result.lastInsertID.toInt();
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
    final result = await _connection!.execute(sql, _toNamedParams(allParams));
    return result.affectedRows.toInt();
  }

  @override
  Future<int> delete(String table, String where, [List<dynamic>? params]) async {
    _ensureConnected();
    final sql = 'DELETE FROM ${escapeId(table)} WHERE $where';
    final result = await _connection!.execute(sql, _toNamedParams(params));
    return result.affectedRows.toInt();
  }

  @override
  Future<Transaction> beginTransaction() async {
    _ensureConnected();
    await _connection!.execute('START TRANSACTION');
    return _MySqlTransaction(_connection!);
  }

  void _ensureConnected() {
    if (_connection == null) {
      throw StateError('Database not connected. Call connect() first.');
    }
  }

  /// Convert list params to named params map for mysql_client.
  Map<String, dynamic>? _toNamedParams(List<dynamic>? params) {
    if (params == null || params.isEmpty) return null;
    final map = <String, dynamic>{};
    for (var i = 0; i < params.length; i++) {
      map['p$i'] = params[i];
    }
    return map;
  }
}

class _MySqlTransaction implements Transaction {
  final MySQLConnection _connection;
  bool _committed = false;
  bool _rolledBack = false;

  _MySqlTransaction(this._connection);

  @override
  Future<QueryResult> query(String sql, [List<dynamic>? params]) async {
    _ensureActive();
    final result = await _connection.execute(sql, _toNamedParams(params));
    final rows = <Map<String, dynamic>>[];
    for (final row in result.rows) {
      rows.add(row.assoc());
    }
    return QueryResult(
      rows: rows,
      affectedRows: result.affectedRows.toInt(),
      insertId: result.lastInsertID.toInt(),
    );
  }

  @override
  Future<void> commit() async {
    _ensureActive();
    await _connection.execute('COMMIT');
    _committed = true;
  }

  @override
  Future<void> rollback() async {
    _ensureActive();
    await _connection.execute('ROLLBACK');
    _rolledBack = true;
  }

  void _ensureActive() {
    if (_committed) throw StateError('Transaction already committed');
    if (_rolledBack) throw StateError('Transaction already rolled back');
  }

  Map<String, dynamic>? _toNamedParams(List<dynamic>? params) {
    if (params == null || params.isEmpty) return null;
    final map = <String, dynamic>{};
    for (var i = 0; i < params.length; i++) {
      map['p$i'] = params[i];
    }
    return map;
  }
}
