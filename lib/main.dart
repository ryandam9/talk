import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'nav.dart';
import 'pages/configuration_page.dart';
import 'pages/events_page.dart';
import 'pages/history_page.dart';
import 'pages/live_session_page.dart';
import 'pages/logs_page.dart';
import 'session_controller.dart';
import 'theme.dart';
import 'widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(TalkApp(controller: SessionController()));
}

class TalkApp extends StatefulWidget {
  const TalkApp({super.key, required this.controller});

  final SessionController controller;

  @override
  State<TalkApp> createState() => _TalkAppState();
}

class _TalkAppState extends State<TalkApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Re-resolve when the OS switches light/dark while the user is on "System".
  @override
  void didChangePlatformBrightness() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final platformBrightness =
        WidgetsBinding.instance.platformDispatcher.platformBrightness;
    return ValueListenableBuilder<String>(
      valueListenable: widget.controller.font,
      builder: (context, fontName, _) {
        return ValueListenableBuilder<AppearanceState>(
          valueListenable: widget.controller.appearance,
          builder: (context, appearance, _) {
            final palette = AppThemes.resolve(
              appearance.themeId,
              appearance.mode,
              platformBrightness,
            );
            // Every widget reads colours through AppColors, so point it at the
            // resolved palette before the tree below is (re)built.
            AppColors.active = palette;
            final dark = palette.brightness == Brightness.dark;
            SystemChrome.setSystemUIOverlayStyle(
              SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                statusBarIconBrightness: dark
                    ? Brightness.light
                    : Brightness.dark,
                systemNavigationBarColor: palette.bg,
                systemNavigationBarIconBrightness: dark
                    ? Brightness.light
                    : Brightness.dark,
              ),
            );
            return MaterialApp(
              title: 'Talk',
              debugShowCheckedModeBanner: false,
              theme: buildAppTheme(palette, fontName),
              home: AppShell(controller: widget.controller),
            );
          },
        );
      },
    );
  }
}

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.controller});
  final SessionController controller;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _page = 0;

  SessionController get c => widget.controller;

  void _select(int page) => setState(() => _page = page);

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return Scaffold(
      backgroundColor: AppColors.bg,
      // On phones the left rail is replaced by a bottom navigation bar.
      bottomNavigationBar: wide
          ? null
          : BottomNav(current: _page, onSelect: _select),
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: c,
          builder: (context, _) {
            return Row(
              children: [
                if (wide)
                  Sidebar(controller: c, current: _page, onSelect: _select),
                Expanded(
                  child: Column(
                    children: [
                      TopBar(
                        controller: c,
                        onNavigate: _select,
                        current: _page,
                      ),
                      if (c.lastError != null)
                        ConnectionWarning(
                          error: c.lastError!,
                          onDismiss: c.clearError,
                          onFix: c.lastError!.pointsToConfig
                              ? () {
                                  c.clearError();
                                  _select(3);
                                }
                              : null,
                        ),
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          switchInCurve: Curves.easeOut,
                          child: KeyedSubtree(
                            key: ValueKey(_page),
                            child: _buildPage(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildPage() {
    switch (_page) {
      case 1:
        return LogsPage(c: c);
      case 2:
        return HistoryPage(c: c);
      case 3:
        return ConfigurationPage(c: c);
      case 4:
        return EventsPage(c: c);
      case 0:
      default:
        return LiveSessionPage(c: c, onNavigate: _select);
    }
  }
}
