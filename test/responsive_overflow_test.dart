import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:talk/main.dart';
import 'package:talk/pages/configuration_page.dart';
import 'package:talk/pages/events_page.dart';
import 'package:talk/pages/history_page.dart';
import 'package:talk/pages/live_session_page.dart';
import 'package:talk/pages/logs_page.dart';
import 'package:talk/session_controller.dart';
import 'package:talk/theme.dart';

/// Layout regression tests: every page (and the whole app shell) must lay out
/// without RenderFlex overflow across phone, tablet and desktop widths.
void main() {
  // Representative logical sizes for the three breakpoints the app cares about
  // (phone < 720 compact, tablet 720–899 wide-but-no-rail, desktop ≥ 900 rail).
  const sizes = <String, Size>{
    'phone': Size(411, 891),
    'tablet': Size(834, 1112),
    'desktop': Size(1366, 900),
  };

  final pages = <String, Widget Function(SessionController)>{
    'Live Session': (c) => LiveSessionPage(c: c),
    'Transcripts': (c) => LogsPage(c: c),
    'History': (c) => HistoryPage(c: c),
    'Settings': (c) => ConfigurationPage(c: c),
    'API Events': (c) => EventsPage(c: c),
  };

  setUp(() {
    // Keep fonts and persistence off the network / platform channels.
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pumpAt(WidgetTester tester, Size size, Widget home) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(
          AppThemes.resolve('talk', AppearanceMode.dark, Brightness.dark),
          'Roboto',
        ),
        home: home,
      ),
    );
    // Pages animate continuously, so settle isn't possible; a few frames are
    // enough to force layout (overflow asserts fire during layout).
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.takeException(), isNull);
  }

  for (final sizeEntry in sizes.entries) {
    final sizeName = sizeEntry.key;
    final size = sizeEntry.value;

    group('$sizeName (${size.width.toInt()}x${size.height.toInt()})', () {
      for (final pageEntry in pages.entries) {
        testWidgets('${pageEntry.key} has no overflow', (tester) async {
          await pumpAt(
            tester,
            size,
            Scaffold(body: pageEntry.value(SessionController())),
          );
        });
      }

      testWidgets('full app shell has no overflow', (tester) async {
        await pumpAt(tester, size, AppShell(controller: SessionController()));
      });
    });
  }
}
