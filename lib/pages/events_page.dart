import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../fonts.dart';
import '../models.dart';
import '../session_controller.dart';
import '../theme.dart';
import '../widgets.dart';

/// Live feed of the raw JSON events streamed over the OpenAI Realtime data
/// channel. Each event the SDK delivers ([SessionController.events]) is rendered
/// as an expandable card, newest first, so the API response can be inspected as
/// it arrives.
class EventsPage extends StatefulWidget {
  const EventsPage({super.key, required this.c});
  final SessionController c;

  @override
  State<EventsPage> createState() => _EventsPageState();
}

class _EventsPageState extends State<EventsPage> {
  SessionController get c => widget.c;

  final _filterController = TextEditingController();
  String _filter = '';

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  /// A category colour keyed off the event `type` prefix so the stream is easy
  /// to scan (errors stand out red, response.* cyan, and so on).
  static Color colorFor(String type) {
    final t = type.toLowerCase();
    if (t.contains('error')) return AppColors.red;
    if (t.startsWith('response')) return AppColors.cyan;
    if (t.startsWith('input_audio') || t.startsWith('conversation')) {
      return AppColors.violet;
    }
    if (t.startsWith('session')) return AppColors.amber;
    if (t.startsWith('rate_limits')) return AppColors.green;
    return AppColors.textDim;
  }

  @override
  Widget build(BuildContext context) {
    final q = _filter.trim().toLowerCase();
    final events = q.isEmpty
        ? c.events
        : c.events
              .where(
                (e) =>
                    e.type.toLowerCase().contains(q) ||
                    e.body.toLowerCase().contains(q),
              )
              .toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 28, 32, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _header(),
              const SizedBox(height: 18),
              _toolbar(events.length),
              const SizedBox(height: 16),
            ],
          ),
        ),
        Expanded(
          child: c.events.isEmpty
              ? _emptyState()
              : events.isEmpty
              ? _noMatches()
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(32, 0, 32, 24),
                  itemCount: events.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final e = events[i];
                    return _EventTile(
                      // Identity key so a tile keeps its expanded state even as
                      // newer events are prepended to the list.
                      key: ObjectKey(e),
                      entry: e,
                      // Sequence number counted from the oldest event so it
                      // reads naturally even though the list is newest-first.
                      seq: c.events.length - c.events.indexOf(e),
                      color: colorFor(e.type),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _header() {
    final live = c.isLive;
    final badgeColor = c.connecting
        ? AppColors.amber
        : (live ? AppColors.green : AppColors.textFaint);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Realtime API Events',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Live JSON events streamed over the OpenAI Realtime data '
                'channel, newest first.',
                style: TextStyle(color: AppColors.textDim, fontSize: 13.5),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: badgeColor.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PulseDot(color: badgeColor, active: live || c.connecting),
              const SizedBox(width: 7),
              Text(
                c.connecting ? 'CONNECTING' : (live ? 'STREAMING' : 'OFFLINE'),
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
      ],
    );
  }

  Widget _toolbar(int shown) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: AppColors.surfaceAlt,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _filter.isNotEmpty
                    ? AppColors.cyan.withValues(alpha: 0.5)
                    : AppColors.border,
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.filter_alt_outlined,
                  size: 16,
                  color: AppColors.textFaint,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _filterController,
                    onChanged: (v) => setState(() => _filter = v),
                    style: const TextStyle(fontSize: 13, color: AppColors.text),
                    cursorColor: AppColors.cyan,
                    decoration: const InputDecoration(
                      isCollapsed: true,
                      border: InputBorder.none,
                      hintText: 'Filter by event type or contents…',
                      hintStyle: TextStyle(
                        color: AppColors.textFaint,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
                if (_filter.isNotEmpty)
                  GestureDetector(
                    onTap: () {
                      _filterController.clear();
                      setState(() => _filter = '');
                    },
                    child: const Icon(
                      Icons.close_rounded,
                      size: 16,
                      color: AppColors.textDim,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 14),
        Text(
          '$shown event${shown == 1 ? '' : 's'}',
          style: const TextStyle(color: AppColors.textDim, fontSize: 13),
        ),
      ],
    );
  }

  Widget _emptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.data_object_rounded,
            size: 52,
            color: AppColors.textFaint.withValues(alpha: 0.6),
          ),
          const SizedBox(height: 16),
          const Text(
            'No events yet',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          const Text(
            'Start a session — every JSON event the Realtime API sends back '
            'will stream in here as it arrives.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textDim, fontSize: 13.5),
          ),
        ],
      ),
    );
  }

  Widget _noMatches() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.search_off_rounded,
            size: 48,
            color: AppColors.textFaint.withValues(alpha: 0.6),
          ),
          const SizedBox(height: 14),
          Text(
            'No events match "${_filter.trim()}".',
            style: const TextStyle(color: AppColors.textDim, fontSize: 14),
          ),
        ],
      ),
    );
  }
}

/// A single expandable event card: a compact header (type + time) that reveals
/// the full pretty-printed JSON body when tapped.
class _EventTile extends StatefulWidget {
  const _EventTile({
    super.key,
    required this.entry,
    required this.seq,
    required this.color,
  });

  final EventEntry entry;
  final int seq;
  final Color color;

  @override
  State<_EventTile> createState() => _EventTileState();
}

class _EventTileState extends State<_EventTile> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final e = widget.entry;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _open
              ? widget.color.withValues(alpha: 0.5)
              : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => _open = !_open),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: widget.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text(
                        e.type.isEmpty ? '(untyped event)' : e.type,
                        overflow: TextOverflow.ellipsis,
                        style: AppFonts.mono(
                          TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: widget.color,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Spacer(),
                    Text(
                      _time(e.timestamp),
                      style: AppFonts.mono(
                        const TextStyle(
                          fontSize: 12,
                          color: AppColors.textDim,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      _open
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 20,
                      color: AppColors.textDim,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_open) ...[
            const Divider(color: AppColors.border, height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '#${widget.seq}',
                        style: const TextStyle(
                          color: AppColors.textFaint,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: e.body));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Event JSON copied'),
                              backgroundColor: AppColors.surfaceAlt,
                              behavior: SnackBarBehavior.floating,
                              width: 220,
                            ),
                          );
                        },
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.copy_rounded,
                                size: 13,
                                color: AppColors.cyan,
                              ),
                              SizedBox(width: 5),
                              Text(
                                'Copy',
                                style: TextStyle(
                                  color: AppColors.cyan,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.bg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: SelectableText(
                      e.body,
                      style: AppFonts.mono(
                        const TextStyle(
                          fontSize: 12.5,
                          height: 1.45,
                          color: AppColors.text,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Pulls a HH:MM:SS label out of the stored ISO-8601 UTC timestamp, falling
  /// back to the raw string if it can't be parsed.
  String _time(String iso) {
    final t = DateTime.tryParse(iso);
    if (t == null) return iso;
    String two(int x) => x.toString().padLeft(2, '0');
    return '${two(t.hour)}:${two(t.minute)}:${two(t.second)} UTC';
  }
}
