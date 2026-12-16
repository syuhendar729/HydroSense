import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/models.dart';

/// Mengelola penyimpanan riwayat minum di SQLite (`hydrosense.db`).
class DrinkDatabaseService {
  static const _dbName = 'hydrosense.db';
  static const _table = 'drink_history';

  Database? _db;
  Future<Database>? _opening;

  Future<Database> _open() {
    if (_db != null) return Future.value(_db!);
    return _opening ??= _initDb();
  }

  Future<Database> _initDb() async {
    final dbPath = p.join(await getDatabasesPath(), _dbName);
    _db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE $_table (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            time_ms INTEGER NOT NULL,
            ml REAL NOT NULL
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_${_table}_time ON $_table (time_ms)',
        );
      },
    );
    return _db!;
  }

  /// Menghapus catatan di luar batas retensi lalu memuat riwayat terbaru.
  Future<List<DrinkEntry>> getRecentHistory(DateTime cutoff) async {
    final db = await _open();
    final cutoffMs = cutoff.millisecondsSinceEpoch;
    await db.delete(_table, where: 'time_ms <= ?', whereArgs: [cutoffMs]);
    final rows = await db.query(
      _table,
      where: 'time_ms > ?',
      whereArgs: [cutoffMs],
      orderBy: 'time_ms ASC',
    );
    return rows
        .map(
          (r) => DrinkEntry(
            DateTime.fromMillisecondsSinceEpoch(r['time_ms'] as int),
            (r['ml'] as num).toDouble(),
          ),
        )
        .toList();
  }

  Future<void> insert(DrinkEntry entry) async {
    final db = await _open();
    await db.insert(_table, {
      'time_ms': entry.time.millisecondsSinceEpoch,
      'ml': entry.ml,
    });
  }

  Future<void> clearAll() async {
    final db = await _open();
    await db.delete(_table);
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
    _opening = null;
  }
}
