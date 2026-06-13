/// Token usage and cost calculation, ported from the original
/// openai-webrtc.html pricing logic.

/// Token counts for a single interaction (one `response.done` event) or an
/// accumulated session total.
class TokenStats {
  const TokenStats({
    this.audioInputTokens = 0,
    this.textInputTokens = 0,
    this.cachedInputTokens = 0,
    this.audioOutputTokens = 0,
    this.textOutputTokens = 0,
  });

  final int audioInputTokens;
  final int textInputTokens;
  final int cachedInputTokens;
  final int audioOutputTokens;
  final int textOutputTokens;

  TokenStats operator +(TokenStats other) => TokenStats(
        audioInputTokens: audioInputTokens + other.audioInputTokens,
        textInputTokens: textInputTokens + other.textInputTokens,
        cachedInputTokens: cachedInputTokens + other.cachedInputTokens,
        audioOutputTokens: audioOutputTokens + other.audioOutputTokens,
        textOutputTokens: textOutputTokens + other.textOutputTokens,
      );
}

/// Dollar costs derived from [TokenStats].
class Costs {
  const Costs({
    this.inputCost = 0,
    this.outputCost = 0,
    this.totalCost = 0,
  });

  final double inputCost;
  final double outputCost;
  final double totalCost;

  Costs operator +(Costs other) => Costs(
        inputCost: inputCost + other.inputCost,
        outputCost: outputCost + other.outputCost,
        totalCost: totalCost + other.totalCost,
      );
}

/// Per-token pricing for a model.
class ModelPricing {
  const ModelPricing({
    required this.audioInput,
    required this.cachedAudioInput,
    required this.textInput,
    required this.cachedTextInput,
    required this.audioOutput,
    required this.textOutput,
  });

  final double audioInput;
  final double cachedAudioInput;
  final double textInput;
  final double cachedTextInput;
  final double audioOutput;
  final double textOutput;
}

const _standardPricing = ModelPricing(
  audioInput: 0.000032,
  cachedAudioInput: 0.0000004,
  textInput: 0.000004,
  cachedTextInput: 0.0000004,
  audioOutput: 0.000064,
  textOutput: 0.000016,
);

const Map<String, ModelPricing> _pricingByModel = {
  'gpt-realtime-2': _standardPricing,
  'gpt-realtime-1.5': _standardPricing,
  'gpt-realtime-mini': ModelPricing(
    audioInput: 0.00001,
    cachedAudioInput: 0.0000003,
    textInput: 0.0000006,
    cachedTextInput: 0.00000006,
    audioOutput: 0.000024,
    textOutput: 0.0000024,
  ),
  'gpt-realtime': _standardPricing,
};

ModelPricing getModelPricing(String model) =>
    _pricingByModel[model] ?? _pricingByModel['gpt-realtime-2']!;

/// Mirrors `calculateCosts` from the original app.
Costs calculateCosts(TokenStats stats, String model) {
  final pricing = getModelPricing(model);

  final audioInputCost = stats.audioInputTokens * pricing.audioInput;
  final cachedAudioInputCost = stats.cachedInputTokens * pricing.cachedAudioInput;
  final textInputCost = stats.textInputTokens * pricing.textInput;
  final cachedTextInputCost = stats.cachedInputTokens * pricing.cachedTextInput;
  final audioOutputCost = stats.audioOutputTokens * pricing.audioOutput;
  final textOutputCost = stats.textOutputTokens * pricing.textOutput;

  final inputCost =
      audioInputCost + cachedAudioInputCost + textInputCost + cachedTextInputCost;
  final outputCost = audioOutputCost + textOutputCost;

  return Costs(
    inputCost: inputCost,
    outputCost: outputCost,
    totalCost: inputCost + outputCost,
  );
}
