import 'dart:async';
import 'dart:convert';

import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:http/http.dart' as http;

import 'models.dart';
import 'pricing.dart';

/// Thrown when the OpenAI realtime handshake returns a non-2xx response.
/// Carries the HTTP status and the parsed `error.code` / `error.message`.
class RealtimeHttpException implements Exception {
  RealtimeHttpException(this.statusCode, this.code, this.message);

  final int statusCode;
  final String? code;
  final String message;

  factory RealtimeHttpException.parse(int statusCode, String body) {
    String message = body.trim();
    String? code;
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded['error'] is Map) {
        final error = decoded['error'] as Map;
        message = (error['message'] as String?)?.trim().isNotEmpty == true
            ? error['message'] as String
            : message;
        code = (error['code'] ?? error['type'])?.toString();
      }
    } catch (_) {
      // Non-JSON body — keep the raw text.
    }
    if (message.isEmpty) message = 'HTTP $statusCode';
    return RealtimeHttpException(statusCode, code, message);
  }

  @override
  String toString() => 'RealtimeHttpException($statusCode, $code): $message';
}

/// Manages a single OpenAI Realtime WebRTC audio session.
///
/// This is a direct port of the connection flow in the original
/// openai-webrtc.html: capture the microphone, create an [RTCPeerConnection]
/// with an `oai-events` data channel, exchange SDP with
/// `https://api.openai.com/v1/realtime/calls`, and surface the resulting
/// events to the UI.
class RealtimeSession {
  RealtimeSession({
    required this.token,
    required this.voice,
    required this.model,
    required this.transcriptionModel,
    required this.vadThreshold,
    required this.vadSilenceMs,
    required this.documentText,
    required this.onEvent,
    required this.onResponseDone,
    required this.onTranscript,
    required this.onAudioLevel,
    this.onUserTranscript,
    this.onTelemetry,
    this.iceServers = const [],
    this.maxAudioBitrateKbps = 0,
  });

  final String token;
  final String voice;
  final String model;

  /// Input speech-to-text model used for `audio.input.transcription`.
  final String transcriptionModel;

  /// Server-VAD activation threshold (0..1) and trailing-silence window (ms).
  /// Higher values make the server less likely to treat background noise or
  /// echo as a user turn.
  final double vadThreshold;
  final int vadSilenceMs;
  final String documentText;

  /// Extra ICE servers (STUN/TURN) supplied by the user, passed to the peer
  /// connection. OpenAI also returns its own relay in the SDP answer.
  final List<Map<String, dynamic>> iceServers;

  /// Optional cap applied to the outgoing audio encoding (0 = no cap).
  final int maxAudioBitrateKbps;

  /// Called for every JSON event received on the data channel.
  final void Function(Map<String, dynamic> event) onEvent;

  /// Called with the per-interaction token stats parsed from a
  /// `response.done` event that carries usage information.
  final void Function(TokenStats stats) onResponseDone;

  /// Called with the latest model transcript text.
  final void Function(String transcript) onTranscript;

  /// Called periodically (0..1) with the local microphone audio level.
  final void Function(double level) onAudioLevel;

  /// Called when the user's spoken input is transcribed by the API.
  final void Function(String transcript)? onUserTranscript;

  /// Called periodically with live connection telemetry from getStats.
  final void Function(Telemetry telemetry)? onTelemetry;

  String _codec = 'OPUS';
  int _clockRate = 48000;
  String _srtpCipher = 'SRTP_AES_256';

  RTCPeerConnection? _pc;
  RTCDataChannel? _dataChannel;
  MediaStream? _localStream;
  MediaStream? _remoteStream;
  Timer? _statsTimer;
  bool _micMuted = false;
  bool _channelOpen = false;

  bool get isActive => _pc != null;
  bool get micMuted => _micMuted;

  static const _endpoint = 'https://api.openai.com/v1/realtime/calls';

  /// Establishes the session. Throws on failure; resources are released
  /// automatically before the error propagates so a failed attempt can't leak
  /// the microphone or peer connection.
  Future<void> start() async {
    try {
      await _connect();
    } catch (_) {
      await stop();
      rethrow;
    }
  }

