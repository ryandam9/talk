import 'package:flutter/material.dart';

import 'session_controller.dart';
import 'theme.dart';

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
  NavItem(Icons.graphic_eq_rounded, 'Configuration', 3),
];

const topItems = [
  NavItem(Icons.dashboard_outlined, 'Dashboard', 0),
  NavItem(Icons.receipt_long_outlined, 'Logs', 1),
  NavItem(Icons.history_rounded, 'History', 2),
  NavItem(Icons.settings_outlined, 'Settings', 3),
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
      decoration: const BoxDecoration(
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
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: AppColors.green,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Flexible(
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
                      const Text(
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
              onTap: () => onSelect(item.page),
            ),
          const Spacer(),
          // Start new session.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: _StartButton(controller: controller),
          ),
          const Divider(color: AppColors.border, height: 1),
          _SidebarTile(
            item: const NavItem(Icons.help_outline_rounded, 'Help', -1),
            active: false,
            onTap: () {},
            dense: true,
          ),
          _SidebarTile(
            item: const NavItem(Icons.logout_rounded, 'Sign Out', -1),
            active: false,
            onTap: () {},
            dense: true,
          ),
          const SizedBox(height: 10),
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
  });

  final NavItem item;
  final bool active;
  final VoidCallback onTap;
  final bool dense;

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
                Icon(
                  item.icon,
                  size: 19,
                  color: active ? AppColors.cyan : AppColors.textDim,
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
            gradient: running ? null : AppColors.accentGradient,
            color: running ? AppColors.surfaceAlt : null,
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

/// Top application bar: brand, primary tabs, search, notifications, profile.
class TopBar extends StatelessWidget {
  const TopBar({super.key, required this.current, required this.onSelect});

  final int current;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      decoration: const BoxDecoration(
        color: AppColors.topbar,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                const Flexible(
                  child: Text(
                    'OpenAI WebRTC Manager',
                    overflow: TextOverflow.ellipsis,
                    softWrap: false,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                      color: AppColors.text,
                    ),
                  ),
                ),
                const SizedBox(width: 28),
                for (final item in topItems)
                  _TopTab(
                    label: item.label,
                    active: current == item.page,
                    onTap: () => onSelect(item.page),
                  ),
              ],
            ),
          ),
          _SearchField(),
          const SizedBox(width: 16),
          const Icon(
            Icons.notifications_none_rounded,
            color: AppColors.textDim,
            size: 22,
          ),
          const SizedBox(width: 18),
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: AppColors.surfaceAlt,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.border),
            ),
            child: const Icon(
              Icons.person_outline_rounded,
              size: 18,
              color: AppColors.textDim,
            ),
          ),
        ],
      ),
    );
  }
}

class _TopTab extends StatelessWidget {
  const _TopTab({
    required this.label,
    required this.active,
    required this.onTap,
  });
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? AppColors.text : AppColors.textDim,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              height: 2,
              width: 22,
              decoration: BoxDecoration(
                color: active ? AppColors.cyan : Colors.transparent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 240,
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppColors.border),
      ),
      child: const Row(
        children: [
          Icon(Icons.search_rounded, size: 18, color: AppColors.textFaint),
          SizedBox(width: 8),
          Expanded(
            child: TextField(
              style: TextStyle(fontSize: 13, color: AppColors.text),
              cursorColor: AppColors.cyan,
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: 'Search transcript…',
                hintStyle: TextStyle(color: AppColors.textFaint, fontSize: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
