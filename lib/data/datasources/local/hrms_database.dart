import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

/// Owns SQLite opening, schema creation, and upgrade versioning.
class HrmsDatabase {
  HrmsDatabase({this.factory, this.databasePath});

  final DatabaseFactory? factory;
  final String? databasePath;
  Future<Database>? _databaseFuture;

  Future<Database> get database => _databaseFuture ??= _open();

  Future<Database> _open() async {
    final dbFactory = factory ?? databaseFactory;
    final dbPath =
        databasePath ?? path.join(await getDatabasesPath(), 'rebs_hrms.db');
    return dbFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: (db, version) async {
          await _createSchema(db);
          await _createMockApiSchema(db);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 1) await _createSchema(db);
          if (oldVersion < 2) await _createMockApiSchema(db);
        },
      ),
    );
  }

  Future<void> close() async {
    final pending = _databaseFuture;
    _databaseFuture = null;
    if (pending != null) await (await pending).close();
  }

  Future<void> _createSchema(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE employees (
        id TEXT PRIMARY KEY NOT NULL,
        payload TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE attendance (
        date TEXT PRIMARY KEY NOT NULL,
        check_in TEXT,
        check_out TEXT,
        status TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE attendance_events (
        sequence INTEGER PRIMARY KEY AUTOINCREMENT,
        event_id TEXT NOT NULL UNIQUE,
        employee_id TEXT NOT NULL,
        type TEXT NOT NULL CHECK (type IN ('check_in', 'check_out')),
        timestamp TEXT NOT NULL,
        local_date TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        sync_status TEXT NOT NULL CHECK (sync_status IN ('pending', 'synced', 'rejected')),
        rejection_reason TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX attendance_events_pending_order
      ON attendance_events(sync_status, sequence)
    ''');
    await db.execute('''
      CREATE TABLE leave_balances (
        employee_id TEXT PRIMARY KEY NOT NULL,
        payload TEXT NOT NULL,
        cached_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE cache_metadata (
        cache_key TEXT PRIMARY KEY NOT NULL,
        cached_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE leave_requests (
        id TEXT PRIMARY KEY NOT NULL,
        employee_id TEXT NOT NULL,
        type TEXT NOT NULL CHECK (type IN ('casual', 'sick')),
        start_date TEXT NOT NULL,
        end_date TEXT NOT NULL,
        number_of_days INTEGER NOT NULL,
        reason TEXT NOT NULL,
        status TEXT NOT NULL,
        submitted_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE INDEX leave_requests_employee_dates
      ON leave_requests(employee_id, start_date, end_date)
    ''');
  }

  Future<void> _createMockApiSchema(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE mock_api_state (
        state_key TEXT PRIMARY KEY NOT NULL,
        payload TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
  }
}
