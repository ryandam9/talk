import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'nav.dart';
import 'pages/configuration_page.dart';
import 'pages/history_page.dart';
import 'pages/live_session_page.dart';
import 'pages/logs_page.dart';
import 'session_controller.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: AppColors.bg,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final controller = SessionController();

  // Demo helpers for showcasing / screenshots without an API key.
  final env = Platform.environment;
  if (env['TALK_DEMO'] == '1') controller.startSimulation();
  final initialPage = int.tryParse(env['TALK_PAGE'] ?? '') ?? 0;

  runApp(TalkApp(controller: controller, initialPage: initialPage));
}

class TalkApp extends StatelessWidget {
  const TalkApp({super.key, required this.controller, this.initialPage = 0});

  final SessionController controller;
  final int initialPage;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'OpenAI WebRTC Manager',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: AppShell(controller: controller, initialPage: initialPage),
    );
  }
}

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.controller, this.initialPage = 0});
  final SessionController controller;
  final int initialPage;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late int _page = widget.initialPage;

  SessionController get c => widget.controller;

  void _select(int page) => setState(() => _page = page);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          return LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 900;
              return Row(
                children: [
                  if (wide)
                    Sidebar(controller: c, current: _page, onSelect: _select),
                  Expanded(
                    child: Column(
                      children: [
                        TopBar(current: _page, onSelect: _select),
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
          );
        },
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
      case 0:
      default:
        return LiveSessionPage(c: c);
    }
  }
}
