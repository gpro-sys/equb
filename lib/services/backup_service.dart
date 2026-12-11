/// Versioned JSON backup and restore for the local ledger.
library;

import 'dart:convert';

import 'package:sqflite/sqflite.dart';

class BackupException implements Exception {
  const BackupException(this.message);

  final String message;

  @override
  String toString() => message;
}

class BackupService {
  const BackupService._();

  static const String appMarker = 'equb-ledger';
  static const int backupVersion = 1;

  /// Insert order is parent-first; delete order is the reverse.
  static const List<String> tables = <String>[
    'members',
    'equb_groups',
    'equb_members',
    'cycles',
    'contributions',
    'payouts',
    'sms_templates',
    'sms_log',
  ];

  static Future<String> buildJson(Database db) async {
    final Map<String, Object?> payload = <String, Object?>{
      'app': appMarker,
      'version': backupVersion,
      'exported_at': DateTime.now().toIso8601String(),
      'tables': <String, Object?>{
        for (final String table in tables) table: await db.query(table),
      },
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Replaces the whole local ledger with [rawJson].
  ///
  /// The operation runs in one transaction, so a malformed file leaves the
  /// existing data untouched.
  static Future<void> restore(Database db, String rawJson) async {
    final Object? decoded;
    try {
      decoded = jsonDecode(rawJson);
    } on FormatException {
      throw const BackupException('That file is not valid JSON.');
    }
    if (decoded is! Map<String, Object?>) {
      throw const BackupException('Unrecognised backup file.');
    }
    if (decoded['app'] != appMarker) {
      throw const BackupException('This is not an Equb Ledger backup.');
    }
    final int version = decoded['version'] as int? ?? 0;
    if (version > backupVersion) {
      throw const BackupException(
        'This backup was made by a newer version of Equb.',
      );
    }
    final Object? tableData = decoded['tables'];
    if (tableData is! Map<String, Object?>) {
      throw const BackupException('Backup is missing its data tables.');
    }

    // Validate every table before touching existing data.
    final Map<String, List<Map<String, Object?>>> rows =
        <String, List<Map<String, Object?>>>{};
    for (final String table in tables) {
      final Object? value = tableData[table];
      if (value == null) {
        rows[table] = <Map<String, Object?>>[];
        continue;
      }
      if (value is! List<Object?>) {
        throw BackupException('Backup table "$table" is malformed.');
      }
      final List<Map<String, Object?>> parsed = <Map<String, Object?>>[];
      for (final Object? row in value) {
        if (row is! Map<String, Object?>) {
          throw BackupException('Backup table "$table" has a bad row.');
        }
        parsed.add(row);
      }
      rows[table] = parsed;
    }

    await db.transaction((Transaction txn) async {
      for (final String table in tables.reversed) {
        await txn.delete(table);
      }
      for (final String table in tables) {
        for (final Map<String, Object?> row in rows[table]!) {
          await txn.insert(table, row);
        }
      }
    });
  }
}
