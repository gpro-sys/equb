import 'package:equb/data/app_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('seeds default SMS templates in Tigrinya', () async {
    final AppDatabase database = await AppDatabase.open(
      path: inMemoryDatabasePath,
      factory: databaseFactoryFfi,
    );
    addTearDown(database.close);

    final List<Map<String, Object?>> rows = await database.db.query(
      'sms_templates',
      orderBy: 'id',
    );
    expect(rows, hasLength(3));
    for (final Map<String, Object?> row in rows) {
      expect(row['body'], contains('ብር'));
      expect(row['body'], isNot(contains('ETB')));
    }
    final Map<String, Object?> reminder = rows.firstWhere(
      (Map<String, Object?> row) => row['kind'] == 'reminder',
    );
    expect(reminder['body'], contains('ክፍሊት ኣባልነት'));
  });
}
