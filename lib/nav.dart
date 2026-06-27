import 'package:flutter/material.dart';

import 'session_controller.dart';
import 'theme.dart';
import 'widgets.dart';

class NavItem {
  const NavItem(this.icon, this.label, this.page);
  final IconData icon;
  final String label;
  final int page;
}

const sidebarItems = [
  NavItem(Icons.mic_none_rounded, 'Live Session', 0),
  NavItem(Icons.subject_rounded, 'Transcripts', 1),
  NavItem(Icons.bar_chart_rounded, 'Analytics', 2),
  NavItem(Icons.data_object_rounded, 'API Events', 4),
  NavItem(Icons.settings_rounded, 'Settings', 3),
];

/// Fixed left navigation rail.
class Sidebar extends StatelessWidget {
  const Sidebar({
    super.key,
    required this.controller,
    required this.current,
    required this.onSelect,
  });

  final SessionController controller;
  final int current;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 248,
      decoration: BoxDecoration(
        color: AppColors.sidebar,
        border: Border(right: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Engine status header.
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    gradient: AppColors.accentGradient,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.psychology_rounded,
                    color: Color(0xFF06222A),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          PulseDot(
                            color: AppColors.green,
                            active: controller.isLive || controller.connecting,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'AI AUDIO ENGINE',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                                color: AppColors.text,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'VAD Enabled',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.textDim,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Nav items.
          for (final item in sidebarItems)
            _SidebarTile(
              item: item,
              active: current == item.page,
              badgeCount: switch (item.page) {
                1 => controller.transcript.length,
                4 => controller.events.length,
                _ => 0,
              },
              onTap: () => onSelect(item.page),
            ),
          const Spacer(),
          // Start new session.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: _StartButton(controller: controller),
          ),
          Divider(color: AppColors.border, height: 1),
          _SidebarTile(
            item: const NavItem(Icons.help_outline_rounded, 'Help', -1),
            active: false,
            onTap: () => showAppHelpDialog(context),
            dense: true,
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }
}

/// Shows the "About Talk" help popup explaining the app and every setting.
Future<void> showAppHelpDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _HelpDialog(),
  );
}

