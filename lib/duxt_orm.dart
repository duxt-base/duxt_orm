/// DuxtOrm - ActiveRecord-style ORM for Duxt framework.
///
/// Supports PostgreSQL, MySQL, and SQLite with GORM-like auto-migrations.
///
/// ## Quick Start
///
/// ```dart
/// import 'package:duxt_orm/duxt_orm.dart';
///
/// // 1. Define your model (extend Entity)
/// class User extends Entity {
///   int? _id;
///   String? email;
///   String? name;
///
///   User({int? id, this.email, this.name}) : _id = id;
///
///   @override dynamic get id => _id;
///   @override set id(dynamic value) => _id = value as int?;
///
///   @override
///   Map<String, dynamic> toMap() => {'email': email, 'name': name};
///
///   factory User.fromRow(Map<String, dynamic> row) => User(
///     id: row['id'] as int?,
///     email: row['email'] as String?,
///     name: row['name'] as String?,
///   );
///
///   static void register() => Entity.registerModel<User>(User.fromRow, schema: {
///     'id': Column.integer().primaryKey().autoIncrement(),
///     'email': Column.string(255).unique().notNull(),
///     'name': Column.string(100).notNull(),
///   });
/// }
///
/// // 2. Initialize
/// User.register();
/// await DuxtOrm.init(DuxtConfig.database);
/// await DuxtOrm.migrate();
///
/// // 3. Use Model<T> for queries - Rails-like syntax!
/// final users = Model<User>();
///
/// final all = await users.all();
/// final user = await users.find(1);
/// final admins = await users.where('role', 'admin').get();
/// await users.create({'email': 'test@example.com', 'name': 'Test'});
/// ```
///
/// ## Model<T> Query API
///
/// ```dart
/// final posts = Model<Post>();
///
/// // CRUD
/// await posts.all();
/// await posts.find(1);
/// await posts.create({'title': 'Hello'});
///
/// // Query Builder
/// await posts.where('published', true).get();
/// await posts.where('views', 100, '>').orderByDesc('created_at').limit(10).get();
///
/// // Aggregates
/// await posts.count();
/// await posts.where('published', true).count();
/// ```
///
/// ## Relations
///
/// ```dart
/// class Post extends Entity {
///   int? categoryId;
///   Category? get category => getRelation<Category>('category');
///
///   static void register() {
///     Entity.registerModel<Post>(Post.fromRow, schema: {...});
///     Entity.registerRelation<Post>('category', BelongsTo<Category>(foreignKey: 'category_id'));
///   }
/// }
///
/// // Eager load relations
/// final posts = await Model<Post>().include(['category']).get();
/// print(posts.first.category?.name);
/// ```
library duxt_orm;

// Core exports
export 'src/duxt_orm_base.dart' show DuxtOrm;
export 'src/adapter.dart' show DatabaseAdapter, QueryResult, Transaction, DatabaseConfig;
export 'src/query_builder.dart' show QueryBuilder, RecordNotFoundException;
export 'src/model.dart' show Model, Entity, ColumnType;
export 'src/schema.dart' show Schema, Column, Migrator;
export 'src/relations.dart' show Relation, HasMany, HasOne, BelongsTo, BelongsToMany;

// Adapters - export for advanced usage / testing
export 'src/adapters/postgres_adapter.dart' show PostgresAdapter;
export 'src/adapters/mysql_adapter.dart' show MySqlAdapter;
export 'src/adapters/sqlite_adapter.dart' show SqliteAdapter;
