import 'adapter.dart';
import 'model.dart';
import 'relations.dart';

/// Exception thrown when a record is not found.
class RecordNotFoundException implements Exception {
  final String message;
  RecordNotFoundException(this.message);

  @override
  String toString() => 'RecordNotFoundException: $message';
}

/// A where clause component.
class _WhereClause {
  final String column;
  final String operator;
  final dynamic value;
  final String conjunction;
  final bool isRaw;
  final String? rawSql;
  final List<dynamic>? rawParams;

  _WhereClause(this.column, this.operator, this.value, this.conjunction)
      : isRaw = false,
        rawSql = null,
        rawParams = null;

  _WhereClause.raw(this.rawSql, this.rawParams, this.conjunction)
      : column = '',
        operator = '',
        value = null,
        isRaw = true;
}

/// An order by clause component.
class _OrderClause {
  final String column;
  final String direction;
  _OrderClause(this.column, this.direction);
}

/// A join clause component.
class _JoinClause {
  final String type;
  final String table;
  final String first;
  final String operator;
  final String second;
  _JoinClause(this.type, this.table, this.first, this.operator, this.second);
}

/// Fluent query builder for constructing SQL queries.
///
/// Provides a chainable API for building SELECT, UPDATE, and DELETE queries.
class QueryBuilder<T extends Entity> {
  final String _table;
  final DatabaseAdapter _adapter;
  final T Function(Map<String, dynamic>) _fromRow;
  final bool _softDelete;

  final List<String> _selects = [];
  final List<_WhereClause> _wheres = [];
  final List<_OrderClause> _orders = [];
  final List<_JoinClause> _joins = [];
  final List<String> _eagerLoad = [];
  int? _limit;
  int? _offset;
  String? _groupBy;
  String? _having;
  bool _distinct = false;
  bool _withTrashed = false;
  bool _onlyTrashed = false;

  QueryBuilder(this._table, this._adapter, this._fromRow, {bool softDelete = false})
      : _softDelete = softDelete;

  /// Helper to get a key value from an entity.
  /// Uses the `id` getter for 'id' key, otherwise uses toMap().
  static dynamic _getKeyValue(Entity entity, String key) {
    if (key == 'id') return entity.id;
    return entity.toMap()[key];
  }

  // ==================== EAGER LOADING ====================

  /// Eager load relations.
  ///
  /// ```dart
  /// final posts = await Model.query[Post]()
  ///     .include(['category', 'comments'])
  ///     .get();
  ///
  /// for (final post in posts) {
  ///   print(post.category?.name);    // No extra query!
  ///   print(post.comments.length);   // Already loaded
  /// }
  /// ```
  QueryBuilder<T> include(List<String> relations) {
    _eagerLoad.addAll(relations);
    return this;
  }

  // ==================== SOFT DELETE SCOPES ====================

  /// Include soft-deleted records in results.
  QueryBuilder<T> withTrashed() {
    _withTrashed = true;
    return this;
  }

  /// Only return soft-deleted records.
  QueryBuilder<T> onlyTrashed() {
    _onlyTrashed = true;
    return this;
  }

  // ==================== SELECT ====================

  /// Select specific columns.
  QueryBuilder<T> select(List<String> columns) {
    _selects.addAll(columns);
    return this;
  }

  /// Make the query return distinct results.
  QueryBuilder<T> distinct() {
    _distinct = true;
    return this;
  }

  // ==================== WHERE ====================

  /// Add a where clause.
  QueryBuilder<T> where(String column, dynamic value, [String operator = '=']) {
    _wheres.add(_WhereClause(column, operator, value, 'AND'));
    return this;
  }

  /// Add an OR where clause.
  QueryBuilder<T> orWhere(String column, dynamic value, [String operator = '=']) {
    _wheres.add(_WhereClause(column, operator, value, 'OR'));
    return this;
  }

  /// Where column is null.
  QueryBuilder<T> whereNull(String column) {
    _wheres.add(_WhereClause(column, 'IS', null, 'AND'));
    return this;
  }

  /// Where column is not null.
  QueryBuilder<T> whereNotNull(String column) {
    _wheres.add(_WhereClause(column, 'IS NOT', null, 'AND'));
    return this;
  }

  /// Where column is in a list of values.
  QueryBuilder<T> whereIn(String column, List<dynamic> values) {
    _wheres.add(_WhereClause(column, 'IN', values, 'AND'));
    return this;
  }

  /// Where column is not in a list of values.
  QueryBuilder<T> whereNotIn(String column, List<dynamic> values) {
    _wheres.add(_WhereClause(column, 'NOT IN', values, 'AND'));
    return this;
  }

