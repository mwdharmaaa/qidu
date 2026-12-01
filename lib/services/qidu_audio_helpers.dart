class LyricLine {
  final Duration time;
  final String text;

  const LyricLine({
    required this.time,
    required this.text,
  });
}

class EqualizerPreset {
  final String name;
  final List<double> gains;

  const EqualizerPreset(this.name, this.gains);
}

class EqualizerBandInfo {
  final int index;
  final double centerFrequency;
  double gain;

  EqualizerBandInfo({
    required this.index,
    required this.centerFrequency,
    this.gain = 0.0,
  });
}

enum AudioQualityTier {
  highQuality,
  lossless,
  hiResLossless,
}

enum PlaybackOrderMode {
  sequential,
  loop,
  shuffle,
}

class AudioQualityInfo {
  final String badgeText;
  final String formatDescription;
  final String sampleRate;
  final String bitDepth;
  final bool isHiRes;
  final bool isLossless;

  const AudioQualityInfo({
    required this.badgeText,
    required this.formatDescription,
    required this.sampleRate,
    required this.bitDepth,
    required this.isHiRes,
    required this.isLossless,
  });
}

class QiduAudioHelpers {
  static const List<EqualizerPreset> defaultPresets = [
    EqualizerPreset("Flat", [0.0, 0.0, 0.0, 0.0, 0.0]),
    EqualizerPreset("Bass Booster", [5.0, 3.5, 0.0, 0.0, 0.0]),
    EqualizerPreset("Bass Reducer", [-5.0, -3.5, 0.0, 0.0, 0.0]),
    EqualizerPreset("Classical", [4.0, 2.5, -1.0, 2.5, 3.5]),
    EqualizerPreset("Electronic", [4.5, 2.5, 0.0, 2.0, 4.0]),
    EqualizerPreset("Hip-Hop", [5.5, 3.0, 0.0, 1.5, 3.0]),
    EqualizerPreset("Pop", [-1.5, 2.0, 4.5, 2.0, -1.0]),
    EqualizerPreset("Rock", [4.5, 2.5, -1.5, 2.5, 4.5]),
    EqualizerPreset("Vocal Booster", [-2.5, 2.0, 5.0, 3.0, 0.0]),
  ];

  static AudioQualityInfo resolveAudioQuality({
    required String? filePath,
    required int? durationMs,
    required int sizeBytes,
    AudioQualityTier maxTier = AudioQualityTier.hiResLossless,
  }) {
    if (filePath == null || filePath.isEmpty) {
      return const AudioQualityInfo(
        badgeText: "HIGH QUALITY",
        formatDescription: "AAC Audio",
        sampleRate: "44.1 kHz",
        bitDepth: "16-bit",
        isHiRes: false,
        isLossless: false,
      );
    }

    final path = filePath.toLowerCase();
    final ext = path.contains('.') ? path.split('.').last : '';
    final durationSec = (durationMs ?? 0) / 1000;
    final bitrateKbps =
        durationSec > 0 ? (sizeBytes * 8) / (durationSec * 1000) : 0.0;

    final isLosslessFormat = ext == 'flac' ||
        ext == 'alac' ||
        ext == 'wav' ||
        ext == 'aiff' ||
        ext == 'dsd';

    if (isLosslessFormat && maxTier != AudioQualityTier.highQuality) {
      final matchesHiRes = bitrateKbps > 1411 ||
          path.contains('24bit') ||
          path.contains('192k') ||
          path.contains('96k');

      if (matchesHiRes && maxTier == AudioQualityTier.hiResLossless) {
        return AudioQualityInfo(
          badgeText: "HI-RES LOSSLESS",
          formatDescription: "${ext.toUpperCase()} Hi-Res Audio",
          sampleRate: "192 kHz",
          bitDepth: "24-bit",
          isHiRes: true,
          isLossless: true,
        );
      }
      return AudioQualityInfo(
        badgeText: "LOSSLESS",
        formatDescription: "${ext.toUpperCase()} Lossless Audio",
        sampleRate: "44.1 kHz",
        bitDepth: "16-bit",
        isHiRes: false,
        isLossless: true,
      );
    }

    return AudioQualityInfo(
      badgeText: "HIGH QUALITY",
      formatDescription: ext == 'mp3' ? "MP3 320 kbps" : "AAC 256 kbps",
      sampleRate: "44.1 kHz",
      bitDepth: "16-bit",
      isHiRes: false,
      isLossless: false,
    );
  }

  static List<LyricLine> parseLrc(String content) {
    final lines = content.split('\n');
    final List<LyricLine> result = [];
    final regExp = RegExp(r'\[(\d{2}):(\d{2})\.?(\d{2,3})?\](.*)');

    for (final line in lines) {
      final match = regExp.firstMatch(line.trim());
      if (match != null) {
        final minutes = int.parse(match.group(1)!);
        final seconds = int.parse(match.group(2)!);
        final millisStr = match.group(3) ?? '00';
        final millis = millisStr.length == 2
            ? int.parse(millisStr) * 10
            : int.parse(millisStr);
        final text = match.group(4)?.trim() ?? '';

        if (text.isNotEmpty) {
          result.add(LyricLine(
            time: Duration(
              minutes: minutes,
              seconds: seconds,
              milliseconds: millis,
            ),
            text: text,
          ));
        }
      }
    }
    result.sort((a, b) => a.time.compareTo(b.time));
    return result;
  }

  static int computeIndexAfterRemove({
    required int currentIndex,
    required int removedIndex,
    required int remainingLength,
  }) {
    if (remainingLength <= 0) return -1;
    if (removedIndex < currentIndex) return currentIndex - 1;
    if (removedIndex == currentIndex) {
      return currentIndex >= remainingLength
          ? remainingLength - 1
          : currentIndex;
    }
    return currentIndex;
  }

  static int computeIndexAfterReorder({
    required int currentIndex,
    required int oldIndex,
    required int adjustedNewIndex,
  }) {
    if (currentIndex == oldIndex) return adjustedNewIndex;
    if (oldIndex < currentIndex && adjustedNewIndex >= currentIndex) {
      return currentIndex - 1;
    }
    if (oldIndex > currentIndex && adjustedNewIndex <= currentIndex) {
      return currentIndex + 1;
    }
    return currentIndex;
  }
}
