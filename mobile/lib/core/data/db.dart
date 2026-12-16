// Local SQLite store. The file lives in the app's private storage; there is no server
// and no sync (decision D18). Android backups are switched off in the manifest.
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'models.dart';

class Db {
  Db._(this._db);
  final Database _db;

  static Future<Db> open() async {
    final path = p.join(await getDatabasesPath(), 'hemosight.db');
    final db = await openDatabase(
      path,
      version: 2,
      // v2 (decision D25): child name, home details, caregiver phone, health centre, risk signs.
      onUpgrade: (db, from, _) async {
        if (from < 2) {
          for (final c in const ['child_name', 'isibo', 'location', 'caregiver_phone', 'health_centre', 'risks']) {
            await db.execute('ALTER TABLE screenings ADD COLUMN $c TEXT');
          }
        }
      },
      onCreate: (db, _) async {
        await db.execute('''
        CREATE TABLE screenings (
          id TEXT PRIMARY KEY,
          created_at INTEGER NOT NULL,
          child_code TEXT,
          child_name TEXT,
          isibo TEXT,
          location TEXT,
          caregiver_phone TEXT,
          health_centre TEXT,
          risks TEXT,
          age_months INTEGER NOT NULL CHECK (age_months BETWEEN 6 AND 59),
          sex TEXT NOT NULL CHECK (sex IN ('F', 'M')),
          village TEXT NOT NULL,
          label TEXT NOT NULL,
          probability REAL NOT NULL,
          threshold REAL NOT NULL,
          model_version TEXT NOT NULL,
          retakes INTEGER NOT NULL DEFAULT 0,
          referral_status TEXT NOT NULL,
          hb_g_dl REAL,
          outcome_at INTEGER
        )''');
        await db.execute('CREATE INDEX idx_screenings_created ON screenings (created_at)');
        await db.execute('CREATE INDEX idx_screenings_code ON screenings (child_code)');
        await db.execute('''
        CREATE TABLE quality_events (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          created_at INTEGER NOT NULL,
          problems TEXT NOT NULL
        )''');
      },
    );
    return Db._(db);
  }

  Future<void> insert(Screening s) => _db.insert('screenings', s.toMap());

  Future<void> recordOutcome(String id, {double? hb, required String status}) => _db.update(
    'screenings',
    {'hb_g_dl': hb, 'referral_status': status, 'outcome_at': DateTime.now().millisecondsSinceEpoch},
    where: 'id = ?',
    whereArgs: [id],
  );

  Future<void> addQualityEvent(List<String> problems) =>
      _db.insert('quality_events', {'created_at': DateTime.now().millisecondsSinceEpoch, 'problems': problems.join(',')});

  Future<List<Screening>> screenings({DateTime? from, DateTime? to}) async {
    final where = <String>[], args = <Object>[];
    if (from != null) {
      where.add('created_at >= ?');
      args.add(from.millisecondsSinceEpoch);
    }
    if (to != null) {
      where.add('created_at < ?');
      args.add(to.millisecondsSinceEpoch);
    }
    final rows = await _db.query('screenings', where: where.isEmpty ? null : where.join(' AND '), whereArgs: args, orderBy: 'created_at DESC');
    return rows.map(Screening.fromMap).toList();
  }

  Future<List<QualityEvent>> qualityEvents({DateTime? from, DateTime? to}) async {
    final where = <String>[], args = <Object>[];
    if (from != null) {
      where.add('created_at >= ?');
      args.add(from.millisecondsSinceEpoch);
    }
    if (to != null) {
      where.add('created_at < ?');
      args.add(to.millisecondsSinceEpoch);
    }
    final rows = await _db.query('quality_events', where: where.isEmpty ? null : where.join(' AND '), whereArgs: args);
    return rows.map((r) => QualityEvent(DateTime.fromMillisecondsSinceEpoch(r['created_at'] as int), (r['problems'] as String).split(','))).toList();
  }

  Future<void> deleteAll() async {
    await _db.delete('screenings');
    await _db.delete('quality_events');
  }
}