  Future<void> _connect() async {
    final pc = await createPeerConnection(<String, dynamic>{
      'iceServers': iceServers,
    });
    _pc = pc;

    // Play back the remote audio track. flutter_webrtc routes received audio
    // to the platform's default output automatically; we hold a reference so
    // the stream is not garbage collected.
    pc.onTrack = (RTCTrackEvent event) {
      if (event.streams.isNotEmpty) {
        _remoteStream = event.streams[0];
      }
    };

    // Capture the microphone with acoustic echo cancellation, noise
    // suppression and auto gain control explicitly enabled.
    //
    // The original web tool passes `audio: true`, but in a *browser* that bare
    // boolean already resolves to echoCancellation/noiseSuppression/
    // autoGainControl = true (the W3C getUserMedia default), which is why it
    // never hears itself. On the native flutter_webrtc targets (Android / Linux
    // desktop) the boolean does NOT reliably engage the audio processing
    // module: the model's own reply, played out of the speaker, leaks back into
    // the microphone, the server-side VAD treats that echo as a fresh user
    // turn, and the model answers itself — surfacing as "random gibberish"
    // while the user is silent. Requesting the constraints as an explicit map
    // turns the processing on across platforms. We pass both the flat W3C keys
    // (read by the desktop audio-options mapping) and the legacy `goog*` keys
    // in the optional list (the shape Android's MediaConstraints parser reads);
    // they are optional so an unrecognised key can never fail the capture.
    _localStream = await navigator.mediaDevices.getUserMedia(<String, dynamic>{
      'audio': <String, dynamic>{
        'echoCancellation': true,
        'noiseSuppression': true,
        'autoGainControl': true,
        'optional': <dynamic>[
          <String, dynamic>{'echoCancellation': true},
          <String, dynamic>{'googEchoCancellation': true},
          <String, dynamic>{'googEchoCancellation2': true},
          <String, dynamic>{'googNoiseSuppression': true},
          <String, dynamic>{'googAutoGainControl': true},
          <String, dynamic>{'googHighpassFilter': true},
        ],
      },
      'video': false,
    });
    for (final track in _localStream!.getTracks()) {
      await pc.addTrack(track, _localStream!);
    }

    // Data channel for realtime events.
    final dc = await pc.createDataChannel('oai-events', RTCDataChannelInit());
    _dataChannel = dc;

    dc.onDataChannelState = (RTCDataChannelState state) {
      _channelOpen = state == RTCDataChannelState.RTCDataChannelOpen;
      if (state == RTCDataChannelState.RTCDataChannelOpen &&
          documentText.isNotEmpty) {
        dc.send(
          RTCDataChannelMessage(
            jsonEncode(<String, dynamic>{
              'type': 'conversation.item.create',
              'item': <String, dynamic>{
                'type': 'message',
                'role': 'user',
                'content': <dynamic>[
                  <String, dynamic>{
                    'type': 'input_text',
                    'text':
                        'The user has provided the following document. They want to '
                        'have a conversation about it. Refer to it when answering '
                        'their questions.\n\n<document>\n$documentText\n</document>',
                  },
                ],
              },
            }),
          ),
        );
      }
    };

    dc.onMessage = (RTCDataChannelMessage message) {
      _handleEvent(message.text);
    };

    // Offer / answer exchange with OpenAI.
    final offer = await pc.createOffer(<String, dynamic>{});
    await pc.setLocalDescription(offer);

    final request = http.MultipartRequest('POST', Uri.parse(_endpoint))
      ..headers['Authorization'] = 'Bearer $token'
      ..fields['sdp'] = offer.sdp ?? ''
      ..fields['session'] = jsonEncode(<String, dynamic>{
        'type': 'realtime',
        'model': model,
        'audio': <String, dynamic>{
          'input': <String, dynamic>{
            'transcription': <String, dynamic>{'model': transcriptionModel},
            // Server voice-activity detection. A tuned threshold / silence
            // window stops the model opening a turn on background noise or
            // echo — i.e. replying while the user is silent.
            'turn_detection': <String, dynamic>{
              'type': 'server_vad',
              'threshold': vadThreshold,
              'prefix_padding_ms': 300,
              'silence_duration_ms': vadSilenceMs,
            },
          },
          'output': <String, dynamic>{'voice': voice},
        },
      });

    final streamed = await request.send();
    final body = await streamed.stream.bytesToString();
    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      throw RealtimeHttpException.parse(streamed.statusCode, body);
    }

