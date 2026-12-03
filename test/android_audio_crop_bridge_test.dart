import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qidu/models/audio_crop_request.dart';
import 'package:qidu/services/android_audio_crop_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.qidu.app/audio_effects');
  const bridge = AndroidAudioCropBridge(channel: channel);

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('returns validation error without calling platform when range invalid', () async {
    var called = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      called = true;
      return null;
    });

    final res = await bridge.cropAudio(
      request: const AudioCropRequest(
        inputPath: '/music/test.mp3',
        startMs: 5000,
        endMs: 5200,
        totalDurationMs: 30000,
      ),
      outputPath: '/music/test_crop.mp3',
    );

    expect(called, isFalse);
    expect(res.success, isFalse);
    expect(res.errorMessage, isNotNull);
  });

  test('invokes cropAudio method channel and parses success result', () async {
    MethodCall? captured;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      captured = call;
      return {
        'success': true,
        'outputPath': '/music/test_crop.mp3',
        'durationMs': 15000,
      };
    });

    final res = await bridge.cropAudio(
      request: const AudioCropRequest(
        inputPath: '/music/test.mp3',
        startMs: 10000,
        endMs: 25000,
        totalDurationMs: 60000,
        replaceOriginal: false,
      ),
      outputPath: '/music/test_crop.mp3',
    );

    expect(captured?.method, 'cropAudio');
    expect(captured?.arguments, {
      'inputPath': '/music/test.mp3',
      'outputPath': '/music/test_crop.mp3',
      'startMs': 10000,
      'endMs': 25000,
      'replaceOriginal': false,
    });
    expect(res.success, isTrue);
    expect(res.outputPath, '/music/test_crop.mp3');
    expect(res.durationMs, 15000);
  });
}
