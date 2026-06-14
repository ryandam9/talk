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
                          PulseDot(
                            color: AppColors.green,
                            active: controller.isLive || controller.connecting,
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
              badgeCount: item.page == 1 ? controller.transcript.length : 0,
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

/// Top application bar: brand + transcript search.
class TopBar extends StatelessWidget {
  const TopBar({super.key, required this.controller, required this.onNavigate});

  final SessionController controller;
  final ValueChanged<int> onNavigate;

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
          const Text(
            'Talk',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              color: AppColors.text,
            ),
          ),
          const Spacer(),
          _SearchField(controller: controller, onNavigate: onNavigate),
        ],
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onNavigate});

  final SessionController controller;
  final ValueChanged<int> onNavigate;

  @override
  Widget build(BuildContext context) {
    final hasQuery = controller.searchQuery.isNotEmpty;
    return Container(
      width: 280,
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
          const Icon(
            Icons.search_rounded,
            size: 18,
            color: AppColors.textFaint,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller.searchController,
              style: const TextStyle(fontSize: 13, color: AppColors.text),
              cursorColor: AppColors.cyan,
              onChanged: (v) {
                controller.setSearch(v);
                // Surface results: jump to the Transcripts page while searching.
                if (v.trim().isNotEmpty) onNavigate(1);
              },
              decoration: const InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: 'Search transcript…',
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
              child: const Icon(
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
