import 'adapter.dart';
import 'query_builder.dart';
import 'schema.dart';
import 'relations.dart';

/// Converts PascalCase to snake_case and pluralizes.
/// User -> users, UserProfile -> user_profiles
String _inferTableName(String className) {
  // Convert PascalCase to snake_case
  final snake = className
      .replaceAllMapped(
        RegExp(r'([A-Z])'),
        (m) => '_${m.group(1)!.toLowerCase()}',
      )
      .substring(1); // Remove leading underscore

  // Simple pluralization (add 's', handle 'y' -> 'ies')
  if (snake.endsWith('y')) {
    return '${snake.substring(0, snake.length - 1)}ies';
  }
  if (snake.endsWith('s') || snake.endsWith('x') || snake.endsWith('ch') || snake.endsWith('sh')) {
    return '${snake}es';
  }
  return '${snake}s';
}

/// Column type definitions for schema.
enum ColumnType {
  integer,
  bigInteger,
  string,
  text,
  boolean,
  dateTime,
  date,
  time,
  decimal,
  float,
  json,
  binary,
}

// ============================================================================
// Model<T> - Query Interface (the Rails-like API)
// ============================================================================

/// Query interface for models - provides clean Rails-like syntax.
///
/// ```dart
/// // Create a query interface
/// final posts = Model<Post>();
///
/// // Use it for all queries
/// final all = await posts.all();
/// final post = await posts.find(1);
/// final published = await posts.where('published', true).get();
/// await posts.create({'title': 'Hello'});
/// ```
class Model<T extends Entity> {
  /// Get a query builder for this model type.
  QueryBuilder<T> query() {
    return QueryBuilder<T>(
      Entity.tableNameFor<T>(),
      Entity.adapter,
      Entity.fromRowFor<T>(),
      softDelete: Entity.isSoftDelete<T>(),
    );
  }

  /// Eager load relations.
  ///
  /// Example:
  /// ```dart
  /// final post = await Model<Post>().include(['author', 'category']).find(1);
  /// print(post.author?.name);
  /// ```
  QueryBuilder<T> include(List<String> relations) {
    return query().include(relations);
  }

  /// Get all records.
  Future<List<T>> all() => query().get();

  /// Find by primary key.
  Future<T?> find(dynamic id) => query().find(id);

  /// Find by primary key or throw.
  Future<T> findOrFail(dynamic id) => query().findOrFail(id);

  /// Get first record.
  Future<T?> first() => query().first();

  /// Get first record or throw.
  Future<T> firstOrFail() => query().firstOrFail();

  /// Start a where query.
  QueryBuilder<T> where(String column, dynamic value, [String operator = '=']) {
    return query().where(column, value, operator);
  }

  /// Start a whereIn query.
  QueryBuilder<T> whereIn(String column, List<dynamic> values) {
    return query().whereIn(column, values);
  }

  /// Include soft-deleted records in results.
  QueryBuilder<T> withTrashed() {
    return query().withTrashed();
  }

  /// Only return soft-deleted records.
  QueryBuilder<T> onlyTrashed() {
    return query().onlyTrashed();
  }

  /// Create a new record.
  Future<T> create(Map<String, dynamic> attributes) async {
    final instance = Entity.fromRowFor<T>()(attributes);
    await instance.save();
    return instance;
  }

  /// Count all records.
  Future<int> count() => query().count();

  /// Check if any records exist.
  Future<bool> exists() => query().exists();

  /// Check if no records exist.
  Future<bool> doesntExist() => query().doesntExist();
}

// ============================================================================
// Entity - Base Class (what models extend)
// ============================================================================

/// Base class for all ORM models.
///
/// Simply extend this class and define a `fromRow` factory:
///
/// ```dart
/// class User extends Entity {
///   int? id;
///   String? email;
///   String? name;
///
///   User({this.id, this.email, this.name});
///
///   // Required: how to create from database row
///   factory User.fromRow(Map<String, dynamic> row) => User(
///     id: row['id'] as int?,
///     email: row['email'] as String?,
///     name: row['name'] as String?,
///   );
///
///   // Required: register the model (call once at startup)
///   static void register() => Entity.registerModel<User>(User.fromRow);
/// }
///
/// // At startup:
/// User.register();
///
/// // Usage with Model<T>:
/// final users = Model<User>();
/// final all = await users.all();
/// final user = await users.find(1);
/// final admins = await users.where('role', 'admin').get();
/// ```
abstract class Entity {
  /// The database adapter.
  static DatabaseAdapter? _adapter;

  /// Model registry: maps type name to fromRow function.
  static final Map<String, Function> _registry = {};

  /// Model table name overrides.
  static final Map<String, String> _tableNames = {};

