import 'dart:async';

import 'package:flutter/material.dart';

import '../fonts.dart';
import '../models.dart';
import '../session_controller.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';

class LiveSessionPage extends StatelessWidget {
  const LiveSessionPage({super.key, required this.c, this.onNavigate});
  final SessionController c;
  final ValueChanged<int>? onNavigate;

  int get _inputTokens =>
      c.sessionTotals.audioInputTokens +
      c.sessionTotals.textInputTokens +
      c.sessionTotals.cachedInputTokens;
  int get _outputTokens =>
      c.sessionTotals.audioOutputTokens + c.sessionTotals.textOutputTokens;

  @override
  Widget build(BuildContext context) {
    final live = c.isLive;
    return LayoutBuilder(
      builder: (context, cons) {
        // Use the scrolling layout when the viewport is too narrow OR too short
        // for the fixed fill-the-viewport layout (e.g. when the connection
        // warning banner is taking space above it).
        final useCompact = cons.maxWidth < 720 || cons.maxHeight < 760;
        return useCompact ? _compact(context, live) : _wide(context, live);
      },
    );
  }

  /// Wide layout: fills the viewport with the visualizer + side column sharing
  /// a row, and the transcript flexing to fill the rest (no scrolling).
  Widget _wide(BuildContext context, bool live) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 16, 32, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(context, live),
          const SizedBox(height: 14),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 5, child: _visualizer(live)),
                const SizedBox(width: 20),
                SizedBox(
                  width: 320,
                  child: Column(
                    children: [
                      _telemetry(live),
                      const SizedBox(height: 20),
                      _tokenUsage(),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _LiveTranscript(
              c: c,
              onViewLogs: onNavigate == null ? null : () => onNavigate!(1),
            ),
          ),
          const SizedBox(height: 12),
          _footer(live),
        ],
      ),
    );
  }

  /// Phone layout: a single scrolling column with the cards stacked and the
  /// transcript given a fixed height.
  Widget _compact(BuildContext context, bool live) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      children: [
        _header(context, live, compact: true),
        const SizedBox(height: 14),
        // The visualizer uses an Expanded internally, so it needs a bounded
        // height inside the scrolling column.
        SizedBox(height: 300, child: _visualizer(live)),
        const SizedBox(height: 16),
        _telemetry(live),
        const SizedBox(height: 16),
        _tokenUsage(),
        const SizedBox(height: 16),
        SizedBox(
          height: 360,
          child: _LiveTranscript(
            c: c,
            onViewLogs: onNavigate == null ? null : () => onNavigate!(1),
          ),
        ),
        const SizedBox(height: 16),
        _footer(live),
      ],
    );
  }

  Widget _header(BuildContext context, bool live, {bool compact = false}) {
    final badgeColor = c.connecting
        ? AppColors.amber
        : (live ? AppColors.green : AppColors.textFaint);
    final badgeText = c.connecting
        ? 'CONNECTING'
        : (live ? 'CONNECTED' : 'OFFLINE');
    final title = live ? 'Live Session #${_idTail()}' : 'Live Session';

    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: compact ? 24 : 30,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PulseDot(color: badgeColor, active: c.isLive || c.connecting),
                  const SizedBox(width: 6),
                  Text(
                    badgeText,
                    style: TextStyle(
                      color: badgeColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Flexible(
              child: Text(
                live
                    ? '${fmtDuration(c.elapsed)} elapsed'
                    : 'No active session',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.textDim, fontSize: 13),
              ),
            ),
          ],
        ),
      ],
    );

    final muteButton = live
        ? GhostButton(
            label: c.micMuted ? 'Unmute Mic' : 'Mute Mic',
            icon: c.micMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
            active: !c.micMuted,
            expand: compact,
            onTap: c.toggleMute,
          )
        : GhostButton(
            label: c.micMuted ? 'Unmute Mic' : 'Mute Mic',
            icon: Icons.mic_rounded,
            expand: compact,
            onTap: null,
          );
    final primaryButton = live
        ? PrimaryButton(
            label: 'End Session',
            icon: Icons.stop_circle_outlined,
            danger: true,
            expand: compact,
            onTap: () => c.stop(),
          )
        : PrimaryButton(
            label: 'Start Session',
            icon: Icons.graphic_eq_rounded,
            expand: compact,
            onTap: c.connecting ? null : c.start,
          );

    // On phones, stack the actions under the title and let them share the
    // width so the labels never overflow.
    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          titleBlock,
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: muteButton),
              const SizedBox(width: 12),
              Expanded(child: primaryButton),
            ],
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: titleBlock),
        muteButton,
        const SizedBox(width: 12),
        primaryButton,
      ],
    );
  }

  String _idTail() {
    final parts = c.sessionId.split('-');
    return parts.length > 1 ? parts[1] : '842';
  }

  Widget _visualizer(bool live) {
    return AppCard(
      glow: live,
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 8),
          Expanded(
            child: Center(
              child: live
                  ? Waveform(
                      levels: c.waveform,
                      active: c.audioActive,
                      height: 150,
                    )
                  : _idleVisual(),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _visualMeta(
                'SPEAKER',
                live ? '${c.model}\n${_cap(c.voice)} voice' : '—',
              ),
              Container(
                width: 1,
                height: 34,
                margin: const EdgeInsets.symmetric(horizontal: 36),
                color: AppColors.border,
              ),
              _visualMeta('STATE', live ? c.speakerState : 'Idle'),
            ],
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _idleVisual() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.graphic_eq_rounded,
          size: 56,
          color: AppColors.textFaint.withValues(alpha: 0.6),
        ),
        const SizedBox(height: 14),
        const Text(
          'Press Start to open a live voice session',
          style: TextStyle(color: AppColors.textDim, fontSize: 14),
        ),
      ],
    );
  }

  static String _cap(String s) =>
      s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

  Widget _visualMeta(String label, String value) {
    return Column(
      children: [
        Text(label, style: AppText.label),
        const SizedBox(height: 6),
        Text(
          value,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            height: 1.25,
          ),
        ),
      ],
    );
  }

  Widget _telemetry(bool live) {
    final t = c.telemetry;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CardTitle(icon: Icons.speed_rounded, title: 'Engine Telemetry'),
          const SizedBox(height: 14),
          _telemetryRow(
            'Round-trip Latency',
            live ? '${t.rttMs.round()}ms' : '—',
            AppColors.cyan,
            t.rttMs / 200,
          ),
          const Divider(color: AppColors.border, height: 18),
          _telemetryRow(
            'Jitter Buffer',
            live ? '${t.jitterMs.round()}ms' : '—',
            AppColors.violet,
            t.jitterMs / 60,
          ),
          const Divider(color: AppColors.border, height: 18),
          _telemetryRow(
            'Packet Loss',
            live ? '${t.packetLoss.toStringAsFixed(2)}%' : '—',
            t.packetLoss > 1 ? AppColors.red : AppColors.green,
            t.packetLoss / 5,
          ),
        ],
      ),
    );
  }

  Widget _telemetryRow(String label, String value, Color color, double frac) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(color: AppColors.textDim, fontSize: 13.5),
            ),
            Text(
              value,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: frac.clamp(0.04, 1.0),
            minHeight: 3,
            backgroundColor: AppColors.surfaceAlt,
            valueColor: AlwaysStoppedAnimation(color.withValues(alpha: 0.8)),
          ),
        ),
      ],
    );
  }

  Widget _tokenUsage() {
    final total = _inputTokens + _outputTokens;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CardTitle(
            icon: Icons.token_outlined,
            title: 'Token Usage',
            trailing: const Icon(
              Icons.storage_rounded,
              size: 16,
              color: AppColors.textFaint,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              AnimatedCount(
                value: total,
                builder: (v) => Text(
                  fmtCompact(v),
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    color: AppColors.cyan,
                    letterSpacing: -1,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'tokens',
                style: TextStyle(color: AppColors.textDim, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _tokenTile('INPUT', _inputTokens)),
              const SizedBox(width: 12),
              Expanded(child: _tokenTile('OUTPUT', _outputTokens)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tokenTile(String label, int value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppText.label),
          const SizedBox(height: 6),
          AnimatedCount(
            value: value,
            builder: (v) => Text(
              fmtCompact(v),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _footer(bool live) {
    final t = c.telemetry;
    final chips = [
      InfoChip(label: 'Session ID', value: live ? c.sessionId : '—'),
      InfoChip(label: 'Codec', value: live ? t.codecLabel : '—'),
      InfoChip(
        label: 'Encryption',
        value: live ? t.srtpCipher : '—',
        valueColor: live ? AppColors.green : AppColors.textDim,
      ),
      InfoChip(label: 'Mic Bitrate', value: '${c.maxBitrate} kbps'),
    ];
    return LayoutBuilder(
      builder: (context, cons) {
        // Two-per-row on narrow widths, a single row otherwise.
        if (cons.maxWidth < 520) {
          return Column(
            children: [
              Row(
                children: [
                  Expanded(child: chips[0]),
                  const SizedBox(width: 12),
                  Expanded(child: chips[1]),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: chips[2]),
                  const SizedBox(width: 12),
                  Expanded(child: chips[3]),
                ],
              ),
            ],
          );
        }
        return Row(
          children: [
            for (var i = 0; i < chips.length; i++) ...[
              if (i > 0) const SizedBox(width: 14),
              Expanded(child: chips[i]),
            ],
          ],
        );
      },
    );
  }
}

/// Fixed-height, auto-scrolling transcript so the card never grows the page.
class _LiveTranscript extends StatefulWidget {
  const _LiveTranscript({required this.c, this.onViewLogs});
  final SessionController c;
  final VoidCallback? onViewLogs;

  @override
  State<_LiveTranscript> createState() => _LiveTranscriptState();
}

class _LiveTranscriptState extends State<_LiveTranscript> {
  final _scroll = ScrollController();
  int _lastCount = -1;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entries = widget.c.transcript;

    // Auto-scroll to the newest line only when a line is added, and only if the
    // user is already near the bottom (so manual scroll-up isn't yanked back).
    if (entries.length != _lastCount) {
      final wasAtBottom =
          !_scroll.hasClients ||
          _scroll.position.pixels >= _scroll.position.maxScrollExtent - 48;
      _lastCount = entries.length;
      if (wasAtBottom) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scroll.hasClients) {
            _scroll.jumpTo(_scroll.position.maxScrollExtent);
          }
        });
      }
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'REAL-TIME TRANSCRIPT',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                      color: AppColors.textDim,
                    ),
                  ),
                  SizedBox(height: 5),
                  _TranscriptClock(),
                ],
              ),
              const Spacer(),
              if (widget.onViewLogs != null)
                InkWell(
                  onTap: widget.onViewLogs,
                  borderRadius: BorderRadius.circular(6),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'View Full Logs',
                          style: TextStyle(
                            color: AppColors.cyan,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(width: 4),
                        Icon(
                          Icons.arrow_forward_rounded,
                          size: 14,
                          color: AppColors.cyan,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Expanded(
            child: entries.isEmpty
                ? const Align(
                    alignment: Alignment.topLeft,
                    child: Text(
                      'Transcript will appear here once the model responds.',
                      style: TextStyle(color: AppColors.textFaint),
                    ),
                  )
                : Scrollbar(
                    controller: _scroll,
                    thumbVisibility: true,
                    child: ListView.separated(
                      controller: _scroll,
                      padding: const EdgeInsets.only(right: 14),
                      itemCount: entries.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 14),
                      itemBuilder: (_, i) => _line(entries[i]),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _line(TranscriptEntry e) {
    final isUser = e.isUser;
    final accent = isUser ? AppColors.cyan : AppColors.violet;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 64,
          child: Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(
              _hms(e.time),
              style: AppFonts.mono(
                TextStyle(
                  fontSize: 12,
                  color: isUser ? AppColors.textDim : AppColors.violet,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(
            // A person for the speaker, a robot for the assistant.
            isUser ? Icons.person_rounded : Icons.smart_toy_rounded,
            size: 16,
            color: accent,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '"${e.text}"',
              style: TextStyle(
                fontSize: 14.5,
                height: 1.5,
                color: isUser ? AppColors.textDim : AppColors.text,
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _hms(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:${t.second.toString().padLeft(2, '0')}';
}

/// Live ticking date + time shown in the transcript header. The date is set a
/// little larger than the time so it reads as the heading of the two.
class _TranscriptClock extends StatefulWidget {
  const _TranscriptClock();

  @override
  State<_TranscriptClock> createState() => _TranscriptClockState();
}

class _TranscriptClockState extends State<_TranscriptClock> {
  Timer? _timer;
  DateTime _now = DateTime.now();

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = _now;
    String two(int x) => x.toString().padLeft(2, '0');
    final date = '${_months[d.month - 1]} ${d.day}, ${d.year}';
    final time = '${two(d.hour)}:${two(d.minute)}:${two(d.second)}';
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: date,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.text,
            ),
          ),
          TextSpan(
            text: '   ·   $time',
            style: const TextStyle(fontSize: 12, color: AppColors.textDim),
          ),
        ],
      ),
    );
  }
}
