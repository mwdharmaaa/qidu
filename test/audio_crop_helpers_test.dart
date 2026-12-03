import 'package:flutter_test/flutter_test.dart';
import 'package:qidu/models/audio_crop_request.dart';
import 'package:qidu/services/audio_crop_helpers.dart';

void main() {
  group('AudioCropRequest', () {
    test('validates bounds and minimum 1 second duration', () {
      const valid = AudioCropRequest(
        inputPath: '/storage/emulated/0/Music/song.mp3',
        startMs: 5000,
        endMs: 25000,
        totalDurationMs: 180000,
      );
      expect(valid.validate(), isNull);
      expect(valid.selectedDurationMs, 20000);

      const tooShort = AudioCropRequest(
        inputPath: '/storage/emulated/0/Music/song.mp3',
        startMs: 5000,
        endMs: 5500,
        totalDurationMs: 180000,
      );
      expect(tooShort.validate(), isNotNull);

      const outOfBounds = AudioCropRequest(
        inputPath: '/storage/emulated/0/Music/song.mp3',
        startMs: 10000,
        endMs: 190000,
        totalDurationMs: 180000,
      );
      expect(outOfBounds.validate(), isNotNull);
    });
  });

  group('AudioCropHelpers.buildCroppedOutputPath', () {
    test('keeps lossless container extension for mp3, wav, and m4a', () {
      expect(
        AudioCropHelpers.buildCroppedOutputPath('/music/Track.mp3'),
        '/music/Track_crop.mp3',
      );
      expect(
        AudioCropHelpers.buildCroppedOutputPath('/music/Track.wav'),
        '/music/Track_crop.wav',
      );
      expect(
        AudioCropHelpers.buildCroppedOutputPath('/music/Track.aac'),
        '/music/Track_crop.m4a',
      );
    });

    test('maps flac and ogg to m4a output container', () {
      expect(
        AudioCropHelpers.buildCroppedOutputPath('/music/Lossless.flac'),
        '/music/Lossless_crop.m4a',
      );
      expect(
        AudioCropHelpers.buildCroppedOutputPath('/music/Podcast.ogg'),
        '/music/Podcast_crop.m4a',
      );
    });

    test('increments suffix when target copy path already exists', () {
      final existing = <String>{
        '/music/Track_crop.mp3',
        '/music/Track_crop_2.mp3',
      };
      final out = AudioCropHelpers.buildCroppedOutputPath(
        '/music/Track.mp3',
        existsCheck: existing.contains,
      );
      expect(out, '/music/Track_crop_3.mp3');
    });

    test('returns original path when replaceOriginal is true and format matches', () {
      expect(
        AudioCropHelpers.buildCroppedOutputPath(
          '/music/Track.mp3',
          replaceOriginal: true,
        ),
        '/music/Track.mp3',
      );
      // FLAC transcodes to m4a, so output path uses .m4a
      expect(
        AudioCropHelpers.buildCroppedOutputPath(
          '/music/Track.flac',
          replaceOriginal: true,
        ),
        '/music/Track_crop.m4a',
      );
    });
  });

  group('AudioCropHelpers.formatCropTimestamp', () {
    test('formats minutes, seconds, and tenths cleanly', () {
      expect(AudioCropHelpers.formatCropTimestamp(0), '00:00.0');
      expect(AudioCropHelpers.formatCropTimestamp(65400), '01:05.4');
    });
  });
}
