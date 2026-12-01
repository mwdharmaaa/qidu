import 'package:flutter_test/flutter_test.dart';
import 'package:qidu/services/qidu_audio_helpers.dart';

void main() {
  group('QiduAudioHelpers.parseLrc', () {
    test('parses sorted timestamps and ignores empty lyrics', () {
      const raw = '''
[00:25.50]Second line
[00:10.00]First line
[00:15.00]
[01:02.125]Third line
''';
      final parsed = QiduAudioHelpers.parseLrc(raw);
      expect(parsed.length, 3);
      expect(parsed[0].text, 'First line');
      expect(parsed[0].time, const Duration(seconds: 10));
      expect(parsed[1].text, 'Second line');
      expect(parsed[1].time, const Duration(seconds: 25, milliseconds: 500));
      expect(parsed[2].text, 'Third line');
      expect(
        parsed[2].time,
        const Duration(minutes: 1, seconds: 2, milliseconds: 125),
      );
    });
  });

  group('QiduAudioHelpers.resolveAudioQuality', () {
    test('detects hi-res lossless FLAC when tier allows hi-res', () {
      final info = QiduAudioHelpers.resolveAudioQuality(
        filePath: '/music/Track_24bit_192k.flac',
        durationMs: 180000,
        sizeBytes: 60000000,
        maxTier: AudioQualityTier.hiResLossless,
      );
      expect(info.isHiRes, isTrue);
      expect(info.isLossless, isTrue);
      expect(info.badgeText, 'HI-RES LOSSLESS');
    });

    test('caps hi-res FLAC to standard lossless under lossless tier', () {
      final info = QiduAudioHelpers.resolveAudioQuality(
        filePath: '/music/Track_24bit_192k.flac',
        durationMs: 180000,
        sizeBytes: 60000000,
        maxTier: AudioQualityTier.lossless,
      );
      expect(info.isHiRes, isFalse);
      expect(info.isLossless, isTrue);
      expect(info.badgeText, 'LOSSLESS');
    });

    test('falls back to high quality under highQuality tier', () {
      final info = QiduAudioHelpers.resolveAudioQuality(
        filePath: '/music/Track.flac',
        durationMs: 180000,
        sizeBytes: 30000000,
        maxTier: AudioQualityTier.highQuality,
      );
      expect(info.isLossless, isFalse);
      expect(info.badgeText, 'HIGH QUALITY');
    });
  });

  group('Queue index math', () {
    test('computeIndexAfterRemove updates currentIndex accurately', () {
      expect(
        QiduAudioHelpers.computeIndexAfterRemove(
          currentIndex: 2,
          removedIndex: 0,
          remainingLength: 3,
        ),
        1,
      );
      expect(
        QiduAudioHelpers.computeIndexAfterRemove(
          currentIndex: 2,
          removedIndex: 2,
          remainingLength: 2,
        ),
        1,
      );
      expect(
        QiduAudioHelpers.computeIndexAfterRemove(
          currentIndex: 0,
          removedIndex: 0,
          remainingLength: 0,
        ),
        -1,
      );
    });

    test('computeIndexAfterReorder tracks active song across moves', () {
      expect(
        QiduAudioHelpers.computeIndexAfterReorder(
          currentIndex: 1,
          oldIndex: 1,
          adjustedNewIndex: 3,
        ),
        3,
      );
      expect(
        QiduAudioHelpers.computeIndexAfterReorder(
          currentIndex: 2,
          oldIndex: 0,
          adjustedNewIndex: 3,
        ),
        1,
      );
      expect(
        QiduAudioHelpers.computeIndexAfterReorder(
          currentIndex: 1,
          oldIndex: 3,
          adjustedNewIndex: 0,
        ),
        2,
      );
    });
  });
}
