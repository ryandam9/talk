import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pricing.dart';
import 'realtime_session.dart';

/// ---------------------------------------------------------------------------
/// Design tokens
/// ---------------------------------------------------------------------------
class _Palette {
  static const bgTop = Color(0xFF120E26);
  static const bgBottom = Color(0xFF050409);
  static const surface = Color(0xFF0B0913);

  static const violet = Color(0xFF8B5CF6);
  static const indigo = Color(0xFF6366F1);
  static const cyan = Color(0xFF22D3EE);
  static const pink = Color(0xFFF472B6);

  static const textPrimary = Color(0xFFF4F2FF);
  static const textMuted = Color(0xFF9A95B8);

  static const success = Color(0xFF34D399);
  static const error = Color(0xFFFB7185);

  static const accentGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [violet, cyan],
  );
  static const dangerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF43F5E), Color(0xFFEC4899)],
  );
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: _Palette.bgBottom,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const TalkApp());
}

class TalkApp extends StatelessWidget {
  const TalkApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: _Palette.violet,
      brightness: Brightness.dark,
    ).copyWith(surface: _Palette.surface);

    return MaterialApp(
      title: 'OpenAI WebRTC Audio Session',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: scheme,
        scaffoldBackgroundColor: Colors.transparent,
        textTheme: Typography.material2021(platform: TargetPlatform.android)
            .white
            .apply(
              bodyColor: _Palette.textPrimary,
              displayColor: _Palette.textPrimary,
            ),
      ),
      home: const SessionPage(),
    );
  }
}

class _LoggedEvent {
  _LoggedEvent(this.timestamp, this.body);
  final String timestamp;
  final String body;
}

class SessionPage extends StatefulWidget {
  const SessionPage({super.key});

  @override
  State<SessionPage> createState() => _SessionPageState();
}

class _SessionPageState extends State<SessionPage> {
  static const _voices = ['ash', 'ballad', 'coral', 'sage', 'verse'];
  static const _models = [
    'gpt-realtime-2',
    'gpt-realtime-1.5',
    'gpt-realtime-mini',
    'gpt-realtime',
  ];

  final _tokenController = TextEditingController();
  final _documentController = TextEditingController();

  String _voice = _voices.first;
  String _model = _models.first;

  RealtimeSession? _session;
  bool _connecting = false;
  bool _micMuted = false;
  bool _audioActive = false;
  double _audioLevel = 0;

  String _statusText = '';
  _StatusKind _statusKind = _StatusKind.none;

  String _lastTranscript = '';

  TokenStats _currentStats = const TokenStats();
  Costs _currentCosts = const Costs();
  TokenStats _sessionTotals = const TokenStats();
  Costs _sessionCosts = const Costs();
  int _statsView = 0; // 0 = this turn, 1 = session total

  final List<_LoggedEvent> _events = [];

  static const _prefApiKey = 'openai_api_key';
  static const _prefModel = 'openai_realtime_model';

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  @override
  void dispose() {
    _session?.stop();
    _tokenController.dispose();
    _documentController.dispose();
    super.dispose();
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final savedToken = prefs.getString(_prefApiKey);
    final savedModel = prefs.getString(_prefModel);
    if (!mounted) return;
    setState(() {
      if (savedToken != null) _tokenController.text = savedToken;
      if (savedModel != null && _models.contains(savedModel)) {
        _model = savedModel;
      }
    });
  }