  /// Where column is between two values.
  QueryBuilder<T> whereBetween(String column, dynamic start, dynamic end) {
    _wheres.add(_WhereClause(column, 'BETWEEN', [start, end], 'AND'));
    return this;
  }

  /// Where column is not between two values.
  QueryBuilder<T> whereNotBetween(String column, dynamic start, dynamic end) {
    _wheres.add(_WhereClause(column, 'NOT BETWEEN', [start, end], 'AND'));
    return this;
  }

  /// Where column matches a pattern (LIKE).
  QueryBuilder<T> whereLike(String column, String pattern) {
    _wheres.add(_WhereClause(column, 'LIKE', pattern, 'AND'));
    return this;
  }

  /// Add a raw where clause.
  QueryBuilder<T> whereRaw(String sql, [List<dynamic>? params]) {
    _wheres.add(_WhereClause.raw(sql, params, 'AND'));
    return this;
  }

  /// Add an OR raw where clause.
  QueryBuilder<T> orWhereRaw(String sql, [List<dynamic>? params]) {
    _wheres.add(_WhereClause.raw(sql, params, 'OR'));
    return this;
  }

  // ==================== ORDER BY ====================

  /// Order by a column.
  QueryBuilder<T> orderBy(String column, [String direction = 'ASC']) {
    _orders.add(_OrderClause(column, direction.toUpperCase()));
    return this;
  }

  /// Order by descending.
  QueryBuilder<T> orderByDesc(String column) => orderBy(column, 'DESC');

  /// Order by newest (created_at DESC).
  QueryBuilder<T> latest([String column = 'created_at']) => orderByDesc(column);

  /// Order by oldest (created_at ASC).
  QueryBuilder<T> oldest([String column = 'created_at']) => orderBy(column, 'ASC');

  // ==================== LIMIT / OFFSET ====================

  /// Limit the number of results.
  QueryBuilder<T> limit(int count) {
    _limit = count;
    return this;
  }

  /// Offset the results.
  QueryBuilder<T> offset(int count) {
    _offset = count;
    return this;
  }

  /// Take (alias for limit).
  QueryBuilder<T> take(int count) => limit(count);

  /// Skip (alias for offset).
  QueryBuilder<T> skip(int count) => offset(count);

  // ==================== JOINS ====================

  /// Join another table.
  QueryBuilder<T> join(
    String table,
    String first,
    String operator,
    String second, [
    String type = 'INNER',
  ]) {
    _joins.add(_JoinClause(type, table, first, operator, second));
    return this;
  }

  /// Left join another table.
  QueryBuilder<T> leftJoin(String table, String first, String operator, String second) {
    return join(table, first, operator, second, 'LEFT');
  }

  /// Right join another table.
  QueryBuilder<T> rightJoin(String table, String first, String operator, String second) {
    return join(table, first, operator, second, 'RIGHT');
  }

  // ==================== GROUP BY / HAVING ====================

  /// Group by a column.
  QueryBuilder<T> groupBy(String column) {
    _groupBy = column;
    return this;
  }

  /// Add a having clause.
  QueryBuilder<T> having(String condition) {
    _having = condition;
    return this;
  }

  // ==================== EXECUTION ====================

  /// Execute the query and get all results.
  Future<List<T>> get() async {
    final (sql, params) = _buildSelectQuery();
    final result = await _adapter.query(sql, params);
    final models = result.rows.map(_fromRow).toList();

    // Eager load relations if specified
    if (_eagerLoad.isNotEmpty && models.isNotEmpty) {
      await _loadRelations(models);
    }

    return models;
  }

  /// Load eager-loaded relations for the given models.
  Future<void> _loadRelations(List<T> models) async {
    final typeName = T.toString();
    final relations = Entity.relationsFor<T>();
    if (relations == null) return;

    // Separate top-level and nested relations
    final topLevel = <String>[];
    final nested = <String, List<String>>{}; // topRelation -> [remaining.chain]

    for (final eagerName in _eagerLoad) {
      final dotIndex = eagerName.indexOf('.');
      if (dotIndex == -1) {
        topLevel.add(eagerName);
      } else {
        final top = eagerName.substring(0, dotIndex);
        final rest = eagerName.substring(dotIndex + 1);
        if (!topLevel.contains(top)) topLevel.add(top);
        nested.putIfAbsent(top, () => []).add(rest);
      }
    }

    for (final relationName in topLevel) {
      final relation = relations[relationName];
      if (relation == null) {
        throw StateError(
          'Relation "$relationName" not registered for $typeName. '
          'Call Entity.registerRelation<$typeName>("$relationName", ...) first.',
        );
      }

      if (relation is HasMany) {
        await _loadHasMany(models, relationName, relation);
      } else if (relation is HasOne) {
        await _loadHasOne(models, relationName, relation);
      } else if (relation is BelongsTo) {
        await _loadBelongsTo(models, relationName, relation);
      } else if (relation is BelongsToMany) {
        await _loadBelongsToMany(models, relationName, relation);
      }

      // Handle nested eager loading
      if (nested.containsKey(relationName)) {
        await _loadNestedRelations(models, relationName, relation, nested[relationName]!);
      }
    }
  }

