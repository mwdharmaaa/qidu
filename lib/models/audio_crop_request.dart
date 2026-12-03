class AudioCropRequest {
  static const int minCropDurationMs = 1000;

  final String inputPath;
  final int startMs;
  final int endMs;
  final int totalDurationMs;
  final bool replaceOriginal;

  const AudioCropRequest({
    required this.inputPath,
    required this.startMs,
    required this.endMs,
    required this.totalDurationMs,
    this.replaceOriginal = false,
  });

  int get selectedDurationMs => (endMs - startMs).clamp(0, totalDurationMs > 0 ? totalDurationMs : endMs);

  String? validate() {
    if (inputPath.trim().isEmpty) {
      return 'Audio file path is missing.';
    }
    if (startMs < 0) {
      return 'Start time cannot be negative.';
    }
    if (endMs <= startMs) {
      return 'End time must be after start time.';
    }
    if (endMs - startMs < minCropDurationMs) {
      return 'Selection must be at least 1 second long.';
    }
    if (totalDurationMs > 0 && endMs > totalDurationMs) {
      return 'End time exceeds total audio duration.';
    }
    return null;
  }
}

class AudioCropResult {
  final bool success;
  final String? outputPath;
  final int durationMs;
  final String? errorMessage;

  const AudioCropResult({
    required this.success,
    this.outputPath,
    this.durationMs = 0,
    this.errorMessage,
  });

  factory AudioCropResult.fromMap(Map<dynamic, dynamic>? raw) {
    if (raw == null) {
      return const AudioCropResult(
        success: false,
        errorMessage: 'No response from audio cropper.',
      );
    }
    return AudioCropResult(
      success: raw['success'] == true,
      outputPath: raw['outputPath']?.toString(),
      durationMs: (raw['durationMs'] as num?)?.toInt() ?? 0,
      errorMessage: raw['errorMessage']?.toString(),
    );
  }
}
