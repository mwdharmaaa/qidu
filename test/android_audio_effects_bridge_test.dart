import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qidu/models/audio_effects_config.dart';
import 'package:qidu/services/android_audio_effects_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.qidu.app/audio_effects');
  const bridge = AndroidAudioEffectsBridge(channel: channel);

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('skips platform call when sessionId <= 0', () async {
    var called = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      called = true;
      return null;
    });

    final caps = await bridge.applyEffects(
      sessionId: 0,
      config: const AudioEffectsConfig(bassBoostEnabled: true),
    );
    expect(called, isFalse);
    expect(caps.bassBoostSupported, isFalse);
  });

  test('sends expected payload and parses capabilities', () async {
    MethodCall? captured;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      captured = call;
      return {
        'bassBoostSupported': true,
        'virtualizerSupported': true,
        'bassBoostActive': true,
        'virtualizerActive': true,
      };
    });

    final caps = await bridge.applyEffects(
      sessionId: 42,
      config: const AudioEffectsConfig(
        bassBoostEnabled: true,
        bassBoostStrength: 800,
        surroundEnabled: true,
        surroundStrength: 900,
        spatialMode: SpatialSoundMode.dolbyAtmos,
      ),
    );

    expect(captured?.method, 'applyEffects');
    expect(captured?.arguments, {
      'sessionId': 42,
      'bassBoostEnabled': true,
      'bassBoostStrength': 800,
      'surroundEnabled': true,
      'surroundStrength': 900,
      'spatialMode': 'dolbyAtmos',
    });
    expect(caps.bassBoostSupported, isTrue);
    expect(caps.virtualizerSupported, isTrue);
    expect(caps.bassBoostActive, isTrue);
    expect(caps.virtualizerActive, isTrue);
  });
}
