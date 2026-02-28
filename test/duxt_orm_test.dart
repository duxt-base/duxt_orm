import 'package:duxt_orm/duxt_orm.dart';
import 'package:test/test.dart';

class TestUser extends Entity {
  int? _id;
  String? email;
  String? name;

  TestUser({int? id, this.email, this.name}) : _id = id;

  @override
  dynamic get id => _id;

  @override
  set id(dynamic value) => _id = value as int?;

  @override
  Map<String, dynamic> toMap() => {
        'email': email,
        'name': name,
      };

  factory TestUser.fromRow(Map<String, dynamic> row) => TestUser(
        id: row['id'] as int?,
        email: row['email'] as String?,
        name: row['name'] as String?,
      );

  static void register() {
    Entity.registerModel<TestUser>(
      TestUser.fromRow,
      schema: {
        'id': Column.integer().primaryKey().autoIncrement(),
        'email': Column.string(255).unique().notNull(),
        'name': Column.string(100).notNull(),
      },
    );
  }
}

class TestSession extends Entity {
  int? _id;
  String? token;

  TestSession({int? id, this.token}) : _id = id;

  @override
  dynamic get id => _id;

  @override
  set id(dynamic value) => _id = value as int?;

  @override
  Map<String, dynamic> toMap() => {'token': token};

  factory TestSession.fromRow(Map<String, dynamic> row) => TestSession(
        id: row['id'] as int?,
        token: row['token'] as String?,
      );

  static void register() {
    Entity.registerModel<TestSession>(
      TestSession.fromRow,
      schema: {
        'id': Column.integer().primaryKey().autoIncrement(),
        'token': Column.string(255).notNull(),
      },
      timestamps: false,
    );
  }
}

class TestAuditLog extends Entity {
  int? _id;
  String? action;

  TestAuditLog({int? id, this.action}) : _id = id;

  @override
  dynamic get id => _id;

  @override
  set id(dynamic value) => _id = value as int?;

  @override
  Map<String, dynamic> toMap() => {'action': action};

  factory TestAuditLog.fromRow(Map<String, dynamic> row) => TestAuditLog(
        id: row['id'] as int?,
        action: row['action'] as String?,
      );

  static void register() {
    Entity.registerModel<TestAuditLog>(
      TestAuditLog.fromRow,
      schema: {
        'id': Column.integer().primaryKey().autoIncrement(),
        'action': Column.string(255).notNull(),
      },
      updatedAt: false,
    );
  }
}

void main() {
  group('Schema', () {
    test('Column.integer() creates integer column', () {
      final column = Column.integer();
      expect(column.type, equals('INTEGER'));
    });

    test('Column.string() creates string column with length', () {
      final column = Column.string(255);
      expect(column.type, equals('VARCHAR'));
      expect(column.length, equals(255));
    });

    test('Column modifiers work correctly', () {
      final column = Column.integer().primaryKey().autoIncrement().notNull();
      expect(column.isPrimaryKey, isTrue);
      expect(column.isAutoIncrement, isTrue);
      expect(column.isNullable, isFalse);
    });

    test('Column.boolean() with default value', () {
      final column = Column.boolean().defaultValue(true);
      expect(column.type, equals('BOOLEAN'));
    });

    test('Column.dateTime() is nullable by default', () {
      final column = Column.dateTime();
      expect(column.type, equals('TIMESTAMP'));
      expect(column.isNullable, isTrue);
    });

    test('Column.references() creates foreign key column', () {
      final column = Column.integer().references('users');
      expect(column.type, equals('INTEGER'));
    });

    test('autoIncrement uses AUTOINCREMENT only for sqlite', () {
      final column = Column.integer().primaryKey().autoIncrement();
      final sqliteSql = column.toSql('id', 'sqlite');
      final mysqlSql = column.toSql('id', 'mysql');
      final postgresSql = column.toSql('id', 'postgres');

      expect(sqliteSql, contains('AUTOINCREMENT'));
      expect(mysqlSql, isNot(contains('AUTOINCREMENT')));
      expect(postgresSql, isNot(contains('AUTOINCREMENT')));
    });
  });

  group('Model registration', () {
    test('registers model with schema', () {
      TestUser.register();
      // Model should be registered without throwing
      expect(true, isTrue);
    });
  });

  group('Timestamps', () {
    test('timestamps enabled by default', () {
      TestUser.register();
      final user = TestUser(email: 'a@b.com', name: 'A');
      expect(user.timestamps, isTrue);
      expect(user.updatedAt, isTrue);
    });

    test('timestamps: false disables both created_at and updated_at', () {
      TestSession.register();
      final session = TestSession(token: 'abc');
      expect(session.timestamps, isFalse);
      expect(session.updatedAt, isFalse);
    });

    test('updatedAt: false disables only updated_at, keeps created_at', () {
      TestAuditLog.register();
      final log = TestAuditLog(action: 'login');
      expect(log.timestamps, isTrue);
      expect(log.updatedAt, isFalse);
    });
  });

  group('Entity', () {
    test('toMap returns correct map', () {
      final user = TestUser(email: 'test@example.com', name: 'Test');
      final map = user.toMap();
      expect(map['email'], equals('test@example.com'));
      expect(map['name'], equals('Test'));
    });

    test('fromRow creates model from map', () {
      final row = {'id': 1, 'email': 'test@example.com', 'name': 'Test'};
      final user = TestUser.fromRow(row);
      expect(user.id, equals(1));
      expect(user.email, equals('test@example.com'));
      expect(user.name, equals('Test'));
    });
  });
}
