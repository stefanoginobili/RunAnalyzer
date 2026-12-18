enum LlmExportGranularity {
  auto,
  s10,
  s30,
  lapsOnly,
}

enum LlmExportMode {
  compact,
  full1Hz,
}

class LlmExportCaveat {
  final String id;
  final String message;

  const LlmExportCaveat({
    required this.id,
    required this.message,
  });
}

class LlmPromptPackage {
  final String text;
  final int charCount;
  final int estimatedTokens;
  final int rowCount;
  final int lapCount;
  final int? effectiveBinWidthSec;
  final String fileName;
  final LlmExportMode mode;
  final LlmExportGranularity granularity;
  final List<String> triggeredCaveatIds;
  final List<String> availableStreams;
  final List<String> unavailableStreams;

  const LlmPromptPackage({
    required this.text,
    required this.charCount,
    required this.estimatedTokens,
    required this.rowCount,
    required this.lapCount,
    required this.effectiveBinWidthSec,
    required this.fileName,
    required this.mode,
    required this.granularity,
    this.triggeredCaveatIds = const [],
    this.availableStreams = const [],
    this.unavailableStreams = const [],
  });

  /// Approximate UTF-8 payload size in KB for UI display on Full 1 Hz download hints.
  double get approxSizeKb => charCount / 1024.0;
}
