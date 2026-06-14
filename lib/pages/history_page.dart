import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models.dart';
import '../session_controller.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key, required this.c});
  final SessionController c;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(32, 28, 32, 32),
      children: [
        Row(
          children: [
            Expanded(
              child: MetricCard(
                label: 'Total Sessions',
                value: fmtInt(c.totalSessions),
                valueColor: AppColors.cyan,
                delta: '+12%',
                sub: 'from last month',
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: MetricCard(
                label: 'Total Duration',
                value: fmtHoursLabel(c.totalDuration),
                sub: 'Avg ${_avgMinutes()}m per session',
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: MetricCard(
                label: 'Tokens Consumed',
                value: fmtCompact(c.totalTokens),
                valueColor: AppColors.violet,
                sub: 'Optimization: 94%',
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        _historyTable(),
        const SizedBox(height: 24),
        _throughput(),
      ],
    );
  }

  String _avgMinutes() {
    if (c.history.isEmpty) return '0';
    final avg = c.totalDuration.inMinutes / c.history.length;
    return avg.toStringAsFixed(0);
  }

  Widget _historyTable() {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 18),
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
                      style: TextStyle(color: AppColors.textDim, fontSize: 13),
                    ),
                  ],
                ),
              ),
              GhostButton(
                label: 'Filter',
                icon: Icons.filter_list_rounded,
                onTap: () {},
              ),
              const SizedBox(width: 12),
              GhostButton(
                label: 'Export CSV',
                icon: Icons.download_rounded,
                onTap: () {},
              ),
            ],
          ),
          const SizedBox(height: 22),
          _tableHeader(),
          const Divider(color: AppColors.border, height: 24),
          for (var i = 0; i < c.history.length; i++) ...[
            _row(c.history[i]),
            if (i < c.history.length - 1)
              const Divider(color: AppColors.borderSubtle, height: 28),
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
          _pagination(),
        ],
      ),
    );
  }

  Widget _tableHeader() {
    const style = AppText.label;
    return Row(
      children: const [
        Expanded(flex: 22, child: Text('DATE & TIME', style: style)),
        Expanded(flex: 14, child: Text('DURATION', style: style)),
        Expanded(
          flex: 26,
          child: Text('TOKEN BREAKDOWN & COSTS', style: style),
        ),
        Expanded(flex: 16, child: Text('STATUS', style: style)),
        Expanded(
          flex: 12,
          child: Text('ACTIONS', style: style, textAlign: TextAlign.right),
        ),
      ],
    );
  }

  Widget _row(SessionRecord r) {
    final (statusColor, statusLabel) = switch (r.status) {
      SessionStatus.completed => (AppColors.green, 'COMPLETED'),
      SessionStatus.failed => (AppColors.red, 'FAILED'),
      SessionStatus.archived => (AppColors.violet, 'ARCHIVED'),
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 22,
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
          flex: 14,
          child: Text(
            _dur(r.duration),
            style: const TextStyle(fontFamily: 'monospace', fontSize: 13.5),
          ),
        ),
        Expanded(flex: 26, child: _tokenBreakdown(r)),
        Expanded(
          flex: 16,
          child: Align(
            alignment: Alignment.centerLeft,
            child: StatusBadge(label: statusLabel, color: statusColor),
          ),
        ),
        Expanded(
          flex: 12,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: const [
              Icon(Icons.article_outlined, size: 18, color: AppColors.textDim),
              SizedBox(width: 16),
              Icon(
                Icons.play_circle_outline_rounded,
                size: 18,
                color: AppColors.textDim,
              ),
            ],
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
              child: Text('$k: $v', style: TextStyle(fontSize: 12.5, color: c)),
            ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 90,
          child: col('INPUT', [
            ('A', fmtCompact(r.stats.audioInputTokens), AppColors.cyan),
            ('T', fmtCompact(r.stats.textInputTokens), AppColors.cyan),
            ('C', fmtCompact(r.stats.cachedInputTokens), AppColors.textDim),
          ]),
        ),
        SizedBox(
          width: 80,
          child: col('OUTPUT', [
            ('A', fmtCompact(r.stats.audioOutputTokens), AppColors.text),
            ('T', fmtCompact(r.stats.textOutputTokens), AppColors.text),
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
    return Row(
      children: [
        Text(
          'Showing ${c.history.length} of ${fmtInt(math.max(c.history.length, 1284))} sessions',
          style: const TextStyle(color: AppColors.textDim, fontSize: 13),
        ),
        const Spacer(),
        _pageArrow(Icons.chevron_left_rounded),
        const SizedBox(width: 6),
        _pageNum('1', true),
        _pageNum('2', false),
        _pageNum('3', false),
        const SizedBox(width: 6),
        _pageArrow(Icons.chevron_right_rounded),
      ],
    );
  }

  Widget _pageArrow(IconData i) => Container(
    width: 30,
    height: 30,
    decoration: BoxDecoration(
      color: AppColors.surfaceAlt,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: AppColors.border),
    ),
    child: Icon(i, size: 18, color: AppColors.textDim),
  );

  Widget _pageNum(String n, bool active) => Container(
    width: 30,
    height: 30,
    margin: const EdgeInsets.symmetric(horizontal: 3),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: active ? AppColors.surfaceAlt : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: active ? AppColors.border : Colors.transparent),
    ),
    child: Text(
      n,
      style: TextStyle(
        fontSize: 13,
        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
        color: active ? AppColors.text : AppColors.textDim,
      ),
    ),
  );

  Widget _throughput() {
    final rnd = math.Random(7);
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
                      'Weekly Audio Throughput',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Global region distribution for past 7 days',
                      style: TextStyle(
                        color: AppColors.textDim,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              _legend('US-East', AppColors.cyan),
              const SizedBox(width: 16),
              _legend('EU-West', AppColors.violet),
            ],
          ),
          const SizedBox(height: 22),
          SizedBox(
            height: 56,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(28, (i) {
                final h = 14 + rnd.nextDouble() * 42;
                final useViolet = rnd.nextDouble() > 0.7;
                final c = useViolet
                    ? AppColors.violet
                    : AppColors.textDim.withValues(alpha: 0.35);
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Container(
                      height: h,
                      decoration: BoxDecoration(
                        color: i % 6 == 3
                            ? AppColors.cyan.withValues(alpha: 0.5)
                            : c,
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
}
