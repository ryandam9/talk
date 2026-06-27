import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform, SocketException;
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fonts.dart';
import 'history_store.dart';
import 'models.dart';
import 'pricing.dart';
import 'realtime_session.dart';
import 'theme.dart';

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
  // Optional extra ICE server. STUN works without credentials; TURN needs the
  // username/credential pair below.
  final stunTurnController = TextEditingController(
    text: 'stun:stun.l.google.com:19302',
  );
  final turnUserController = TextEditingController();
  final turnCredController = TextEditingController();

  // Live transcript search (driven by the top-bar search field).
  final searchController = TextEditingController();
  String searchQuery = '';

  // Typed-message composer at the bottom of the Logs page.
  final composerController = TextEditingController();

  void setSearch(String value) {
    searchQuery = value;
    notifyListeners();
  }

  // Interface font. A ValueNotifier so only the MaterialApp theme rebuilds
  // when it changes, not the whole UI on every session tick.
  final ValueNotifier<String> font = ValueNotifier(AppFonts.defaultFont);

  void setFont(String name) {
    font.value = AppFonts.normalize(name);
    notifyListeners();
    SharedPreferences.getInstance().then(
      (p) => p.setString(_kFont, font.value),
    );
  }

  // Appearance: the selected colour theme and light/dark mode. Kept in a single
  // ValueNotifier so only the MaterialApp theme rebuilds when either changes,
  // not the whole UI on every session tick.
  String themeId = AppThemes.defaultId;
  AppearanceMode appearanceMode = AppearanceMode.dark;
  final ValueNotifier<AppearanceState> appearance = ValueNotifier(
    const AppearanceState(AppThemes.defaultId, AppearanceMode.dark),
  );

  void setTheme(String id) {
    if (!AppThemes.exists(id) || id == themeId) return;
    themeId = id;
    _emitAppearance();
    SharedPreferences.getInstance().then((p) => p.setString(_kThemeId, id));
  }

  void setAppearanceMode(AppearanceMode mode) {
    if (mode == appearanceMode) return;
    appearanceMode = mode;
    _emitAppearance();
    SharedPreferences.getInstance().then((p) => p.setString(_kMode, mode.name));
  }

  void _emitAppearance() {
    appearance.value = AppearanceState(themeId, appearanceMode);
    notifyListeners();
  }

  static const voices = ['ash', 'ballad', 'coral', 'sage', 'verse'];
  static const models = [
    'gpt-realtime-2',
    'gpt-realtime-1.5',
    'gpt-realtime-mini',
    'gpt-realtime',
  ];

  // Input speech-to-text models for audio.input.transcription. Exposed in
  // Configuration so the choice isn't hardcoded; gpt-4o-mini-transcribe is the
  // default because whisper-1 is prone to hallucinating phrases on non-speech.
  static const transcriptionModels = [
    'gpt-4o-mini-transcribe',
    'gpt-4o-transcribe',
    'whisper-1',
  ];

  // Server-VAD sensitivity presets. Each maps to a (threshold, silence-ms)
  // pair: a higher threshold + longer trailing silence makes the server ignore
  // background noise instead of letting the model reply to it.
  static const micSensitivities = ['High', 'Medium', 'Low'];

  static (double, int) vadParamsFor(String sensitivity) =>
      switch (sensitivity) {
        'High' => (0.45, 300),
        'Low' => (0.75, 800),
        _ => (0.6, 500),
      };

  String voice = voices.first;
  String model = models.first;
  String transcriptionModel = transcriptionModels.first;
  String micSensitivity = 'Medium';
  int maxBitrate = 128; // kbps — applied to the audio sender

  // ---- live session state ----
  RealtimeSession? _session;
  bool connecting = false;
  bool micMuted = false;
  double audioLevel = 0;
  bool audioActive = false;
  final List<double> waveform = List.filled(56, 0);

  String statusText = '';
  StatusKind statusKind = StatusKind.none;

  /// Set when a session fails to connect/authenticate; drives the warning
  /// banner. Cleared on a new start attempt or when dismissed.
  SessionError? lastError;

  void clearError() {
    if (lastError == null) return;
    lastError = null;
    notifyListeners();
  }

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
  // Monotonic counter so each captured event gets a unique sequence number.
  int _eventSeq = 0;

  final List<SessionRecord> history = [];
  final HistoryStore _store = HistoryStore();

  bool get isRunning => _session != null;
  bool get isLive => isRunning && !connecting;

  static const _kToken = 'openai_api_key';
  static const _kModel = 'openai_realtime_model';
  static const _kTranscription = 'openai_transcription_model';
  static const _kVoice = 'openai_voice';
  static const _kContext = 'session_context';
  static const _kBitrate = 'rtc_bitrate';
  static const _kMicSensitivity = 'rtc_mic_sensitivity';
  static const _kStun = 'rtc_stun';
  static const _kTurnUser = 'rtc_turn_user';
  static const _kTurnCred = 'rtc_turn_cred';
  static const _kFont = 'ui_font';
  static const _kThemeId = 'ui_theme';
  static const _kMode = 'ui_appearance_mode';
  static const _kHistory = 'session_history';

  void _readConfig(SharedPreferences p) {
    tokenController.text = p.getString(_kToken) ?? '';
    contextController.text = p.getString(_kContext) ?? '';
    final savedModel = p.getString(_kModel);
    if (savedModel != null && models.contains(savedModel)) model = savedModel;
    final savedTranscription = p.getString(_kTranscription);
    if (savedTranscription != null &&
        transcriptionModels.contains(savedTranscription)) {
      transcriptionModel = savedTranscription;
    }
    final savedVoice = p.getString(_kVoice);
    if (savedVoice != null && voices.contains(savedVoice)) voice = savedVoice;
    maxBitrate = p.getInt(_kBitrate) ?? maxBitrate;
    final savedSensitivity = p.getString(_kMicSensitivity);
    if (savedSensitivity != null &&
        micSensitivities.contains(savedSensitivity)) {
      micSensitivity = savedSensitivity;
    }
    stunTurnController.text = p.getString(_kStun) ?? stunTurnController.text;
    turnUserController.text = p.getString(_kTurnUser) ?? '';
    turnCredController.text = p.getString(_kTurnCred) ?? '';
    font.value = AppFonts.normalize(p.getString(_kFont));
    final savedTheme = p.getString(_kThemeId);
    if (savedTheme != null && AppThemes.exists(savedTheme)) {
      themeId = savedTheme;
    }
    appearanceMode = AppearanceModeLabel.fromName(p.getString(_kMode));
    appearance.value = AppearanceState(themeId, appearanceMode);
  }

  /// Builds the optional extra ICE server list from the configured endpoint.
  /// STUN URLs are used as-is; TURN URLs are only included when credentials
  /// are supplied (a credential-less TURN entry is useless and can error).
  List<Map<String, dynamic>> buildIceServers() {
    final url = stunTurnController.text.trim();
    if (url.isEmpty) return const [];
    if (url.startsWith('turn:') || url.startsWith('turns:')) {
      if (turnUserController.text.trim().isEmpty) return const [];
      return [
        {
          'urls': url,
          'username': turnUserController.text.trim(),
          'credential': turnCredController.text,
        },
      ];
    }
    return [
      {'urls': url},
    ];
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
    await p.setString(_kTranscription, transcriptionModel);
    await p.setString(_kVoice, voice);
    await p.setString(_kContext, contextController.text);
    await p.setInt(_kBitrate, maxBitrate);
    await p.setString(_kMicSensitivity, micSensitivity);
    await p.setString(_kStun, stunTurnController.text);
    await p.setString(_kTurnUser, turnUserController.text);
    await p.setString(_kTurnCred, turnCredController.text);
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
    if (tokenController.text.trim().isEmpty) {
      lastError = const SessionError(
        SessionErrorKind.auth,
        'API token required',
        'Add your Talk API token in Settings to start a session.',
      );
      statusKind = StatusKind.error;
      statusText = lastError!.title;
      notifyListeners();
      return;
    }

    lastError = null;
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

      final (vadThreshold, vadSilenceMs) = vadParamsFor(micSensitivity);
      final session = RealtimeSession(
        token: tokenController.text,
        voice: voice,
        model: model,
        transcriptionModel: transcriptionModel,
        vadThreshold: vadThreshold,
        vadSilenceMs: vadSilenceMs,
        documentText: contextController.text.trim(),
        iceServers: buildIceServers(),
        maxAudioBitrateKbps: maxBitrate,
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
      // Fresh conversation per session (the previous one is saved to history).
      transcript.clear();
      events.clear();
      _eventSeq = 0;
      lastTranscript = '';
      lastError = null;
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
      lastError = _classifyError(err);
      statusKind = StatusKind.error;
      statusText = lastError!.title;
      notifyListeners();
    }
  }

  /// Turns a raw start() failure into a user-facing [SessionError].
  SessionError _classifyError(Object err) {
    if (err is RealtimeHttpException) {
      final code = err.code?.toLowerCase() ?? '';
      final msg = err.message;
      if (err.statusCode == 401 ||
          code.contains('invalid_api_key') ||
          code.contains('authentication')) {
        return SessionError(
          SessionErrorKind.auth,
          'Authentication failed',
          'Your Talk API key is invalid or revoked. Check it in '
              'Settings.\n\n$msg',
        );
      }
      if (err.statusCode == 403) {
        return SessionError(
          SessionErrorKind.auth,
          'Access denied',
          'This key isn\'t allowed to use the Realtime API (project access '
              'or region). \n\n$msg',
        );
      }
      if (err.statusCode == 429) {
        final quota =
            code.contains('insufficient_quota') ||
            msg.toLowerCase().contains('quota') ||
            msg.toLowerCase().contains('billing') ||
            msg.toLowerCase().contains('credit');
        if (quota) {
          return SessionError(
            SessionErrorKind.quota,
            'Insufficient credits',
            'Your Talk account is out of credits or quota. Add billing to '
                'your account, then try again.\n\n$msg',
          );
        }
        return SessionError(
          SessionErrorKind.rateLimit,
          'Rate limited',
          'Too many requests right now. Wait a few seconds and try again.'
              '\n\n$msg',
        );
      }
      if (err.statusCode >= 500) {
        return SessionError(
          SessionErrorKind.server,
          'Talk service error',
          'Talk returned a server error (${err.statusCode}). Try again '
              'shortly.\n\n$msg',
        );
      }
      return SessionError(
        SessionErrorKind.unknown,
        'Connection failed (${err.statusCode})',
        msg,
      );
    }

    final text = err.toString();
    if (text.contains('Microphone permission')) {
      return const SessionError(
        SessionErrorKind.permission,
        'Microphone blocked',
        'Microphone permission was denied. Grant mic access to start a '
            'voice session.',
      );
    }
    if (err is SocketException ||
        text.contains('SocketException') ||
        text.contains('Failed host lookup') ||
        text.contains('Connection refused') ||
        text.contains('timed out')) {
      return const SessionError(
        SessionErrorKind.network,
        'Network error',
        'Could not reach Talk. Check your internet connection and try '
            'again.',
      );
    }
    return SessionError(SessionErrorKind.unknown, 'Connection failed', text);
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
        transcript: List.of(transcript),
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

  /// Sends the composer's text to the model and echoes it into the transcript.
  /// No-op unless a live session's data channel is open.
  void sendTypedMessage() {
    final s = _session;
    if (s == null) return;
    final text = composerController.text.trim();
    if (text.isEmpty) return;
    if (s.sendText(text)) {
      composerController.clear();
      _onTranscript('user', text);
    }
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
    _eventSeq += 1;
    events.insert(
      0,
      EventEntry(
        DateTime.now().toUtc().toIso8601String(),
        const JsonEncoder.withIndent('  ').convert(e),
        type: e['type']?.toString() ?? '',
        seq: _eventSeq,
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
    turnUserController.dispose();
    turnCredController.dispose();
    searchController.dispose();
    composerController.dispose();
    font.dispose();
    appearance.dispose();
    super.dispose();
  }
}
