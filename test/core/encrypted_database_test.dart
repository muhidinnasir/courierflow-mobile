import 'dart:convert';
import 'dart:io';

import 'package:courierflow_mobile/core/database/encrypted_database.dart';
import 'package:courierflow_mobile/core/storage/secure_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  late Directory directory;
  late String path;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('courierflow');
    path = '${directory.path}/test.sqlite';
  });
  tearDown(() => directory.deleteSync(recursive: true));

  test('creates a random 256-bit key once and then reuses it', () async {
    final store = MemorySecureStore();
    final key = await databaseKey(store);
    expect(key, matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(await databaseKey(store), key);
    expect(await databaseKey(MemorySecureStore()), isNot(key));
  });

  test('nothing readable reaches the disk', () async {
    final key = await databaseKey(MemorySecureStore());
    final database = sqlite3.open(path);
    applyDatabaseKey(database, key);
    database
      ..execute('CREATE TABLE people (name TEXT)')
      ..execute("INSERT INTO people VALUES ('Sample Recipient')")
      ..close();

    final bytes = latin1.decode(File(path).readAsBytesSync());
    expect(bytes, isNot(contains('SQLite format 3')));
    expect(bytes, isNot(contains('Sample Recipient')));

    final reopened = sqlite3.open(path);
    applyDatabaseKey(reopened, key);
    expect(
      reopened.select('SELECT name FROM people').single['name'],
      'Sample Recipient',
    );
    reopened.close();
  });

  test('the wrong key is refused', () async {
    final database = sqlite3.open(path);
    applyDatabaseKey(database, await databaseKey(MemorySecureStore()));
    database
      ..execute('CREATE TABLE people (name TEXT)')
      ..close();

    final other = sqlite3.open(path);
    final wrongKey = await databaseKey(MemorySecureStore());
    expect(
      () => applyDatabaseKey(other, wrongKey),
      throwsA(isA<SqliteException>()),
    );
    other.close();
  });

  test('a database without its key is removed, and only then', () async {
    final store = MemorySecureStore();
    final file = File(path)..writeAsStringSync('unreadable');

    await deleteOrphanedDatabase(store, file);
    expect(file.existsSync(), isFalse);

    await databaseKey(store);
    file.writeAsStringSync('readable');
    await deleteOrphanedDatabase(store, file);
    expect(file.existsSync(), isTrue);
  });
}
