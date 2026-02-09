# Migrations

DuxtOrm provides GORM-style auto-migrations that create tables based on your model schemas.

## Defining Schema

When registering a model, provide a schema map:

```dart
Model.registerModel<User>(
  User.fromRow,
  schema: {
    'id': Column.integer().primaryKey().autoIncrement(),
    'email': Column.string(255).unique().notNull(),
    'name': Column.string(100).notNull(),
    'bio': Column.text().nullable(),
    'is_active': Column.boolean().defaultValue(true),
    'created_at': Column.dateTime().nullable(),
    'updated_at': Column.dateTime().nullable(),
  },
);
```

## Running Migrations

After registering all models, run migrations:

```dart
// Register all models
User.register();
Post.register();
Comment.register();

// Initialize ORM
await DuxtOrm.init(DuxtConfig.database);

// Create/update all tables
await DuxtOrm.migrate();
```

## Column Types

### Numeric Types

```dart
Column.integer()          // INTEGER
Column.bigInteger()       // BIGINT
Column.smallInteger()     // SMALLINT
Column.decimal(10, 2)     // DECIMAL(10, 2)
Column.float()            // FLOAT
Column.double_()          // DOUBLE
```

### String Types

```dart
Column.string(255)        // VARCHAR(255)
Column.string(100)        // VARCHAR(100)
Column.text()             // TEXT (unlimited)
```

### Date/Time Types

```dart
Column.dateTime()         // TIMESTAMP
Column.date()             // DATE
Column.time()             // TIME
```

### Other Types

```dart
Column.boolean()          // BOOLEAN (SQLite: INTEGER)
Column.json()             // JSON
Column.binary()           // BLOB/BYTEA
```

## Column Modifiers

### Primary Key

```dart
Column.integer().primaryKey()
Column.integer().primaryKey().autoIncrement()
```

### Nullable

```dart
Column.string(255).nullable()   // NULL allowed (default)
Column.string(255).notNull()    // NOT NULL
```

### Unique

```dart
Column.string(255).unique()
```

### Default Value

```dart
Column.boolean().defaultValue(true)
Column.integer().defaultValue(0)
Column.string(50).defaultValue('pending')
```

### Foreign Key

```dart
Column.integer().references('users')  // References users(id)
Column.integer().references('users').onDelete('CASCADE')
Column.integer().references('users').onUpdate('SET NULL')
```

## Example Schemas

### Users Table

```dart
schema: {
  'id': Column.integer().primaryKey().autoIncrement(),
  'email': Column.string(255).unique().notNull(),
  'password_hash': Column.string(255).notNull(),
  'name': Column.string(100).notNull(),
  'avatar_url': Column.string(500).nullable(),
  'role': Column.string(20).defaultValue('user'),
  'is_active': Column.boolean().defaultValue(true),
  'email_verified_at': Column.dateTime().nullable(),
  'last_login_at': Column.dateTime().nullable(),
  'created_at': Column.dateTime().nullable(),
  'updated_at': Column.dateTime().nullable(),
}
```

### Posts Table

```dart
schema: {
  'id': Column.integer().primaryKey().autoIncrement(),
  'user_id': Column.integer().notNull().references('users'),
  'title': Column.string(200).notNull(),
  'slug': Column.string(200).unique().notNull(),
  'content': Column.text().nullable(),
  'excerpt': Column.string(500).nullable(),
  'featured_image': Column.string(500).nullable(),
  'status': Column.string(20).defaultValue('draft'),
  'published_at': Column.dateTime().nullable(),
  'views': Column.integer().defaultValue(0),
  'created_at': Column.dateTime().nullable(),
  'updated_at': Column.dateTime().nullable(),
}
```

### Categories Table (with self-reference)

```dart
schema: {
  'id': Column.integer().primaryKey().autoIncrement(),
  'parent_id': Column.integer().nullable().references('categories'),
  'name': Column.string(100).notNull(),
  'slug': Column.string(100).unique().notNull(),
  'description': Column.text().nullable(),
  'sort_order': Column.integer().defaultValue(0),
  'created_at': Column.dateTime().nullable(),
}
```

### Pivot Table (Many-to-Many)

```dart
schema: {
  'id': Column.integer().primaryKey().autoIncrement(),
  'post_id': Column.integer().notNull().references('posts').onDelete('CASCADE'),
  'tag_id': Column.integer().notNull().references('tags').onDelete('CASCADE'),
  'created_at': Column.dateTime().nullable(),
}
```

## Manual Schema Operations

### Check if Table Exists

```dart
if (await DuxtOrm.tableExists('users')) {
  print('Users table exists');
}
```

### Drop Table

```dart
await DuxtOrm.dropTable('old_table');
```

### Custom Migration

```dart
// Create schema manually
final schema = Schema(
  table: 'custom_table',
  columns: {
    'id': Column.integer().primaryKey().autoIncrement(),
    'name': Column.string(100).notNull(),
  },
);

await DuxtOrm.migrateSchemas([schema]);
```

## Database-Specific Behavior

### PostgreSQL

- `autoIncrement()` uses `SERIAL` or `BIGSERIAL`
- Boolean is native `BOOLEAN`
- Binary uses `BYTEA`

### MySQL

- `autoIncrement()` uses `AUTO_INCREMENT`
- Boolean uses `TINYINT(1)`
- Identifier escaping uses backticks

### SQLite

- `autoIncrement()` uses `AUTOINCREMENT`
- Boolean stored as `INTEGER` (0/1)
- DateTime stored as `TEXT` (ISO format)
- All types are flexible (SQLite is dynamically typed)

## Best Practices

1. **Always define a schema** - Even if you create tables manually, the schema helps document your data structure.

2. **Use migrations in development** - Run `DuxtOrm.migrate()` to keep your database in sync.

3. **Be careful in production** - Auto-migrate only creates tables if they don't exist. For production changes, consider manual migrations or a migration tool.

4. **Use nullable for optional fields** - Explicitly mark optional fields as `.nullable()`.

5. **Add timestamps** - Include `created_at` and `updated_at` for audit trails.

6. **Define foreign keys** - Use `.references()` to document relationships and enable database-level constraints.