    await pc.setRemoteDescription(RTCSessionDescription(body, 'answer'));

    await _applyAudioBitrate();
    _startAudioLevelPolling();
  }

  /// Caps the outgoing audio encoding bitrate via the sender parameters.
  /// Best-effort: platform differences are swallowed rather than failing the
  /// session.
  Future<void> _applyAudioBitrate() async {
    final pc = _pc;
    if (pc == null || maxAudioBitrateKbps <= 0) return;
    try {
      final senders = await pc.getSenders();
      for (final sender in senders) {
        if (sender.track?.kind != 'audio') continue;
        final params = sender.parameters;
        final existing = params.encodings;
        final encodings = (existing == null || existing.isEmpty)
            ? [RTCRtpEncoding(maxBitrate: maxAudioBitrateKbps * 1000)]
            : existing
                  .map(
                    (e) => RTCRtpEncoding(
                      rid: e.rid,
                      active: e.active,
                      maxBitrate: maxAudioBitrateKbps * 1000,
                      minBitrate: e.minBitrate,
                      maxFramerate: e.maxFramerate,
                      numTemporalLayers: e.numTemporalLayers,
                      scaleResolutionDownBy: e.scaleResolutionDownBy,
                    ),
                  )
                  .toList();
        params.encodings = encodings;
        await sender.setParameters(params);
      }
    } catch (_) {
      // Bitrate capping is best-effort.
    }
  }

  void _handleEvent(String? data) {
    if (data == null) return;
    try {
      final decoded = jsonDecode(data);
      if (decoded is! Map<String, dynamic>) return;

      // User speech transcription (when input audio transcription is enabled).
      final type = decoded['type'];
      if (type == 'conversation.item.input_audio_transcription.completed') {
        final t = decoded['transcript'];
        if (t is String && t.trim().isNotEmpty) {
          onUserTranscript?.call(t.trim());
        }
      }

      // Always surface the raw event first so nothing is dropped from the log
      // even if usage parsing below hits an unexpected shape.
      onEvent(decoded);

      if (decoded['type'] == 'response.done' && decoded['response'] is Map) {
        final transcript = _extractLastTranscript(decoded);
        if (transcript != null) {
          onTranscript(transcript);
        }

        final response = decoded['response'] as Map;
        final usage = response['usage'];
        if (usage is Map) {
          final inputDetails =
              (usage['input_token_details'] as Map?) ?? const {};
          final outputDetails =
              (usage['output_token_details'] as Map?) ?? const {};
          final cachedDetails =
              (inputDetails['cached_tokens_details'] as Map?) ?? const {};

          int asInt(dynamic v) => (v as num?)?.toInt() ?? 0;

          final stats = TokenStats(
            audioInputTokens:
                asInt(inputDetails['audio_tokens']) -
                asInt(cachedDetails['audio_tokens']),
            textInputTokens:
                asInt(inputDetails['text_tokens']) -
                asInt(cachedDetails['text_tokens']),
            cachedInputTokens: asInt(inputDetails['cached_tokens']),
            audioOutputTokens: asInt(outputDetails['audio_tokens']),
            textOutputTokens: asInt(outputDetails['text_tokens']),
          );
          onResponseDone(stats);
        }
      }
    } catch (_) {
      // Mirror the original's silent catch on parse errors.
    }
  }

  /// Walks the response output items to find the most recent transcript,
  /// matching `extractLastTranscript` from the original app.
  String? _extractLastTranscript(Map<String, dynamic> eventData) {
    final response = eventData['response'];
    if (response is! Map<String, dynamic>) return null;
    final outputs = response['output'];
    if (outputs is! List) return null;

    for (var i = outputs.length - 1; i >= 0; i--) {
      final item = outputs[i];
      if (item is! Map<String, dynamic>) continue;
      final content = item['content'];
      if (content is! List) continue;

      for (var j = content.length - 1; j >= 0; j--) {
        final part = content[j];
        if (part is Map<String, dynamic>) {
          final transcript = part['transcript'];
          if (transcript is String && transcript.trim().isNotEmpty) {
            return transcript.trim();
          }
        }
      }
    }
    return null;
  }

  /// Polls getStats for the local microphone audio level so the UI can show
  /// an activity indicator (the original used a Web Audio FFT analyser).
  void _startAudioLevelPolling() {
    _statsTimer = Timer.periodic(const Duration(milliseconds: 200), (_) async {
      final pc = _pc;
      if (pc == null) return;
      try {
        final reports = await pc.getStats();
        double level = 0;
        double rttMs = 0;
        double jitterMs = 0;
        double packetLoss = 0;
        num? num_(Object? v) => v is num ? v : num.tryParse('$v');

        for (final report in reports) {
          final values = report.values;
          final type = report.type;

          if ((type == 'media-source' || type == 'outbound-rtp') &&
              values['audioLevel'] is num) {
            final l = (values['audioLevel'] as num).toDouble();
            if (l > level) level = l;
          }

          if (type == 'remote-inbound-rtp') {
            final rtt = num_(values['roundTripTime']);
            if (rtt != null && rtt > 0) rttMs = rtt.toDouble() * 1000;
            final jit = num_(values['jitter']);
            if (jit != null) jitterMs = jit.toDouble() * 1000;
            final frac = num_(values['fractionLost']);
            if (frac != null) packetLoss = frac.toDouble() * 100;
          }
          if (type == 'inbound-rtp' && values['jitter'] is num) {
            jitterMs = (values['jitter'] as num).toDouble() * 1000;
          }
          if (type == 'candidate-pair' && rttMs == 0) {
            final rtt = num_(values['currentRoundTripTime']);
            if (rtt != null && rtt > 0) rttMs = rtt.toDouble() * 1000;
          }
          if (type == 'codec' && values['mimeType'] is String) {
            final mime = values['mimeType'] as String;
            _codec = mime.split('/').last;
            final clock = num_(values['clockRate']);
            if (clock != null) _clockRate = clock.toInt();
          }
          if (type == 'transport') {
            final cipher = values['srtpCipher'] ?? values['dtlsCipher'];
            if (cipher is String && cipher.isNotEmpty) _srtpCipher = cipher;
          }
        }

        onAudioLevel(level);
        onTelemetry?.call(
          Telemetry(
            rttMs: rttMs,
            jitterMs: jitterMs,
            packetLoss: packetLoss,
            codec: _codec,
            clockRate: _clockRate,
            srtpCipher: _srtpCipher,
          ),
        );
      } catch (_) {
        // Ignore stats errors.
      }
    });
  }

  /// Sends a typed user message over the data channel and asks the model to
  /// respond. Returns false if the channel isn't open yet (so the caller can
  /// avoid echoing an unsent line into the transcript).
  bool sendText(String text) {
    final dc = _dataChannel;
    final trimmed = text.trim();
    if (dc == null || !_channelOpen || trimmed.isEmpty) return false;
    try {
      dc.send(
        RTCDataChannelMessage(
          jsonEncode(<String, dynamic>{
            'type': 'conversation.item.create',
            'item': <String, dynamic>{
              'type': 'message',
              'role': 'user',
              'content': <dynamic>[
                <String, dynamic>{'type': 'input_text', 'text': trimmed},
              ],
            },
          }),
        ),
      );
      // The document injection only adds context; a typed message is a turn the
      // user expects a reply to, so explicitly request one.
      dc.send(
        RTCDataChannelMessage(
          jsonEncode(<String, dynamic>{'type': 'response.create'}),
        ),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Toggles the microphone mute state and returns the new state.
  bool toggleMute() {
    _micMuted = !_micMuted;
    final stream = _localStream;
    if (stream != null) {
      for (final track in stream.getAudioTracks()) {
        track.enabled = !_micMuted;
      }
    }
    return _micMuted;
  }

  /// Tears down the session and releases all resources.
  Future<void> stop() async {
    _statsTimer?.cancel();
    _statsTimer = null;

    try {
      await _dataChannel?.close();
    } catch (_) {}
    _dataChannel = null;
    _channelOpen = false;

    final stream = _localStream;
    if (stream != null) {
      for (final track in stream.getTracks()) {
        await track.stop();
      }
      await stream.dispose();
    }
    _localStream = null;

    try {
      await _remoteStream?.dispose();
    } catch (_) {}
    _remoteStream = null;

    try {
      await _pc?.close();
    } catch (_) {}
    _pc = null;
    _micMuted = false;
  }
}
