import 'adapter.dart';

/// Column definition for schema.
///
/// Use the static constructors to define columns:
/// ```dart
/// Column.integer().primaryKey().autoIncrement()
/// Column.string(255).unique().notNull()
/// Column.text().nullable()
/// Column.boolean().defaultValue(false)
/// Column.dateTime().nullable()
/// ```
class Column {
  final String type;
  final int? length;
  final int? precision;
  final int? scale;
  bool _primaryKey = false;
  bool _autoIncrement = false;
  bool _nullable = true;
  bool _unique = false;
  dynamic _defaultValue;
  String? _references;
  String? _onDelete;
  String? _onUpdate;

  Column._(this.type, {this.length, this.precision, this.scale});

  // ==================== Type Constructors ====================

  /// Integer column.
  static Column integer() => Column._('INTEGER');

  /// Big integer column.
  static Column bigInteger() => Column._('BIGINT');

  /// Small integer column.
  static Column smallInteger() => Column._('SMALLINT');

  /// String/VARCHAR column.
  static Column string([int length = 255]) => Column._('VARCHAR', length: length);

  /// Text column (unlimited length).
  static Column text() => Column._('TEXT');

  /// Boolean column.
  static Column boolean() => Column._('BOOLEAN');

  /// Date column.
  static Column date() => Column._('DATE');

  /// Time column.
  static Column time() => Column._('TIME');

  /// DateTime/Timestamp column.
  static Column dateTime() => Column._('TIMESTAMP');

  /// Decimal column.
  static Column decimal([int precision = 10, int scale = 2]) =>
      Column._('DECIMAL', precision: precision, scale: scale);

  /// Float column.
  static Column float() => Column._('FLOAT');

  /// Double column.
  static Column double_() => Column._('DOUBLE');

  /// JSON column.
  static Column json() => Column._('JSON');

  /// Binary/BLOB column.
  static Column binary() => Column._('BLOB');

  // ==================== Modifiers ====================

  /// Mark as primary key.
  Column primaryKey() {
    _primaryKey = true;
    return this;
  }

  /// Enable auto-increment.
  Column autoIncrement() {
    _autoIncrement = true;
    return this;
  }

  /// Mark as NOT NULL.
  Column notNull() {
    _nullable = false;
    return this;
  }

  /// Mark as nullable (default).
  Column nullable() {
    _nullable = true;
    return this;
  }

  /// Mark as unique.
  Column unique() {
    _unique = true;
    return this;
  }

  /// Set default value.
  Column defaultValue(dynamic value) {
    _defaultValue = value;
    return this;
  }

  /// Add foreign key reference.
  Column references(String table, {String column = 'id'}) {
    _references = '$table($column)';
    return this;
  }

  /// Set ON DELETE action.
  Column onDelete(String action) {
    _onDelete = action;
    return this;
  }

  /// Set ON UPDATE action.
  Column onUpdate(String action) {
    _onUpdate = action;
    return this;
  }

  // ==================== SQL Generation ====================

  /// Generate SQL for this column.
  String toSql(String name, String driver) {
    final buffer = StringBuffer();

    // Column name and type
    buffer.write(_escapeId(name, driver));
    buffer.write(' ');
    buffer.write(_sqlType(driver));

    // Primary key
    if (_primaryKey) {
      buffer.write(' PRIMARY KEY');
      if (_autoIncrement) {
        buffer.write(driver == 'postgres' ? '' : ' AUTOINCREMENT');
      }
    }

    // Not null
    if (!_nullable && !_primaryKey) {
      buffer.write(' NOT NULL');
    }

    // Unique
    if (_unique && !_primaryKey) {
      buffer.write(' UNIQUE');
    }

    // Default value
    if (_defaultValue != null) {
      buffer.write(' DEFAULT ');
      if (_defaultValue is String) {
        buffer.write("'$_defaultValue'");
      } else if (_defaultValue is bool) {
        buffer.write(_defaultValue ? '1' : '0');
      } else {
        buffer.write(_defaultValue);
      }
    }

    // Foreign key reference
    if (_references != null) {
      buffer.write(' REFERENCES $_references');
      if (_onDelete != null) {
        buffer.write(' ON DELETE $_onDelete');
      }
      if (_onUpdate != null) {
        buffer.write(' ON UPDATE $_onUpdate');
      }
    }

    return buffer.toString();
  }

  String _sqlType(String driver) {
    // Handle driver-specific type mappings
    if (driver == 'postgres') {
      if (_primaryKey && _autoIncrement) {
        return type == 'BIGINT' ? 'BIGSERIAL' : 'SERIAL';
      }
      if (type == 'BOOLEAN') return 'BOOLEAN';
      if (type == 'BLOB') return 'BYTEA';
    } else if (driver == 'mysql') {
      if (type == 'BOOLEAN') return 'TINYINT(1)';
      if (_autoIncrement) return '$type AUTO_INCREMENT';
    } else if (driver == 'sqlite') {
      if (type == 'BOOLEAN') return 'INTEGER';
      if (type == 'TIMESTAMP' || type == 'DATE' || type == 'TIME') return 'TEXT';
    }

    // Standard type with length/precision
    if (length != null) {
      return '$type($length)';
    }
    if (precision != null && scale != null) {
      return '$type($precision, $scale)';
    }
    return type;
  }

  String _escapeId(String id, String driver) {
    return driver == 'mysql' ? '`$id`' : '"$id"';
  }

  bool get isPrimaryKey => _primaryKey;
  bool get isAutoIncrement => _autoIncrement;
  bool get isNullable => _nullable;
  bool get isUnique => _unique;
  dynamic get defaultVal => _defaultValue;
}

