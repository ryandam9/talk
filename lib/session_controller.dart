import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'history_store.dart';
import 'models.dart';
import 'pricing.dart';
import 'realtime_session.dart';

enum StatusKind { none, info, success, error }

/// Owns every piece of session state and bridges the [RealtimeSession] into the
/// dashboard. Pages listen to this via [AnimatedBuilder]/[ListenableBuilder].
class SessionController extends ChangeNotifier {
  SessionController() {
    _load();
  }

  // ---- configuration (persisted) ----
  final tokenController = TextEditingController();
  final contextController = TextEditingController();
  final stunTurnController = TextEditingController(
    text: 'turn:global.relay.openai.com:443',
  );

  static const voices = ['ash', 'ballad', 'coral', 'sage', 'verse'];
  static const models = [
    'gpt-realtime-2',
    'gpt-realtime-1.5',
    'gpt-realtime-mini',
    'gpt-realtime',
  ];
  static const regions = [
    'US East (Virginia)',
    'US West (Oregon)',
    'EU West (Ireland)',
    'Asia Pacific (Tokyo)',
  ];

  String voice = voices.first;
  String model = models.first;
  String region = regions.first;
  String transport = 'UDP'; // UDP | TCP
  int maxBitrate = 128; // kbps
  int bufferFrames = 1024;
  bool iceLite = false;

  // ---- live session state ----
  RealtimeSession? _session;
  bool connecting = false;
  bool micMuted = false;
  double audioLevel = 0;
  bool audioActive = false;
  final List<double> waveform = List.filled(56, 0);

  String statusText = '';
  StatusKind statusKind = StatusKind.none;

  String sessionId = '';
  DateTime? startedAt;
  Duration elapsed = Duration.zero;
  Timer? _clock;

  String speakerState = 'Idle';

  Telemetry telemetry = const Telemetry();

  TokenStats currentStats = const TokenStats();
  Costs currentCosts = const Costs();
  TokenStats sessionTotals = const TokenStats();
  Costs sessionCosts = const Costs();

  String lastTranscript = '';
  final List<TranscriptEntry> transcript = [];
  final List<EventEntry> events = [];

  final List<SessionRecord> history = [];
  final HistoryStore _store = HistoryStore();

  bool get isRunning => _session != null;
  bool get isLive => isRunning && !connecting;

  static const _kToken = 'openai_api_key';
  static const _kModel = 'openai_realtime_model';
  static const _kVoice = 'openai_voice';
  static const _kContext = 'session_context';
  static const _kRegion = 'rtc_region';
  static const _kTransport = 'rtc_transport';
  static const _kBitrate = 'rtc_bitrate';
  static const _kBuffer = 'rtc_buffer';
  static const _kIceLite = 'rtc_ice_lite';
  static const _kStun = 'rtc_stun';
  static const _kHistory = 'session_history';

  void _readConfig(SharedPreferences p) {
    tokenController.text = p.getString(_kToken) ?? '';
    contextController.text = p.getString(_kContext) ?? '';
    final savedModel = p.getString(_kModel);
    if (savedModel != null && models.contains(savedModel)) model = savedModel;
    final savedVoice = p.getString(_kVoice);
    if (savedVoice != null && voices.contains(savedVoice)) voice = savedVoice;
    final savedRegion = p.getString(_kRegion);
    if (savedRegion != null && regions.contains(savedRegion)) {
      region = savedRegion;
    }
    transport = p.getString(_kTransport) ?? transport;
    maxBitrate = p.getInt(_kBitrate) ?? maxBitrate;
    bufferFrames = p.getInt(_kBuffer) ?? bufferFrames;
    iceLite = p.getBool(_kIceLite) ?? iceLite;
    stunTurnController.text = p.getString(_kStun) ?? stunTurnController.text;
  }

  /// Re-reads persisted settings, discarding unsaved in-memory edits.
  Future<void> reloadConfig() async {
    final p = await SharedPreferences.getInstance();
    _readConfig(p);
    notifyListeners();
  }

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      _readConfig(p);
      notifyListeners();