  /// Model schema registry.
  static final Map<String, Schema> _schemas = {};

  /// Model relations registry: maps type name to {relationName: Relation}.
  static final Map<String, Map<String, Relation>> _relations = {};

  /// Pivot table schemas for many-to-many relations.
  static final Map<String, Schema> _pivotSchemas = {};

  /// Tracks which model types have soft deletes enabled.
  static final Set<String> _softDeleteTypes = {};

  /// Tracks which model types have timestamps disabled.
  static final Set<String> _noTimestampTypes = {};

  /// Tracks which model types have updated_at disabled.
  static final Set<String> _noUpdatedAtTypes = {};

  /// Register the database adapter.
  static void setAdapter(DatabaseAdapter adapter) {
    _adapter = adapter;
  }

  /// Get the adapter.
  static DatabaseAdapter get adapter {
    if (_adapter == null) {
      throw StateError('DuxtOrm not initialized. Call DuxtOrm.init() first.');
    }
    return _adapter!;
  }

  /// Check if ORM is initialized.
  static bool get isInitialized => _adapter != null;

  /// Register a model type with its fromRow factory and schema.
  ///
  /// Call this once at startup for each model:
  /// ```dart
  /// Entity.registerModel<User>(
  ///   User.fromRow,
  ///   schema: {
  ///     'id': Column.integer().primaryKey().autoIncrement(),
  ///     'email': Column.string(255).unique().notNull(),
  ///     'name': Column.string(100).notNull(),
  ///   },
  /// );
  /// ```
  static void registerModel<T extends Entity>(
    T Function(Map<String, dynamic>) fromRow, {
    String? tableName,
    Map<String, Column>? schema,
    bool softDeletes = true,
    bool timestamps = true,
    bool updatedAt = true,
  }) {
    final typeName = T.toString();
    _registry[typeName] = fromRow;
    if (tableName != null) {
      _tableNames[typeName] = tableName;
    }
    if (softDeletes) {
      _softDeleteTypes.add(typeName);
    }
    if (!timestamps) {
      _noTimestampTypes.add(typeName);
    }
    if (!updatedAt) {
      _noUpdatedAtTypes.add(typeName);
    }
    if (schema != null) {
      // Auto-inject deleted_at column for soft deletes if not already defined
      if (softDeletes && !schema.containsKey('deleted_at')) {
        schema['deleted_at'] = Column.dateTime().nullable();
      }
      final table = tableName ?? _inferTableName(typeName);
      _schemas[typeName] = Schema(table: table, columns: schema);
    }
  }

  /// Get all registered schemas.
  static List<Schema> get schemas => _schemas.values.toList();

  /// Register a relation for a model type.
  ///
  /// ```dart
  /// Entity.registerRelation<Post>(
  ///   'category',
  ///   BelongsTo<Category>(foreignKey: 'category_id'),
  /// );
  /// Entity.registerRelation<Post>(
  ///   'comments',
  ///   HasMany<Comment>(foreignKey: 'post_id'),
  /// );
  /// ```
  static void registerRelation<T extends Entity>(
    String name,
    Relation relation,
  ) {
    final typeName = T.toString();
    _relations[typeName] ??= {};
    _relations[typeName]![name] = relation;
  }

  /// Get registered relations for a model type.
  static Map<String, Relation>? relationsFor<T extends Entity>() {
    return _relations[T.toString()];
  }

  /// Get registered relations for a model type by type name (runtime lookup).
  static Map<String, Relation>? relationsForName(String typeName) {
    return _relations[typeName];
  }

  /// Check if a model type has soft deletes enabled.
  static bool isSoftDelete<T extends Entity>() {
    return _softDeleteTypes.contains(T.toString());
  }

  /// Check if a model type has soft deletes enabled (by type name).
  static bool isSoftDeleteByName(String typeName) {
    return _softDeleteTypes.contains(typeName);
  }

  /// Register a pivot table schema for many-to-many relationships.
  ///
  /// ```dart
  /// Entity.registerPivotTable('post_tags', schema: {
  ///   'post_id': Column.integer().notNull().references('posts'),
  ///   'tag_id': Column.integer().notNull().references('tags'),
  /// }, primaryKey: ['post_id', 'tag_id']);
  /// ```
  static void registerPivotTable(
    String tableName, {
    required Map<String, Column> schema,
    List<String>? primaryKey,
  }) {
    _pivotSchemas[tableName] = Schema(
      table: tableName,
      columns: schema,
      primaryKey: primaryKey,
    );
  }

  /// Get all registered pivot table schemas.
  static List<Schema> get pivotSchemas => _pivotSchemas.values.toList();

