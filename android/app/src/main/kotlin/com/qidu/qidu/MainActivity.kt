package com.qidu.qidu

import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    companion object {
        private const val AUDIO_EFFECTS_CHANNEL = "com.qidu.app/audio_effects"
    }

    private val effectsController = AudioEffectsController()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            AUDIO_EFFECTS_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "applyEffects" -> {
                    val sessionId = call.argument<Int>("sessionId") ?: 0
                    val bassEnabled = call.argument<Boolean>("bassBoostEnabled") ?: false
                    val bassStrength = call.argument<Int>("bassBoostStrength") ?: 0
                    val surroundEnabled = call.argument<Boolean>("surroundEnabled") ?: false
                    val surroundStrength = call.argument<Int>("surroundStrength") ?: 0
                    val spatialMode = call.argument<String>("spatialMode") ?: "off"

                    val status = effectsController.applyEffects(
                        sessionId = sessionId,
                        bassBoostEnabled = bassEnabled,
                        bassBoostStrength = bassStrength,
                        surroundEnabled = surroundEnabled,
                        surroundStrength = surroundStrength,
                        spatialMode = spatialMode
                    )
                    result.success(status)
                }
                "release" -> {
                    effectsController.release()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        effectsController.release()
        super.onDestroy()
    }
}