  /// Load nested relations (dot notation) on already-loaded related entities.
  Future<void> _loadNestedRelations(
    List<T> models,
    String relationName,
    Relation relation,
    List<String> nestedChains,
  ) async {
    // Collect all loaded related entities for this relation
    final relatedEntities = <Entity>[];
    for (final model in models) {
      final loaded = (model as Entity).getRelation<dynamic>(relationName);
      if (loaded == null) continue;
      if (loaded is List) {
        relatedEntities.addAll(loaded.cast<Entity>());
      } else if (loaded is Entity) {
        relatedEntities.add(loaded);
      }
    }

    if (relatedEntities.isEmpty) return;

    // Look up relations for the related type
    final relatedTypeName = relation.relatedTypeName;
    final relatedRelations = Entity.relationsForName(relatedTypeName);
    if (relatedRelations == null) return;

    // Separate next level from deeper chains
    final nextTopLevel = <String>[];
    final nextNested = <String, List<String>>{};

    for (final chain in nestedChains) {
      final dotIndex = chain.indexOf('.');
      if (dotIndex == -1) {
        if (!nextTopLevel.contains(chain)) nextTopLevel.add(chain);
      } else {
        final top = chain.substring(0, dotIndex);
        final rest = chain.substring(dotIndex + 1);
        if (!nextTopLevel.contains(top)) nextTopLevel.add(top);
        nextNested.putIfAbsent(top, () => []).add(rest);
      }
    }

    for (final nestedRelName in nextTopLevel) {
      final nestedRelation = relatedRelations[nestedRelName];
      if (nestedRelation == null) {
        throw StateError(
          'Relation "$nestedRelName" not registered for $relatedTypeName.',
        );
      }

      if (nestedRelation is HasMany) {
        await _loadHasManyGeneric(relatedEntities, nestedRelName, nestedRelation);
      } else if (nestedRelation is HasOne) {
        await _loadHasOneGeneric(relatedEntities, nestedRelName, nestedRelation);
      } else if (nestedRelation is BelongsTo) {
        await _loadBelongsToGeneric(relatedEntities, nestedRelName, nestedRelation);
      } else if (nestedRelation is BelongsToMany) {
        await _loadBelongsToManyGeneric(relatedEntities, nestedRelName, nestedRelation);
      }

      // Recursively handle deeper nesting
      if (nextNested.containsKey(nestedRelName)) {
        // Re-collect the entities loaded at this level and go deeper
        final deeperEntities = <Entity>[];
        for (final entity in relatedEntities) {
          final loaded = entity.getRelation<dynamic>(nestedRelName);
          if (loaded == null) continue;
          if (loaded is List) {
            deeperEntities.addAll(loaded.cast<Entity>());
          } else if (loaded is Entity) {
            deeperEntities.add(loaded);
          }
        }
        if (deeperEntities.isNotEmpty) {
          final deeperRelations = Entity.relationsForName(nestedRelation.relatedTypeName);
          if (deeperRelations != null) {
            // Process deeper chains
            final deepChains = nextNested[nestedRelName]!;
            final deepTopLevel = <String>[];
            final deepNested2 = <String, List<String>>{};
            for (final chain in deepChains) {
              final dotIndex = chain.indexOf('.');
              if (dotIndex == -1) {
                if (!deepTopLevel.contains(chain)) deepTopLevel.add(chain);
              } else {
                final top = chain.substring(0, dotIndex);
                final rest = chain.substring(dotIndex + 1);
                if (!deepTopLevel.contains(top)) deepTopLevel.add(top);
                deepNested2.putIfAbsent(top, () => []).add(rest);
              }
            }
            for (final deepRelName in deepTopLevel) {
              final deepRelation = deeperRelations[deepRelName];
              if (deepRelation == null) {
                throw StateError(
                  'Relation "$deepRelName" not registered for ${nestedRelation.relatedTypeName}.',
                );
              }
              if (deepRelation is HasMany) {
                await _loadHasManyGeneric(deeperEntities, deepRelName, deepRelation);
              } else if (deepRelation is HasOne) {
                await _loadHasOneGeneric(deeperEntities, deepRelName, deepRelation);
              } else if (deepRelation is BelongsTo) {
                await _loadBelongsToGeneric(deeperEntities, deepRelName, deepRelation);
              } else if (deepRelation is BelongsToMany) {
                await _loadBelongsToManyGeneric(deeperEntities, deepRelName, deepRelation);
              }
            }
          }
        }
      }
    }
  }

