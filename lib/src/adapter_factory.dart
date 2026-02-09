import 'adapter.dart';
import 'adapters/postgres_adapter.dart';
import 'adapters/mysql_adapter.dart';
import 'adapters/sqlite_adapter.dart';

/// Factory to create database adapters from configuration.
class AdapterFactory {
  /// Create an adapter from configuration.
  static DatabaseAdapter create(DatabaseConfig config) {
    switch (config.driver) {
      case 'postgres':
      case 'postgresql':
        return PostgresAdapter(
          host: config.host,
          port: config.port,
          database: config.database,
          username: config.username,
          password: config.password,
          ssl: config.ssl,
        );
      case 'mysql':
      case 'mariadb':
        return MySqlAdapter(
          host: config.host,
          port: config.port,
          database: config.database,
          username: config.username,
          password: config.password,
          ssl: config.ssl,
        );
      case 'sqlite':
      case 'sqlite3':
        return SqliteAdapter(path: config.path);
      default:
        throw ArgumentError('Unsupported database driver: ${config.driver}');
    }
  }
}