  Future<void> _savePreferences() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefApiKey, _tokenController.text);
    await prefs.setString(_prefModel, _model);
  }

  bool get _sessionRunning => _session != null;

  Future<void> _onStartStopPressed() async {
    if (_sessionRunning || _connecting) {
      await _stopSession();
      return;
    }
    if (_tokenController.text.isEmpty) {
      setState(() {
        _statusKind = _StatusKind.error;
        _statusText = 'Add your OpenAI API token to begin';
      });
      await _openSettings();
      return;
    }
    await _startSession();
  }

  Future<void> _startSession() async {
    setState(() {
      _connecting = true;
      _statusKind = _StatusKind.none;
      _statusText = 'Requesting microphone access…';
    });

    try {
      await _savePreferences();

      // On Android the microphone permission must be granted at runtime.
      if (Platform.isAndroid) {
        final status = await Permission.microphone.request();
        if (!status.isGranted) {
          throw Exception('Microphone permission denied');
        }
      }

      setState(() => _statusText = 'Establishing connection…');

      final session = RealtimeSession(
        token: _tokenController.text,
        voice: _voice,
        model: _model,
        documentText: _documentController.text.trim(),
        onEvent: _addEventToLog,
        onResponseDone: _onResponseDone,
        onTranscript: _onTranscript,
        onAudioLevel: _onAudioLevel,
      );

      await session.start();

      if (!mounted) {
        await session.stop();
        return;
      }
      setState(() {
        _session = session;
        _connecting = false;
        _micMuted = false;
        _statusKind = _StatusKind.success;
        _statusText = 'Live — start talking';
      });
    } catch (err) {
      await _stopSession();
      if (!mounted) return;
      setState(() {
        _statusKind = _StatusKind.error;
        _statusText = 'Error: $err';
      });
    }
  }

  Future<void> _stopSession() async {
    final session = _session;
    _session = null;
    await session?.stop();
    if (!mounted) return;
    setState(() {
      _connecting = false;
      _micMuted = false;
      _audioActive = false;
      _audioLevel = 0;
      if (_statusKind == _StatusKind.success) {
        _statusText = 'Session ended';
        _statusKind = _StatusKind.none;
      }
    });
  }

  void _toggleMute() {
    final session = _session;
    if (session == null) return;
    final muted = session.toggleMute();
    setState(() => _micMuted = muted);
  }

  void _onResponseDone(TokenStats stats) {
    final costs = calculateCosts(stats, _model);
    if (!mounted) return;
    setState(() {
      _currentStats = stats;
      _currentCosts = costs;
      _sessionTotals = _sessionTotals + stats;
      _sessionCosts = _sessionCosts + costs;
    });
  }

  void _onTranscript(String transcript) {
    if (!mounted) return;
    setState(() => _lastTranscript = transcript);
  }

  void _onAudioLevel(double level) {
    final active = level > 0.01;
    final smoothed = _audioLevel * 0.6 + level * 0.4;
    if (!mounted) return;
    if ((smoothed - _audioLevel).abs() > 0.004 || active != _audioActive) {
      setState(() {
        _audioLevel = smoothed;
        _audioActive = active;
      });
    }
  }

  void _addEventToLog(Map<String, dynamic> event) {
    if (!mounted) return;
    setState(() {
      _events.insert(
        0,
        _LoggedEvent(
          DateTime.now().toUtc().toIso8601String(),
          const JsonEncoder.withIndent('  ').convert(event),
        ),
      );
      if (_events.length > 50) {
        _events.removeRange(50, _events.length);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final running = _sessionRunning;
    final hasToken = _tokenController.text.isNotEmpty;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          const Positioned.fill(child: _AuroraBackground()),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 48),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Header(
                          running: running,
                          connecting: _connecting,
                          active: _audioActive,
                          onSettings: _openSettings,
                        ),
                        const SizedBox(height: 28),
                        Center(
                          child: _VoiceOrb(
                            level: running && !_micMuted ? _audioLevel : 0,
                            active: running && !_micMuted,
                            connecting: _connecting,
                            onTap: _connecting ? null : _onStartStopPressed,
                          ),
                        ),
                        const SizedBox(height: 24),
                        _StatusPill(kind: _statusKind, text: _statusText),
                        const SizedBox(height: 24),
                        _PrimaryButton(
                          label: _connecting
                              ? 'Connecting…'
                              : (running ? 'Stop Session' : 'Start Session'),
                          icon: running
                              ? Icons.stop_rounded
                              : Icons.graphic_eq_rounded,
                          danger: running,
                          loading: _connecting,
                          onTap: _connecting ? null : _onStartStopPressed,
                        ),
                        const SizedBox(height: 12),
                        Center(
                          child: _GhostButton(
                            label: _micMuted ? 'Unmute Mic' : 'Mute Mic',
                            icon: _micMuted
                                ? Icons.mic_off_rounded
                                : Icons.mic_rounded,
                            highlighted: running && !_micMuted,
                            onTap: running ? _toggleMute : null,
                          ),
                        ),
                        const SizedBox(height: 20),
                        _ConfigStrip(
                          voice: _capitalize(_voice),
                          model: _model,
                          hasToken: hasToken,
                          onTap: _openSettings,
                        ),
                        const SizedBox(height: 20),
                        _TranscriptCard(transcript: _lastTranscript),
                        const SizedBox(height: 16),
                        _UsageCard(
                          view: _statsView,
                          onViewChanged: (v) => setState(() => _statsView = v),
                          stats: _statsView == 0
                              ? _currentStats
                              : _sessionTotals,
                          costs: _statsView == 0
                              ? _currentCosts
                              : _sessionCosts,
                        ),
                        const SizedBox(height: 16),
                        _EventsCard(events: _events),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ settings
  Future<void> _openSettings() async {
    final running = _sessionRunning || _connecting;
    var obscure = true;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom,
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                  child: Container(
                    decoration: BoxDecoration(
                      color: _Palette.surface.withValues(alpha: 0.92),
                      border: Border(
                        top: BorderSide(
                          color: Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                    ),
                    padding: const EdgeInsets.fromLTRB(22, 14, 22, 28),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Center(
                            child: Container(
                              width: 44,
                              height: 4,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          const Text(
                            'Configuration',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.4,
                            ),
                          ),
                          if (running) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Stop the session to change these settings.',
                              style: TextStyle(
                                color: _Palette.textMuted,
                                fontSize: 13,
                              ),
                            ),
                          ],
                          const SizedBox(height: 22),
                          const _SheetLabel('OpenAI API token'),
                          TextField(
                            controller: _tokenController,
                            obscureText: obscure,
                            enabled: !running,
                            onChanged: (_) => setSheet(() {}),
                            style: const TextStyle(fontFamily: 'monospace'),
                            decoration: InputDecoration(
                              hintText: 'sk-…',
                              filled: true,
                              fillColor: Colors.white.withValues(alpha: 0.05),
                              prefixIcon: const Icon(
                                Icons.key_rounded,
                                size: 20,
                              ),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  obscure
                                      ? Icons.visibility_rounded
                                      : Icons.visibility_off_rounded,
                                  size: 20,
                                ),
                                onPressed: () =>
                                    setSheet(() => obscure = !obscure),
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                          const SizedBox(height: 22),
                          const _SheetLabel('Voice'),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final v in _voices)
                                _Chip(
                                  label: _capitalize(v),
                                  selected: _voice == v,
                                  onTap: running
                                      ? null
                                      : () {
                                          setSheet(() {});
                                          setState(() => _voice = v);
                                        },
                                ),
                            ],
                          ),
                          const SizedBox(height: 22),
                          const _SheetLabel('Model'),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final m in _models)
                                _Chip(
                                  label: m,
                                  selected: _model == m,
                                  onTap: running
                                      ? null
                                      : () {
                                          setSheet(() {});
                                          setState(() => _model = m);
                                        },
                                ),
                            ],
                          ),
                          const SizedBox(height: 22),
                          Row(
                            children: [
                              const _SheetLabel('Document context'),
                              const SizedBox(width: 8),
                              Text(
                                'optional',
                                style: TextStyle(
                                  color: _Palette.textMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Paste text before starting and the model can '
                            'discuss it with you.',
                            style: TextStyle(
                              color: _Palette.textMuted,
                              fontSize: 12.5,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _documentController,
                            enabled: !running,
                            maxLines: 6,
                            minLines: 4,
                            decoration: InputDecoration(
                              hintText: 'Paste your document text here…',
                              filled: true,
                              fillColor: Colors.white.withValues(alpha: 0.05),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          SizedBox(
                            width: double.infinity,
                            child: _PrimaryButton(
                              label: 'Done',
                              icon: Icons.check_rounded,
                              onTap: () => Navigator.of(ctx).pop(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    await _savePreferences();
    if (mounted) setState(() {});
  }

  static String _capitalize(String s) =>
      s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';
}

enum _StatusKind { none, error, success }

/// ---------------------------------------------------------------------------
/// Animated aurora backdrop
/// ---------------------------------------------------------------------------
class _AuroraBackground extends StatefulWidget {
  const _AuroraBackground();

  @override
  State<_AuroraBackground> createState() => _AuroraBackgroundState();
}

class _AuroraBackgroundState extends State<_AuroraBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_Palette.bgTop, _Palette.bgBottom],
        ),
      ),
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value * 2 * math.pi;
          return Stack(
            children: [
              _blob(
                Alignment(0.85 * math.sin(t), -0.75 + 0.18 * math.cos(t)),
                _Palette.violet,
                360,
                0.30,
              ),
              _blob(
                Alignment(-0.8 * math.cos(t * 0.8), 0.65 + 0.2 * math.sin(t)),
                _Palette.cyan,
                320,
                0.22,
              ),
              _blob(
                Alignment(0.3 * math.sin(t * 1.3), 0.05 * math.cos(t)),
                _Palette.pink,
                240,
                0.16,
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _blob(Alignment align, Color color, double size, double opacity) {
    return Align(
      alignment: align,
      child: ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 110, sigmaY: 110),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: opacity),
          ),
        ),
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// Header
/// ---------------------------------------------------------------------------
class _Header extends StatelessWidget {
  const _Header({
    required this.running,
    required this.connecting,
    required this.active,
    required this.onSettings,
  });

  final bool running;
  final bool connecting;
  final bool active;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            gradient: _Palette.accentGradient,
            borderRadius: BorderRadius.circular(15),
            boxShadow: [
              BoxShadow(
                color: _Palette.violet.withValues(alpha: 0.45),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: const Icon(
            Icons.graphic_eq_rounded,
            color: Colors.white,
            size: 26,
          ),
        ),
        const SizedBox(width: 14),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Talk',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                  height: 1.0,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'OpenAI WebRTC Audio Session',
                style: TextStyle(
                  fontSize: 12.5,
                  color: _Palette.textMuted,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
        ),
        _ConnectionDot(
          running: running,
          connecting: connecting,
          active: active,
        ),
        const SizedBox(width: 4),
        IconButton(
          onPressed: onSettings,
          icon: const Icon(Icons.tune_rounded),
          color: _Palette.textPrimary,
          tooltip: 'Configuration',
        ),
      ],
    );
  }
}

class _ConnectionDot extends StatelessWidget {
  const _ConnectionDot({
    required this.running,
    required this.connecting,
    required this.active,
  });

  final bool running;
  final bool connecting;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final Color color;
    final String label;
    if (connecting) {
      color = const Color(0xFFFBBF24);
      label = 'Connecting';
    } else if (running) {
      color = _Palette.success;
      label = active ? 'Listening' : 'Live';
    } else {
      color = _Palette.textMuted;
      label = 'Idle';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
              boxShadow: [
                BoxShadow(color: color.withValues(alpha: 0.8), blurRadius: 8),
              ],
            ),
          ),
          const SizedBox(width: 7),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// Voice orb — the centrepiece
/// ---------------------------------------------------------------------------
class _VoiceOrb extends StatefulWidget {
  const _VoiceOrb({
    required this.level,
    required this.active,
    required this.connecting,
    required this.onTap,
  });

  final double level;
  final bool active;
  final bool connecting;
  final VoidCallback? onTap;

  @override
  State<_VoiceOrb> createState() => _VoiceOrbState();
}

class _VoiceOrbState extends State<_VoiceOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 5),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 300,
        height: 300,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            return CustomPaint(
              painter: _VoiceOrbPainter(
                t: _c.value,
                level: widget.level,
                active: widget.active,
                connecting: widget.connecting,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _VoiceOrbPainter extends CustomPainter {
  _VoiceOrbPainter({
    required this.t,
    required this.level,
    required this.active,
    required this.connecting,
  });

  final double t;
  final double level;
  final bool active;
  final bool connecting;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final maxR = size.shortestSide / 2;
    final lvl = level.clamp(0.0, 1.0);
    const twoPi = 2 * math.pi;

    final c1 = active ? _Palette.cyan : _Palette.indigo;
    final c2 = _Palette.violet;
    final glowColor = Color.lerp(
      _Palette.violet,
      _Palette.cyan,
      active ? (0.4 + lvl * 0.4) : 0.15,
    )!;

    // Ambient halo.
    final halo = Paint()
      ..shader = RadialGradient(
        colors: [
          glowColor.withValues(alpha: active ? 0.30 + lvl * 0.22 : 0.16),
          glowColor.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: maxR));
    canvas.drawCircle(center, maxR, halo);

    // Pulsing glow rings.
    for (var i = 0; i < 3; i++) {
      final phase = i / 3;
      final pulse = 0.5 + 0.5 * math.sin(t * twoPi + phase * twoPi);
      final r =
          maxR * (0.52 + i * 0.13) + lvl * maxR * 0.22 + pulse * maxR * 0.04;
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0 + (active ? lvl * 3 : 0.5)
        ..color = Color.lerp(
          c1,
          c2,
          phase,
        )!.withValues(alpha: (active ? 0.5 : 0.22) * (1 - i * 0.26))
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 6 + i * 4.0);
      canvas.drawCircle(center, r, ring);
    }

    // Core sphere.
    final coreR = maxR * 0.46 + lvl * maxR * 0.05;
    final coreRect = Rect.fromCircle(center: center, radius: coreR);
    final corePaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.35, -0.4),
        radius: 1.1,
        colors: [
          Color.lerp(Colors.white, c1, 0.25)!.withValues(alpha: 0.95),
          c2.withValues(alpha: 0.95),
          Color.lerp(
            c2,
            const Color(0xFF1A1730),
            0.72,
          )!.withValues(alpha: 0.98),
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(coreRect);
    canvas.drawCircle(center, coreR, corePaint);

    // Glossy highlight.
    final hi = Paint()
      ..color = Colors.white.withValues(alpha: active ? 0.35 : 0.22)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
    canvas.drawCircle(
      center.translate(-coreR * 0.32, -coreR * 0.38),
      coreR * 0.30,
      hi,
    );

    // Rim light.
    final rim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = Colors.white.withValues(alpha: 0.18);
    canvas.drawCircle(center, coreR, rim);

    // Connecting arc.
    if (connecting) {
      final arc = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3
        ..color = Colors.white.withValues(alpha: 0.85);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: coreR + 14),
        t * twoPi,
        math.pi * 0.6,
        false,
        arc,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _VoiceOrbPainter old) => true;
}

/// ---------------------------------------------------------------------------
/// Status pill
/// ---------------------------------------------------------------------------
class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.kind, required this.text});
  final _StatusKind kind;
  final String text;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 280),
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: SizeTransition(
          sizeFactor: anim,
          alignment: Alignment.topCenter,
          child: child,
        ),
      ),
      child: text.isEmpty
          ? const SizedBox(key: ValueKey('empty'), height: 0)
          : _build(context),
    );
  }

  Widget _build(BuildContext context) {
    Color color;
    IconData icon;
    switch (kind) {
      case _StatusKind.error:
        color = _Palette.error;
        icon = Icons.error_outline_rounded;
      case _StatusKind.success:
        color = _Palette.success;
        icon = Icons.check_circle_outline_rounded;
      case _StatusKind.none:
        color = _Palette.textMuted;
        icon = Icons.info_outline_rounded;
    }
    return Center(
      key: ValueKey(text),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                text,
                style: TextStyle(
                  color: color,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// Buttons
/// ---------------------------------------------------------------------------
class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.danger = false,
    this.loading = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool danger;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final gradient = danger ? _Palette.dangerGradient : _Palette.accentGradient;
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(20),
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: (danger ? _Palette.pink : _Palette.violet)
                        .withValues(alpha: 0.4),
                    blurRadius: 26,
                    offset: const Offset(0, 10),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: SizedBox(
              height: 58,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (loading)
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  else
                    Icon(icon, color: Colors.white, size: 22),
                  const SizedBox(width: 10),
                  Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GhostButton extends StatelessWidget {
  const _GhostButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.highlighted = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final accent = highlighted ? _Palette.success : _Palette.textPrimary;
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Material(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(30),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(30),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(30),
              border: Border.all(
                color: accent.withValues(alpha: highlighted ? 0.5 : 0.18),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: accent),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(
                    color: accent,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            gradient: selected ? _Palette.accentGradient : null,
            color: selected ? null : Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? Colors.transparent
                  : Colors.white.withValues(alpha: 0.12),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : _Palette.textPrimary,
              fontSize: 13.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetLabel extends StatelessWidget {
  const _SheetLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.2,
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// Config strip
/// ---------------------------------------------------------------------------
class _ConfigStrip extends StatelessWidget {
  const _ConfigStrip({
    required this.voice,
    required this.model,
    required this.hasToken,
    required this.onTap,
  });

  final String voice;
  final String model;
  final bool hasToken;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _pill(
            Icons.record_voice_over_rounded,
            'Voice',
            voice,
            _Palette.violet,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _pill(
            Icons.auto_awesome_rounded,
            'Model',
            model,
            _Palette.cyan,
          ),
        ),
        const SizedBox(width: 10),
        _pill(
          hasToken ? Icons.verified_rounded : Icons.key_off_rounded,
          'Token',
          hasToken ? 'Set' : 'Missing',
          hasToken ? _Palette.success : _Palette.error,
          compact: true,
        ),
      ],
    );
  }

  Widget _pill(
    IconData icon,
    String label,
    String value,
    Color color, {
    bool compact = false,
  }) {
    return Material(
      color: Colors.white.withValues(alpha: 0.05),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: color),
              if (!compact) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        label.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 9.5,
                          letterSpacing: 1.0,
                          color: _Palette.textMuted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        value,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// Glass card shell
/// ---------------------------------------------------------------------------
class _GlassCard extends StatelessWidget {
  const _GlassCard({
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _CardHeader extends StatelessWidget {
  const _CardHeader({required this.icon, required this.title, this.trailing});
  final IconData icon;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: _Palette.textPrimary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// ---------------------------------------------------------------------------
/// Transcript
/// ---------------------------------------------------------------------------
class _TranscriptCard extends StatelessWidget {
  const _TranscriptCard({required this.transcript});
  final String transcript;

  @override
  Widget build(BuildContext context) {
    final has = transcript.isNotEmpty;
    return _GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _CardHeader(
            icon: Icons.forum_rounded,
            title: 'Last transcript',
          ),
          const SizedBox(height: 14),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: Text(
              has ? transcript : 'Waiting for the first response...',
              key: ValueKey(transcript),
              style: TextStyle(
                fontSize: 17,
                height: 1.55,
                color: has ? _Palette.textPrimary : _Palette.textMuted,
                fontStyle: has ? FontStyle.normal : FontStyle.italic,
                fontWeight: has ? FontWeight.w500 : FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// Usage & cost
/// ---------------------------------------------------------------------------
class _UsageCard extends StatelessWidget {
  const _UsageCard({
    required this.view,
    required this.onViewChanged,
    required this.stats,
    required this.costs,
  });

  final int view;
  final ValueChanged<int> onViewChanged;
  final TokenStats stats;
  final Costs costs;

  @override
  Widget build(BuildContext context) {
    return _GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CardHeader(
            icon: Icons.insights_rounded,
            title: 'Usage & cost',
            trailing: _Segmented(
              value: view,
              labels: const ['This turn', 'Session'],
              onChanged: onViewChanged,
            ),
          ),
          const SizedBox(height: 18),
          // Headline total cost.
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TOTAL ESTIMATED COST',
                      style: TextStyle(
                        fontSize: 10.5,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.w700,
                        color: _Palette.textMuted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: costs.totalCost),
                      duration: const Duration(milliseconds: 500),
                      curve: Curves.easeOutCubic,
                      builder: (context, value, _) => ShaderMask(
                        shaderCallback: (rect) =>
                            _Palette.accentGradient.createShader(rect),
                        child: Text(
                          _money(value),
                          style: const TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: -1,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              _miniCost('Input', costs.inputCost),
              const SizedBox(width: 16),
              _miniCost('Output', costs.outputCost),
            ],
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _StatTile(
                'Audio in',
                _fmt(stats.audioInputTokens),
                _Palette.cyan,
              ),
              _StatTile('Text in', _fmt(stats.textInputTokens), _Palette.cyan),
              _StatTile(
                'Cached',
                _fmt(stats.cachedInputTokens),
                _Palette.textMuted,
              ),
              _StatTile(
                'Audio out',
                _fmt(stats.audioOutputTokens),
                _Palette.violet,
              ),
              _StatTile(
                'Text out',
                _fmt(stats.textOutputTokens),
                _Palette.violet,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 13,
                color: _Palette.textMuted.withValues(alpha: 0.8),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Cost calculations are best-effort estimates.',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontStyle: FontStyle.italic,
                    color: _Palette.textMuted.withValues(alpha: 0.8),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniCost(String label, double value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 9.5,
            letterSpacing: 1,
            fontWeight: FontWeight.w700,
            color: _Palette.textMuted,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          _money(value),
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile(this.label, this.value, this.accent);
  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 96,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: accent,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: _Palette.textMuted,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _Segmented extends StatelessWidget {
  const _Segmented({
    required this.value,
    required this.labels,
    required this.onChanged,
  });

  final int value;
  final List<String> labels;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < labels.length; i++)
            GestureDetector(
              onTap: () => onChanged(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  gradient: value == i ? _Palette.accentGradient : null,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  labels[i],
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: value == i ? Colors.white : _Palette.textMuted,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// Event log
/// ---------------------------------------------------------------------------
class _EventsCard extends StatelessWidget {
  const _EventsCard({required this.events});
  final List<_LoggedEvent> events;

  @override
  Widget build(BuildContext context) {
    return _GlassCard(
      padding: const EdgeInsets.fromLTRB(20, 6, 12, 6),
      child: Material(
        type: MaterialType.transparency,
        child: Theme(
          data: Theme.of(context).copyWith(
            dividerColor: Colors.transparent,
            splashColor: Colors.transparent,
          ),
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(vertical: 8),
            childrenPadding: const EdgeInsets.only(right: 8, bottom: 12),
            iconColor: _Palette.textPrimary,
            collapsedIconColor: _Palette.textMuted,
            title: Row(
              children: [
                const Icon(Icons.terminal_rounded, size: 20),
                const SizedBox(width: 10),
                const Text(
                  'Session Events',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(width: 8),
                if (events.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: _Palette.violet.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${events.length}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: _Palette.violet,
                      ),
                    ),
                  ),
              ],
            ),
            children: [
              if (events.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8, left: 2),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'No events yet.',
                      style: TextStyle(color: _Palette.textMuted),
                    ),
                  ),
                )
              else
                for (final event in events) _EventEntry(event: event),
            ],
          ),
        ),
      ),
    );
  }
}

class _EventEntry extends StatelessWidget {
  const _EventEntry({required this.event});
  final _LoggedEvent event;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(14),
        border: Border(
          left: BorderSide(
            color: _Palette.cyan.withValues(alpha: 0.6),
            width: 3,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            event.timestamp,
            style: TextStyle(
              color: _Palette.cyan.withValues(alpha: 0.8),
              fontSize: 11,
              fontFamily: 'monospace',
            ),
          ),
          const SizedBox(height: 6),
          SelectableText(
            event.body,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 12,
              height: 1.4,
              color: _Palette.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// Formatting helpers
/// ---------------------------------------------------------------------------
String _fmt(int n) {
  final s = n.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return '${n < 0 ? '-' : ''}$buf';
}

String _money(double v) => '\$${v.toStringAsFixed(4)}';