  /// Load HasMany relations.
  Future<void> _loadHasMany(
    List<T> models,
    String relationName,
    HasMany relation,
  ) async {
    // Get all local key values
    final localKeyValues = models
        .map((m) => _getKeyValue(m as Entity, relation.localKey))
        .where((v) => v != null)
        .toSet()
        .toList();

    if (localKeyValues.isEmpty) return;

    // Query related models using relation's accessors
    final relatedTable = relation.relatedTableName;
    final relatedFromRow = relation.relatedFromRow;

    final placeholders = localKeyValues
        .indexed
        .map((e) => _adapter.placeholder(e.$1))
        .join(', ');
    final sql = 'SELECT * FROM ${_adapter.escapeId(relatedTable)} '
        'WHERE ${_adapter.escapeId(relation.foreignKey)} IN ($placeholders)';
    final result = await _adapter.query(sql, localKeyValues);
    final relatedModels = result.rows.map(relatedFromRow).toList();

    // Group by foreign key and assign to models
    final groupedByFk = <dynamic, List<Entity>>{};
    for (final related in relatedModels) {
      final fkValue = _getKeyValue(related, relation.foreignKey);
      groupedByFk.putIfAbsent(fkValue, () => []).add(related);
    }

    for (final model in models) {
      final localValue = _getKeyValue(model as Entity, relation.localKey);
      model.setRelation(relationName, groupedByFk[localValue] ?? <Entity>[]);
    }
  }

  /// Load HasOne relations.
  Future<void> _loadHasOne(
    List<T> models,
    String relationName,
    HasOne relation,
  ) async {
    // Get all local key values
    final localKeyValues = models
        .map((m) => _getKeyValue(m as Entity, relation.localKey))
        .where((v) => v != null)
        .toSet()
        .toList();

    if (localKeyValues.isEmpty) return;

    // Query related models using relation's accessors
    final relatedTable = relation.relatedTableName;
    final relatedFromRow = relation.relatedFromRow;

    final placeholders = localKeyValues
        .indexed
        .map((e) => _adapter.placeholder(e.$1))
        .join(', ');
    final sql = 'SELECT * FROM ${_adapter.escapeId(relatedTable)} '
        'WHERE ${_adapter.escapeId(relation.foreignKey)} IN ($placeholders)';
    final result = await _adapter.query(sql, localKeyValues);
    final relatedModels = result.rows.map(relatedFromRow).toList();

    // Map by foreign key (first match)
    final mapByFk = <dynamic, Entity>{};
    for (final related in relatedModels) {
      final fkValue = _getKeyValue(related, relation.foreignKey);
      mapByFk.putIfAbsent(fkValue, () => related);
    }

    for (final model in models) {
      final localValue = _getKeyValue(model as Entity, relation.localKey);
      model.setRelation(relationName, mapByFk[localValue]);
    }
  }

  /// Load BelongsTo relations.
  Future<void> _loadBelongsTo(
    List<T> models,
    String relationName,
    BelongsTo relation,
  ) async {
    // Get all foreign key values from the models
    final foreignKeyValues = models
        .map((m) => _getKeyValue(m as Entity, relation.foreignKey))
        .where((v) => v != null)
        .toSet()
        .toList();

    if (foreignKeyValues.isEmpty) return;

    // Query related models using relation's accessors
    final relatedTable = relation.relatedTableName;
    final relatedFromRow = relation.relatedFromRow;

    final placeholders = foreignKeyValues
        .indexed
        .map((e) => _adapter.placeholder(e.$1))
        .join(', ');
    final sql = 'SELECT * FROM ${_adapter.escapeId(relatedTable)} '
        'WHERE ${_adapter.escapeId(relation.ownerKey)} IN ($placeholders)';
    final result = await _adapter.query(sql, foreignKeyValues);
    final relatedModels = result.rows.map(relatedFromRow).toList();

    // Map by owner key
    final mapByPk = <dynamic, Entity>{};
    for (final related in relatedModels) {
      final pkValue = _getKeyValue(related, relation.ownerKey);
      mapByPk[pkValue] = related;
    }

    // Assign to models
    for (final model in models) {
      final fkValue = _getKeyValue(model as Entity, relation.foreignKey);
      model.setRelation(relationName, mapByPk[fkValue]);
    }
  }

