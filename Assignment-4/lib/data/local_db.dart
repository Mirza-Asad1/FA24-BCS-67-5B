import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/student.dart';

class LocalDb {
  LocalDb._();
  static final LocalDb instance = LocalDb._();
  Database? _db;

  Future<Database> get database async => _db ??= await _open();

  Future<Database> _open() async {
    final path = join(await getDatabasesPath(), 'students.db');
    return openDatabase(
      path,
      version: 2,
      onCreate: (db, _) async {
        await db.execute('''
        CREATE TABLE students(
          id TEXT PRIMARY KEY, name TEXT NOT NULL, roll_no TEXT NOT NULL, reg_no TEXT NOT NULL,
          phone TEXT NOT NULL, email TEXT, department TEXT NOT NULL, semester INTEGER NOT NULL,
          address TEXT, created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL,
          sync_status TEXT NOT NULL, is_deleted INTEGER NOT NULL DEFAULT 0, last_error TEXT,
          gender TEXT, photo_bytes BLOB, photo_mime_type TEXT, photo_path TEXT,
          photo_needs_upload INTEGER NOT NULL DEFAULT 0, photo_delete_path TEXT)''');
        await db.execute(
            'CREATE UNIQUE INDEX ux_roll ON students(roll_no) WHERE is_deleted = 0');
        await db.execute(
            'CREATE UNIQUE INDEX ux_reg ON students(reg_no) WHERE is_deleted = 0');
        await db.execute('CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT)');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE students ADD COLUMN gender TEXT');
          await db.execute('ALTER TABLE students ADD COLUMN photo_bytes BLOB');
          await db
              .execute('ALTER TABLE students ADD COLUMN photo_mime_type TEXT');
          await db.execute('ALTER TABLE students ADD COLUMN photo_path TEXT');
          await db.execute(
              'ALTER TABLE students ADD COLUMN photo_needs_upload INTEGER NOT NULL DEFAULT 0');
          await db.execute(
              'ALTER TABLE students ADD COLUMN photo_delete_path TEXT');
        }
      },
    );
  }

  // ---------- UI queries ----------
  Future<List<Student>> getAll() async {
    final db = await database;
    final rows = await db.query('students',
        where: 'is_deleted = 0', orderBy: 'name COLLATE NOCASE');
    return rows.map(Student.fromLocal).toList();
  }

  Future<bool> exists(String column, String value, {String? excludeId}) async {
    final db = await database;
    final rows = await db.query('students',
        where: 'is_deleted = 0 AND $column = ? AND id != ?',
        whereArgs: [value, excludeId ?? ''],
        limit: 1);
    return rows.isNotEmpty;
  }

  // ---------- user writes (always marked pending) ----------
  Future<void> save(Student s) async {
    final db = await database;
    await db.insert('students', s.toLocal(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> softDelete(String id) async {
    final db = await database;
    await db.update(
        'students',
        {
          'is_deleted': 1,
          'sync_status': 'pending',
          'last_error': null,
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        },
        where: 'id = ?',
        whereArgs: [id]);
  }

  // ---------- sync helpers ----------
  /// App was killed mid-sync -> anything stuck in "syncing" goes back to pending.
  Future<void> resetStuckSyncing() async {
    final db = await database;
    await db.update('students', {'sync_status': 'pending'},
        where: "sync_status = 'syncing'");
  }

  Future<List<Student>> pendingRows() async {
    final db = await database;
    final rows = await db.query('students',
        where: "sync_status IN ('pending','failed')", orderBy: 'updated_at');
    return rows.map(Student.fromLocal).toList();
  }

  Future<void> setSyncing(String id) async {
    final db = await database;
    await db.update('students', {'sync_status': 'syncing', 'last_error': null},
        where: 'id = ?', whereArgs: [id]);
  }

  Future<void> markPhotoUploaded(
      String id, int updatedAt, String path, String mimeType) async {
    final db = await database;
    await db.update(
      'students',
      {
        'photo_path': path,
        'photo_mime_type': mimeType,
        'photo_needs_upload': 0,
      },
      where: 'id = ? AND updated_at = ?',
      whereArgs: [id, updatedAt],
    );
  }

  Future<void> clearPhotoDeletePath(String id) async {
    final db = await database;
    await db.update(
      'students',
      {'photo_delete_path': null},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Only marks synced if the row was NOT edited while the upload was in flight.
  Future<void> markSynced(Student s) async {
    final db = await database;
    if (s.isDeleted) {
      await db.delete('students',
          where: 'id = ? AND updated_at = ?', whereArgs: [s.id, s.updatedAt]);
    } else {
      await db.update('students', {'sync_status': 'synced', 'last_error': null},
          where: 'id = ? AND updated_at = ?', whereArgs: [s.id, s.updatedAt]);
    }
  }

  Future<void> markFailed(String id, String error) async {
    final db = await database;
    await db.update('students', {'sync_status': 'failed', 'last_error': error},
        where: "id = ? AND sync_status = 'syncing'", whereArgs: [id]);
  }

  /// Merge a row downloaded from the cloud. Local unsynced changes always win.
  Future<void> applyRemote(Student remote) async {
    final db = await database;
    await db.transaction((txn) async {
      final rows =
          await txn.query('students', where: 'id = ?', whereArgs: [remote.id]);
      if (rows.isEmpty) {
        if (!remote.isDeleted) {
          await txn.insert('students', remote.toLocal(),
              conflictAlgorithm: ConflictAlgorithm.ignore);
        }
        return;
      }
      final local = Student.fromLocal(rows.first);
      if (local.syncStatus != SyncStatus.synced) {
        return;
      }
      if (remote.updatedAt <= local.updatedAt) return; // nothing newer
      if (remote.isDeleted) {
        await txn.delete('students', where: 'id = ?', whereArgs: [remote.id]);
      } else {
        await txn.update('students', remote.toLocal(),
            where: 'id = ?', whereArgs: [remote.id]);
      }
    });
  }

  Future<int> getLastPull() async {
    final db = await database;
    final r = await db.query('meta', where: "key = 'last_pull'");
    return r.isEmpty ? 0 : int.parse(r.first['value'] as String);
  }

  Future<void> setLastPull(int v) async {
    final db = await database;
    await db.insert('meta', {'key': 'last_pull', 'value': '$v'},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
