import 'package:flutter_test/flutter_test.dart';
import 'package:qidu/models/audio_effects_config.dart';

void main() {
  group('AudioEffectsConfig', () {
    test('defaults have bass boost and surround disabled with valid strengths', () {
      const config = AudioEffectsConfig();
      expect(config.bassBoostEnabled, isFalse);
      expect(config.bassBoostStrength, 550);
      expect(config.surroundEnabled, isFalse);
      expect(config.surroundStrength, 700);
      expect(config.spatialMode, SpatialSoundMode.off);
      expect(config.effectiveBassStrength, 0);
      expect(config.effectiveSurroundStrength, 0);
    });

    test('clamps strengths to 0..1000 and computes effective values', () {
      final config = const AudioEffectsConfig().copyWith(
        bassBoostEnabled: true,
        bassBoostStrength: 1500,
        surroundEnabled: true,
        surroundStrength: -100,
        spatialMode: SpatialSoundMode.dolbyAtmos,
      );

      expect(config.bassBoostStrength, 1000);
      expect(config.effectiveBassStrength, 1000);
      expect(config.surroundStrength, 0);
      expect(config.effectiveSurroundStrength, 0);
      expect(config.bassBoostPercent, 100);
    });

    test('spatialMode off forces effectiveSurroundStrength to 0', () {
      final config = const AudioEffectsConfig().copyWith(
        surroundEnabled: true,
        surroundStrength: 800,
        spatialMode: SpatialSoundMode.off,
      );

      expect(config.effectiveSurroundStrength, 0);
    });

    test('serializes and deserializes cleanly including unknown mode fallback', () {
      const original = AudioEffectsConfig(
        bassBoostEnabled: true,
        bassBoostStrength: 680,
        surroundEnabled: true,
        surroundStrength: 850,
        spatialMode: SpatialSoundMode.wide,
      );

      final restored = AudioEffectsConfig.fromJson(original.toJson());
      expect(restored.bassBoostEnabled, isTrue);
      expect(restored.bassBoostStrength, 680);
      expect(restored.surroundEnabled, isTrue);
      expect(restored.surroundStrength, 850);
      expect(restored.spatialMode, SpatialSoundMode.wide);

      final fallback = AudioEffectsConfig.fromJson({
        'spatialMode': 'non_existent_mode',
        'bassBoostStrength': 9999,
      });
      expect(fallback.spatialMode, SpatialSoundMode.off);
      expect(fallback.bassBoostStrength, 1000);
    });
  });
}
