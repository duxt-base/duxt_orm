# Query Builder

DuxtOrm provides a fluent query builder for constructing database queries.

## Getting a Query Builder

```dart
// Start a query
final query = Model.query<User>();

// Or with an initial where clause
final query = Model.where<User>('is_active', 1);
```

## Where Clauses

### Basic Where

```dart
// Equals (default)
Model.where<User>('name', 'John')

// With operator
Model.where<User>('age', 18, '>=')
Model.where<User>('status', 'banned', '!=')

// Chain multiple
Model.query<User>()
    .where('is_active', 1)
    .where('role', 'admin')
    .get()
```

### Or Where

```dart
Model.query<User>()
    .where('role', 'admin')
    .orWhere('role', 'moderator')
    .get()
```

### Where Null / Not Null

```dart
// Records where field is NULL
Model.query<User>().whereNull('deleted_at').get()

// Records where field is NOT NULL
Model.query<User>().whereNotNull('email_verified_at').get()
```

### Where In / Not In

```dart
// ID in list
Model.query<User>().whereIn('id', [1, 2, 3, 4, 5]).get()

// Status not in list
Model.query<User>().whereNotIn('status', ['banned', 'suspended']).get()
```

### Where Between

```dart
// Age between 18 and 65
Model.query<User>().whereBetween('age', 18, 65).get()

// Not between
Model.query<User>().whereNotBetween('score', 0, 50).get()
```

### Where Like

```dart
// Name contains 'john'
Model.query<User>().whereLike('name', '%john%').get()

// Email ends with domain
Model.query<User>().whereLike('email', '%@example.com').get()
```

### Raw Where

For complex conditions:

```dart
Model.query<User>()
    .whereRaw('YEAR(created_at) = ?', [2024])
    .get()

Model.query<User>()
    .where('is_active', 1)
    .orWhereRaw('role IN (?, ?)', ['admin', 'moderator'])
    .get()
```

## Ordering

```dart
// Ascending (default)
Model.query<User>().orderBy('name').get()

// Descending
Model.query<User>().orderByDesc('created_at').get()

// Multiple columns
Model.query<User>()
    .orderBy('role')
    .orderByDesc('name')
    .get()

// Shortcuts for timestamps
Model.query<User>().latest().get()   // created_at DESC
Model.query<User>().oldest().get()   // created_at ASC

Model.query<User>().latest('updated_at').get()  // Custom column
```

## Pagination

```dart
// Limit
Model.query<User>().limit(10).get()
Model.query<User>().take(10).get()   // Alias

// Offset
Model.query<User>().offset(20).get()
Model.query<User>().skip(20).get()   // Alias

// Paginate (page 3, 10 per page)
final page = 3;
final perPage = 10;
Model.query<User>()
    .orderByDesc('created_at')
    .skip((page - 1) * perPage)
    .take(perPage)
    .get()
```

## Selecting Columns

```dart
// Select specific columns
Model.query<User>()
    .select(['id', 'name', 'email'])
    .get()

// Distinct
Model.query<User>()
    .select(['role'])
    .distinct()
    .get()
```

## Aggregates

```dart
// Count
final count = await Model.query<User>().count();
final activeCount = await Model.where<User>('is_active', 1).count();

// Sum
final total = await Model.query<Order>().sum('amount');

// Average
final avgAge = await Model.query<User>().avg('age');

// Max / Min
final maxPrice = await Model.query<Product>().max('price');
final minPrice = await Model.query<Product>().min('price');
```

## Existence Checks

```dart
// Check if any records exist
if (await Model.where<User>('email', email).exists()) {
  throw Exception('Email already taken');
}

// Check if no records exist
if (await Model.where<User>('role', 'admin').doesntExist()) {
  // Create first admin
}
```

## Retrieving Results

```dart
// Get all matching records
final users = await Model.query<User>().where('is_active', 1).get();

// Get first record or null
final user = await Model.query<User>().where('email', email).first();

// Get first record or throw
final user = await Model.query<User>().where('email', email).firstOrFail();

// Find by ID
final user = await Model.query<User>().find(1);
final user = await Model.query<User>().findOrFail(1);
```

## Pluck

Get a single column as a list:

```dart
final emails = await Model.query<User>()
    .where('is_active', 1)
    .pluck('email');
// ['john@example.com', 'jane@example.com', ...]

final ids = await Model.query<User>()
    .where('role', 'admin')
    .pluck('id');
// [1, 5, 12, ...]
```

## Bulk Updates

```dart
// Update all matching records
final affected = await Model.query<User>()
    .where('last_login', DateTime(2023), '<')
    .update({'is_active': 0});

print('Deactivated $affected users');
```

## Bulk Deletes

```dart
// Delete all matching records
final deleted = await Model.query<User>()
    .where('is_active', 0)
    .where('created_at', DateTime(2020), '<')
    .delete();

print('Deleted $deleted inactive users');
```

## Increment / Decrement

```dart
// Increment a column
await Model.query<Post>().where('id', postId).increment('views');
await Model.query<Post>().where('id', postId).increment('likes', 5);

// Decrement a column
await Model.query<Product>().where('id', productId).decrement('stock');
await Model.query<Product>().where('id', productId).decrement('stock', 10);
```

## Joins

```dart
Model.query<Post>()
    .join('users', 'posts.user_id', '=', 'users.id')
    .select(['posts.*', 'users.name as author_name'])
    .get()

Model.query<Post>()
    .leftJoin('comments', 'posts.id', '=', 'comments.post_id')
    .get()
```

## Group By / Having

```dart
Model.query<Order>()
    .select(['user_id', 'SUM(amount) as total'])
    .groupBy('user_id')
    .having('total > 1000')
    .get()
```

## Debugging

Get the raw SQL:

```dart
final query = Model.query<User>()
    .where('is_active', 1)
    .orderByDesc('created_at')
    .limit(10);

print(query.toSql());
// SELECT * FROM "users" WHERE "is_active" = ? ORDER BY created_at DESC LIMIT 10
```
