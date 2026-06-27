// Basic smoke + unit tests for the OpenAI WebRTC Manager dashboard.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:talk/main.dart';
import 'package:talk/models.dart';
import 'package:talk/pricing.dart';
import 'package:talk/realtime_session.dart';
import 'package:talk/session_controller.dart';

void main() {
  testWidgets('App renders the dashboard shell', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = SessionController();
    await tester.pumpWidget(TalkApp(controller: controller));
    await tester.pump();

    // Brand + primary navigation.
    expect(find.text('Talk'), findsOneWidget);
    expect(find.text('Start New Session'), findsOneWidget);

    // Sidebar nav items.
    expect(find.text('Live Session'), findsWidgets);
    expect(find.text('Settings'), findsOneWidget);

    // Default page is the Live Session view with a mic control.
    expect(find.text('Mute Mic'), findsOneWidget);

    controller.dispose();
  });

  testWidgets('Navigates to the Settings page', (WidgetTester tester) async {
    // Tall viewport so the whole (lazily built) settings ListView — Model &
    // Voice, Appearance and Connection cards — is laid out without scrolling.
    tester.view.physicalSize = const Size(1440, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = SessionController();
    await tester.pumpWidget(TalkApp(controller: controller));
    await tester.pump();

    // Navigation is driven from the sidebar.
    await tester.tap(find.text('Settings'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('AI MODEL & VOICE'), findsOneWidget);
    // Appearance (theme + light/dark) controls live on the Settings page.
    expect(find.text('APPEARANCE'), findsOneWidget);
    expect(find.text('CONNECTION'), findsOneWidget);
    // The required API token field must be present on this page.
    expect(find.text('TALK API TOKEN'), findsOneWidget);

    controller.dispose();
  });

  testWidgets('Long transcript stays bounded and View Full Logs navigates', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = SessionController();
    // A long conversation must not grow the page; the card scrolls internally.
    controller.transcript.addAll(
      List.generate(
        40,
        (i) => TranscriptEntry(
          role: i.isEven ? 'user' : 'assistant',
          text: 'Message $i — some reasonably long line that may wrap around.',
          time: DateTime(2026, 6, 14, 7, i % 60),
        ),
      ),
    );

    await tester.pumpWidget(TalkApp(controller: controller));
    await tester.pump();

    // No overflow despite 40 lines, and the jump-to-logs affordance is present.
    expect(tester.takeException(), isNull);
    expect(find.text('View Full Logs'), findsOneWidget);

    await tester.tap(find.text('View Full Logs'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Live Conversation Transcript'), findsOneWidget);

    controller.dispose();
  });

  testWidgets('Search filters the transcript and navigates to Logs', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = SessionController();
    controller.transcript.addAll([
      TranscriptEntry(role: 'user', text: 'How is the weather today?'),
      TranscriptEntry(role: 'assistant', text: 'Tell me about WebRTC jitter.'),
      TranscriptEntry(role: 'user', text: 'What about the buffer size?'),
    ]);

    await tester.pumpWidget(TalkApp(controller: controller));
    await tester.pump();

    await tester.enterText(find.byType(TextField).first, 'jitter');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Typing jumps to the Logs page and shows a single matching result.
    expect(find.text('Live Conversation Transcript'), findsOneWidget);
    expect(find.text('1 result for "jitter"'), findsOneWidget);

    controller.dispose();
  });

  testWidgets('Session details dialog opens with the saved transcript', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = SessionController();
    controller.history.add(
      SessionRecord(
        startedAt: DateTime(2026, 6, 14, 7, 30),
        duration: const Duration(minutes: 5),
        stats: const TokenStats(audioInputTokens: 100),
        costs: const Costs(totalCost: 0.05),
        status: SessionStatus.completed,
        model: 'gpt-realtime-2',
        voice: 'coral',
        transcript: [TranscriptEntry(role: 'user', text: 'Persisted hello')],
      ),
    );

    await tester.pumpWidget(TalkApp(controller: controller));
    await tester.pump();

    await tester.tap(find.text('Analytics')); // sidebar → History
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byTooltip('View session details'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Session Details'), findsOneWidget);
    expect(find.text('TRANSCRIPT'), findsOneWidget);

    controller.dispose();
  });

  testWidgets('Shows a warning banner when starting without a token', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = SessionController();
    controller.tokenController.text = '';

    await tester.pumpWidget(TalkApp(controller: controller));
    await tester.pump();

    await tester.tap(find.text('Start New Session'));
    await tester.pump();
    await tester.pump();

    expect(find.text('API token required'), findsOneWidget);
    expect(find.text('Open Settings'), findsOneWidget);

    await tester.tap(find.byTooltip('Dismiss'));
    await tester.pump();
    expect(find.text('API token required'), findsNothing);

    controller.dispose();
  });

  test('RealtimeHttpException.parse extracts the OpenAI error fields', () {
    final e = RealtimeHttpException.parse(
      401,
      '{"error":{"message":"Incorrect API key provided","code":"invalid_api_key","type":"invalid_request_error"}}',
    );
    expect(e.statusCode, 401);
    expect(e.code, 'invalid_api_key');
    expect(e.message, 'Incorrect API key provided');

    final quota = RealtimeHttpException.parse(
      429,
      '{"error":{"message":"You exceeded your current quota","type":"insufficient_quota"}}',
    );
    expect(quota.statusCode, 429);
    expect(quota.code, 'insufficient_quota');
  });

  test('calculateCosts matches the original pricing for gpt-realtime-2', () {
    const stats = TokenStats(
      audioInputTokens: 1000,
      textInputTokens: 1000,
      cachedInputTokens: 1000,
      audioOutputTokens: 1000,
      textOutputTokens: 1000,
    );

    final costs = calculateCosts(stats, 'gpt-realtime-2');

    expect(costs.inputCost, closeTo(0.0368, 1e-9));
    expect(costs.outputCost, closeTo(0.08, 1e-9));
    expect(costs.totalCost, closeTo(0.1168, 1e-9));
  });

  test('unknown model falls back to gpt-realtime-2 pricing', () {
    final pricing = getModelPricing('does-not-exist');
    expect(pricing.audioInput, getModelPricing('gpt-realtime-2').audioInput);
  });

  test('TokenStats and Costs accumulate', () {
    const a = TokenStats(audioInputTokens: 5, textOutputTokens: 2);
    const b = TokenStats(audioInputTokens: 3, textOutputTokens: 4);
    final sum = a + b;
    expect(sum.audioInputTokens, 8);
    expect(sum.textOutputTokens, 6);

    const c1 = Costs(inputCost: 1, outputCost: 2, totalCost: 3);
    const c2 = Costs(inputCost: 0.5, outputCost: 0.5, totalCost: 1);
    final cSum = c1 + c2;
    expect(cSum.inputCost, 1.5);
    expect(cSum.totalCost, 4);
  });
}
