import 'dart:io';

class AudioCropHelpers {
  static String resolveOutputExtension(String inputPath) {
    final lower = inputPath.trim().toLowerCase();
    final dot = lower.lastIndexOf('.');
    final ext = dot != -1 ? lower.substring(dot + 1) : '';
    switch (ext) {
      case 'mp3':
        return 'mp3';
      case 'wav':
        return 'wav';
      case 'm4a':
      case 'aac':
      case 'mp4':
        return 'm4a';
      default:
        return 'm4a';
    }
  }

  static String buildCroppedOutputPath(
    String inputPath, {
    bool replaceOriginal = false,
    bool Function(String path)? existsCheck,
  }) {
    final clean = inputPath.trim();
    final dot = clean.lastIndexOf('.');
    final rawExt = dot != -1 ? clean.substring(dot + 1).toLowerCase() : '';
    final outExt = resolveOutputExtension(clean);

    if (replaceOriginal && rawExt == outExt) {
      return clean;
    }

    final stem = dot != -1 ? clean.substring(0, dot) : clean;
    final check = existsCheck ?? (p) => File(p).existsSync();

    final firstCandidate = '${stem}_crop.$outExt';
    if (!check(firstCandidate)) {
      return firstCandidate;
    }

    var counter = 2;
    while (counter < 1000) {
      final candidate = '${stem}_crop_$counter.$outExt';
      if (!check(candidate)) {
        return candidate;
      }
      counter++;
    }
    return '${stem}_crop_${DateTime.now().millisecondsSinceEpoch}.$outExt';
  }

  static String formatCropTimestamp(int ms) {
    final safeMs = ms < 0 ? 0 : ms;
    final totalSeconds = safeMs ~/ 1000;
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    final tenths = ((safeMs % 1000) ~/ 100).toString();
    return '$minutes:$seconds.$tenths';
  }
}
