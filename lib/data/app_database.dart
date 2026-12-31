/// SQLite schema and connection handling for the offline Equb ledger.
library;

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  const AppDatabase(this.db);

  final Database db;

  static const int schemaVersion = 1;

  /// Default SMS templates ship in Tigrinya.
  static const List<Map<String, String>>
  _defaultTemplates = <Map<String, String>>[
    <String, String>{
      'name': 'Payment receipt',
      'kind': 'receipt',
      'body':
          'ሰላም {name}፣ ክፍሊት {amount} ብር ን{equb_name} ዙር {cycle} ተመዝጊቡ። የቐንየለይ።',
    },
    <String, String>{
      'name': 'Payment reminder',
      'kind': 'reminder',
      'body':
          'መዘኻኸሪ፦ {name}፣ ክፍሊት ኣባልነት {amount} ብር ን{equb_name} ዙር {cycle} ኣብ {due_date} ክኽፈል ኣለዎ። ብግዜኡ ክትከፍሉ ተስፋ ንገብር።',
    },
    <String, String>{
      'name': 'Winner notice',
      'kind': 'winner',
      'body':
          'እንቋዕ ሓጎሰኩም {name}! ኣብ {equb_name} ዙር {cycle} ብዕጫ ተዓዊትኩም፣ ክፍሊት {amount} ብር ትቕበሉ።',
    },
  ];

  /// Opens the app database, creating tables and default SMS templates.
  static Future<AppDatabase> open({
    String? path,
    DatabaseFactory? factory,
  }) async {
    final DatabaseFactory dbFactory = factory ?? databaseFactory;
    final String dbPath =
        path ?? p.join(await dbFactory.getDatabasesPath(), 'equb.db');
    final Database db = await dbFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onConfigure: (Database db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: createSchema,
      ),
    );
    return AppDatabase(db);
  }

  Future<void> close() => db.close();

  static Future<void> createSchema(Database db, int version) async {
    await db.execute('''
      CREATE TABLE members (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        full_name TEXT NOT NULL,
        phone TEXT NOT NULL,
        note TEXT,
        archived INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute('CREATE UNIQUE INDEX idx_members_phone ON members(phone)');

    await db.execute('''
      CREATE TABLE equb_groups (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        amount_cents INTEGER NOT NULL,
        frequency TEXT NOT NULL,
        start_date INTEGER NOT NULL,
        total_cycles INTEGER NOT NULL,
        status TEXT NOT NULL DEFAULT 'active',
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE equb_members (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        equb_id INTEGER NOT NULL REFERENCES equb_groups(id) ON DELETE CASCADE,
        member_id INTEGER NOT NULL REFERENCES members(id),
        share REAL NOT NULL,
        pair_id INTEGER,
        won_units INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        UNIQUE(equb_id, member_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE cycles (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        equb_id INTEGER NOT NULL REFERENCES equb_groups(id) ON DELETE CASCADE,
        cycle_number INTEGER NOT NULL,
        due_date INTEGER NOT NULL,
        status TEXT NOT NULL DEFAULT 'open',
        drawn_at INTEGER,
        UNIQUE(equb_id, cycle_number)
      )
    ''');

    await db.execute('''
      CREATE TABLE contributions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        equb_id INTEGER NOT NULL,
        equb_member_id INTEGER NOT NULL REFERENCES equb_members(id) ON DELETE CASCADE,
        cycle_number INTEGER NOT NULL,
        amount_cents INTEGER NOT NULL,
        paid_at INTEGER NOT NULL,
        status TEXT NOT NULL DEFAULT 'paid',
        note TEXT,
        UNIQUE(equb_member_id, cycle_number)
      )
    ''');

    await db.execute('''
      CREATE TABLE payouts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        equb_id INTEGER NOT NULL,
        equb_member_id INTEGER NOT NULL REFERENCES equb_members(id) ON DELETE CASCADE,
        cycle_number INTEGER NOT NULL,
        amount_cents INTEGER NOT NULL,
        paid_at INTEGER NOT NULL,
        method TEXT NOT NULL DEFAULT 'random',
        note TEXT,
        paid INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE sms_templates (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        kind TEXT NOT NULL,
        body TEXT NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE sms_log (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        member_id INTEGER,
        equb_id INTEGER,
        equb_name TEXT,
        phone TEXT NOT NULL,
        body TEXT NOT NULL,
        kind TEXT NOT NULL,
        status TEXT NOT NULL,
        error TEXT,
        created_at INTEGER NOT NULL
      )
    ''');

    await _seedTemplates(db);
  }

  static Future<void> _seedTemplates(Database db) async {
    final int now = DateTime.now().millisecondsSinceEpoch;
    for (final Map<String, String> seed in _defaultTemplates) {
      await db.insert('sms_templates', <String, Object?>{
        'name': seed['name'],
        'kind': seed['kind'],
        'body': seed['body'],
        'updated_at': now,
      });
    }
  }
}
