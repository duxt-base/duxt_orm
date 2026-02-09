import 'package:postgres/postgres.dart' as pg;
import '../adapter.dart';

/// PostgreSQL database adapter.
class PostgresAdapter extends DatabaseAdapter {
  final String host;
  final int port;
  final String database;
  final String username;
  final String password;
  final bool ssl;

  pg.Connection? _connection;

  PostgresAdapter({
    required this.host,
    required this.port,
    required this.database,
    required this.username,
    required this.password,
    this.ssl = false,
  });

  @override
  String get driver => 'postgres';

  @override
  bool get isConnected => _connection != null;

  @override
  String escapeId(String identifier) => '"${identifier.replaceAll('"', '')}"';

  @override
  String placeholder(int index) => '\$${index + 1}';

  @override
  Future<void> connect() async {
    _connection = await pg.Connection.open(
      pg.Endpoint(
        host: host,
        port: port,
        database: database,
        username: username,
        password: password,
      ),
      settings: pg.ConnectionSettings(
        sslMode: ssl ? pg.SslMode.require : pg.SslMode.disable,
      ),
    );
  }

  @override
  Future<void> close() async {
    await _connection?.close();
    _connection = null;
  }

  @override
  Future<QueryResult> query(String sql, [List<dynamic>? params]) async {
    _ensureConnected();
    final result = await _connection!.execute(
      pg.Sql.named(_convertPlaceholders(sql)),
      parameters: _toNamedParams(params),
    );
    return QueryResult(
      rows: result.map((r) => r.toColumnMap()).toList(),
      affectedRows: result.affectedRows,
    );
  }

  @override
  Future<int> insert(String table, Map<String, dynamic> values) async {
    _ensureConnected();
    final columns = values.keys.toList();
    final sql = '${buildInsert(table, columns)} RETURNING id';
    final result = await _connection!.execute(
      pg.Sql.named(_convertPlaceholders(sql)),
      parameters: _toNamedParams(values.values.toList()),
    );
    if (result.isNotEmpty && result.first.toColumnMap().containsKey('id')) {
      return result.first.toColumnMap()['id'] as int;
    }
    return 0;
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
    final result = await _connection!.execute(
      pg.Sql.named(_convertPlaceholders(sql)),
      parameters: _toNamedParams(allParams),
    );
    return result.affectedRows;
  }

  @override
  Future<int> delete(String table, String where, [List<dynamic>? params]) async {
    _ensureConnected();
    final sql = 'DELETE FROM ${escapeId(table)} WHERE $where';
    final result = await _connection!.execute(
      pg.Sql.named(_convertPlaceholders(sql)),
      parameters: _toNamedParams(params),
    );
    return result.affectedRows;
  }

  @override
  Future<Transaction> beginTransaction() async {
    _ensureConnected();
    // PostgreSQL transactions are handled differently
    // For now, return a simple transaction wrapper
    return _PostgresTransaction(_connection!);
  }

  void _ensureConnected() {
    if (_connection == null) {
      throw StateError('Database not connected. Call connect() first.');
    }
  }

  /// Convert $1, $2 style placeholders to named parameters for postgres package.
  String _convertPlaceholders(String sql) {
    var result = sql;
    var index = 1;
    while (result.contains('\$${index}')) {
      result = result.replaceFirst('\$${index}', '@p$index');
      index++;
    }
    return result;
  }

  /// Convert list params to named params map.
  Map<String, dynamic>? _toNamedParams(List<dynamic>? params) {
    if (params == null || params.isEmpty) return null;
    final map = <String, dynamic>{};
    for (var i = 0; i < params.length; i++) {
      map['p${i + 1}'] = params[i];
    }
    return map;
  }
}

class _PostgresTransaction implements Transaction {
  final pg.Connection _connection;
  bool _committed = false;
  bool _rolledBack = false;

  _PostgresTransaction(this._connection);

  @override
  Future<QueryResult> query(String sql, [List<dynamic>? params]) async {
    _ensureActive();
    final result = await _connection.execute(pg.Sql.named(sql));
    return QueryResult(
      rows: result.map((r) => r.toColumnMap()).toList(),
      affectedRows: result.affectedRows,
    );
  }

  @override
  Future<void> commit() async {
    _ensureActive();
    await _connection.execute(pg.Sql.named('COMMIT'));
    _committed = true;
  }

  @override
  Future<void> rollback() async {
    _ensureActive();
    await _connection.execute(pg.Sql.named('ROLLBACK'));
    _rolledBack = true;
  }

  void _ensureActive() {
    if (_committed) throw StateError('Transaction already committed');
    if (_rolledBack) throw StateError('Transaction already rolled back');
  }
}