      // History lives in SQLite. Open the database, migrate any legacy
      // shared_preferences records once, then load.
      await _store.init();
      await _migrateLegacyHistory(p);
      final records = await _store.all();
      history
        ..clear()
        ..addAll(records);
      notifyListeners();
    } catch (_) {
      // Tests / platforms without plugin channels: degrade to empty state.
    }
  }

  Future<void> _migrateLegacyHistory(SharedPreferences p) async {
    final legacy = p.getStringList(_kHistory);
    if (legacy == null || legacy.isEmpty) return;
    if (!_store.isReady) return;
    if (await _store.count() == 0) {
      for (final e in legacy) {
        await _store.insert(
          SessionRecord.fromJson(jsonDecode(e) as Map<String, dynamic>),
        );
      }
    }
    await p.remove(_kHistory);
  }

  Future<void> saveConfig() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kToken, tokenController.text);
    await p.setString(_kModel, model);
    await p.setString(_kVoice, voice);
    await p.setString(_kContext, contextController.text);
    await p.setString(_kRegion, region);
    await p.setString(_kTransport, transport);
    await p.setInt(_kBitrate, maxBitrate);
    await p.setInt(_kBuffer, bufferFrames);
    await p.setBool(_kIceLite, iceLite);
    await p.setString(_kStun, stunTurnController.text);
    notifyListeners();
  }

  void update(VoidCallback fn) {
    fn();
    notifyListeners();
  }

  // ---- session lifecycle ----
  Future<void> start() async {
    if (isRunning || connecting) {
      await stop();
      return;
    }
    if (tokenController.text.isEmpty) {
      statusKind = StatusKind.error;
      statusText = 'Add your OpenAI API token in Configuration to begin.';
      notifyListeners();
      return;
    }

    connecting = true;
    statusKind = StatusKind.info;
    statusText = 'Requesting microphone access…';
    speakerState = 'Connecting…';
    notifyListeners();

    try {
      await saveConfig();
      if (Platform.isAndroid) {
        final s = await Permission.microphone.request();
        if (!s.isGranted) throw Exception('Microphone permission denied');
      }

      statusText = 'Establishing WebRTC connection…';
      notifyListeners();

      final session = RealtimeSession(
        token: tokenController.text,
        voice: voice,
        model: model,
        documentText: contextController.text.trim(),
        onEvent: _onEvent,
        onResponseDone: _onResponseDone,
        onTranscript: (t) => _onTranscript('assistant', t),
        onUserTranscript: (t) => _onTranscript('user', t),
        onAudioLevel: _onAudioLevel,
        onTelemetry: _onTelemetry,
      );
      await session.start();

      _session = session;
      connecting = false;
      micMuted = false;
      sessionId = _newSessionId();
      startedAt = DateTime.now();
      elapsed = Duration.zero;
      currentStats = const TokenStats();
      currentCosts = const Costs();
      sessionTotals = const TokenStats();
      sessionCosts = const Costs();
      statusKind = StatusKind.success;
      statusText = 'Connected — start talking.';
      speakerState = 'Listening…';
      _clock = Timer.periodic(const Duration(seconds: 1), (_) {
        if (startedAt != null) {
          elapsed = DateTime.now().difference(startedAt!);
          notifyListeners();
        }
      });
      notifyListeners();
    } catch (err) {
      await stop(failed: true);
      statusKind = StatusKind.error;
      statusText = 'Error: $err';
      notifyListeners();
    }
  }

  Future<void> stop({bool failed = false}) async {
    final session = _session;
    final started = startedAt;
    final totals = sessionTotals;
    _session = null;
    _clock?.cancel();
    _clock = null;
    await session?.stop();

    // Record finished session if it produced any usage.
    if (started != null && (failed || _hasUsage(totals)) && session != null) {
      final record = SessionRecord(
        startedAt: started,
        duration: DateTime.now().difference(started),
        stats: totals,
        costs: sessionCosts,
        status: failed ? SessionStatus.failed : SessionStatus.completed,
        model: model,
        voice: voice,
      );
      history.insert(0, record);
      await _store.insert(record);
    }

    connecting = false;
    micMuted = false;
    audioActive = false;
    audioLevel = 0;
    for (var i = 0; i < waveform.length; i++) {
      waveform[i] = 0;
    }
    startedAt = null;
    telemetry = const Telemetry();
    speakerState = 'Idle';
    if (statusKind == StatusKind.success) {
      statusKind = StatusKind.none;
      statusText = 'Session ended.';
    }
    notifyListeners();
  }

  void toggleMute() {
    final s = _session;
    if (s == null) return;
    micMuted = s.toggleMute();
    notifyListeners();
  }

  // ---- callbacks ----
  void _onAudioLevel(double level) {
    final active = level > 0.012;
    audioLevel = audioLevel * 0.55 + level * 0.45;
    audioActive = active;
    waveform.removeAt(0);
    waveform.add((audioLevel * 6).clamp(0.0, 1.0));
    speakerState = active ? 'Speaking…' : 'Listening…';
    notifyListeners();
  }

  void _onTelemetry(Telemetry t) {
    telemetry = t;
    notifyListeners();
  }

  void _onResponseDone(TokenStats stats) {
    currentStats = stats;
    currentCosts = calculateCosts(stats, model);
    sessionTotals = sessionTotals + stats;
    sessionCosts = sessionCosts + currentCosts;
    notifyListeners();
  }

  void _onTranscript(String role, String text) {
    if (text.isEmpty) return;
    if (role == 'assistant') lastTranscript = text;
    transcript.add(TranscriptEntry(role: role, text: text));
    if (transcript.length > 200) transcript.removeAt(0);
    notifyListeners();
  }

  void _onEvent(Map<String, dynamic> e) {
    events.insert(
      0,
      EventEntry(
        DateTime.now().toUtc().toIso8601String(),
        const JsonEncoder.withIndent('  ').convert(e),
        type: e['type']?.toString() ?? '',
      ),
    );
    if (events.length > 60) events.removeRange(60, events.length);
    notifyListeners();
  }

  // ---- derived history metrics ----
  int get totalSessions => history.length;
  Duration get totalDuration =>
      history.fold(Duration.zero, (a, r) => a + r.duration);
  int get totalTokens => history.fold(
    0,
    (a, r) =>
        a +
        r.stats.audioInputTokens +
        r.stats.textInputTokens +
        r.stats.cachedInputTokens +
        r.stats.audioOutputTokens +
        r.stats.textOutputTokens,
  );

  String _newSessionId() {
    final r = Random();
    return 'WEBRTC-${r.nextInt(900) + 100}-'
        '${(r.nextInt(16 * 16)).toRadixString(16).toUpperCase().padLeft(2, '0')}';
  }

  bool _hasUsage(TokenStats s) =>
      s.audioInputTokens +
          s.textInputTokens +
          s.audioOutputTokens +
          s.textOutputTokens >
      0;

  /// Tokens consumed per calendar day across recorded history, oldest → newest,
  /// for the throughput chart (real data only).
  List<int> tokensPerDay({int days = 14}) {
    final today = DateTime.now();
    final buckets = List<int>.filled(days, 0);
    for (final r in history) {
      final dayIndex = days - 1 - today.difference(r.startedAt).inDays;
      if (dayIndex < 0 || dayIndex >= days) continue;
      buckets[dayIndex] +=
          r.stats.audioInputTokens +
          r.stats.textInputTokens +
          r.stats.cachedInputTokens +
          r.stats.audioOutputTokens +
          r.stats.textOutputTokens;
    }
    return buckets;
  }

  @override
  void dispose() {
    _session?.stop();
    _clock?.cancel();
    tokenController.dispose();
    contextController.dispose();
    stunTurnController.dispose();
    super.dispose();
  }
}
