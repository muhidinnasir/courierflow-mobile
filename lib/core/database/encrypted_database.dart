import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/common.dart';

import '../storage/secure_store.dart';

const _keyName = 'database_key';
const _databaseName = 'courierflow';

/// Opens the on-device database, encrypted with a key that only the platform
/// key store holds. Shipments carry recipient names and phone numbers.
QueryExecutor openEncryptedDatabase(SecureStore store) =>
    LazyDatabase(() async {
      final directory = await getApplicationSupportDirectory();
      final file = File('${directory.path}/$_databaseName.sqlite');
      await deleteOrphanedDatabase(store, file);
      final key = await databaseKey(store);
      return driftDatabase(
        name: _databaseName,
        native: DriftNativeOptions(
          databaseDirectory: () async => directory,
          setup: (database) => applyDatabaseKey(database, key),
        ),
      );
    });

/// Removes a database whose key is gone, for example after the platform reset
/// its key store. Nobody can read it any more, and it would stop the app from
/// starting.
Future<void> deleteOrphanedDatabase(SecureStore store, File file) async {
  if (await store.read(_keyName) != null) return;
  for (final suffix in ['', '-wal', '-shm', '-journal']) {
    final part = File('${file.path}$suffix');
    if (part.existsSync()) await part.delete();
  }
}

/// Returns the 256-bit database key, creating it on first use.
Future<String> databaseKey(SecureStore store) async {
  final existing = await store.read(_keyName);
  if (existing != null) return existing;
  final random = Random.secure();
  final key = [
    for (var i = 0; i < 32; i++)
      random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();
  await store.write(_keyName, key);
  return key;
}

/// Unlocks [database], and fails now rather than on the first query if the key
/// is wrong or this SQLite build has no encryption.
void applyDatabaseKey(CommonDatabase database, String key) {
  if (database.select('PRAGMA cipher').isEmpty) {
    throw StateError('This SQLite build does not support encryption.');
  }
  database
    ..execute("PRAGMA key = 'raw:$key'")
    ..select('SELECT count(*) FROM sqlite_master');
}