class _HelpDialog extends StatelessWidget {
  const _HelpDialog();

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 680),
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
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      gradient: AppColors.accentGradient,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(
                      Icons.psychology_rounded,
                      color: Color(0xFF06222A),
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'About Talk',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, size: 20),
                    color: AppColors.textDim,
                    splashRadius: 18,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Talk is a dashboard for real-time voice conversations '
                        'with Talk’s Realtime models over a direct WebRTC '
                        'connection. Press Start to stream your microphone to '
                        'the model and hear its spoken replies, with a live '
                        'transcript, engine telemetry and per-session token '
                        'costs. Everything runs from your device — your API key '
                        'and history are stored locally.',
                        style: TextStyle(
                          color: AppColors.textDim,
                          fontSize: 13.5,
                          height: 1.55,
                        ),
                      ),
                      const SizedBox(height: 22),
                      _section(
                        Icons.tune_rounded,
                        'AI Model & Voice',
                        AppColors.cyan,
                      ),
                      const SizedBox(height: 12),
                      _item(
                        'Talk API Token',
                        'Your secret key (sk-…). Sent directly from this device '
                            'to Talk and stored locally — never to any other '
                            'server.',
                      ),
                      _item(
                        'Voice',
                        'The synthesized voice the model speaks its replies in.',
                      ),
                      _item(
                        'Model',
                        'The Realtime model that powers the live conversation.',
                      ),
                      _item(
                        'Interface Font',
                        'Typeface used across the entire dashboard.',
                      ),
                      _item(
                        'Transcribe Model',
                        'Model used to transcribe your speech into the live '
                            'transcript.',
                      ),
                      _item(
                        'Session Context',
                        'Background information or instructions handed to the '
                            'model at the start of every session.',
                      ),
                      const SizedBox(height: 14),
                      _section(
                        Icons.palette_outlined,
                        'Appearance',
                        AppColors.cyan,
                      ),
                      const SizedBox(height: 12),
                      _item(
                        'Mode',
                        'Light, Dark or System. Applies to the bird palettes; '
                            'the default Talk theme always stays dark.',
                      ),
                      _item(
                        'Theme',
                        'The dashboard colour palette — the original Talk look '
                            'or one of the Australian-bird palettes.',
                      ),
                      const SizedBox(height: 14),
                      _section(
                        Icons.dns_rounded,
                        'Connection',
                        AppColors.violet,
                      ),
                      const SizedBox(height: 12),
                      _item(
                        'STUN / TURN server',
                        'ICE server passed to the WebRTC peer connection. STUN '
                            'discovers your network path; TURN relays audio when '
                            'a direct connection isn’t possible.',
                      ),
                      _item(
                        'TURN Username & Credential',
                        'Credentials for your TURN server, if it requires '
                            'authentication.',
                      ),
                      _item(
                        'Mic Sensitivity',
                        'Tunes server voice-activity detection — how readily '
                            'incoming audio is treated as speech. Lower it for '
                            'noisy rooms, raise it if soft speech is missed.',
                      ),
                      _item(
                        'Max Mic Bitrate',
                        'Upper bound on the Opus encoding bitrate for your '
                            'microphone audio.',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerRight,
                child: PrimaryButton(
                  label: 'Got it',
                  icon: Icons.check_rounded,
                  onTap: () => Navigator.of(context).pop(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _section(IconData icon, String title, Color color) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 15, color: color),
        ),
        const SizedBox(width: 10),
        Text(
          title.toUpperCase(),
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            color: AppColors.text,
          ),
        ),
      ],
    );
  }

  static Widget _item(String name, String desc) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, left: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            name,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            desc,
            style: TextStyle(
              fontSize: 12.5,
              color: AppColors.textDim,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarTile extends StatelessWidget {
  const _SidebarTile({
    required this.item,
    required this.active,
    required this.onTap,
    this.dense = false,
    this.badgeCount = 0,
  });

  final NavItem item;
  final bool active;
  final VoidCallback onTap;
  final bool dense;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: dense ? 1 : 3),
      child: Material(
        color: active
            ? AppColors.cyan.withValues(alpha: 0.10)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: 14,
              vertical: dense ? 11 : 12,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border(
                left: BorderSide(
                  color: active ? AppColors.cyan : Colors.transparent,
                  width: 2.5,
                ),
              ),
            ),
            child: Row(
              children: [
                Badge(
                  isLabelVisible: badgeCount > 0,
                  backgroundColor: AppColors.cyan,
                  textColor: const Color(0xFF06222A),
                  label: Text(badgeCount > 99 ? '99+' : '$badgeCount'),
                  child: Icon(
                    item.icon,
                    size: 19,
                    color: active ? AppColors.cyan : AppColors.textDim,
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Text(
                    item.label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                      color: active ? AppColors.cyan : AppColors.textDim,
                    ),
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

class _StartButton extends StatelessWidget {
  const _StartButton({required this.controller});
  final SessionController controller;

  @override
  Widget build(BuildContext context) {
    final running = controller.isRunning || controller.connecting;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: controller.connecting ? null : controller.start,
        borderRadius: BorderRadius.circular(12),
        child: Ink(
          decoration: BoxDecoration(
            // Single solid accent fill (no gradient) when idle.
            color: running ? AppColors.surfaceAlt : AppColors.cyan,
            borderRadius: BorderRadius.circular(12),
            border: running ? Border.all(color: AppColors.border) : null,
          ),
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                running ? Icons.stop_rounded : Icons.add_rounded,
                size: 19,
                color: running ? AppColors.text : const Color(0xFF06222A),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  running ? 'Stop Session' : 'Start New Session',
                  overflow: TextOverflow.ellipsis,
                  softWrap: false,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: running ? AppColors.text : const Color(0xFF06222A),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom navigation shown on narrow (phone) layouts in place of the left
/// rail, so every page stays reachable without a sidebar.
class BottomNav extends StatelessWidget {
  const BottomNav({super.key, required this.current, required this.onSelect});

  final int current;
  final ValueChanged<int> onSelect;

  /// Shorter labels so the selected destination never clips on a phone.
  static String _short(String label) => switch (label) {
    'Live Session' => 'Live',
    'API Events' => 'Events',
    _ => label,
  };

  @override
  Widget build(BuildContext context) {
    var selected = sidebarItems.indexWhere((i) => i.page == current);
    if (selected < 0) selected = 0;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.sidebar,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: AppColors.sidebar,
          indicatorColor: AppColors.cyan.withValues(alpha: 0.16),
          surfaceTintColor: Colors.transparent,
          labelTextStyle: WidgetStateProperty.resolveWith(
            (s) => TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: s.contains(WidgetState.selected)
                  ? AppColors.cyan
                  : AppColors.textDim,
            ),
          ),
          iconTheme: WidgetStateProperty.resolveWith(
            (s) => IconThemeData(
              size: 22,
              color: s.contains(WidgetState.selected)
                  ? AppColors.cyan
                  : AppColors.textDim,
            ),
          ),
        ),
        child: NavigationBar(
          height: 62,
          selectedIndex: selected,
          labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
          onDestinationSelected: (i) => onSelect(sidebarItems[i].page),
          destinations: [
            for (final it in sidebarItems)
              NavigationDestination(
                icon: Icon(it.icon),
                label: _short(it.label),
              ),
          ],
        ),
      ),
    );
  }
}

/// Top application bar: brand + transcript/event search.
class TopBar extends StatelessWidget {
  const TopBar({
    super.key,
    required this.controller,
    required this.onNavigate,
    required this.current,
  });

  final SessionController controller;
  final ValueChanged<int> onNavigate;

  /// Currently visible page, so search doesn't navigate away from a page that
  /// already searches its own content (Transcripts, API Events).
  final int current;

  @override
  Widget build(BuildContext context) {
    // On phones the left rail is hidden, so expose Help here instead.
    final narrow = MediaQuery.sizeOf(context).width < 900;
    return Container(
      height: 64,
      decoration: BoxDecoration(
        color: AppColors.topbar,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Text(
            'Talk',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              color: AppColors.text,
            ),
          ),
          const SizedBox(width: 12),
          const Spacer(),
          // Search takes the spare width but never grows past 280px.
          Flexible(
            flex: 6,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 280),
              child: _SearchField(
                controller: controller,
                onNavigate: onNavigate,
                current: current,
              ),
            ),
          ),
          if (narrow) ...[
            const SizedBox(width: 4),
            IconButton(
              onPressed: () => showAppHelpDialog(context),
              icon: const Icon(Icons.help_outline_rounded, size: 20),
              color: AppColors.textDim,
              tooltip: 'Help',
            ),
          ],
        ],
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onNavigate,
    required this.current,
  });

  final SessionController controller;
  final ValueChanged<int> onNavigate;
  final int current;

  @override
  Widget build(BuildContext context) {
    final hasQuery = controller.searchQuery.isNotEmpty;
    return Container(
      width: double.infinity,
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: hasQuery
              ? AppColors.cyan.withValues(alpha: 0.5)
              : AppColors.border,
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.search_rounded, size: 18, color: AppColors.textFaint),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller.searchController,
              style: TextStyle(fontSize: 13, color: AppColors.text),
              cursorColor: AppColors.cyan,
              onChanged: (v) {
                controller.setSearch(v);
                // Surface results by jumping to Transcripts — but only from
                // pages that don't already search their own content (1 =
                // Transcripts, 4 = API Events).
                if (v.trim().isNotEmpty && current != 1 && current != 4) {
                  onNavigate(1);
                }
              },
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: 'Search transcripts & events…',
                hintStyle: TextStyle(color: AppColors.textFaint, fontSize: 13),
              ),
            ),
          ),
          if (hasQuery)
            GestureDetector(
              onTap: () {
                controller.searchController.clear();
                controller.setSearch('');
              },
              child: Icon(
                Icons.close_rounded,
                size: 16,
                color: AppColors.textDim,
              ),
            ),
        ],
      ),
    );
  }
}