  /// Load BelongsToMany (many-to-many) relations.
  Future<void> _loadBelongsToMany(
    List<T> models,
    String relationName,
    BelongsToMany relation,
  ) async {
    // Get all local key values
    final localKeyValues = models
        .map((m) => _getKeyValue(m as Entity, relation.localKey))
        .where((v) => v != null)
        .toSet()
        .toList();

    if (localKeyValues.isEmpty) return;

    // Query pivot table
    final placeholders = localKeyValues
        .indexed
        .map((e) => _adapter.placeholder(e.$1))
        .join(', ');
    final pivotSql = 'SELECT * FROM ${_adapter.escapeId(relation.pivotTable)} '
        'WHERE ${_adapter.escapeId(relation.foreignPivotKey)} IN ($placeholders)';
    final pivotResult = await _adapter.query(pivotSql, localKeyValues);

    // Get all related model IDs
    final relatedIds = pivotResult.rows
        .map((r) => r[relation.relatedPivotKey])
        .where((v) => v != null)
        .toSet()
        .toList();

    if (relatedIds.isEmpty) {
      // No related models, set empty lists
      for (final model in models) {
        (model as Entity).setRelation(relationName, <Entity>[]);
      }
      return;
    }

    // Query related models using relation's accessors
    final relatedTable = relation.relatedTableName;
    final relatedFromRow = relation.relatedFromRow;

    final relatedPlaceholders = relatedIds
        .indexed
        .map((e) => _adapter.placeholder(e.$1))
        .join(', ');
    final relatedSql = 'SELECT * FROM ${_adapter.escapeId(relatedTable)} '
        'WHERE ${_adapter.escapeId(relation.relatedKey)} IN ($relatedPlaceholders)';
    final relatedResult = await _adapter.query(relatedSql, relatedIds);
    final relatedModels = relatedResult.rows.map(relatedFromRow).toList();

    // Map related models by their key
    final relatedByKey = <dynamic, Entity>{};
    for (final related in relatedModels) {
      final keyValue = _getKeyValue(related, relation.relatedKey);
      relatedByKey[keyValue] = related;
    }

    // Group pivot rows by foreign key
    final pivotByFk = <dynamic, List<dynamic>>{};
    for (final row in pivotResult.rows) {
      final fk = row[relation.foreignPivotKey];
      final relatedKey = row[relation.relatedPivotKey];
      pivotByFk.putIfAbsent(fk, () => []).add(relatedKey);
    }

    // Assign to models
    for (final model in models) {
      final localValue = _getKeyValue(model as Entity, relation.localKey);
      final relatedKeys = pivotByFk[localValue] ?? [];
      final relatedList = relatedKeys
          .map((k) => relatedByKey[k])
          .whereType<Entity>()
          .toList();
      model.setRelation(relationName, relatedList);
    }
  }

  // ==================== GENERIC RELATION LOADERS (for nested eager loading) ====================

  /// Load HasMany relations on arbitrary entities (not type-constrained to T).
  Future<void> _loadHasManyGeneric(
    List<Entity> models,
    String relationName,
    HasMany relation,
  ) async {
    final localKeyValues = models
        .map((m) => _getKeyValue(m, relation.localKey))
        .where((v) => v != null)
        .toSet()
        .toList();

    if (localKeyValues.isEmpty) return;

    final relatedTable = relation.relatedTableName;
    final relatedFromRow = relation.relatedFromRow;

    final placeholders = localKeyValues
        .indexed
        .map((e) => _adapter.placeholder(e.$1))
        .join(', ');
    final sql = 'SELECT * FROM ${_adapter.escapeId(relatedTable)} '
        'WHERE ${_adapter.escapeId(relation.foreignKey)} IN ($placeholders)';
    final result = await _adapter.query(sql, localKeyValues);
    final relatedModels = result.rows.map(relatedFromRow).toList();

    final groupedByFk = <dynamic, List<Entity>>{};
    for (final related in relatedModels) {
      final fkValue = _getKeyValue(related, relation.foreignKey);
      groupedByFk.putIfAbsent(fkValue, () => []).add(related);
    }

    for (final model in models) {
      final localValue = _getKeyValue(model, relation.localKey);
      model.setRelation(relationName, groupedByFk[localValue] ?? <Entity>[]);
    }
  }

