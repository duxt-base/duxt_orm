import 'model.dart';

/// Base class for all relation definitions.
abstract class Relation<T extends Entity> {
  /// The foreign key column name.
  final String foreignKey;

  /// Explicitly stored table name (required for runtime resolution).
  final String? _tableName;

  /// Explicitly stored fromRow factory (required for runtime resolution).
  final Entity Function(Map<String, dynamic>)? _fromRow;

  /// The related model type name (for runtime type lookup).
  String get relatedTypeName => T.toString();

  const Relation({
    required this.foreignKey,
    String? tableName,
    Entity Function(Map<String, dynamic>)? fromRow,
  })  : _tableName = tableName,
        _fromRow = fromRow;

  /// Get the table name for the related model.
  /// Uses explicit value if provided, otherwise looks up from registry.
  String get relatedTableName {
    final tn = _tableName;
    if (tn != null) return tn;
    // Fallback to registry lookup (may not work with const constructors)
    return Entity.tableNameFor<T>();
  }

  /// Get the fromRow factory for the related model.
  /// Uses explicit value if provided, otherwise looks up from registry.
  T Function(Map<String, dynamic>) get relatedFromRow {
    final fr = _fromRow;
    if (fr != null) return fr as T Function(Map<String, dynamic>);
    // Fallback to registry lookup (may not work with const constructors)
    return Entity.fromRowFor<T>();
  }
}

/// Defines a "has many" relationship.
///
/// Example: A Category has many Posts.
/// ```dart
/// Entity.registerRelation[Category](
///   'posts',
///   HasMany[Post](foreignKey: 'category_id'),
/// );
/// ```
class HasMany<T extends Entity> extends Relation<T> {
  /// The local key to match against (default: 'id').
  final String localKey;

  const HasMany({
    required super.foreignKey,
    this.localKey = 'id',
    super.tableName,
    super.fromRow,
  });
}

/// Defines a "belongs to" relationship.
///
/// Example: A Post belongs to a Category.
/// ```dart
/// Entity.registerRelation[Post](
///   'category',
///   BelongsTo[Category](foreignKey: 'category_id'),
/// );
/// ```
class BelongsTo<T extends Entity> extends Relation<T> {
  /// The owner key on the related model (default: 'id').
  final String ownerKey;

  const BelongsTo({
    required super.foreignKey,
    this.ownerKey = 'id',
    super.tableName,
    super.fromRow,
  });
}

/// Defines a "has one" relationship.
///
/// Example: A User has one Profile.
/// ```dart
/// Entity.registerRelation[User](
///   'profile',
///   HasOne[Profile](foreignKey: 'user_id'),
/// );
/// ```
class HasOne<T extends Entity> extends Relation<T> {
  /// The local key to match against (default: 'id').
  final String localKey;

  const HasOne({
    required super.foreignKey,
    this.localKey = 'id',
    super.tableName,
    super.fromRow,
  });
}

/// Defines a "belongs to many" (many-to-many) relationship.
///
/// Example: A Post has many Tags through post_tags pivot table.
/// ```dart
/// Entity.registerRelation[Post](
///   'tags',
///   BelongsToMany[Tag](
///     pivotTable: 'post_tags',
///     foreignPivotKey: 'post_id',
///     relatedPivotKey: 'tag_id',
///   ),
/// );
/// ```
class BelongsToMany<T extends Entity> extends Relation<T> {
  /// The pivot/join table name.
  final String pivotTable;

  /// The foreign key on the pivot table for this model.
  final String foreignPivotKey;

  /// The foreign key on the pivot table for the related model.
  final String relatedPivotKey;

  /// The local key on this model (default: 'id').
  final String localKey;

  /// The related key on the related model (default: 'id').
  final String relatedKey;

  const BelongsToMany({
    required this.pivotTable,
    required this.foreignPivotKey,
    required this.relatedPivotKey,
    this.localKey = 'id',
    this.relatedKey = 'id',
    super.tableName,
    super.fromRow,
  }) : super(foreignKey: foreignPivotKey);
}
