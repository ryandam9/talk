import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:talk/main.dart';
import 'package:talk/nav.dart';
import 'package:talk/session_controller.dart';
import 'package:talk/theme.dart';

/// Navigation behaviour across desktop (left rail) and mobile (bottom bar).
void main() {
  const phone = Size(411, 891);
  const desktop = Size(1366, 900);

  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pumpShell(WidgetTester tester, Size size) async {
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
        home: AppShell(controller: SessionController()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }

  // Lets AnimatedSwitcher finish without waiting on the looping animations
  // (PulseDot/Waveform never settle).
  Future<void> settleNav(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  group('desktop layout', () {
    testWidgets('shows the side rail, not the bottom bar', (tester) async {
      await pumpShell(tester, desktop);
      expect(find.byType(Sidebar), findsOneWidget);
      expect(find.byType(BottomNav), findsNothing);
      // Defaults to the Live Session page.
      expect(find.text('No active session'), findsOneWidget);
    });

    testWidgets('rail switches pages', (tester) async {
      await pumpShell(tester, desktop);

      await tester.tap(find.text('Analytics'));
      await settleNav(tester);
      expect(find.text('Session History'), findsOneWidget);

      await tester.tap(find.text('Settings'));
      await settleNav(tester);
      expect(find.text('Apply Settings'), findsOneWidget);

      await tester.tap(find.text('API Events'));
      await settleNav(tester);
      expect(find.text('Realtime API Events'), findsOneWidget);
    });
  });

  group('mobile layout', () {
    testWidgets('shows the bottom bar, not the side rail', (tester) async {
      await pumpShell(tester, phone);
      expect(find.byType(BottomNav), findsOneWidget);
      expect(find.byType(Sidebar), findsNothing);
      expect(find.text('No active session'), findsOneWidget);
    });

    testWidgets('bottom bar switches pages', (tester) async {
      await pumpShell(tester, phone);

      await tester.tap(find.byIcon(Icons.bar_chart_rounded));
      await settleNav(tester);
      expect(find.text('Session History'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.settings_rounded));
      await settleNav(tester);
      expect(find.text('Apply Settings'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.data_object_rounded));
      await settleNav(tester);
      expect(find.text('Realtime API Events'), findsOneWidget);
    });

    testWidgets('Help button opens the about dialog', (tester) async {
      await pumpShell(tester, phone);
      expect(find.byIcon(Icons.help_outline_rounded), findsOneWidget);

      await tester.tap(find.byIcon(Icons.help_outline_rounded));
      await settleNav(tester);
      expect(find.text('About Talk'), findsOneWidget);
    });
  });

  testWidgets('top-bar search jumps to the transcripts page', (tester) async {
    await pumpShell(tester, desktop);
    // Start on Live Session.
    expect(find.text('No active session'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'hello');
    await settleNav(tester);

    // Transcripts page is now showing (its header is always present).
    expect(find.text('Live Conversation Transcript'), findsOneWidget);
  });
}
