import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  bool simulated = false;
  Timer? _sim;

  bool get isRunning => _session != null || simulated;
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
    final p = await SharedPreferences.getInstance();
    _readConfig(p);

    final rawHistory = p.getStringList(_kHistory);
    if (rawHistory != null) {
      history
        ..clear()
        ..addAll(
          rawHistory.map(
            (e) =>
                SessionRecord.fromJson(jsonDecode(e) as Map<String, dynamic>),
          ),
        );
    }
    if (history.isEmpty) _seedDemoHistory();
    if (transcript.isEmpty) _seedDemoTranscript();
    notifyListeners();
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

  Future<void> _saveHistory() async {
    final p = await SharedPreferences.getInstance();
    // Keep only real (non-demo) records persisted, capped at 100.
    final real = history.where((r) => !_demoRecords.contains(r)).toList();
    await p.setStringList(
      _kHistory,
      real.take(100).map((r) => jsonEncode(r.toJson())).toList(),
    );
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

  /// Starts a fully local simulated session — no network, no API key — so the
  /// dashboard can be demoed live. Clearly surfaced as "SIMULATED" in the UI.
  void startSimulation() {
    if (isRunning) return;
    final rnd = Random();
    simulated = true;
    connecting = false;
    micMuted = false;
    sessionId = _newSessionId();
    startedAt = DateTime.now().subtract(
      const Duration(minutes: 14, seconds: 32),
    );
    statusKind = StatusKind.success;
    statusText = 'Simulated session running.';
    speakerState = 'Listening…';
    telemetry = const Telemetry(
      rttMs: 42,
      jitterMs: 12,
      packetLoss: 0.02,
      codec: 'opus',
      clockRate: 48000,
      srtpCipher: 'SRTP_AES_256',
    );
    sessionTotals = const TokenStats(
      audioInputTokens: 4100,
      textInputTokens: 700,
      cachedInputTokens: 300,
      audioOutputTokens: 6200,
      textOutputTokens: 1100,
    );
    sessionCosts = calculateCosts(sessionTotals, model);
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (startedAt != null) elapsed = DateTime.now().difference(startedAt!);
      notifyListeners();
    });
    _sim = Timer.periodic(const Duration(milliseconds: 120), (_) {
      final speaking = rnd.nextDouble() > 0.35;
      final lvl = speaking
          ? 0.3 + rnd.nextDouble() * 0.7
          : rnd.nextDouble() * 0.1;
      audioLevel = audioLevel * 0.5 + lvl * 0.5;
      audioActive = speaking;
      speakerState = speaking ? 'Speaking…' : 'Listening…';
      waveform.removeAt(0);
      waveform.add(audioLevel.clamp(0.0, 1.0));
      telemetry = Telemetry(
        rttMs: 38 + rnd.nextDouble() * 10,
        jitterMs: 9 + rnd.nextDouble() * 7,
        packetLoss: rnd.nextDouble() * 0.06,
        codec: 'opus',
        clockRate: 48000,
        srtpCipher: 'SRTP_AES_256',
      );
      notifyListeners();
    });
    notifyListeners();
  }

  Future<void> stop({bool failed = false}) async {
    _sim?.cancel();
    _sim = null;
    if (simulated) {
      simulated = false;
      _clock?.cancel();
      _clock = null;
      audioActive = false;
      audioLevel = 0;
      for (var i = 0; i < waveform.length; i++) {
        waveform[i] = 0;
      }
      startedAt = null;
      telemetry = const Telemetry();
      speakerState = 'Idle';
      statusKind = StatusKind.none;
      statusText = 'Session ended.';
      notifyListeners();
      return;
    }
    final session = _session;
    final started = startedAt;
    final totals = sessionTotals;
    _session = null;
    _clock?.cancel();
    _clock = null;
    await session?.stop();

    // Record finished session if it produced any usage.
    if (started != null && (failed || _hasUsage(totals)) && session != null) {
      history.insert(
        0,
        SessionRecord(
          startedAt: started,
          duration: DateTime.now().difference(started),
          stats: totals,
          costs: sessionCosts,
          status: failed ? SessionStatus.failed : SessionStatus.completed,
          model: model,
          voice: voice,
        ),
      );
      await _saveHistory();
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

  // ---- demo seed (hybrid: only when nothing real exists) ----
  final List<SessionRecord> _demoRecords = [];

  void _seedDemoHistory() {
    final now = DateTime.now();
    SessionRecord rec(
      int hAgo,
      int sec,
      SessionStatus status,
      TokenStats s,
      String model,
      String voice,
    ) {
      final r = SessionRecord(
        startedAt: now.subtract(Duration(hours: hAgo)),
        duration: Duration(seconds: sec),
        stats: s,
        costs: calculateCosts(s, model),
        status: status,
        model: model,
        voice: voice,
      );
      _demoRecords.add(r);
      return r;
    }

    history.addAll([
      rec(
        2,
        942,
        SessionStatus.completed,
        const TokenStats(
          audioInputTokens: 8200,
          textInputTokens: 1400,
          cachedInputTokens: 2800,
          audioOutputTokens: 2100,
          textOutputTokens: 700,
        ),
        'gpt-realtime-2',
        'coral',
      ),
      rec(
        5,
        3852,
        SessionStatus.completed,
        const TokenStats(
          audioInputTokens: 42100,
          textInputTokens: 5200,
          cachedInputTokens: 10900,
          audioOutputTokens: 8400,
          textOutputTokens: 2500,
        ),
        'gpt-realtime-2',
        'sage',
      ),
      rec(
        14,
        135,
        SessionStatus.failed,
        const TokenStats(audioInputTokens: 800, textInputTokens: 300),
        'gpt-realtime-mini',
        'ash',
      ),
      rec(
        19,
        1921,
        SessionStatus.completed,
        const TokenStats(
          audioInputTokens: 15400,
          textInputTokens: 2100,
          cachedInputTokens: 5000,
          audioOutputTokens: 4200,
          textOutputTokens: 800,
        ),
        'gpt-realtime-1.5',
        'verse',
      ),
      rec(
        29,
        535,
        SessionStatus.archived,
        const TokenStats(
          audioInputTokens: 4200,
          textInputTokens: 900,
          cachedInputTokens: 1600,
          audioOutputTokens: 1200,
          textOutputTokens: 400,
        ),
        'gpt-realtime',
        'ballad',
      ),
    ]);
  }

  void _seedDemoTranscript() {
    final base = DateTime.now().subtract(const Duration(minutes: 3));
    transcript.addAll([
      TranscriptEntry(
        role: 'user',
        text: 'Hey, can you help me optimize my WebRTC connection settings?',
        time: base,
      ),
      TranscriptEntry(
        role: 'assistant',
        text:
            'Of course! To optimize your connection, we should look at your '
            'TURN server configuration and ensure you\'re using a low-latency '
            'codec like Opus with a reduced frame size.',
        time: base.add(const Duration(seconds: 3)),
      ),
      TranscriptEntry(
        role: 'user',
        text: 'That makes sense. What about the buffer size?',
        time: base.add(const Duration(seconds: 68)),
      ),
    ]);
    lastTranscript = transcript.last.text;
  }

  bool isDemo(SessionRecord r) => _demoRecords.contains(r);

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