/// Schema definition for a model.
///
/// Define schema in your model:
/// ```dart
/// class User extends Model {
///   @override
///   Map<String, Column> get schema => {
///     'id': Column.integer().primaryKey().autoIncrement(),
///     'email': Column.string(255).unique().notNull(),
///     'name': Column.string(100).notNull(),
///     'is_active': Column.boolean().defaultValue(true),
///     'created_at': Column.dateTime().nullable(),
///     'updated_at': Column.dateTime().nullable(),
///   };
/// }
/// ```
class Schema {
  final String table;
  final Map<String, Column> columns;
  final List<String> indexes;
  final List<String> uniqueIndexes;
  final List<String>? primaryKey; // For composite primary keys (pivot tables)

  Schema({
    required this.table,
    required this.columns,
    this.indexes = const [],
    this.uniqueIndexes = const [],
    this.primaryKey,
  });

  /// Generate CREATE TABLE SQL.
  String createTableSql(String driver) {
    final buffer = StringBuffer('CREATE TABLE IF NOT EXISTS ');
    final escId = driver == 'mysql' ? '`' : '"';
    buffer.write('$escId$table$escId');
    buffer.write(' (\n');

    final columnSql =
        columns.entries.map((e) => '  ${e.value.toSql(e.key, driver)}').toList();

    buffer.write(columnSql.join(',\n'));

    // Add composite primary key constraint for pivot tables
    if (primaryKey != null && primaryKey!.isNotEmpty) {
      final pkColumns = primaryKey!.map((k) => '$escId$k$escId').join(', ');
      buffer.write(',\n  PRIMARY KEY ($pkColumns)');
    }

    buffer.write('\n)');

    return buffer.toString();
  }

  /// Generate CREATE INDEX statements.
  List<String> createIndexSql(String driver) {
    final sqls = <String>[];
    final escId = driver == 'mysql' ? '`' : '"';

    for (final idx in indexes) {
      sqls.add(
        'CREATE INDEX IF NOT EXISTS ${escId}idx_${table}_$idx$escId '
        'ON $escId$table$escId ($escId$idx$escId)',
      );
    }

    for (final idx in uniqueIndexes) {
      sqls.add(
        'CREATE UNIQUE INDEX IF NOT EXISTS ${escId}idx_${table}_${idx}_unique$escId '
        'ON $escId$table$escId ($escId$idx$escId)',
      );
    }

    return sqls;
  }
}

/// Database migration helper.
class Migrator {
  final DatabaseAdapter _adapter;

  Migrator(this._adapter);

  /// Run migrations for the given schemas.
  Future<void> migrate(List<Schema> schemas) async {
    for (final schema in schemas) {
      await _migrateTable(schema);
    }
  }

  /// Migrate a single table.
  ///
  /// Creates the table if it doesn't exist, then adds any columns
  /// from the schema that are missing in the existing table.
  /// Existing columns are never modified or dropped.
  Future<void> _migrateTable(Schema schema) async {
    final driver = _adapter.driver;

    // Create table if not exists
    final createSql = schema.createTableSql(driver);
    await _adapter.query(createSql);

    // Add missing columns to existing tables
    final existingColumns = await _getExistingColumns(schema.table);
    if (existingColumns.isNotEmpty) {
      final escapedTable = _adapter.escapeId(schema.table);
      for (final entry in schema.columns.entries) {
        if (!existingColumns.contains(entry.key)) {
          final columnSql = entry.value.toSql(entry.key, driver);
          try {
            await _adapter.query(
              'ALTER TABLE $escapedTable ADD COLUMN $columnSql',
            );
          } catch (e) {
            // Column might have constraints incompatible with ALTER
            // (e.g., SQLite doesn't allow NOT NULL without DEFAULT)
            print('[migrate] Could not add column "${entry.key}" '
                'to "${ schema.table}": $e');
          }
        }
      }
    }

    // Create indexes
    for (final indexSql in schema.createIndexSql(driver)) {
      try {
        await _adapter.query(indexSql);
      } catch (_) {
        // Index might already exist
      }
    }
  }

  /// Get the set of column names that already exist in a table.
  Future<Set<String>> _getExistingColumns(String table) async {
    final driver = _adapter.driver;
    try {
      if (driver == 'sqlite') {
        DatabaseAdapter.validateIdentifier(table);
        final result = await _adapter.query('PRAGMA table_info("$table")');
        return result.rows.map((r) => r['name'] as String).toSet();
      } else if (driver == 'postgres') {
        final result = await _adapter.query(
          'SELECT column_name FROM information_schema.columns '
          'WHERE table_name = \$1',
          [table],
        );
        return result.rows.map((r) => r['column_name'] as String).toSet();
      } else {
        // MySQL
        final result = await _adapter.query(
          'SELECT column_name FROM information_schema.columns '
          'WHERE table_name = ?',
          [table],
        );
        return result.rows.map((r) => r['column_name'] as String).toSet();
      }
    } catch (_) {
      return {};
    }
  }

  /// Drop a table.
  Future<void> dropTable(String table) async {
    final escId = _adapter.driver == 'mysql' ? '`' : '"';
    await _adapter.query('DROP TABLE IF EXISTS $escId$table$escId');
  }

  /// Check if a table exists.
  Future<bool> tableExists(String table) async {
    final driver = _adapter.driver;
    String sql;

    if (driver == 'postgres') {
      sql = "SELECT 1 FROM information_schema.tables WHERE table_name = '$table'";
    } else if (driver == 'mysql') {
      sql = "SELECT 1 FROM information_schema.tables WHERE table_name = '$table'";
    } else {
      sql = "SELECT 1 FROM sqlite_master WHERE type='table' AND name='$table'";
    }

    final result = await _adapter.query(sql);
    return result.isNotEmpty;
  }
}
