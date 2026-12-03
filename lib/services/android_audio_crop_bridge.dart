import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/audio_crop_request.dart';

class AndroidAudioCropBridge {
  static const MethodChannel _defaultChannel =
      MethodChannel('com.qidu.app/audio_effects');

  final MethodChannel channel;

  const AndroidAudioCropBridge({MethodChannel? channel})
      : channel = channel ?? _defaultChannel;

  Future<AudioCropResult> cropAudio({
    required AudioCropRequest request,
    required String outputPath,
  }) async {
    final validationError = request.validate();
    if (validationError != null) {
      return AudioCropResult(success: false, errorMessage: validationError);
    }

    try {
      final result = await channel.invokeMethod<dynamic>('cropAudio', {
        'inputPath': request.inputPath,
        'outputPath': outputPath,
        'startMs': request.startMs,
        'endMs': request.endMs,
        'replaceOriginal': request.replaceOriginal,
      });
      if (result is Map) {
        return AudioCropResult.fromMap(result);
      }
      return const AudioCropResult(
        success: false,
        errorMessage: 'Unexpected empty response from native audio cropper.',
      );
    } on MissingPluginException {
      return const AudioCropResult(
        success: false,
        errorMessage: 'Native audio cropper is unavailable on this platform.',
      );
    } catch (e) {
      debugPrint('Audio crop bridge error: $e');
      return AudioCropResult(
        success: false,
        errorMessage: 'Failed to crop audio: $e',
      );
    }
  }
}
