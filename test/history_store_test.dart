// Round-trip test for the SQLite-backed session history store.

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:talk/history_store.dart';
import 'package:talk/models.dart';
import 'package:talk/pricing.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('persists and reads back session records via SQLite', () async {
    final store = HistoryStore();
    await store.init(factory: databaseFactoryFfi, dbPath: inMemoryDatabasePath);
    await store.clear();
    expect(store.isReady, isTrue);
    expect(await store.count(), 0);

    final record = SessionRecord(
      startedAt: DateTime.utc(2026, 6, 14, 7, 30),
      duration: const Duration(minutes: 3, seconds: 42),
      stats: const TokenStats(
        audioInputTokens: 1200,
        textInputTokens: 300,
        cachedInputTokens: 150,
        audioOutputTokens: 800,
        textOutputTokens: 200,
      ),
      costs: const Costs(inputCost: 0.04, outputCost: 0.06, totalCost: 0.10),
      status: SessionStatus.completed,
      model: 'gpt-realtime-2',
      voice: 'coral',
      transcript: [
        TranscriptEntry(role: 'user', text: 'Hello there'),
        TranscriptEntry(role: 'assistant', text: 'Hi! How can I help?'),
      ],
    );

    await store.insert(record);
    expect(await store.count(), 1);

    final all = await store.all();
    expect(all, hasLength(1));
    final r = all.first;
    expect(r.startedAt, record.startedAt);
    expect(r.duration, record.duration);
    expect(r.status, SessionStatus.completed);
    expect(r.model, 'gpt-realtime-2');
    expect(r.voice, 'coral');
    expect(r.stats.audioInputTokens, 1200);
    expect(r.stats.cachedInputTokens, 150);
    expect(r.stats.textOutputTokens, 200);
    expect(r.costs.totalCost, closeTo(0.10, 1e-9));
    // Transcript round-trips through the new column.
    expect(r.transcript, hasLength(2));
    expect(r.transcript.first.role, 'user');
    expect(r.transcript.first.text, 'Hello there');
    expect(r.transcript.last.text, 'Hi! How can I help?');
  });

  test('orders records newest-first', () async {
    final store = HistoryStore();
    await store.init(factory: databaseFactoryFfi, dbPath: inMemoryDatabasePath);
    await store.clear();

    SessionRecord at(DateTime t) => SessionRecord(
      startedAt: t,
      duration: const Duration(seconds: 30),
      stats: const TokenStats(audioInputTokens: 1),
      costs: const Costs(),
      status: SessionStatus.completed,
      model: 'gpt-realtime',
      voice: 'ash',
    );

    await store.insert(at(DateTime.utc(2026, 1, 1)));
    await store.insert(at(DateTime.utc(2026, 6, 1)));
    await store.insert(at(DateTime.utc(2026, 3, 1)));

    final all = await store.all();
    expect(all.map((r) => r.startedAt.month).toList(), [6, 3, 1]);
  });
}
