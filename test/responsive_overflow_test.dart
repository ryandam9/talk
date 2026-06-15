import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:talk/pages/configuration_page.dart';
import 'package:talk/pages/events_page.dart';
import 'package:talk/pages/history_page.dart';
import 'package:talk/pages/live_session_page.dart';
import 'package:talk/pages/logs_page.dart';
import 'package:talk/session_controller.dart';
import 'package:talk/theme.dart';

/// Verifies the pages lay out without RenderFlex overflow at a typical phone
/// width (~411 x 891 logical px), the size that triggered the reported errors.
void main() {
  setUpAll(() {
    // Don't hit the network for fonts during tests; the app's font helpers
    // already fall back gracefully when a family can't be loaded.
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Future<void> pumpPage(WidgetTester tester, Widget page) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(411, 891);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme('Roboto'),
        home: Scaffold(body: page),
      ),
    );
    // A couple of frames — the pages have repeating animations, so we can't
    // pumpAndSettle. Overflow asserts fire during layout regardless.
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.takeException(), isNull);
  }

  testWidgets('Live Session has no overflow on a phone', (tester) async {
    await pumpPage(tester, LiveSessionPage(c: SessionController()));
  });

  testWidgets('Transcripts has no overflow on a phone', (tester) async {
    await pumpPage(tester, LogsPage(c: SessionController()));
  });

  testWidgets('History has no overflow on a phone', (tester) async {
    await pumpPage(tester, HistoryPage(c: SessionController()));
  });

  testWidgets('Settings has no overflow on a phone', (tester) async {
    await pumpPage(tester, ConfigurationPage(c: SessionController()));
  });

  testWidgets('API Events has no overflow on a phone', (tester) async {
    await pumpPage(tester, EventsPage(c: SessionController()));
  });
}
