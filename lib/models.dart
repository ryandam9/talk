import 'pricing.dart';

/// Live connection telemetry derived from `RTCPeerConnection.getStats()`.
class Telemetry {
  const Telemetry({
    this.rttMs = 0,
    this.jitterMs = 0,
    this.packetLoss = 0,
    this.codec = 'OPUS',
    this.clockRate = 48000,
    this.srtpCipher = 'SRTP_AES_256',
  });

  final double rttMs;
  final double jitterMs;
  final double packetLoss; // percentage 0..100
  final String codec;
  final int clockRate;
  final String srtpCipher;

  String get codecLabel =>
      '${codec.toUpperCase()} @ ${(clockRate / 1000).round()}kHz';

  /// 0..1 health score, mostly driven by packet loss + latency.
  double get health {
    final lossPenalty = (packetLoss / 5).clamp(0.0, 1.0);
    final rttPenalty = (rttMs / 400).clamp(0.0, 1.0);
    return (1 - (lossPenalty * 0.7 + rttPenalty * 0.3)).clamp(0.0, 1.0);
  }
}

/// A single line in the conversation (user or assistant).
class TranscriptEntry {
  TranscriptEntry({required this.role, required this.text, DateTime? time})
    : time = time ?? DateTime.now();

  final String role; // 'user' | 'assistant'
  final String text;
  final DateTime time;

  bool get isUser => role == 'user';

  Map<String, dynamic> toJson() => {
    'role': role,
    'text': text,
    'time': time.toIso8601String(),
  };

  static TranscriptEntry fromJson(Map<String, dynamic> j) => TranscriptEntry(
    role: j['role'] as String? ?? 'assistant',
    text: j['text'] as String? ?? '',
    time: DateTime.tryParse(j['time'] as String? ?? ''),
  );
}

/// A raw realtime event captured from the data channel.
class EventEntry {
  EventEntry(this.timestamp, this.body, {this.type = '', this.seq = 0});
  final String timestamp;
  final String body;
  final String type;

  /// Monotonic per-session sequence number (1-based), stable even as older
  /// events are trimmed from the in-memory buffer.
  final int seq;
}

enum SessionStatus { completed, failed, archived }

/// Classification of a connection/authentication failure, used to drive the
/// warning banner in the UI.
enum SessionErrorKind {
  auth,
  quota,
  rateLimit,
  network,
  permission,
  server,
  unknown,
}

class SessionError {
  const SessionError(this.kind, this.title, this.message);

  final SessionErrorKind kind;
  final String title;
  final String message;

  /// Auth and quota problems are fixed by editing settings, so the banner
  /// offers a shortcut to the Configuration page.
  bool get pointsToConfig =>
      kind == SessionErrorKind.auth || kind == SessionErrorKind.quota;
}

/// A finished session, persisted to the History page.
class SessionRecord {
  SessionRecord({
    required this.startedAt,
    required this.duration,
    required this.stats,
    required this.costs,
    required this.status,
    required this.model,
    required this.voice,
    this.transcript = const [],
  });

  final DateTime startedAt;
  final Duration duration;
  final TokenStats stats;
  final Costs costs;
  final SessionStatus status;
  final String model;
  final String voice;
  final List<TranscriptEntry> transcript;

  Map<String, dynamic> toJson() => {
    'startedAt': startedAt.toIso8601String(),
    'durationMs': duration.inMilliseconds,
    'status': status.name,
    'model': model,
    'voice': voice,
    'audioIn': stats.audioInputTokens,
    'textIn': stats.textInputTokens,
    'cachedIn': stats.cachedInputTokens,
    'audioOut': stats.audioOutputTokens,
    'textOut': stats.textOutputTokens,
    'inputCost': costs.inputCost,
    'outputCost': costs.outputCost,
    'totalCost': costs.totalCost,
    'transcript': transcript.map((e) => e.toJson()).toList(),
  };

  static SessionRecord fromJson(Map<String, dynamic> j) {
    int i(String k) => (j[k] as num?)?.toInt() ?? 0;
    double d(String k) => (j[k] as num?)?.toDouble() ?? 0;
    return SessionRecord(
      startedAt:
          DateTime.tryParse(j['startedAt'] as String? ?? '') ?? DateTime.now(),
      duration: Duration(milliseconds: i('durationMs')),
      status: SessionStatus.values.firstWhere(
        (s) => s.name == j['status'],
        orElse: () => SessionStatus.completed,
      ),
      model: j['model'] as String? ?? 'gpt-realtime-2',
      voice: j['voice'] as String? ?? 'ash',
      stats: TokenStats(
        audioInputTokens: i('audioIn'),
        textInputTokens: i('textIn'),
        cachedInputTokens: i('cachedIn'),
        audioOutputTokens: i('audioOut'),
        textOutputTokens: i('textOut'),
      ),
      costs: Costs(
        inputCost: d('inputCost'),
        outputCost: d('outputCost'),
        totalCost: d('totalCost'),
      ),
      transcript:
          (j['transcript'] as List?)
              ?.map((e) => TranscriptEntry.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
    );
  }
}
