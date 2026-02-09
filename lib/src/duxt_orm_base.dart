import 'adapter.dart';
import 'adapter_factory.dart';
import 'model.dart';
import 'schema.dart';

/// DuxtOrm - ActiveRecord-style ORM for Duxt framework.
///
/// Initialize the ORM in your server's main function:
/// ```dart
/// void main() async {
///   await DuxtOrm.init((
///     driver: 'postgres',
///     host: 'localhost',
///     port: 5432,
///     database: 'myapp',
///     username: 'postgres',
///     password: 'secret',
///     path: '',
///     ssl: false,
///   ));
///
///   // Your server code...
/// }
/// ```
class DuxtOrm {
  static DatabaseAdapter? _adapter;

  /// Get the current database adapter.
  static DatabaseAdapter get adapter {
    if (_adapter == null) {
      throw StateError('DuxtOrm not initialized. Call DuxtOrm.init() first.');
    }
    return _adapter!;
  }

  /// Check if ORM is initialized.
  static bool get isInitialized => _adapter != null;

  /// Initialize the ORM from configuration.
  ///
  /// The configuration should match your `DuxtConfig.database`:
  /// ```dart
  /// await DuxtOrm.init(DuxtConfig.database);
  /// ```
  static Future<void> init(DatabaseConfig config) async {
    _adapter = AdapterFactory.create(config);
    await _adapter!.connect();
    Entity.setAdapter(_adapter!);
  }

  /// Initialize with a custom adapter (for testing or custom databases).
  static Future<void> initWith(DatabaseAdapter adapter) async {
    _adapter = adapter;
    await _adapter!.connect();
    Entity.setAdapter(_adapter!);
  }

  /// Close the database connection.
  static Future<void> close() async {
    await _adapter?.close();
    _adapter = null;
  }

  /// Execute a callback within a transaction.
  ///
  /// If the callback throws, the transaction is rolled back.
  /// Otherwise, it's committed.
  ///
  /// ```dart
  /// await DuxtOrm.transaction((tx) async {
  ///   await tx.query('INSERT INTO users ...');
  ///   await tx.query('INSERT INTO profiles ...');
  /// });
  /// ```
  static Future<T> transaction<T>(
    Future<T> Function(Transaction tx) callback,
  ) async {
    final tx = await adapter.beginTransaction();
    try {
      final result = await callback(tx);
      await tx.commit();
      return result;
    } catch (e) {
      await tx.rollback();
      rethrow;
    }
  }

  /// Execute a raw SQL query.
  ///
  /// Use parameterized queries to prevent SQL injection:
  /// ```dart
  /// final result = await DuxtOrm.raw(
  ///   'SELECT * FROM users WHERE email = ?',
  ///   ['user@example.com'],
  /// );
  /// ```
  static Future<QueryResult> raw(String sql, [List<dynamic>? params]) {
    return adapter.query(sql, params);
  }

  /// Execute raw SQL that doesn't return results (INSERT/UPDATE/DELETE).
  static Future<int> execute(String sql, [List<dynamic>? params]) async {
    final result = await adapter.query(sql, params);
    return result.affectedRows;
  }

  /// Get the current driver name.
  static String get driver => adapter.driver;

  /// Check if connected to the database.
  static bool get isConnected => _adapter?.isConnected ?? false;

  /// Auto-migrate all registered models.
  ///
  /// Creates tables based on the schemas defined when registering models.
  /// This is similar to GORM's AutoMigrate.
  ///
  /// ```dart
  /// // Register models with schema
  /// Entity.registerModel<User>(
  ///   User.fromRow,
  ///   schema: {
  ///     'id': Column.integer().primaryKey().autoIncrement(),
  ///     'email': Column.string(255).unique().notNull(),
  ///     'name': Column.string(100).notNull(),
  ///     'created_at': Column.dateTime().nullable(),
  ///     'updated_at': Column.dateTime().nullable(),
  ///   },
  /// );
  ///
  /// // Run migrations
  /// await DuxtOrm.migrate();
  /// ```
  static Future<void> migrate() async {
    final migrator = Migrator(adapter);
    // Migrate entity tables first
    await migrator.migrate(Entity.schemas);
    // Then migrate pivot tables for many-to-many relations
    await migrator.migrate(Entity.pivotSchemas);
  }

  /// Migrate specific schemas (not from registered models).
  static Future<void> migrateSchemas(List<Schema> schemas) async {
    final migrator = Migrator(adapter);
    await migrator.migrate(schemas);
  }

  /// Drop a table.
  static Future<void> dropTable(String table) async {
    final migrator = Migrator(adapter);
    await migrator.dropTable(table);
  }

  /// Check if a table exists.
  static Future<bool> tableExists(String table) async {
    final migrator = Migrator(adapter);
    return migrator.tableExists(table);
  }
}