  /// Load HasOne relations on arbitrary entities.
  Future<void> _loadHasOneGeneric(
    List<Entity> models,
    String relationName,
    HasOne relation,
  ) async {
    final localKeyValues = models
        .map((m) => _getKeyValue(m, relation.localKey))
        .where((v) => v != null)
        .toSet()
        .toList();

    if (localKeyValues.isEmpty) return;

    final relatedTable = relation.relatedTableName;
    final relatedFromRow = relation.relatedFromRow;

    final placeholders = localKeyValues
        .indexed
        .map((e) => _adapter.placeholder(e.$1))
        .join(', ');
    final sql = 'SELECT * FROM ${_adapter.escapeId(relatedTable)} '
        'WHERE ${_adapter.escapeId(relation.foreignKey)} IN ($placeholders)';
    final result = await _adapter.query(sql, localKeyValues);
    final relatedModels = result.rows.map(relatedFromRow).toList();

    final mapByFk = <dynamic, Entity>{};
    for (final related in relatedModels) {
      final fkValue = _getKeyValue(related, relation.foreignKey);
      mapByFk.putIfAbsent(fkValue, () => related);
    }

    for (final model in models) {
      final localValue = _getKeyValue(model, relation.localKey);
      model.setRelation(relationName, mapByFk[localValue]);
    }
  }

  /// Load BelongsTo relations on arbitrary entities.
  Future<void> _loadBelongsToGeneric(
    List<Entity> models,
    String relationName,
    BelongsTo relation,
  ) async {
    final foreignKeyValues = models
        .map((m) => _getKeyValue(m, relation.foreignKey))
        .where((v) => v != null)
        .toSet()
        .toList();

    if (foreignKeyValues.isEmpty) return;

    final relatedTable = relation.relatedTableName;
    final relatedFromRow = relation.relatedFromRow;

    final placeholders = foreignKeyValues
        .indexed
        .map((e) => _adapter.placeholder(e.$1))
        .join(', ');
    final sql = 'SELECT * FROM ${_adapter.escapeId(relatedTable)} '
        'WHERE ${_adapter.escapeId(relation.ownerKey)} IN ($placeholders)';
    final result = await _adapter.query(sql, foreignKeyValues);
    final relatedModels = result.rows.map(relatedFromRow).toList();

    final mapByPk = <dynamic, Entity>{};
    for (final related in relatedModels) {
      final pkValue = _getKeyValue(related, relation.ownerKey);
      mapByPk[pkValue] = related;
    }

    for (final model in models) {
      final fkValue = _getKeyValue(model, relation.foreignKey);
      model.setRelation(relationName, mapByPk[fkValue]);
    }
  }

  /// Load BelongsToMany relations on arbitrary entities.
  Future<void> _loadBelongsToManyGeneric(
    List<Entity> models,
    String relationName,
    BelongsToMany relation,
  ) async {
    final localKeyValues = models
        .map((m) => _getKeyValue(m, relation.localKey))
        .where((v) => v != null)
        .toSet()
        .toList();

    if (localKeyValues.isEmpty) return;

    final placeholders = localKeyValues
        .indexed
        .map((e) => _adapter.placeholder(e.$1))
        .join(', ');
    final pivotSql = 'SELECT * FROM ${_adapter.escapeId(relation.pivotTable)} '
        'WHERE ${_adapter.escapeId(relation.foreignPivotKey)} IN ($placeholders)';
    final pivotResult = await _adapter.query(pivotSql, localKeyValues);

    final relatedIds = pivotResult.rows
        .map((r) => r[relation.relatedPivotKey])
        .where((v) => v != null)
        .toSet()
        .toList();

    if (relatedIds.isEmpty) {
      for (final model in models) {
        model.setRelation(relationName, <Entity>[]);
      }
      return;
    }

    final relatedTable = relation.relatedTableName;
    final relatedFromRow = relation.relatedFromRow;

    final relatedPlaceholders = relatedIds
        .indexed
        .map((e) => _adapter.placeholder(e.$1))
        .join(', ');
    final relatedSql = 'SELECT * FROM ${_adapter.escapeId(relatedTable)} '
        'WHERE ${_adapter.escapeId(relation.relatedKey)} IN ($relatedPlaceholders)';
    final relatedResult = await _adapter.query(relatedSql, relatedIds);
    final relatedModels = relatedResult.rows.map(relatedFromRow).toList();

    final relatedByKey = <dynamic, Entity>{};
    for (final related in relatedModels) {
      final keyValue = _getKeyValue(related, relation.relatedKey);
      relatedByKey[keyValue] = related;
    }

    final pivotByFk = <dynamic, List<dynamic>>{};
    for (final row in pivotResult.rows) {
      final fk = row[relation.foreignPivotKey];
      final relatedKey = row[relation.relatedPivotKey];
      pivotByFk.putIfAbsent(fk, () => []).add(relatedKey);
    }

    for (final model in models) {
      final localValue = _getKeyValue(model, relation.localKey);
      final relatedKeys = pivotByFk[localValue] ?? [];
      final relatedList = relatedKeys
          .map((k) => relatedByKey[k])
          .whereType<Entity>()
          .toList();
      model.setRelation(relationName, relatedList);
    }
  }

