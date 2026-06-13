import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pricing.dart';
import 'realtime_session.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TalkApp());
}

class TalkApp extends StatelessWidget {
  const TalkApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'OpenAI WebRTC Audio Session',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF007BFF)),
        useMaterial3: true,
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

  String _statusText = '';
  _StatusKind _statusKind = _StatusKind.none;

  String _lastTranscript = '';

  TokenStats _currentStats = const TokenStats();
  Costs _currentCosts = const Costs();
  TokenStats _sessionTotals = const TokenStats();
  Costs _sessionCosts = const Costs();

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
        _statusText = 'Please enter an API token';
      });
      return;
    }
    await _startSession();
  }

  Future<void> _startSession() async {
    setState(() {
      _connecting = true;
      _statusKind = _StatusKind.none;
      _statusText = 'Requesting microphone access...';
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

      setState(() => _statusText = 'Establishing connection...');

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
        _statusText = 'Session established successfully!';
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
    if (active != _audioActive && mounted) {
      setState(() => _audioActive = active);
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
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        title: Row(
          children: [
            _AudioIndicator(active: _audioActive),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'OpenAI WebRTC Audio Session',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              _buildControls(running),
              if (_statusText.isNotEmpty) ...[
                const SizedBox(height: 16),
                _StatusBanner(kind: _statusKind, text: _statusText),
              ],
              const SizedBox(height: 20),
              _buildTranscriptBox(),
              const SizedBox(height: 20),
              _StatsCard(
                title: 'Most recent interaction',
                stats: _currentStats,
                costs: _currentCosts,
              ),
              const SizedBox(height: 20),
              _StatsCard(
                title: 'Session total',
                stats: _sessionTotals,
                costs: _sessionCosts,
              ),
              const SizedBox(height: 8),
              const Text(
                "I'm not 100% confident that these cost calculations are correct.",
                style: TextStyle(fontStyle: FontStyle.italic),
              ),
              const SizedBox(height: 20),
              _buildEvents(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildControls(bool running) {
    final busy = _connecting;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _FieldLabel('OpenAI API Token'),
            TextField(
              controller: _tokenController,
              obscureText: true,
              enabled: !running && !busy,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 15),
            const _FieldLabel('Voice'),
            DropdownButtonFormField<String>(
              initialValue: _voice,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: [
                for (final v in _voices)
                  DropdownMenuItem(value: v, child: Text(_capitalize(v))),
              ],
              onChanged: running || busy
                  ? null
                  : (v) => setState(() => _voice = v ?? _voice),
            ),
            const SizedBox(height: 15),
            const _FieldLabel('Model'),
            DropdownButtonFormField<String>(
              initialValue: _model,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: [
                for (final m in _models)
                  DropdownMenuItem(value: m, child: Text(m)),
              ],
              onChanged: running || busy
                  ? null
                  : (m) => setState(() => _model = m ?? _model),
            ),
            const SizedBox(height: 15),
            _buildDocumentSection(running, busy),
            const SizedBox(height: 15),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                FilledButton(
                  onPressed: busy ? null : _onStartStopPressed,
                  child: Text(running ? 'Stop Session' : 'Start Session'),
                ),
                OutlinedButton(
                  onPressed: running ? _toggleMute : null,
                  child: Text(_micMuted ? 'Unmute Mic' : 'Mute Mic'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDocumentSection(bool running, bool busy) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(top: 8),
        title: const Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'Document context ',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              TextSpan(
                text: '(optional — paste text to talk about)',
                style: TextStyle(color: Color(0xFF666666)),
              ),
            ],
          ),
        ),
        children: [
          const _FieldLabel(
            'Paste a document here before starting the session and the model '
            'will be able to discuss it with you',
          ),
          TextField(
            controller: _documentController,
            enabled: !running && !busy,
            maxLines: 8,
            minLines: 5,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'Paste your document text here...',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTranscriptBox() {
    final hasTranscript = _lastTranscript.isNotEmpty;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(4),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Last transcript',
            style: TextStyle(
              color: Color(0xFFF8FAFC),
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const Divider(color: Color(0x26FFFFFF)),
          const SizedBox(height: 6),
          Text(
            hasTranscript
                ? _lastTranscript
                : 'Waiting for the first response...',
            style: TextStyle(
              color: hasTranscript
                  ? const Color(0xFFF8FAFC)
                  : const Color(0xFF94A3B8),
              fontSize: 18,
              height: 1.5,
              fontStyle: hasTranscript ? FontStyle.normal : FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEvents() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Session Events',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            if (_events.isEmpty)
              const Text(
                'No events yet.',
                style: TextStyle(color: Color(0xFF666666)),
              )
            else
              for (final event in _events) _EventEntry(event: event),
          ],
        ),
      ),
    );
  }

  static String _capitalize(String s) =>
      s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';
}

enum _StatusKind { none, error, success }

class _AudioIndicator extends StatelessWidget {
  const _AudioIndicator({required this.active});
  final bool active;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: active ? const Color(0xFF4CAF50) : const Color(0xFFCCCCCC),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(text, style: const TextStyle(fontWeight: FontWeight.bold)),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.kind, required this.text});
  final _StatusKind kind;
  final String text;

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;
    switch (kind) {
      case _StatusKind.error:
        bg = const Color(0xFFFFEEEE);
        fg = const Color(0xFFCC0000);
      case _StatusKind.success:
        bg = const Color(0xFFEEFFEE);
        fg = const Color(0xFF00AA00);
      case _StatusKind.none:
        bg = const Color(0xFFEEEEEE);
        fg = const Color(0xFF333333);
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(text, style: TextStyle(color: fg)),
    );
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({
    required this.title,
    required this.stats,
    required this.costs,
  });

  final String title;
  final TokenStats stats;
  final Costs costs;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style:
                  const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const Divider(),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final narrow = constraints.maxWidth < 520;
                final sections = [
                  _StatsSection(
                    heading: 'Input tokens',
                    rows: [
                      ('Audio', _fmt(stats.audioInputTokens)),
                      ('Text', _fmt(stats.textInputTokens)),
                      ('Cached', _fmt(stats.cachedInputTokens)),
                    ],
                  ),
                  _StatsSection(
                    heading: 'Output tokens',
                    rows: [
                      ('Audio', _fmt(stats.audioOutputTokens)),
                      ('Text', _fmt(stats.textOutputTokens)),
                    ],
                  ),
                  _StatsSection(
                    heading: 'Costs',
                    rows: [
                      ('Input cost', _money(costs.inputCost)),
                      ('Output cost', _money(costs.outputCost)),
                      ('Total cost', _money(costs.totalCost)),
                    ],
                  ),
                ];
                if (narrow) {
                  return Column(
                    children: [
                      for (final s in sections)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: s,
                        ),
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < sections.length; i++) ...[
                      Expanded(child: sections[i]),
                      if (i < sections.length - 1) const SizedBox(width: 20),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  static String _fmt(int n) {
    final s = n.abs().toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return '${n < 0 ? '-' : ''}$buf';
  }

  static String _money(double v) => '\$${v.toStringAsFixed(4)}';
}

class _StatsSection extends StatelessWidget {
  const _StatsSection({required this.heading, required this.rows});
  final String heading;
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            heading,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFF495057),
            ),
          ),
          const SizedBox(height: 8),
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '${row.$1}: '),
                    TextSpan(
                      text: row.$2,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF007BFF),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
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
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(10),
      decoration: const BoxDecoration(
        color: Color(0xFFF8F9FA),
        border: Border(
          left: BorderSide(color: Color(0xFF007BFF), width: 4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            event.timestamp,
            style: const TextStyle(
              color: Color(0xFF666666),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 5),
          SelectableText(
            event.body,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
