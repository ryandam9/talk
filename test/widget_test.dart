// Basic smoke + unit tests for the OpenAI WebRTC audio session app.

import 'package:flutter_test/flutter_test.dart';

import 'package:talk/main.dart';
import 'package:talk/pricing.dart';

void main() {
  testWidgets('App renders the session UI', (WidgetTester tester) async {
    await tester.pumpWidget(const TalkApp());
    await tester.pump();

    expect(find.text('OpenAI WebRTC Audio Session'), findsWidgets);
    expect(find.text('Start Session'), findsOneWidget);
    expect(find.text('Mute Mic'), findsOneWidget);
    expect(find.text('Waiting for the first response...'), findsOneWidget);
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

    // audioInput 1000*0.000032 + cachedAudio 1000*0.0000004
    // + textInput 1000*0.000004 + cachedText 1000*0.0000004
    expect(costs.inputCost, closeTo(0.0368, 1e-9));
    // audioOutput 1000*0.000064 + textOutput 1000*0.000016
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