  /// Get the first result or null.
  Future<T?> first() async {
    _limit = 1;
    final results = await get();
    return results.isNotEmpty ? results.first : null;
  }

  /// Get the first result or throw.
  Future<T> firstOrFail() async {
    final result = await first();
    if (result == null) {
      throw RecordNotFoundException('No record found in $_table');
    }
    return result;
  }

  /// Find by primary key.
  Future<T?> find(dynamic id, [String primaryKey = 'id']) {
    return where(primaryKey, id).first();
  }

  /// Find by primary key or throw.
  Future<T> findOrFail(dynamic id, [String primaryKey = 'id']) async {
    final result = await find(id, primaryKey);
    if (result == null) {
      throw RecordNotFoundException('Record with $primaryKey=$id not found in $_table');
    }
    return result;
  }

  // ==================== AGGREGATES ====================

  /// Count the results.
  Future<int> count([String column = '*']) async {
    final (sql, params) = _buildAggregateQuery('COUNT', column);
    final result = await _adapter.query(sql, params);
    final value = result.first?['count'] ?? result.first?.values.first;
    return (value as num?)?.toInt() ?? 0;
  }

  /// Sum of a column.
  Future<num> sum(String column) async {
    final (sql, params) = _buildAggregateQuery('SUM', column);
    final result = await _adapter.query(sql, params);
    final value = result.first?['sum'] ?? result.first?.values.first;
    return (value as num?) ?? 0;
  }

  /// Average of a column.
  Future<num> avg(String column) async {
    final (sql, params) = _buildAggregateQuery('AVG', column);
    final result = await _adapter.query(sql, params);
    final value = result.first?['avg'] ?? result.first?.values.first;
    return (value as num?) ?? 0;
  }

  /// Maximum value of a column.
  Future<dynamic> max(String column) async {
    final (sql, params) = _buildAggregateQuery('MAX', column);
    final result = await _adapter.query(sql, params);
    return result.first?['max'] ?? result.first?.values.first;
  }

  /// Minimum value of a column.
  Future<dynamic> min(String column) async {
    final (sql, params) = _buildAggregateQuery('MIN', column);
    final result = await _adapter.query(sql, params);
    return result.first?['min'] ?? result.first?.values.first;
  }

  /// Check if any records exist.
  Future<bool> exists() async => await count() > 0;

  /// Check if no records exist.
  Future<bool> doesntExist() async => await count() == 0;

  // ==================== PLUCK ====================

  /// Get a single column's values.
  Future<List<dynamic>> pluck(String column) async {
    _selects.clear();
    _selects.add(column);
    final (sql, params) = _buildSelectQuery();
    final result = await _adapter.query(sql, params);
    return result.rows.map((r) => r[column]).toList();
  }

  // ==================== MODIFICATION ====================

  /// Delete matching records.
  /// If soft deletes are enabled, sets `deleted_at` instead of removing rows.
  Future<int> delete() async {
    if (_softDelete && !_withTrashed) {
      // Soft delete: UPDATE SET deleted_at = NOW()
      return update({'deleted_at': DateTime.now().toIso8601String()});
    }
    final (whereClause, params) = _buildWhereClause();
    final sql = 'DELETE FROM ${_adapter.escapeId(_table)}$whereClause';
    final result = await _adapter.query(sql, params);
    return result.affectedRows;
  }

  /// Permanently delete matching records, bypassing soft deletes.
  Future<int> forceDelete() async {
    final (whereClause, params) = _buildWhereClause();
    final sql = 'DELETE FROM ${_adapter.escapeId(_table)}$whereClause';
    final result = await _adapter.query(sql, params);
    return result.affectedRows;
  }

  /// Restore soft-deleted records matching the query.
  Future<int> restore() async {
    _withTrashed = true; // Need to see trashed records to restore them
    return update({'deleted_at': null});
  }

  /// Update matching records.
  Future<int> update(Map<String, dynamic> values) async {
    final columns = values.keys.toList();
    final setClause = columns
        .indexed
        .map((e) => '${_adapter.escapeId(e.$2)} = ${_adapter.placeholder(e.$1)}')
        .join(', ');
    final (whereClause, whereParams) = _buildWhereClause(columns.length);
    final sql = 'UPDATE ${_adapter.escapeId(_table)} SET $setClause$whereClause';
    final result = await _adapter.query(sql, [...values.values, ...whereParams]);
    return result.affectedRows;
  }

  /// Increment a column's value.
  Future<int> increment(String column, [int amount = 1]) async {
    final (whereClause, params) = _buildWhereClause();
    final sql = 'UPDATE ${_adapter.escapeId(_table)} '
        'SET ${_adapter.escapeId(column)} = ${_adapter.escapeId(column)} + $amount'
        '$whereClause';
    final result = await _adapter.query(sql, params);
    return result.affectedRows;
  }

