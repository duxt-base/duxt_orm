/// Database adapter interface and related classes for DuxtOrm.

/// Result from a database query.
class QueryResult {
  /// The rows returned by the query.
  final List<Map<String, dynamic>> rows;

  /// Number of rows affected by the query.
  final int affectedRows;

  /// The ID of the last inserted row (if applicable).
  final int? insertId;

  const QueryResult({
    required this.rows,
    this.affectedRows = 0,
    this.insertId,
  });

  /// Whether the result has no rows.
  bool get isEmpty => rows.isEmpty;

  /// Whether the result has rows.
  bool get isNotEmpty => rows.isNotEmpty;

  /// The first row, or null if empty.
  Map<String, dynamic>? get first => rows.isNotEmpty ? rows.first : null;

  /// Number of rows in the result.
  int get length => rows.length;
}

/// Database adapter interface.
///
/// Implementations provide database-specific functionality while
/// exposing a unified API to the ORM.
abstract class DatabaseAdapter {
  /// Connect to the database.
  Future<void> connect();

  /// Close the connection.
  Future<void> close();

  /// Execute a raw query with parameters.
  Future<QueryResult> query(String sql, [List<dynamic>? params]);

  /// Execute an insert and return the last insert ID.
  Future<int> insert(String table, Map<String, dynamic> values);

  /// Execute an update and return affected rows.
  Future<int> update(
    String table,
    Map<String, dynamic> values,
    String where, [
    List<dynamic>? params,
  ]);

  /// Execute a delete and return affected rows.
  Future<int> delete(String table, String where, [List<dynamic>? params]);

  /// Begin a transaction.
  Future<Transaction> beginTransaction();

  /// Check if connected.
  bool get isConnected;

  /// Get the driver name.
  String get driver;

  /// Escape an identifier (table/column name).
  /// Implementations must strip or reject quote characters from the identifier
  /// to prevent SQL injection via identifier manipulation.
  String escapeId(String identifier);

  /// Validate that an identifier contains only safe characters.
  /// Throws [ArgumentError] if the identifier contains unsafe characters.
  static void validateIdentifier(String identifier) {
    if (!RegExp(r'^[a-zA-Z_][a-zA-Z0-9_]*$').hasMatch(identifier)) {
      throw ArgumentError('Invalid SQL identifier: "$identifier"');
    }
  }

  /// Get placeholder for parameterized query ($1, ?, etc.).
  String placeholder(int index);

  /// Build a parameterized INSERT statement.
  String buildInsert(String table, List<String> columns) {
    final cols = columns.map(escapeId).join(', ');
    final placeholders =
        List.generate(columns.length, (i) => placeholder(i)).join(', ');
    return 'INSERT INTO ${escapeId(table)} ($cols) VALUES ($placeholders)';
  }

  /// Build a parameterized UPDATE statement.
  String buildUpdate(String table, List<String> columns, String where) {
    final sets = columns
        .indexed
        .map((e) => '${escapeId(e.$2)} = ${placeholder(e.$1)}')
        .join(', ');
    return 'UPDATE ${escapeId(table)} SET $sets WHERE $where';
  }
}

/// Transaction interface.
abstract class Transaction {
  /// Execute a query within the transaction.
  Future<QueryResult> query(String sql, [List<dynamic>? params]);

  /// Commit the transaction.
  Future<void> commit();

  /// Rollback the transaction.
  Future<void> rollback();
}

/// Database configuration record.
typedef DatabaseConfig = ({
  String driver,
  String host,
  int port,
  String database,
  String username,
  String password,
  String path,
  bool ssl,
});