  /// Get the table name for a model type.
  static String tableNameFor<T extends Entity>() {
    final typeName = T.toString();
    return _tableNames[typeName] ?? _inferTableName(typeName);
  }

  /// Get the fromRow factory for a model type.
  static T Function(Map<String, dynamic>) fromRowFor<T extends Entity>() {
    final typeName = T.toString();
    final factory = _registry[typeName];
    if (factory == null) {
      throw StateError(
        'Model $typeName not registered. Call Entity.registerModel<$typeName>() first.',
      );
    }
    return factory as T Function(Map<String, dynamic>);
  }

  // ==================== Instance Properties ====================

  /// Storage for loaded relations.
  final Map<String, dynamic> _loadedRelations = {};

  /// The table name (auto-inferred from class name, override if needed).
  String get tableName => _tableNames[runtimeType.toString()] ??
      _inferTableName(runtimeType.toString());

  /// The primary key column (default: 'id').
  String get primaryKey => 'id';

  /// Get the primary key value (override in subclass).
  dynamic get id;

  /// Set the primary key value (override in subclass).
  set id(dynamic value);

  /// Whether timestamps are enabled.
  bool get timestamps =>
      !_noTimestampTypes.contains(runtimeType.toString());

  /// Whether updated_at is auto-set on save.
  bool get updatedAt =>
      timestamps && !_noUpdatedAtTypes.contains(runtimeType.toString());

  /// Whether soft deletes are enabled for this model.
  /// Defaults to true. Override to return false to disable.
  bool get softDeletes =>
      _softDeleteTypes.contains(runtimeType.toString());

  /// Whether this model has been soft-deleted.
  bool get trashed => toMap()['deleted_at'] != null;

  /// Whether this is a new record.
  bool get isNew => id == null;

  /// Convert model to a map for database.
  Map<String, dynamic> toMap();

  /// Columns that should not be mass-assigned.
  List<String> get guarded => [primaryKey, 'created_at', 'updated_at', 'deleted_at'];

  /// Columns that can be mass-assigned (empty = all except guarded).
  List<String> get fillable => [];

  // ==================== Relation Accessors ====================

  /// Get a loaded relation by name.
  ///
  /// Returns null if the relation hasn't been loaded yet.
  /// Use `.include(['relationName'])` on the query to eager load relations.
  ///
  /// ```dart
  /// // In your model:
  /// Category? get category => getRelation<Category>('category');
  /// List<Comment> get comments => getRelation<List<Comment>>('comments') ?? [];
  /// ```
  T? getRelation<T>(String name) => _loadedRelations[name] as T?;

  /// Set a loaded relation (used internally by QueryBuilder).
  void setRelation(String name, dynamic value) {
    _loadedRelations[name] = value;
  }

  /// Check if a relation has been loaded.
  bool relationLoaded(String name) => _loadedRelations.containsKey(name);

  // ==================== Lifecycle Hooks ====================

  /// Called before insert or update. Override to add custom logic.
  Future<void> beforeSave() async {}

  /// Called after insert or update. Override to add custom logic.
  Future<void> afterSave() async {}

  /// Called before delete (including soft delete). Override to add custom logic.
  Future<void> beforeDelete() async {}

  /// Called after delete (including soft delete). Override to add custom logic.
  Future<void> afterDelete() async {}

  // ==================== Instance Methods ====================

  /// Save the model (insert or update).
  Future<void> save() async {
    await beforeSave();

    final data = _prepareData(toMap());

    if (timestamps) {
      if (isNew) {
        data['created_at'] = DateTime.now().toIso8601String();
      }
      if (updatedAt) {
        data['updated_at'] = DateTime.now().toIso8601String();
      }
    }

    if (isNew && data[primaryKey] == null) {
      data.remove(primaryKey);
    }

    if (isNew) {
      final insertId = await adapter.insert(tableName, data);
      id = insertId;
    } else {
      await adapter.update(
        tableName,
        data,
        '$primaryKey = ${adapter.placeholder(data.length)}',
        [id],
      );
    }

    await afterSave();
  }

  /// Delete this model from the database.
  /// If soft deletes are enabled, sets `deleted_at` instead of removing the row.
  Future<void> destroy() async {
    if (isNew) return;
    await beforeDelete();

    if (softDeletes) {
      // Soft delete: set deleted_at timestamp
      await adapter.update(
        tableName,
        {'deleted_at': DateTime.now().toIso8601String()},
        '$primaryKey = ${adapter.placeholder(1)}',
        [id],
      );
    } else {
      await adapter.delete(
        tableName,
        '$primaryKey = ${adapter.placeholder(0)}',
        [id],
      );
    }

    await afterDelete();
  }

