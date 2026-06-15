import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../fonts.dart';
import '../models.dart';
import '../session_controller.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key, required this.c});
  final SessionController c;

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  SessionController get c => widget.c;

  /// Index into [c.history] of the session selected for CSV export.
  int? _selected;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, cons) {
        // Use the stacked card layout whenever the wide multi-column table
        // would be cramped (i.e. below the desktop / sidebar breakpoint).
        final compact = cons.maxWidth < 900;
        final pad = compact ? 16.0 : 32.0;
        return ListView(
          padding: EdgeInsets.fromLTRB(pad, compact ? 18 : 28, pad, 32),
          children: [
            _metrics(compact),
            SizedBox(height: compact ? 16 : 24),
            _historyTable(context, compact),
            SizedBox(height: compact ? 16 : 24),
            _throughput(),
          ],
        );
      },
    );
  }

  Widget _metrics(bool compact) {
    final cards = [
      MetricCard(
        label: 'Total Sessions',
        value: fmtInt(c.totalSessions),
        valueColor: AppColors.cyan,
        sub: 'recorded on this device',
      ),
      MetricCard(
        label: 'Total Duration',
        value: fmtHoursLabel(c.totalDuration),
        sub: 'Avg ${_avgMinutes()}m per session',
      ),
      MetricCard(
        label: 'Tokens Consumed',
        value: fmtCompact(c.totalTokens),
        valueColor: AppColors.violet,
        sub: 'across all sessions',
      ),
    ];
    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          cards[0],
          const SizedBox(height: 12),
          cards[1],
          const SizedBox(height: 12),
          cards[2],
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: cards[0]),
        const SizedBox(width: 20),
        Expanded(child: cards[1]),
        const SizedBox(width: 20),
        Expanded(child: cards[2]),
      ],
    );
  }

  String _avgMinutes() {
    if (c.history.isEmpty) return '0';
    final avg = c.totalDuration.inMinutes / c.history.length;
    return avg.toStringAsFixed(0);
  }

  Widget _historyTable(BuildContext context, bool compact) {
    // A RadioGroup ancestor manages selection so the individual Radios don't
    // need the (now deprecated) groupValue/onChanged.
    return RadioGroup<int>(
      groupValue: _selected,
      onChanged: (v) => setState(() => _selected = v),
      child: AppCard(
        padding: EdgeInsets.fromLTRB(
          compact ? 16 : 24,
          compact ? 18 : 22,
          compact ? 16 : 24,
          18,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Session History',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Audit trail of all WebRTC audio interactions',
                        style: TextStyle(
                          color: AppColors.textDim,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                GhostButton(
                  label: 'Export CSV',
                  icon: Icons.download_rounded,
                  onTap: () => _exportCsv(context),
                ),
              ],
            ),
            SizedBox(height: compact ? 16 : 22),
            if (!compact) ...[
              _tableHeader(),
              const Divider(color: AppColors.border, height: 24),
            ],
            for (var i = 0; i < c.history.length; i++) ...[
              compact
                  ? _sessionCard(context, i, c.history[i])
                  : _row(context, i, c.history[i]),
              if (i < c.history.length - 1)
                Divider(
                  color: AppColors.borderSubtle,
                  height: compact ? 18 : 28,
                ),
            ],
            if (c.history.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(
                  child: Text(
                    'No sessions recorded yet.',
                    style: TextStyle(color: AppColors.textFaint),
                  ),
                ),
              ),
            const SizedBox(height: 18),
            if (compact)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _pagination(),
                  const SizedBox(height: 8),
                  const _ApproxCostNote(),
                ],
              )
            else
              Row(
                children: [
                  _pagination(),
                  const Spacer(),
                  const _ApproxCostNote(),
                ],
              ),
          ],
        ),
      ),
    );
  }

  /// Phone-friendly stacked card for one session (replaces the wide table row).
  Widget _sessionCard(BuildContext context, int index, SessionRecord r) {
    final (statusColor, statusLabel) = switch (r.status) {
      SessionStatus.completed => (AppColors.green, 'COMPLETED'),
      SessionStatus.failed => (AppColors.red, 'FAILED'),
      SessionStatus.archived => (AppColors.violet, 'ARCHIVED'),
    };
    final total =
        r.stats.audioInputTokens +
        r.stats.textInputTokens +
        r.stats.cachedInputTokens +
        r.stats.audioOutputTokens +
        r.stats.textOutputTokens;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 12, 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Radio<int>(
                value: index,
                activeColor: AppColors.cyan,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _date(r.startedAt),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_time(r.startedAt)} UTC · ${_dur(r.duration)}',
                      style: const TextStyle(
                        color: AppColors.textDim,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              StatusBadge(label: statusLabel, color: statusColor),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _miniStat('Tokens', fmtCompact(total))),
              const SizedBox(width: 10),
              Expanded(
                child: _miniStat(
                  'Total Cost',
                  money(r.costs.totalCost),
                  color: AppColors.cyan,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Input — Audio ${fmtCompact(r.stats.audioInputTokens)}, '
            'Text ${fmtCompact(r.stats.textInputTokens)}, '
            'Cached ${fmtCompact(r.stats.cachedInputTokens)}\n'
            'Output — Audio ${fmtCompact(r.stats.audioOutputTokens)}, '
            'Text ${fmtCompact(r.stats.textOutputTokens)}',
            style: const TextStyle(
              color: AppColors.textDim,
              fontSize: 12,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => _SessionDetailsDialog(record: r),
              ),
              icon: const Icon(Icons.article_outlined, size: 16),
              label: const Text('Details'),
              style: TextButton.styleFrom(foregroundColor: AppColors.cyan),
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniStat(String label, String value, {Color color = AppColors.text}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(), style: AppText.label),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _tableHeader() {
    const style = AppText.label;
    return Row(
      children: const [
        SizedBox(width: 40),
        Expanded(flex: 20, child: Text('DATE & TIME', style: style)),
        Expanded(flex: 12, child: Text('DURATION', style: style)),
        Expanded(
          flex: 34,
          child: Text('TOKEN BREAKDOWN & COSTS', style: style),
        ),
        Expanded(flex: 14, child: Text('STATUS', style: style)),
        Expanded(
          flex: 10,
          child: Text('ACTIONS', style: style, textAlign: TextAlign.right),
        ),
      ],
    );
  }

  Widget _row(BuildContext context, int index, SessionRecord r) {
    final (statusColor, statusLabel) = switch (r.status) {
      SessionStatus.completed => (AppColors.green, 'COMPLETED'),
      SessionStatus.failed => (AppColors.red, 'FAILED'),
      SessionStatus.archived => (AppColors.violet, 'ARCHIVED'),
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 40,
          child: Align(
            alignment: Alignment.topLeft,
            child: Radio<int>(
              value: index,
              activeColor: AppColors.cyan,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            ),
          ),
        ),
        Expanded(
          flex: 20,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _date(r.startedAt),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '${_time(r.startedAt)} UTC',
                style: const TextStyle(
                  color: AppColors.textDim,
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          flex: 12,
          child: Text(
            _dur(r.duration),
            style: AppFonts.mono(const TextStyle(fontSize: 13.5)),
          ),
        ),
        Expanded(flex: 34, child: _tokenBreakdown(r)),
        Expanded(
          flex: 14,
          child: Align(
            alignment: Alignment.centerLeft,
            child: StatusBadge(label: statusLabel, color: statusColor),
          ),
        ),
        Expanded(
          flex: 10,
          child: Align(
            alignment: Alignment.centerRight,
            child: IconButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => _SessionDetailsDialog(record: r),
              ),
              icon: const Icon(Icons.article_outlined, size: 18),
              color: AppColors.textDim,
              hoverColor: AppColors.cyan.withValues(alpha: 0.1),
              tooltip: 'View session details',
              splashRadius: 20,
            ),
          ),
        ),
      ],
    );
  }

  Widget _tokenBreakdown(SessionRecord r) {
    Widget col(String head, List<(String, String, Color)> rows) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(head, style: AppText.label),
          const SizedBox(height: 4),
          for (final (k, v, c) in rows)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                '$k: $v',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, color: c),
              ),
            ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 122,
          child: col('INPUT', [
            ('Audio', fmtCompact(r.stats.audioInputTokens), AppColors.cyan),
            ('Text', fmtCompact(r.stats.textInputTokens), AppColors.cyan),
            (
              'Cached',
              fmtCompact(r.stats.cachedInputTokens),
              AppColors.textDim,
            ),
          ]),
        ),
        SizedBox(
          width: 108,
          child: col('OUTPUT', [
            ('Audio', fmtCompact(r.stats.audioOutputTokens), AppColors.text),
            ('Text', fmtCompact(r.stats.textOutputTokens), AppColors.text),
          ]),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 18),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                children: [
                  const Text('TOTAL COST  ', style: AppText.label),
                  Text(
                    money(r.costs.totalCost),
                    style: const TextStyle(
                      color: AppColors.cyan,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _pagination() {
    final n = c.history.length;
    return Text(
      n == 0 ? 'No sessions' : 'Showing $n session${n == 1 ? '' : 's'}',
      style: const TextStyle(color: AppColors.textDim, fontSize: 13),
    );
  }

  Widget _throughput() {
    const days = 14;
    final perDay = c.tokensPerDay(days: days);
    final maxTokens = perDay.fold(0, math.max);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Token Throughput',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Tokens consumed per day over the past two weeks',
                      style: TextStyle(
                        color: AppColors.textDim,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              _legend('Tokens / day', AppColors.cyan),
            ],
          ),
          const SizedBox(height: 22),
          if (maxTokens == 0)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'No usage in the past two weeks.',
                style: TextStyle(color: AppColors.textFaint, fontSize: 13),
              ),
            )
          else
            SizedBox(
              height: 56,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(days, (i) {
                  final frac = perDay[i] / maxTokens;
                  final h = 4 + frac * 52;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Container(
                        height: h,
                        decoration: BoxDecoration(
                          color: perDay[i] == 0
                              ? AppColors.textDim.withValues(alpha: 0.2)
                              : AppColors.cyan.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
        ],
      ),
    );
  }

  Widget _legend(String label, Color color) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 7),
      Text(
        label,
        style: const TextStyle(color: AppColors.textDim, fontSize: 12.5),
      ),
    ],
  );

  String _date(DateTime t) {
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

  String _time(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:${t.second.toString().padLeft(2, '0')}';

  String _dur(Duration d) {
    String two(int x) => x.toString().padLeft(2, '0');
    return '${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
  }

  /// Writes the selected session to a CSV file in the Downloads folder (falling
  /// back to the app documents directory) and reports the path.
  Future<void> _exportCsv(BuildContext context) async {
    final idx = _selected;
    if (idx == null || idx < 0 || idx >= c.history.length) {
      _toast(context, 'Select a session to export first.');
      return;
    }
    final r = c.history[idx];
    final csv = _buildCsv(r);
    try {
      Directory? dir;
      try {
        dir = await getDownloadsDirectory();
      } catch (_) {
        // Downloads dir isn't available on every platform (e.g. Android).
      }
      dir ??= await getApplicationDocumentsDirectory();
      final stamp = r.startedAt
          .toIso8601String()
          .split('.')
          .first
          .replaceAll(':', '-');
      final file = File(p.join(dir.path, 'talk_session_$stamp.csv'));
      await file.writeAsString(csv);
      if (context.mounted) _toast(context, 'Exported to ${file.path}');
    } catch (e) {
      if (context.mounted) _toast(context, 'Export failed: $e');
    }
  }

  String _buildCsv(SessionRecord r) {
    String esc(Object? v) {
      final s = '$v';
      if (s.contains(',') || s.contains('"') || s.contains('\n')) {
        return '"${s.replaceAll('"', '""')}"';
      }
      return s;
    }

    String line(List<Object?> cells) => cells.map(esc).join(',');

    final b = StringBuffer();
    b.writeln(line(['Field', 'Value']));
    b.writeln(line(['Started At', r.startedAt.toIso8601String()]));
    b.writeln(line(['Duration', fmtDuration(r.duration)]));
    b.writeln(line(['Status', r.status.name]));
    b.writeln(line(['Model', r.model]));
    b.writeln(line(['Voice', r.voice]));
    b.writeln(line(['Audio Input Tokens', r.stats.audioInputTokens]));
    b.writeln(line(['Text Input Tokens', r.stats.textInputTokens]));
    b.writeln(line(['Cached Input Tokens', r.stats.cachedInputTokens]));
    b.writeln(line(['Audio Output Tokens', r.stats.audioOutputTokens]));
    b.writeln(line(['Text Output Tokens', r.stats.textOutputTokens]));
    b.writeln(line(['Input Cost (USD, approx)', r.costs.inputCost]));
    b.writeln(line(['Output Cost (USD, approx)', r.costs.outputCost]));
    b.writeln(line(['Total Cost (USD, approx)', r.costs.totalCost]));
    if (r.transcript.isNotEmpty) {
      b.writeln();
      b.writeln(line(['Time', 'Role', 'Text']));
      for (final e in r.transcript) {
        b.writeln(line([e.time.toIso8601String(), e.role, e.text]));
      }
    }
    return b.toString();
  }

  void _toast(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: AppColors.surfaceAlt,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

/// Read-only details for a recorded session: metadata, token/cost breakdown,
/// and the saved conversation transcript.
class _SessionDetailsDialog extends StatefulWidget {
  const _SessionDetailsDialog({required this.record});
  final SessionRecord record;

  @override
  State<_SessionDetailsDialog> createState() => _SessionDetailsDialogState();
}

class _SessionDetailsDialogState extends State<_SessionDetailsDialog> {
  final ScrollController _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.record;
    final (statusColor, statusLabel) = switch (r.status) {
      SessionStatus.completed => (AppColors.green, 'COMPLETED'),
      SessionStatus.failed => (AppColors.red, 'FAILED'),
      SessionStatus.archived => (AppColors.violet, 'ARCHIVED'),
    };

    return Dialog(
      backgroundColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600, maxHeight: 660),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text(
                    'Session Details',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(width: 12),
                  StatusBadge(label: statusLabel, color: statusColor),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, size: 20),
                    color: AppColors.textDim,
                    splashRadius: 18,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  _meta('Date', _dt(r.startedAt)),
                  _meta('Duration', fmtDuration(r.duration)),
                  _meta('Model', r.model),
                  _meta('Voice', _cap(r.voice)),
                  _meta('Total cost', money(r.costs.totalCost)),
                ],
              ),
              const SizedBox(height: 16),
              _tokens(r),
              const SizedBox(height: 10),
              const _ApproxCostNote(),
              const Divider(color: AppColors.border, height: 32),
              const SectionLabel('Transcript'),
              const SizedBox(height: 10),
              Flexible(
                child: r.transcript.isEmpty
                    ? const Text(
                        'No transcript was recorded for this session.',
                        style: TextStyle(color: AppColors.textFaint),
                      )
                    : Scrollbar(
                        controller: _scroll,
                        thumbVisibility: true,
                        child: ListView.separated(
                          controller: _scroll,
                          shrinkWrap: true,
                          padding: const EdgeInsets.only(right: 12),
                          itemCount: r.transcript.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (_, i) => _line(r.transcript[i]),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _meta(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label.toUpperCase(), style: AppText.label),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _tokens(SessionRecord r) {
    Widget tile(String label, String value, Color color) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surfaceAlt,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(fontSize: 11, color: AppColors.textDim),
            ),
          ],
        ),
      ),
    );
    final input =
        r.stats.audioInputTokens +
        r.stats.textInputTokens +
        r.stats.cachedInputTokens;
    final output = r.stats.audioOutputTokens + r.stats.textOutputTokens;
    return Row(
      children: [
        tile('Input tokens', fmtCompact(input), AppColors.cyan),
        const SizedBox(width: 12),
        tile('Output tokens', fmtCompact(output), AppColors.violet),
        const SizedBox(width: 12),
        tile('Input cost', money(r.costs.inputCost), AppColors.text),
        const SizedBox(width: 12),
        tile('Output cost', money(r.costs.outputCost), AppColors.text),
      ],
    );
  }

  Widget _line(TranscriptEntry e) {
    final isUser = e.isUser;
    final accent = isUser ? AppColors.cyan : AppColors.violet;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 44,
          child: Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(
              '${e.time.hour.toString().padLeft(2, '0')}:${e.time.minute.toString().padLeft(2, '0')}',
              style: AppFonts.mono(
                TextStyle(
                  fontSize: 12,
                  color: isUser ? AppColors.textDim : AppColors.violet,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            isUser ? Icons.person_rounded : Icons.smart_toy_rounded,
            size: 15,
            color: accent,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              e.text,
              style: TextStyle(
                fontSize: 14,
                height: 1.45,
                color: isUser ? AppColors.textDim : AppColors.text,
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _dt(DateTime t) {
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
    final hh = t.hour.toString().padLeft(2, '0');
    final mm = t.minute.toString().padLeft(2, '0');
    return '${months[t.month - 1]} ${t.day}, ${t.year} · $hh:$mm';
  }

  static String _cap(String s) =>
      s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';
}

/// Small italic note clarifying that all displayed costs are estimates derived
/// from token counts and published prices, not billed amounts.
class _ApproxCostNote extends StatelessWidget {
  const _ApproxCostNote();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: const [
        Icon(Icons.info_outline_rounded, size: 13, color: AppColors.textFaint),
        SizedBox(width: 6),
        Flexible(
          child: Text(
            'Costs are approximate estimates, not exact billed amounts.',
            style: TextStyle(
              color: AppColors.textFaint,
              fontSize: 12,
              fontStyle: FontStyle.italic,
            ),
          ),
        ),
      ],
    );
  }
}
