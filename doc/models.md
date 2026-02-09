# Models

Models are the core of DuxtOrm. Each model represents a database table and provides methods for CRUD operations.

## Defining a Model

Extend the `Model` class and implement the required methods:

```dart
import 'package:duxt_orm/duxt_orm.dart';

class User extends Model {
  // Fields
  int? _id;
  String? email;
  String? name;
  bool isActive;
  DateTime? createdAt;
  DateTime? updatedAt;

  // Constructor
  User({
    int? id,
    this.email,
    this.name,
    this.isActive = true,
    this.createdAt,
    this.updatedAt,
  }) : _id = id;

  // Required: Primary key getter/setter
  @override
  dynamic get id => _id;

  @override
  set id(dynamic value) => _id = value as int?;

  // Required: Convert to map for INSERT/UPDATE
  @override
  Map<String, dynamic> toMap() => {
    'email': email,
    'name': name,
    'is_active': isActive ? 1 : 0,
  };

  // Required: Factory to create from database row
  factory User.fromRow(Map<String, dynamic> row) => User(
    id: row['id'] as int?,
    email: row['email'] as String?,
    name: row['name'] as String?,
    isActive: (row['is_active'] as int?) == 1,
    createdAt: row['created_at'] != null
        ? DateTime.tryParse(row['created_at'] as String)
        : null,
    updatedAt: row['updated_at'] != null
        ? DateTime.tryParse(row['updated_at'] as String)
        : null,
  );

  // Recommended: Registration method with schema
  static void register() {
    Model.registerModel<User>(
      User.fromRow,
      schema: {
        'id': Column.integer().primaryKey().autoIncrement(),
        'email': Column.string(255).unique().notNull(),
        'name': Column.string(100).notNull(),
        'is_active': Column.boolean().defaultValue(true),
        'created_at': Column.dateTime().nullable(),
        'updated_at': Column.dateTime().nullable(),
      },
    );
  }
}
```

## Table Name Convention

By default, table names are inferred from the class name:

| Class | Table |
|-------|-------|
| `User` | `users` |
| `Post` | `posts` |
| `UserProfile` | `user_profiles` |
| `Category` | `categories` |
| `Person` | `persons` |

Override with a custom table name:

```dart
Model.registerModel<User>(
  User.fromRow,
  tableName: 'app_users',  // Custom table name
  schema: {...},
);
```

## Timestamps

By default, models support `created_at` and `updated_at` timestamps. These are automatically set when calling `save()`.

Disable timestamps:

```dart
class LogEntry extends Model {
  @override
  bool get timestamps => false;

  // ...
}
```

## Primary Key

The default primary key is `id`. Override if different:

```dart
class Country extends Model {
  String? _code;

  @override
  String get primaryKey => 'code';

  @override
  dynamic get id => _code;

  @override
  set id(dynamic value) => _code = value as String?;
}
```

## Mass Assignment Protection

### Guarded Fields

Fields that cannot be mass-assigned (default: `id`, `created_at`, `updated_at`):

```dart
@override
List<String> get guarded => ['id', 'created_at', 'updated_at', 'role'];
```

### Fillable Fields

Explicitly allow fields for mass assignment:

```dart
@override
List<String> get fillable => ['email', 'name', 'bio'];
```

## CRUD Operations

### Create

```dart
// Method 1: Instantiate and save
final user = User(email: 'test@example.com', name: 'Test');
await user.save();
print(user.id);  // Auto-assigned ID

// Method 2: Static create
final user = await Model.create<User>({
  'email': 'test@example.com',
  'name': 'Test',
});
```

### Read

```dart
// All records
final users = await Model.all<User>();

// Find by ID
final user = await Model.find<User>(1);

// Find or throw
final user = await Model.findOrFail<User>(1);

// First record
final user = await Model.first<User>();

// With conditions
final admins = await Model.where<User>('role', 'admin').get();
```

### Update

```dart
// Method 1: Modify and save
final user = await Model.find<User>(1);
user!.name = 'New Name';
await user.save();

// Method 2: Update method
await user.update({'name': 'New Name', 'bio': 'Updated bio'});
```

### Delete

```dart
final user = await Model.find<User>(1);
await user!.destroy();
```

### Refresh

Reload the model from the database:

```dart
await user.refresh();
```

## Checking State

```dart
if (user.isNew) {
  // Not yet saved to database
}

if (user.id != null) {
  // Has been saved
}
```
