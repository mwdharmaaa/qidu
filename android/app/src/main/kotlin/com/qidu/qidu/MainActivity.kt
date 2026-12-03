package com.qidu.qidu

import android.os.Handler
import android.os.Looper
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : AudioServiceActivity() {
    companion object {
        private const val AUDIO_EFFECTS_CHANNEL = "com.qidu.app/audio_effects"
    }

    private val effectsController = AudioEffectsController()
    private val cropExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val cropper = AudioCropper(applicationContext)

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
                "cropAudio" -> {
                    val inputPath = call.argument<String>("inputPath") ?: ""
                    val outputPath = call.argument<String>("outputPath") ?: ""
                    val startMs = (call.argument<Number>("startMs")?.toLong()) ?: 0L
                    val endMs = (call.argument<Number>("endMs")?.toLong()) ?: 0L
                    val replaceOriginal = call.argument<Boolean>("replaceOriginal") ?: false

                    cropExecutor.execute {
                        val response = cropper.crop(
                            inputPath = inputPath,
                            outputPath = outputPath,
                            startMs = startMs,
                            endMs = endMs,
                            replaceOriginal = replaceOriginal
                        )
                        mainHandler.post {
                            result.success(response)
                        }
                    }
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
        cropExecutor.shutdown()
        super.onDestroy()
    }
}