  /// Decrement a column's value.
  Future<int> decrement(String column, [int amount = 1]) async {
    return increment(column, -amount);
  }

  // ==================== SQL BUILDING ====================

  /// Build the SELECT query.
  (String, List<dynamic>) _buildSelectQuery() {
    final columns = _selects.isEmpty ? '*' : _selects.join(', ');
    final distinct = _distinct ? 'DISTINCT ' : '';
    final buffer = StringBuffer(
      'SELECT $distinct$columns FROM ${_adapter.escapeId(_table)}',
    );
    final params = <dynamic>[];

    // Joins
    for (final join in _joins) {
      buffer.write(
        ' ${join.type} JOIN ${_adapter.escapeId(join.table)} '
        'ON ${join.first} ${join.operator} ${join.second}',
      );
    }

    // Where
    final (whereClause, whereParams) = _buildWhereClause();
    buffer.write(whereClause);
    params.addAll(whereParams);

    // Group By
    if (_groupBy != null) {
      buffer.write(' GROUP BY $_groupBy');
    }

    // Having
    if (_having != null) {
      buffer.write(' HAVING $_having');
    }

    // Order By
    if (_orders.isNotEmpty) {
      buffer.write(' ORDER BY ');
      buffer.write(_orders.map((o) => '${o.column} ${o.direction}').join(', '));
    }

    // Limit
    if (_limit != null) {
      buffer.write(' LIMIT $_limit');
    }

    // Offset
    if (_offset != null) {
      buffer.write(' OFFSET $_offset');
    }

    return (buffer.toString(), params);
  }

  /// Build the WHERE clause.
  (String, List<dynamic>) _buildWhereClause([int paramOffset = 0]) {
    // Determine if we need soft-delete filtering
    final needsSoftDeleteFilter = _softDelete && !_withTrashed;

    if (_wheres.isEmpty && !needsSoftDeleteFilter) return ('', []);

    final buffer = StringBuffer(' WHERE ');
    final params = <dynamic>[];
    var paramIndex = paramOffset;

    // Inject soft-delete filter first
    if (needsSoftDeleteFilter) {
      if (_onlyTrashed) {
        buffer.write('${_adapter.escapeId('deleted_at')} IS NOT NULL');
      } else {
        buffer.write('${_adapter.escapeId('deleted_at')} IS NULL');
      }
      if (_wheres.isNotEmpty) {
        buffer.write(' AND ');
      }
    }

    for (var i = 0; i < _wheres.length; i++) {
      final w = _wheres[i];

      if (i > 0) {
        buffer.write(' ${w.conjunction} ');
      }

      if (w.isRaw) {
        buffer.write(w.rawSql!);
        if (w.rawParams != null) {
          params.addAll(w.rawParams!);
          paramIndex += w.rawParams!.length;
        }
      } else if (w.operator == 'IS' || w.operator == 'IS NOT') {
        buffer.write('${_adapter.escapeId(w.column)} ${w.operator} NULL');
      } else if (w.operator == 'IN' || w.operator == 'NOT IN') {
        final values = w.value as List;
        final placeholders =
            values.map((_) => _adapter.placeholder(paramIndex++)).join(', ');
        buffer.write(
          '${_adapter.escapeId(w.column)} ${w.operator} ($placeholders)',
        );
        params.addAll(values);
      } else if (w.operator == 'BETWEEN' || w.operator == 'NOT BETWEEN') {
        final values = w.value as List;
        buffer.write(
          '${_adapter.escapeId(w.column)} ${w.operator} '
          '${_adapter.placeholder(paramIndex++)} AND ${_adapter.placeholder(paramIndex++)}',
        );
        params.addAll(values);
      } else {
        buffer.write(
          '${_adapter.escapeId(w.column)} ${w.operator} ${_adapter.placeholder(paramIndex++)}',
        );
        params.add(w.value);
      }
    }

    return (buffer.toString(), params);
  }

  /// Build an aggregate query.
  (String, List<dynamic>) _buildAggregateQuery(String function, String column) {
    final func = function.toUpperCase();
    final col = column == '*' ? '*' : _adapter.escapeId(column);
    final buffer = StringBuffer(
      'SELECT $func($col) as ${func.toLowerCase()} '
      'FROM ${_adapter.escapeId(_table)}',
    );
    final (whereClause, params) = _buildWhereClause();
    buffer.write(whereClause);
    return (buffer.toString(), params);
  }

  /// Get the raw SQL query (for debugging).
  String toSql() {
    final (sql, _) = _buildSelectQuery();
    return sql;
  }
}
