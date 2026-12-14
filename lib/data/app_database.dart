/// SQLite schema and connection handling for the offline Equb ledger.
library;

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  const AppDatabase(this.db);

  final Database db;

  static const int schemaVersion = 2;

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
        onUpgrade: upgradeSchema,
      ),
    );
    return AppDatabase(db);
  }

  /// v1 -> v2: payouts gain a settled flag (older payouts were always treated
  /// as paid) and template languages collapse to one set.
  static Future<void> upgradeSchema(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await db.execute(
        'ALTER TABLE payouts ADD COLUMN paid INTEGER NOT NULL DEFAULT 1',
      );
      await _dedupeTemplates(db);
    }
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
        language TEXT NOT NULL DEFAULT 'en',
        body TEXT NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE sms_log (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        member_id INTEGER,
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
    const List<Map<String, String>> seeds = <Map<String, String>>[
      <String, String>{
        'name': 'Payment receipt',
        'kind': 'receipt',
        'body':
            'Hello {name}, your {amount} ETB payment for {equb_name} cycle {cycle} has been recorded. Thank you.',
      },
      <String, String>{
        'name': 'Payment reminder',
        'kind': 'reminder',
        'body':
            'Reminder: {name}, your {amount} ETB contribution for {equb_name} cycle {cycle} is due on {due_date}. Please pay on time.',
      },
      <String, String>{
        'name': 'Winner notice',
        'kind': 'winner',
        'body':
            'Congratulations {name}! You won {equb_name} cycle {cycle} with a payout of {amount} ETB.',
      },
    ];
    for (final Map<String, String> seed in seeds) {
      await db.insert('sms_templates', <String, Object?>{
        'name': seed['name'],
        'kind': seed['kind'],
        'language': 'en',
        'body': seed['body'],
        'updated_at': now,
      });
    }
  }

  /// Collapses every template to one row per (kind, name), preferring the
  /// English copy when an older database contains several languages.
  static Future<void> _dedupeTemplates(Database db) async {
    await db.execute('''
      DELETE FROM sms_templates
      WHERE language <> 'en'
        AND EXISTS (
          SELECT 1 FROM sms_templates e
          WHERE e.kind = sms_templates.kind
            AND e.name = sms_templates.name
            AND e.language = 'en'
        )
    ''');
    await db.execute('''
      DELETE FROM sms_templates
      WHERE id NOT IN (
        SELECT MIN(id) FROM sms_templates GROUP BY kind, name
      )
    ''');
  }
}
