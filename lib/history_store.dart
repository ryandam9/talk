import 'dart:convert';
import 'dart:io' show Platform;

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
// ignore: unnecessary_import
import 'package:sqflite/sqflite.dart'; // registers Android's default factory
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'models.dart';
import 'pricing.dart';

/// SQLite-backed persistence for finished sessions (the History page).
///
/// Uses the native `sqflite` plugin on Android and the FFI backend on
/// Linux/desktop. All methods are defensive: if the database can't be opened
/// (e.g. in unit tests with no platform channels) they degrade to no-ops.
class HistoryStore {
  Database? _db;
  bool _initFailed = false;

  static const _table = 'sessions';

  /// Opens the database. [factory] and [dbPath] are injectable for tests; in
  /// production they are derived from the platform and app support directory.
  Future<void> init({DatabaseFactory? factory, String? dbPath}) async {
    if (_db != null || _initFailed) return;
    try {
      DatabaseFactory dbFactory;
      String path;
      if (factory != null) {
        dbFactory = factory;
        path = dbPath ?? inMemoryDatabasePath;
      } else {
        // Desktop platforms need the FFI implementation registered.
        if (Platform.isLinux || Platform.isWindows || Platform.isMacOS) {
          sqfliteFfiInit();
          databaseFactory = databaseFactoryFfi;
        }
        dbFactory = databaseFactory;
        final dir = await getApplicationSupportDirectory();
        path = p.join(dir.path, 'talk_history.db');
      }
      _db = await dbFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 2,
          onCreate: (db, version) async {
            await db.execute('''
              CREATE TABLE $_table(
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                started_at TEXT NOT NULL,
                duration_ms INTEGER NOT NULL,
                status TEXT NOT NULL,
                model TEXT NOT NULL,
                voice TEXT NOT NULL,
                audio_in INTEGER NOT NULL,
                text_in INTEGER NOT NULL,
                cached_in INTEGER NOT NULL,
                audio_out INTEGER NOT NULL,
                text_out INTEGER NOT NULL,
                input_cost REAL NOT NULL,
                output_cost REAL NOT NULL,
                total_cost REAL NOT NULL,
                transcript TEXT NOT NULL DEFAULT '[]'
              )''');
            await db.execute(
              'CREATE INDEX idx_started_at ON $_table(started_at DESC)',
            );
          },
          onUpgrade: (db, oldVersion, newVersion) async {
            if (oldVersion < 2) {
              await db.execute(
                "ALTER TABLE $_table ADD COLUMN transcript TEXT NOT NULL "
                "DEFAULT '[]'",
              );
            }
          },
        ),
      );
    } catch (_) {
      _initFailed = true;
    }
  }

  bool get isReady => _db != null;

  Future<void> insert(SessionRecord r) async {
    final db = _db;
    if (db == null) return;
    try {
      await db.insert(_table, _toRow(r));
    } catch (_) {
      // Ignore write failures rather than disrupt the session teardown.
    }
  }

  Future<List<SessionRecord>> all({int limit = 500}) async {
    final db = _db;
    if (db == null) return [];
    try {
      final rows = await db.query(
        _table,
        orderBy: 'started_at DESC',
        limit: limit,
      );
      return rows.map(_fromRow).toList();
    } catch (_) {
      return [];
    }
  }

  Future<int> count() async {
    final db = _db;
    if (db == null) return 0;
    try {
      final r = await db.rawQuery('SELECT COUNT(*) AS c FROM $_table');
      return (r.first['c'] as int?) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  Future<void> clear() async {
    await _db?.delete(_table);
  }

  Map<String, Object?> _toRow(SessionRecord r) => {
    'started_at': r.startedAt.toIso8601String(),
    'duration_ms': r.duration.inMilliseconds,
    'status': r.status.name,
    'model': r.model,
    'voice': r.voice,
    'audio_in': r.stats.audioInputTokens,
    'text_in': r.stats.textInputTokens,
    'cached_in': r.stats.cachedInputTokens,
    'audio_out': r.stats.audioOutputTokens,
    'text_out': r.stats.textOutputTokens,
    'input_cost': r.costs.inputCost,
    'output_cost': r.costs.outputCost,
    'total_cost': r.costs.totalCost,
    'transcript': jsonEncode(r.transcript.map((e) => e.toJson()).toList()),
  };

  SessionRecord _fromRow(Map<String, Object?> m) {
    int i(String k) => (m[k] as num?)?.toInt() ?? 0;
    double d(String k) => (m[k] as num?)?.toDouble() ?? 0;
    return SessionRecord(
      startedAt:
          DateTime.tryParse(m['started_at'] as String? ?? '') ?? DateTime.now(),
      duration: Duration(milliseconds: i('duration_ms')),
      status: SessionStatus.values.firstWhere(
        (s) => s.name == m['status'],
        orElse: () => SessionStatus.completed,
      ),
      model: m['model'] as String? ?? 'gpt-realtime-2',
      voice: m['voice'] as String? ?? 'ash',
      stats: TokenStats(
        audioInputTokens: i('audio_in'),
        textInputTokens: i('text_in'),
        cachedInputTokens: i('cached_in'),
        audioOutputTokens: i('audio_out'),
        textOutputTokens: i('text_out'),
      ),
      costs: Costs(
        inputCost: d('input_cost'),
        outputCost: d('output_cost'),
        totalCost: d('total_cost'),
      ),
      transcript: _decodeTranscript(m['transcript']),
    );
  }

  List<TranscriptEntry> _decodeTranscript(Object? raw) {
    if (raw is! String || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => TranscriptEntry.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }
}