  /// Permanently delete this model, bypassing soft deletes.
  Future<void> forceDelete() async {
    if (isNew) return;
    await beforeDelete();
    await adapter.delete(
      tableName,
      '$primaryKey = ${adapter.placeholder(0)}',
      [id],
    );
    await afterDelete();
  }

  /// Restore a soft-deleted model.
  Future<void> restore() async {
    if (isNew) return;
    await adapter.update(
      tableName,
      {'deleted_at': null},
      '$primaryKey = ${adapter.placeholder(1)}',
      [id],
    );
  }

  /// Reload the model from the database.
  Future<void> refresh() async {
    if (isNew) return;
    final result = await adapter.query(
      'SELECT * FROM ${adapter.escapeId(tableName)} '
      'WHERE $primaryKey = ${adapter.placeholder(0)}',
      [id],
    );
    if (result.isNotEmpty) {
      _loadFromMap(result.first!);
    }
  }

  /// Update specific attributes and save.
  Future<void> update(Map<String, dynamic> attributes) async {
    _fillFromMap(attributes);
    await save();
  }

  // ==================== Many-to-Many Relation Methods ====================

  /// Attach a related model through a pivot table (many-to-many).
  ///
  /// ```dart
  /// await post.attach('tags', tagId);
  /// ```
  Future<void> attach(String relationName, int relatedId) async {
    final relations = _relations[runtimeType.toString()];
    final relation = relations?[relationName];
    if (relation is! BelongsToMany) {
      throw StateError('Relation "$relationName" is not a BelongsToMany relation');
    }

    final sql = 'INSERT OR IGNORE INTO ${adapter.escapeId(relation.pivotTable)} '
        '(${adapter.escapeId(relation.foreignPivotKey)}, ${adapter.escapeId(relation.relatedPivotKey)}) '
        'VALUES (${adapter.placeholder(0)}, ${adapter.placeholder(1)})';
    await adapter.query(sql, [id, relatedId]);
  }

  /// Detach a related model from a pivot table (many-to-many).
  ///
  /// ```dart
  /// await post.detach('tags', tagId);
  /// ```
  Future<void> detach(String relationName, int relatedId) async {
    final relations = _relations[runtimeType.toString()];
    final relation = relations?[relationName];
    if (relation is! BelongsToMany) {
      throw StateError('Relation "$relationName" is not a BelongsToMany relation');
    }

    final sql = 'DELETE FROM ${adapter.escapeId(relation.pivotTable)} '
        'WHERE ${adapter.escapeId(relation.foreignPivotKey)} = ${adapter.placeholder(0)} '
        'AND ${adapter.escapeId(relation.relatedPivotKey)} = ${adapter.placeholder(1)}';
    await adapter.query(sql, [id, relatedId]);
  }

  /// Sync related models - replace all with new list (many-to-many).
  ///
  /// ```dart
  /// await post.sync('tags', [1, 2, 3]);
  /// ```
  Future<void> sync(String relationName, List<int> relatedIds) async {
    final relations = _relations[runtimeType.toString()];
    final relation = relations?[relationName];
    if (relation is! BelongsToMany) {
      throw StateError('Relation "$relationName" is not a BelongsToMany relation');
    }

    // Delete existing relations
    final deleteSql = 'DELETE FROM ${adapter.escapeId(relation.pivotTable)} '
        'WHERE ${adapter.escapeId(relation.foreignPivotKey)} = ${adapter.placeholder(0)}';
    await adapter.query(deleteSql, [id]);

    // Insert new relations
    for (final relatedId in relatedIds) {
      final insertSql = 'INSERT INTO ${adapter.escapeId(relation.pivotTable)} '
          '(${adapter.escapeId(relation.foreignPivotKey)}, ${adapter.escapeId(relation.relatedPivotKey)}) '
          'VALUES (${adapter.placeholder(0)}, ${adapter.placeholder(1)})';
      await adapter.query(insertSql, [id, relatedId]);
    }
  }

  /// Override to load data from a database row.
  void _loadFromMap(Map<String, dynamic> data) {}

  /// Override to fill data from a map (mass assignment).
  void _fillFromMap(Map<String, dynamic> data) {}

  /// Prepare data for database.
  Map<String, dynamic> _prepareData(Map<String, dynamic> data) {
    final prepared = <String, dynamic>{};
    final allowed = fillable.isEmpty
        ? data.keys.where((k) => !guarded.contains(k)).toSet()
        : fillable.toSet();

    for (final entry in data.entries) {
      if (allowed.contains(entry.key) || entry.key == primaryKey) {
        prepared[entry.key] = entry.value;
      }
    }

    return prepared;
  }
}
