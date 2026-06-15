import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models.dart';
import '../session_controller.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';

class LogsPage extends StatelessWidget {
  const LogsPage({super.key, required this.c});
  final SessionController c;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 720;
    final pad = compact ? 16.0 : 40.0;
    final query = c.searchQuery.trim();
    final searching = query.isNotEmpty;
    final entries = searching
        ? c.transcript
              .where((e) => e.text.toLowerCase().contains(query.toLowerCase()))
              .toList()
        : c.transcript;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.fromLTRB(pad, compact ? 18 : 28, pad, 16),
            children: [
              _header(context),
              const SizedBox(height: 28),
              if (searching) ...[
                _searchBar(entries.length),
                const SizedBox(height: 20),
              ],
              if (entries.isEmpty && searching)
                _noMatches(query)
              else if (entries.isEmpty && !c.isLive)
                _emptyState()
              else ...[
                for (final e in entries) ...[
                  _bubble(e, query),
                  const SizedBox(height: 22),
                ],
                if (!searching && c.isLive) ...[
                  _statRow(),
                  const SizedBox(height: 22),
                ],
              ],
            ],
          ),
        ),
        _composer(compact, pad),
      ],
    );
  }

  Widget _searchBar(int count) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          const Icon(Icons.search_rounded, size: 16, color: AppColors.cyan),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '$count result${count == 1 ? '' : 's'} for "${c.searchQuery.trim()}"',
              style: const TextStyle(color: AppColors.textDim, fontSize: 13),
            ),
          ),
          GestureDetector(
            onTap: () {
              c.searchController.clear();
              c.setSearch('');
            },
            child: const Text(
              'Clear',
              style: TextStyle(
                color: AppColors.cyan,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _noMatches(String query) {
    return Padding(
      padding: const EdgeInsets.only(top: 64),
      child: Center(
        child: Column(
          children: [
            Icon(
              Icons.search_off_rounded,
              size: 48,
              color: AppColors.textFaint.withValues(alpha: 0.6),
            ),
            const SizedBox(height: 14),
            Text(
              'No transcript lines match "$query".',
              style: const TextStyle(color: AppColors.textDim, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }

  /// Builds a Text that highlights occurrences of [query] within [text].
  Widget _highlighted(String text, String query, TextStyle style) {
    if (query.isEmpty) return Text(text, style: style);
    final lower = text.toLowerCase();
    final q = query.toLowerCase();
    final spans = <TextSpan>[];
    var start = 0;
    while (true) {
      final idx = lower.indexOf(q, start);
      if (idx < 0) {
        spans.add(TextSpan(text: text.substring(start)));
        break;
      }
      if (idx > start) spans.add(TextSpan(text: text.substring(start, idx)));
      spans.add(
        TextSpan(
          text: text.substring(idx, idx + q.length),
          style: const TextStyle(
            backgroundColor: Color(0x552DD6E0),
            color: AppColors.text,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
      start = idx + q.length;
    }
    return Text.rich(TextSpan(style: style, children: spans));
  }

  Widget _emptyState() {
    return Padding(
      padding: const EdgeInsets.only(top: 80),
      child: Center(
        child: Column(
          children: [
            Icon(
              Icons.forum_outlined,
              size: 52,
              color: AppColors.textFaint.withValues(alpha: 0.6),
            ),
            const SizedBox(height: 16),
            const Text(
              'No conversation yet',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            const Text(
              'Start a session and your spoken words and the model’s '
              'replies will appear here in real time.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textDim, fontSize: 13.5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final dur = c.elapsed;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Live Conversation Transcript',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 18,
                runSpacing: 6,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.calendar_today_rounded,
                        size: 13,
                        color: AppColors.textDim,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _dateLabel(),
                        style: const TextStyle(
                          color: AppColors.textDim,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.timer_outlined,
                        size: 13,
                        color: AppColors.textDim,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Duration: ${fmtDuration(dur)}',
                        style: const TextStyle(
                          color: AppColors.textDim,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
        GhostButton(
          label: 'Export Log',
          icon: Icons.download_rounded,
          onTap: () => _exportLog(context),
        ),
      ],
    );
  }

  /// Writes the current transcript to a text file in the user's Downloads
  /// folder (or the app documents directory on platforms without one) and
  /// reports the path. Replaces the button's former no-op handler.
  Future<void> _exportLog(BuildContext context) async {
    final entries = c.transcript;
    if (entries.isEmpty) {
      _snack(context, 'Nothing to export yet.');
      return;
    }
    final buf = StringBuffer()
      ..writeln('Talk — conversation transcript')
      ..writeln('Exported: ${DateTime.now().toIso8601String()}')
      ..writeln('Model: ${c.model}   Voice: ${c.voice}')
      ..writeln('');
    for (final e in entries) {
      buf.writeln(
        '[${fmtClock(e.time)}] ${e.isUser ? 'User' : 'Assistant'}: ${e.text}',
      );
    }
    try {
      // getDownloadsDirectory is desktop-oriented and may return null or throw
      // on mobile, so fall back to the always-available app documents dir.
      Directory? dir;
      try {
        dir = await getDownloadsDirectory();
      } catch (_) {
        dir = null;
      }
      dir ??= await getApplicationDocumentsDirectory();
      final stamp = DateTime.now().toIso8601String().replaceAll(
        RegExp(r'[:.]'),
        '-',
      );
      final file = File(p.join(dir.path, 'talk-transcript-$stamp.txt'));
      await file.writeAsString(buf.toString());
      if (context.mounted) _snack(context, 'Transcript saved to ${file.path}');
    } catch (err) {
      if (context.mounted) _snack(context, 'Export failed: $err');
    }
  }

  void _snack(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: AppColors.surfaceAlt,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String _dateLabel() {
    final t = c.transcript.isNotEmpty
        ? c.transcript.first.time
        : DateTime.now();
    const months = [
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
    return '${months[t.month - 1]} ${t.day}, ${t.year}';
  }

  Widget _bubble(TranscriptEntry e, String query) {
    if (e.isUser) {
      return Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              decoration: BoxDecoration(
                color: AppColors.surfaceAlt,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: _highlighted(
                e.text,
                query,
                const TextStyle(fontSize: 15, height: 1.5),
              ),
            ),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _avatar(),
            const SizedBox(width: 12),
            const Text(
              'OPENAI ASSISTANT',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
                color: AppColors.cyan,
              ),
            ),
            const Spacer(),
            Text(
              fmtClock(e.time),
              style: const TextStyle(color: AppColors.textDim, fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.only(left: 44),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(13),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      width: 2.5,
                      color: AppColors.cyan.withValues(alpha: 0.6),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                        child: _highlighted(
                          e.text,
                          query,
                          const TextStyle(fontSize: 15, height: 1.55),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        const Padding(
          padding: EdgeInsets.only(left: 44),
          child: Row(
            children: [
              Icon(
                Icons.auto_awesome_rounded,
                size: 13,
                color: AppColors.green,
              ),
              SizedBox(width: 6),
              Text(
                'Real-time Analysis',
                style: TextStyle(
                  color: AppColors.green,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _avatar() {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        gradient: AppColors.accentGradient,
        borderRadius: BorderRadius.circular(9),
      ),
      child: const Icon(
        Icons.smart_toy_outlined,
        size: 18,
        color: Color(0xFF06222A),
      ),
    );
  }

  Widget _statRow() {
    return Padding(
      padding: const EdgeInsets.only(left: 44),
      child: Row(
        children: [
          Expanded(child: _streamHealth()),
          const SizedBox(width: 20),
          Expanded(child: _processingLoad()),
        ],
      ),
    );
  }

  Widget _streamHealth() {
    final value = c.telemetry.health * 100;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionLabel('Stream Health'),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '${value.toStringAsFixed(1)}%',
                style: const TextStyle(
                  fontSize: 38,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${c.telemetry.packetLoss.toStringAsFixed(2)}% loss',
                style: const TextStyle(
                  color: AppColors.textDim,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: (value / 100).clamp(0.0, 1.0),
              minHeight: 4,
              backgroundColor: AppColors.surfaceAlt,
              valueColor: const AlwaysStoppedAnimation(AppColors.cyan),
            ),
          ),
        ],
      ),
    );
  }

  Widget _processingLoad() {
    final jitter = c.telemetry.jitterMs.round();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionLabel('Processing Load'),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '${jitter}ms',
                style: const TextStyle(
                  fontSize: 38,
                  fontWeight: FontWeight.w800,
                  color: AppColors.violet,
                  letterSpacing: -1,
                ),
              ),
              const SizedBox(width: 10),
              const Text(
                'Avg Jitter',
                style: TextStyle(color: AppColors.textDim, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: List.generate(5, (i) {
              final hts = [6.0, 10.0, 7.0, 14.0, 9.0];
              return Container(
                width: 10,
                height: hts[i],
                margin: const EdgeInsets.only(right: 6),
                decoration: BoxDecoration(
                  color: AppColors.violet.withValues(alpha: 0.4 + i * 0.12),
                  borderRadius: BorderRadius.circular(2),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _composer(bool compact, double pad) {
    return Padding(
      padding: EdgeInsets.fromLTRB(pad, 8, pad, compact ? 12 : 24),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: c.isLive
                ? AppColors.cyan.withValues(alpha: 0.4)
                : AppColors.border,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: c.isLive ? AppColors.cyan : AppColors.textFaint,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 10),
            // The status label, live waveform and attach affordance are
            // desktop-only; phones keep just the dot, field and send button.
            if (!compact) ...[
              Text(
                c.isLive ? 'Live Stream' : 'Offline',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(width: 20),
              const Icon(Icons.mic_rounded, size: 20, color: AppColors.textDim),
              const SizedBox(width: 12),
              SizedBox(
                width: 56,
                height: 24,
                child: Waveform(
                  levels: c.waveform.sublist(c.waveform.length - 12),
                  active: c.audioActive,
                  height: 24,
                ),
              ),
              const SizedBox(width: 16),
            ],
            Expanded(
              child: TextField(
                controller: c.composerController,
                enabled: c.isLive,
                onSubmitted: (_) => c.sendTypedMessage(),
                textInputAction: TextInputAction.send,
                style: const TextStyle(fontSize: 14, color: AppColors.text),
                cursorColor: AppColors.cyan,
                decoration: InputDecoration(
                  isCollapsed: true,
                  border: InputBorder.none,
                  hintText: c.isLive
                      ? 'Type a message or just keep speaking…'
                      : 'Start a session to send a message…',
                  hintStyle: const TextStyle(
                    color: AppColors.textFaint,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
            if (!compact) ...[
              const SizedBox(width: 12),
              const Icon(
                Icons.attach_file_rounded,
                size: 20,
                color: AppColors.textDim,
              ),
            ],
            const SizedBox(width: 14),
            GestureDetector(
              onTap: c.isLive ? c.sendTypedMessage : null,
              child: Opacity(
                opacity: c.isLive ? 1 : 0.5,
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    gradient: AppColors.accentGradient,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.send_rounded,
                    size: 18,
                    color: Color(0xFF06222A),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
