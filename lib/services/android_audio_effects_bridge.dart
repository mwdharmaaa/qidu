import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/audio_effects_config.dart';

class AudioEffectsCapabilities {
  final bool bassBoostSupported;
  final bool virtualizerSupported;
  final bool bassBoostActive;
  final bool virtualizerActive;

  const AudioEffectsCapabilities({
    this.bassBoostSupported = false,
    this.virtualizerSupported = false,
    this.bassBoostActive = false,
    this.virtualizerActive = false,
  });

  factory AudioEffectsCapabilities.fromMap(Map<dynamic, dynamic>? raw) {
    if (raw == null) return const AudioEffectsCapabilities();
    return AudioEffectsCapabilities(
      bassBoostSupported: raw['bassBoostSupported'] == true,
      virtualizerSupported: raw['virtualizerSupported'] == true,
      bassBoostActive: raw['bassBoostActive'] == true,
      virtualizerActive: raw['virtualizerActive'] == true,
    );
  }
}

class AndroidAudioEffectsBridge {
  static const MethodChannel _channel =
      MethodChannel('com.qidu.app/audio_effects');

  final MethodChannel channel;

  const AndroidAudioEffectsBridge({MethodChannel? channel})
      : channel = channel ?? _channel;

  Future<AudioEffectsCapabilities> applyEffects({
    required int sessionId,
    required AudioEffectsConfig config,
  }) async {
    if (sessionId <= 0) {
      return const AudioEffectsCapabilities();
    }
    try {
      final result = await channel.invokeMethod<dynamic>('applyEffects', {
        'sessionId': sessionId,
        'bassBoostEnabled': config.bassBoostEnabled,
        'bassBoostStrength': config.effectiveBassStrength,
        'surroundEnabled': config.surroundEnabled,
        'surroundStrength': config.effectiveSurroundStrength,
        'spatialMode': config.spatialMode.name,
      });
      if (result is Map) {
        return AudioEffectsCapabilities.fromMap(result);
      }
      return const AudioEffectsCapabilities();
    } on MissingPluginException {
      return const AudioEffectsCapabilities();
    } catch (e) {
      debugPrint('Audio effects bridge error: $e');
      return const AudioEffectsCapabilities();
    }
  }

  Future<void> release() async {
    try {
      await channel.invokeMethod<void>('release');
    } on MissingPluginException {
      // Ignore in non-Android or unit test environments.
    } catch (e) {
      debugPrint('Audio effects release error: $e');
    }
  }
}
