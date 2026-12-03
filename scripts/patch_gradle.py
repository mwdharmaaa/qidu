import glob
import os

IC_SEQUENTIAL_XML = """<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp"
    android:height="24dp"
    android:viewportWidth="24"
    android:viewportHeight="24">
  <path
      android:fillColor="#FFFFFFFF"
      android:pathData="M19,9H2v2h17V9zm0,-4H2v2h17V5zM2,15h11v-2H2v2zm14,4l6,-4 -6,-4v8z"/>
</vector>
"""

IC_SHUFFLE_XML = """<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp"
    android:height="24dp"
    android:viewportWidth="24"
    android:viewportHeight="24">
  <path
      android:fillColor="#FFFFFFFF"
      android:pathData="M10.59,9.17L5.41,4 4,5.41l5.17,5.17 1.42,-1.41zM14.5,4l2.04,2.04L4,18.59 5.41,20 17.96,7.46 20,9.5V4h-5.5zm0.33,9.41l-1.41,1.41 3.13,3.13L14.5,20H20v-5.5l-2.04,2.04 -3.13,-3.13z"/>
</vector>
"""

IC_REPEAT_XML = """<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp"
    android:height="24dp"
    android:viewportWidth="24"
    android:viewportHeight="24">
  <path
      android:fillColor="#FFFFFFFF"
      android:pathData="M7,7h10v3l4,-4 -4,-4v3H5v6h2V7zm10,10H7v-3l-4,4 4,4v-3h12v-6h-2v4z"/>
</vector>
"""

IC_REPEAT_ONE_XML = """<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp"
    android:height="24dp"
    android:viewportWidth="24"
    android:viewportHeight="24">
  <path
      android:fillColor="#FFFFFFFF"
      android:pathData="M7,7h10v3l4,-4 -4,-4v3H5v6h2V7zm10,10H7v-3l-4,4 4,4v-3h12v-6h-2v4zm-4,-2V9h-1l-2,1v1h1.5v4H13z"/>
</vector>
"""

AUDIO_EFFECTS_CONTROLLER_KT = """package com.qidu.qidu

import android.media.audiofx.BassBoost
import android.media.audiofx.PresetReverb
import android.media.audiofx.Virtualizer
import kotlin.math.roundToInt

class AudioEffectsController {
    private var currentSessionId: Int = 0
    private var bassBoost: BassBoost? = null
    private var virtualizer: Virtualizer? = null
    private var presetReverb: PresetReverb? = null

    fun applyEffects(
        sessionId: Int,
        bassBoostEnabled: Boolean,
        bassBoostStrength: Int,
        surroundEnabled: Boolean,
        surroundStrength: Int,
        spatialMode: String
    ): Map<String, Any> {
        if (sessionId <= 0) {
            return mapOf(
                "bassBoostSupported" to false,
                "virtualizerSupported" to false,
                "bassBoostActive" to false,
                "virtualizerActive" to false
            )
        }

        if (sessionId != currentSessionId) {
            release()
            currentSessionId = sessionId
            initEffectsForSession(sessionId)
        }

        var bassActive = false
        var virtualizerActive = false

        try {
            bassBoost?.let { bb ->
                val clamped = bassBoostStrength.coerceIn(0, 1000).toShort()
                if (bb.strengthSupported) {
                    bb.setStrength(clamped)
                }
                val shouldEnable = bassBoostEnabled && clamped > 0
                bb.enabled = shouldEnable
                bassActive = bb.enabled
            }
        } catch (_: Throwable) {
            bassActive = false
        }

        try {
            virtualizer?.let { virt ->
                val isSpatialOn = surroundEnabled && spatialMode != "off"
                val multiplier = when (spatialMode) {
                    "dolbyAtmos" -> 1.0
                    "wide" -> 0.92
                    "fixed" -> 0.78
                    else -> 0.0
                }
                val scaledStrength = (surroundStrength.coerceIn(0, 1000) * multiplier)
                    .roundToInt()
                    .coerceIn(0, 1000)
                    .toShort()

                @Suppress("DEPRECATION")
                val targetMode = when (spatialMode) {
                    "fixed" -> Virtualizer.VIRTUALIZATION_MODE_BINAURAL
                    else -> Virtualizer.VIRTUALIZATION_MODE_AUTO
                }
                try {
                    virt.forceVirtualizationMode(targetMode)
                } catch (_: Throwable) {
                    // Keep device default virtualization mode when forced mode is unsupported.
                }

                if (virt.strengthSupported) {
                    virt.setStrength(scaledStrength)
                }
                virt.enabled = isSpatialOn && scaledStrength > 0
                virtualizerActive = virt.enabled
            }
        } catch (_: Throwable) {
            virtualizerActive = false
        }

        try {
            presetReverb?.let { reverb ->
                val reverbOn = surroundEnabled && (spatialMode == "wide" || spatialMode == "dolbyAtmos")
                if (reverbOn) {
                    reverb.preset = if (spatialMode == "dolbyAtmos") {
                        PresetReverb.PRESET_MEDIUMROOM
                    } else {
                        PresetReverb.PRESET_SMALLROOM
                    }
                    reverb.enabled = true
                } else {
                    reverb.enabled = false
                }
            }
        } catch (_: Throwable) {
            // Optional subtle ambience; ignore if OEM rejects PresetReverb.
        }

        return mapOf(
            "bassBoostSupported" to (bassBoost != null),
            "virtualizerSupported" to (virtualizer != null),
            "bassBoostActive" to bassActive,
            "virtualizerActive" to virtualizerActive
        )
    }

    private fun initEffectsForSession(sessionId: Int) {
        bassBoost = try {
            BassBoost(0, sessionId)
        } catch (_: Throwable) {
            null
        }

        virtualizer = try {
            Virtualizer(0, sessionId)
        } catch (_: Throwable) {
            null
        }

        presetReverb = try {
            PresetReverb(0, sessionId)
        } catch (_: Throwable) {
            null
        }
    }

    fun release() {
        try {
            bassBoost?.release()
        } catch (_: Throwable) {}
        try {
            virtualizer?.release()
        } catch (_: Throwable) {}
        try {
            presetReverb?.release()
        } catch (_: Throwable) {}
        bassBoost = null
        virtualizer = null
        presetReverb = null
        currentSessionId = 0
    }
}
"""

MAIN_ACTIVITY_KT = """package com.qidu.qidu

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
"""

AUDIO_CROPPER_KT = """package com.qidu.qidu

import android.content.Context
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import android.media.MediaScannerConnection
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.max
import kotlin.math.min

class AudioCropper(private val context: Context) {

    fun crop(
        inputPath: String,
        outputPath: String,
        startMs: Long,
        endMs: Long,
        replaceOriginal: Boolean
    ): Map<String, Any?> {
        val inputFile = File(inputPath)
        if (!inputFile.exists() || !inputFile.isFile) {
            return errorResult("Input audio file was not found.")
        }
        if (endMs <= startMs || endMs - startMs < 1000L) {
            return errorResult("Selection must be at least 1 second long.")
        }

        val targetFile = File(outputPath)
        targetFile.parentFile?.mkdirs()
        val tempFile = File(
            targetFile.parentFile ?: inputFile.parentFile,
            ".qidu_crop_${System.currentTimeMillis()}_${targetFile.name}"
        )

        return try {
            val ext = inputFile.extension.lowercase()
            val cropped = when (ext) {
                "wav" -> cropWav(inputFile, tempFile, startMs, endMs)
                "mp3" -> cropMp3(inputFile, tempFile, startMs, endMs) ||
                    transcodeTrimToM4a(inputFile, tempFile, startMs, endMs)
                "m4a", "aac", "mp4" -> trimWithMuxer(inputFile, tempFile, startMs, endMs)
                else -> transcodeTrimToM4a(inputFile, tempFile, startMs, endMs)
            }

            if (!cropped || !tempFile.exists() || tempFile.length() == 0L) {
                tempFile.delete()
                return errorResult("Failed to encode trimmed audio output.")
            }

            if (targetFile.exists()) {
                targetFile.delete()
            }
            if (!tempFile.renameTo(targetFile)) {
                tempFile.copyTo(targetFile, overwrite = true)
                tempFile.delete()
            }

            if (replaceOriginal && inputFile.absolutePath != targetFile.absolutePath) {
                inputFile.delete()
            }

            MediaScannerConnection.scanFile(
                context,
                arrayOf(targetFile.absolutePath),
                null,
                null
            )

            mapOf(
                "success" to true,
                "outputPath" to targetFile.absolutePath,
                "durationMs" to (endMs - startMs).toInt(),
                "errorMessage" to null
            )
        } catch (e: Throwable) {
            tempFile.delete()
            errorResult(e.message ?: "Audio crop failed.")
        }
    }

    private fun errorResult(message: String): Map<String, Any?> = mapOf(
        "success" to false,
        "outputPath" to null,
        "durationMs" to 0,
        "errorMessage" to message
    )

    private fun cropWav(input: File, output: File, startMs: Long, endMs: Long): Boolean {
        val bytes = input.readBytes()
        if (bytes.size < 44) return false
        if (String(bytes, 0, 4) != "RIFF" || String(bytes, 8, 4) != "WAVE") return false

        var offset = 12
        var channels = 2
        var sampleRate = 44100
        var byteRate = 176400
        var blockAlign = 4
        var bitsPerSample = 16
        var dataStart = -1
        var dataSize = 0

        val buf = ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN)
        while (offset + 8 <= bytes.size) {
            val chunkId = String(bytes, offset, 4)
            val chunkSize = buf.getInt(offset + 4)
            val bodyStart = offset + 8
            if (chunkId == "fmt " && bodyStart + 16 <= bytes.size) {
                channels = buf.getShort(bodyStart + 2).toInt() and 0xFFFF
                sampleRate = buf.getInt(bodyStart + 4)
                byteRate = buf.getInt(bodyStart + 8)
                blockAlign = (buf.getShort(bodyStart + 12).toInt() and 0xFFFF).coerceAtLeast(1)
                bitsPerSample = buf.getShort(bodyStart + 14).toInt() and 0xFFFF
            } else if (chunkId == "data") {
                dataStart = bodyStart
                dataSize = min(chunkSize, bytes.size - bodyStart).coerceAtLeast(0)
                break
            }
            val padded = chunkSize + (chunkSize and 1)
            offset = bodyStart + padded
        }

        if (dataStart < 0 || dataSize <= 0 || byteRate <= 0) return false

        val rawStartByte = ((startMs * byteRate) / 1000L).toInt()
        val rawEndByte = ((endMs * byteRate) / 1000L).toInt()
        val alignedStart = ((rawStartByte / blockAlign) * blockAlign).coerceIn(0, dataSize)
        val alignedEnd = (((rawEndByte + blockAlign - 1) / blockAlign) * blockAlign)
            .coerceIn(alignedStart, dataSize)
        val sliceLen = alignedEnd - alignedStart
        if (sliceLen <= 0) return false

        val header = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN).apply {
            put("RIFF".toByteArray())
            putInt(36 + sliceLen)
            put("WAVE".toByteArray())
            put("fmt ".toByteArray())
            putInt(16)
            putShort(1)
            putShort(channels.toShort())
            putInt(sampleRate)
            putInt(byteRate)
            putShort(blockAlign.toShort())
            putShort(bitsPerSample.toShort())
            put("data".toByteArray())
            putInt(sliceLen)
        }

        FileOutputStream(output).use { out ->
            out.write(header.array())
            out.write(bytes, dataStart + alignedStart, sliceLen)
        }
        return true
    }

    private fun cropMp3(input: File, output: File, startMs: Long, endMs: Long): Boolean {
        val data = input.readBytes()
        if (data.size < 16) return false

        var pos = 0
        var id3Size = 0
        if (data.size >= 10 &&
            data[0] == 'I'.code.toByte() &&
            data[1] == 'D'.code.toByte() &&
            data[2] == '3'.code.toByte()
        ) {
            val tagBody = ((data[6].toInt() and 0x7F) shl 21) or
                ((data[7].toInt() and 0x7F) shl 14) or
                ((data[8].toInt() and 0x7F) shl 7) or
                (data[9].toInt() and 0x7F)
            id3Size = min(10 + tagBody, data.size)
            pos = id3Size
        }

        val bitratesMpeg1L3 = intArrayOf(0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 0)
        val bitratesMpeg2L3 = intArrayOf(0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160, 0)
        val ratesMpeg1 = intArrayOf(44100, 48000, 32000, 0)
        val ratesMpeg2 = intArrayOf(22050, 24000, 16000, 0)
        val ratesMpeg25 = intArrayOf(11025, 12000, 8000, 0)

        var elapsedMs = 0.0
        var sliceStart = -1
        var sliceEnd = -1
        var validFrames = 0

        while (pos + 4 <= data.size) {
            val b0 = data[pos].toInt() and 0xFF
            val b1 = data[pos + 1].toInt() and 0xFF
            if (b0 != 0xFF || (b1 and 0xE0) != 0xE0) {
                pos++
                continue
            }

            val versionBits = (b1 shr 3) and 0x03
            val layerBits = (b1 shr 1) and 0x03
            val b2 = data[pos + 2].toInt() and 0xFF
            val brIdx = (b2 shr 4) and 0x0F
            val srIdx = (b2 shr 2) and 0x03
            val padding = (b2 shr 1) and 0x01

            if (versionBits == 1 || layerBits != 1 || brIdx == 0 || brIdx == 15 || srIdx == 3) {
                pos++
                continue
            }

            val sampleRate = when (versionBits) {
                3 -> ratesMpeg1[srIdx]
                2 -> ratesMpeg2[srIdx]
                else -> ratesMpeg25[srIdx]
            }
            val bitrateKbps = if (versionBits == 3) bitratesMpeg1L3[brIdx] else bitratesMpeg2L3[brIdx]
            if (sampleRate <= 0 || bitrateKbps <= 0) {
                pos++
                continue
            }

            val samplesPerFrame = if (versionBits == 3) 1152 else 576
            val coeff = if (versionBits == 3) 144 else 72
            val frameSize = (coeff * bitrateKbps * 1000) / sampleRate + padding
            if (frameSize < 4 || pos + frameSize > data.size) break

            val frameDurationMs = (samplesPerFrame * 1000.0) / sampleRate
            validFrames++

            if (elapsedMs + frameDurationMs >= startMs && sliceStart == -1) {
                sliceStart = pos
            }
            if (elapsedMs <= endMs) {
                sliceEnd = pos + frameSize
            }
            elapsedMs += frameDurationMs
            pos += frameSize
            if (elapsedMs > endMs && sliceStart != -1) break
        }

        if (validFrames < 5 || sliceStart < 0 || sliceEnd <= sliceStart) {
            return false
        }

        FileOutputStream(output).use { out ->
            if (id3Size > 0) {
                out.write(data, 0, id3Size)
            }
            out.write(data, sliceStart, sliceEnd - sliceStart)
        }
        return true
    }

    private fun trimWithMuxer(input: File, output: File, startMs: Long, endMs: Long): Boolean {
        val extractor = MediaExtractor()
        var muxer: MediaMuxer? = null
        return try {
            extractor.setDataSource(input.absolutePath)
            val trackIdx = findAudioTrack(extractor)
            if (trackIdx < 0) return false
            extractor.selectTrack(trackIdx)
            val format = extractor.getTrackFormat(trackIdx)

            muxer = MediaMuxer(output.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            val outTrack = muxer.addTrack(format)
            muxer.start()

            val startUs = startMs * 1000L
            val endUs = endMs * 1000L
            extractor.seekTo(startUs, MediaExtractor.SEEK_TO_CLOSEST_SYNC)

            val buffer = ByteBuffer.allocate(256 * 1024)
            val info = MediaCodec.BufferInfo()
            var basePtsUs = -1L

            while (true) {
                val sampleSize = extractor.readSampleData(buffer, 0)
                if (sampleSize < 0) break
                val ptsUs = extractor.sampleTime
                if (ptsUs < 0 || ptsUs > endUs) break

                if (basePtsUs < 0) basePtsUs = ptsUs
                info.offset = 0
                info.size = sampleSize
                info.presentationTimeUs = max(0L, ptsUs - basePtsUs)
                info.flags = extractor.sampleFlags
                muxer.writeSampleData(outTrack, buffer, info)
                extractor.advance()
            }
            basePtsUs >= 0
        } finally {
            try {
                muxer?.stop()
            } catch (_: Throwable) {}
            try {
                muxer?.release()
            } catch (_: Throwable) {}
            try {
                extractor.release()
            } catch (_: Throwable) {}
        }
    }

    private fun transcodeTrimToM4a(input: File, output: File, startMs: Long, endMs: Long): Boolean {
        val extractor = MediaExtractor()
        var decoder: MediaCodec? = null
        var encoder: MediaCodec? = null
        var muxer: MediaMuxer? = null

        return try {
            extractor.setDataSource(input.absolutePath)
            val trackIdx = findAudioTrack(extractor)
            if (trackIdx < 0) return false
            extractor.selectTrack(trackIdx)
            val inFormat = extractor.getTrackFormat(trackIdx)
            val mime = inFormat.getString(MediaFormat.KEY_MIME) ?: return false
            val sampleRate = if (inFormat.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                inFormat.getInteger(MediaFormat.KEY_SAMPLE_RATE)
            } else {
                44100
            }
            val channels = if (inFormat.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                inFormat.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
            } else {
                2
            }

            decoder = MediaCodec.createDecoderByType(mime).apply {
                configure(inFormat, null, null, 0)
                start()
            }

            val outFormat = MediaFormat.createAudioFormat(
                MediaFormat.MIMETYPE_AUDIO_AAC,
                sampleRate,
                channels
            ).apply {
                setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
                setInteger(MediaFormat.KEY_BIT_RATE, 256000)
                setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, 64 * 1024)
            }

            encoder = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC).apply {
                configure(outFormat, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
                start()
            }

            muxer = MediaMuxer(output.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            val startUs = startMs * 1000L
            val endUs = endMs * 1000L
            extractor.seekTo(startUs, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)

            val decInfo = MediaCodec.BufferInfo()
            val encInfo = MediaCodec.BufferInfo()
            var extractorDone = false
            var decoderDone = false
            var encoderDone = false
            var muxerStarted = false
            var muxerTrack = -1
            var firstOutPts = -1L

            while (!encoderDone) {
                if (!extractorDone) {
                    val inIdx = decoder.dequeueInputBuffer(5000L)
                    if (inIdx >= 0) {
                        val inBuf = decoder.getInputBuffer(inIdx)!!
                        val size = extractor.readSampleData(inBuf, 0)
                        val pts = extractor.sampleTime
                        if (size < 0 || pts > endUs) {
                            decoder.queueInputBuffer(inIdx, 0, 0, 0L, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                            extractorDone = true
                        } else {
                            decoder.queueInputBuffer(inIdx, 0, size, pts, 0)
                            extractor.advance()
                        }
                    }
                }

                if (!decoderDone) {
                    val outIdx = decoder.dequeueOutputBuffer(decInfo, 5000L)
                    if (outIdx >= 0) {
                        val outBuf = decoder.getOutputBuffer(outIdx)!!
                        val isEos = (decInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0
                        if (decInfo.size > 0 && decInfo.presentationTimeUs in startUs..endUs) {
                            val encInIdx = encoder.dequeueInputBuffer(10000L)
                            if (encInIdx >= 0) {
                                val encInBuf = encoder.getInputBuffer(encInIdx)!!
                                encInBuf.clear()
                                val chunk = ByteArray(min(decInfo.size, encInBuf.remaining()))
                                outBuf.position(decInfo.offset)
                                outBuf.get(chunk)
                                encInBuf.put(chunk)
                                val relPts = max(0L, decInfo.presentationTimeUs - startUs)
                                encoder.queueInputBuffer(encInIdx, 0, chunk.size, relPts, 0)
                            }
                        }
                        decoder.releaseOutputBuffer(outIdx, false)
                        if (isEos) {
                            val encInIdx = encoder.dequeueInputBuffer(10000L)
                            if (encInIdx >= 0) {
                                encoder.queueInputBuffer(encInIdx, 0, 0, 0L, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                            }
                            decoderDone = true
                        }
                    }
                }

                val encOutIdx = encoder.dequeueOutputBuffer(encInfo, 5000L)
                when {
                    encOutIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                        if (!muxerStarted) {
                            muxerTrack = muxer.addTrack(encoder.outputFormat)
                            muxer.start()
                            muxerStarted = true
                        }
                    }
                    encOutIdx >= 0 -> {
                        val encOutBuf = encoder.getOutputBuffer(encOutIdx)!!
                        if ((encInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) == 0 &&
                            encInfo.size > 0 &&
                            muxerStarted
                        ) {
                            if (firstOutPts < 0) firstOutPts = encInfo.presentationTimeUs
                            encInfo.presentationTimeUs = max(0L, encInfo.presentationTimeUs - firstOutPts)
                            encOutBuf.position(encInfo.offset)
                            encOutBuf.limit(encInfo.offset + encInfo.size)
                            muxer.writeSampleData(muxerTrack, encOutBuf, encInfo)
                        }
                        encoder.releaseOutputBuffer(encOutIdx, false)
                        if ((encInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                            encoderDone = true
                        }
                    }
                }
            }
            muxerStarted
        } finally {
            try {
                decoder?.stop()
                decoder?.release()
            } catch (_: Throwable) {}
            try {
                encoder?.stop()
                encoder?.release()
            } catch (_: Throwable) {}
            try {
                muxer?.stop()
            } catch (_: Throwable) {}
            try {
                muxer?.release()
            } catch (_: Throwable) {}
            try {
                extractor.release()
            } catch (_: Throwable) {}
        }
    }

    private fun findAudioTrack(extractor: MediaExtractor): Int {
        for (i in 0 until extractor.trackCount) {
            val format = extractor.getTrackFormat(i)
            val mime = format.getString(MediaFormat.KEY_MIME) ?: ""
            if (mime.startsWith("audio/")) return i
        }
        return -1
    }
}
"""

def patch():
    # 1. Update android/app/build.gradle
    app_gradle = "android/app/build.gradle"
    if os.path.exists(app_gradle):
        with open(app_gradle, "r", encoding="utf-8") as f:
            content = f.read()
        content = content.replace("JavaVersion.VERSION_1_8", "JavaVersion.VERSION_17")
        content = content.replace("jvmTarget = '1.8'", "jvmTarget = '17'")
        content = content.replace('jvmTarget = "1.8"', 'jvmTarget = "17"')
        with open(app_gradle, "w", encoding="utf-8") as f:
            f.write(content)
        print(f"[OK] Patched {app_gradle} to Java 17")

    # 2. Inject vector drawables into android/app/src/main/res/drawable/
    drawable_dir = "android/app/src/main/res/drawable"
    os.makedirs(drawable_dir, exist_ok=True)
    with open(os.path.join(drawable_dir, "ic_sequential.xml"), "w", encoding="utf-8") as f:
        f.write(IC_SEQUENTIAL_XML)
    with open(os.path.join(drawable_dir, "ic_shuffle.xml"), "w", encoding="utf-8") as f:
        f.write(IC_SHUFFLE_XML)
    with open(os.path.join(drawable_dir, "ic_repeat.xml"), "w", encoding="utf-8") as f:
        f.write(IC_REPEAT_XML)
    with open(os.path.join(drawable_dir, "ic_repeat_one.xml"), "w", encoding="utf-8") as f:
        f.write(IC_REPEAT_ONE_XML)
    print(f"[OK] Injected notification vector drawables into {drawable_dir}")

    # 2b. Inject Kotlin AudioEffectsController, AudioCropper, and MainActivity after flutter create
    kotlin_dir = "android/app/src/main/kotlin/com/qidu/qidu"
    os.makedirs(kotlin_dir, exist_ok=True)
    with open(os.path.join(kotlin_dir, "AudioEffectsController.kt"), "w", encoding="utf-8") as f:
        f.write(AUDIO_EFFECTS_CONTROLLER_KT)
    with open(os.path.join(kotlin_dir, "AudioCropper.kt"), "w", encoding="utf-8") as f:
        f.write(AUDIO_CROPPER_KT)
    with open(os.path.join(kotlin_dir, "MainActivity.kt"), "w", encoding="utf-8") as f:
        f.write(MAIN_ACTIVITY_KT)
    print(f"[OK] Injected Kotlin audio effects & cropper bridge into {kotlin_dir}")

    # 3. Patch on_audio_query_android in pub-cache
    pub_cache = os.path.expanduser("~/.pub-cache")
    for path in glob.glob(f"{pub_cache}/hosted/pub.dev/on_audio_query_android-*/android/build.gradle"):
        with open(path, "r", encoding="utf-8") as f:
            content = f.read()
        
        if "namespace" not in content:
            patch_block = """android {
    namespace "com.lucasjosino.on_audio_query"
    compileOptions {
        sourceCompatibility JavaVersion.VERSION_17
        targetCompatibility JavaVersion.VERSION_17
    }
    kotlinOptions {
        jvmTarget = "17"
    }"""
            content = content.replace("android {", patch_block, 1)
            with open(path, "w", encoding="utf-8") as f:
                f.write(content)
            print(f"[OK] Patched on_audio_query at {path}")

    # 4. Upgrade any other plugins in pub-cache with JavaVersion.VERSION_1_8 to 17
    for path in glob.glob(f"{pub_cache}/hosted/pub.dev/*/android/build.gradle"):
        with open(path, "r", encoding="utf-8") as f:
            content = f.read()
        if "JavaVersion.VERSION_1_8" in content:
            content = content.replace("JavaVersion.VERSION_1_8", "JavaVersion.VERSION_17")
            with open(path, "w", encoding="utf-8") as f:
                f.write(content)
            print(f"[OK] Upgraded Java version to 17 in {path}")

    # 5. Patch MediaButtonReceiver.java for broadcast handling of cycle action
    for path in glob.glob(f"{pub_cache}/hosted/pub.dev/audio_service-*/android/src/main/java/com/ryanheise/audioservice/MediaButtonReceiver.java"):
        with open(path, "r", encoding="utf-8") as f:
            content = f.read()
        old_mbr = """        if (intent != null
                && ACTION_NOTIFICATION_DELETE.equals(intent.getAction())
                && AudioService.instance != null) {
            AudioService.instance.handleDeleteNotification();
            return;
        }"""
        new_mbr = """        if (intent != null) {
            String action = intent.getAction();
            if ((AudioService.ACTION_CYCLE_ORDER_MODE.equals(action) || "cycleOrderMode".equals(action))
                    && AudioService.instance != null) {
                AudioService.instance.cycleOrderMode();
                return;
            }
            if (ACTION_NOTIFICATION_DELETE.equals(action) && AudioService.instance != null) {
                AudioService.instance.handleDeleteNotification();
                return;
            }
        }"""
        if old_mbr in content:
            content = content.replace(old_mbr, new_mbr)
            with open(path, "w", encoding="utf-8") as f:
                f.write(content)
            print(f"[OK] Patched MediaButtonReceiver in {path}")

    # 6. Patch AudioService.java for single combined mode button (Berurutan -> Loop -> Shuffle)
    for path in glob.glob(f"{pub_cache}/hosted/pub.dev/audio_service-*/android/src/main/java/com/ryanheise/audioservice/AudioService.java"):
        with open(path, "r", encoding="utf-8") as f:
            content = f.read()

        # Constants and cycleOrderMode()
        old_constants = "    public static final int MAX_COMPACT_ACTIONS = 3;"
        new_constants = """    public static final int MAX_COMPACT_ACTIONS = 3;
    public static final String ACTION_CYCLE_ORDER_MODE = "com.ryanheise.audioservice.action.CYCLE_ORDER_MODE";
    public static final String ACTION_TOGGLE_SHUFFLE = "com.ryanheise.audioservice.action.TOGGLE_SHUFFLE";
    public static final String ACTION_TOGGLE_REPEAT = "com.ryanheise.audioservice.action.TOGGLE_REPEAT";

    public void cycleOrderMode() {
        if (mediaSessionCallback == null) return;
        if (this.shuffleMode == PlaybackStateCompat.SHUFFLE_MODE_ALL) {
            // Shuffle -> Berurutan
            this.shuffleMode = PlaybackStateCompat.SHUFFLE_MODE_NONE;
            this.repeatMode = PlaybackStateCompat.REPEAT_MODE_NONE;
            mediaSessionCallback.onSetShuffleMode(PlaybackStateCompat.SHUFFLE_MODE_NONE);
            mediaSessionCallback.onSetRepeatMode(PlaybackStateCompat.REPEAT_MODE_NONE);
        } else if (this.repeatMode == PlaybackStateCompat.REPEAT_MODE_ONE) {
            // Loop (One) -> Shuffle
            this.repeatMode = PlaybackStateCompat.REPEAT_MODE_NONE;
            this.shuffleMode = PlaybackStateCompat.SHUFFLE_MODE_ALL;
            mediaSessionCallback.onSetRepeatMode(PlaybackStateCompat.REPEAT_MODE_NONE);
            mediaSessionCallback.onSetShuffleMode(PlaybackStateCompat.SHUFFLE_MODE_ALL);
        } else {
            // Berurutan -> Loop (One)
            this.shuffleMode = PlaybackStateCompat.SHUFFLE_MODE_NONE;
            this.repeatMode = PlaybackStateCompat.REPEAT_MODE_ONE;
            mediaSessionCallback.onSetShuffleMode(PlaybackStateCompat.SHUFFLE_MODE_NONE);
            mediaSessionCallback.onSetRepeatMode(PlaybackStateCompat.REPEAT_MODE_ONE);
        }
    }"""
        if old_constants in content and "ACTION_CYCLE_ORDER_MODE" not in content:
            content = content.replace(old_constants, new_constants)
            print(f"[OK] Added cycleOrderMode & constants in {path}")

        # AUTO_ENABLED_ACTIONS: remove STOP, enable SKIP_TO_PREVIOUS and SKIP_TO_NEXT
        old_auto = """    private static final long AUTO_ENABLED_ACTIONS = PlaybackStateCompat.ACTION_STOP
            | PlaybackStateCompat.ACTION_PAUSE
            | PlaybackStateCompat.ACTION_PLAY
            | PlaybackStateCompat.ACTION_REWIND
            // Auto-enabling these is bad for Android Auto since it forces the
            // previous/next buttons to always show.
            //| PlaybackStateCompat.ACTION_SKIP_TO_PREVIOUS
            //| PlaybackStateCompat.ACTION_SKIP_TO_NEXT"""
        new_auto = """    private static final long AUTO_ENABLED_ACTIONS = PlaybackStateCompat.ACTION_PAUSE
            | PlaybackStateCompat.ACTION_PLAY
            | PlaybackStateCompat.ACTION_REWIND
            | PlaybackStateCompat.ACTION_SKIP_TO_PREVIOUS
            | PlaybackStateCompat.ACTION_SKIP_TO_NEXT"""
        if old_auto in content:
            content = content.replace(old_auto, new_auto)
            print(f"[OK] Patched AUTO_ENABLED_ACTIONS in {path}")

        # createAction: ensure Broadcast PendingIntent for order mode button
        old_create_action = """    NotificationCompat.Action createAction(String resource, String label, long actionCode) {
        int iconId = getResourceId(resource);
        return new NotificationCompat.Action(iconId, label,
                buildMediaButtonPendingIntent(actionCode));
    }"""
        new_create_action = """    NotificationCompat.Action createAction(String resource, String label, long actionCode) {
        int iconId = getResourceId(resource);
        PendingIntent intent = buildMediaButtonPendingIntent(actionCode);
        if (intent == null) {
            Intent customIntent = new Intent(this, MediaButtonReceiver.class);
            int flags = 0;
            if (Build.VERSION.SDK_INT >= 23) {
                flags |= PendingIntent.FLAG_IMMUTABLE;
            }
            customIntent.setAction(ACTION_CYCLE_ORDER_MODE);
            intent = PendingIntent.getBroadcast(this, 1000, customIntent, flags);
        }
        return new NotificationCompat.Action(iconId, label, intent);
    }"""
        if old_create_action in content:
            content = content.replace(old_create_action, new_create_action)
            print(f"[OK] Patched createAction in {path}")

        # setState: inject single combined custom action for Android 11+ Quick Settings
        old_state = """        PlaybackStateCompat.Builder stateBuilder = new PlaybackStateCompat.Builder()
                .setActions(AUTO_ENABLED_ACTIONS | actionBits)
                .setState(getPlaybackState(), position, speed, updateTime)
                .setBufferedPosition(bufferedPosition);"""
        new_state = """        PlaybackStateCompat.Builder stateBuilder = new PlaybackStateCompat.Builder()
                .setActions(AUTO_ENABLED_ACTIONS | actionBits)
                .setState(getPlaybackState(), position, speed, updateTime)
                .setBufferedPosition(bufferedPosition);

        int orderIcon;
        String orderLabel;
        if (shuffleMode == PlaybackStateCompat.SHUFFLE_MODE_ALL) {
            orderIcon = getResourceId("drawable/ic_shuffle");
            orderLabel = "Mode: Acak (Shuffle)";
        } else if (repeatMode == PlaybackStateCompat.REPEAT_MODE_ONE) {
            orderIcon = getResourceId("drawable/ic_repeat_one");
            orderLabel = "Mode: Loop (Ulang 1 Lagu)";
        } else {
            orderIcon = getResourceId("drawable/ic_repeat");
            orderLabel = "Mode: Berurutan";
        }

        stateBuilder.addCustomAction(new PlaybackStateCompat.CustomAction.Builder(
                ACTION_CYCLE_ORDER_MODE,
                orderLabel,
                orderIcon).build());"""
        if old_state in content and "int orderIcon;" not in content:
            content = content.replace(old_state, new_state)
            print(f"[OK] Patched setState custom action in {path}")

        # MediaSessionCallback.onCustomAction
        old_on_custom = """        @Override
        public void onCustomAction(String action, Bundle extras) {
            if (listener == null) return;
            if (CUSTOM_ACTION_STOP.equals(action)) {
                listener.onStop();
            } else if (CUSTOM_ACTION_FAST_FORWARD.equals(action)) {
                listener.onFastForward();
            } else if (CUSTOM_ACTION_REWIND.equals(action)) {
                listener.onRewind();
            } else {
                listener.onCustomAction(action, extras);
            }
        }"""
        new_on_custom = """        @Override
        public void onCustomAction(String action, Bundle extras) {
            if (ACTION_CYCLE_ORDER_MODE.equals(action) || "cycleOrderMode".equals(action) || ACTION_TOGGLE_SHUFFLE.equals(action) || ACTION_TOGGLE_REPEAT.equals(action)) {
                cycleOrderMode();
                if (listener != null) {
                    listener.onCustomAction(action, extras);
                }
                return;
            }
            if (listener == null) return;
            if (CUSTOM_ACTION_STOP.equals(action)) {
                listener.onStop();
            } else if (CUSTOM_ACTION_FAST_FORWARD.equals(action)) {
                listener.onFastForward();
            } else if (CUSTOM_ACTION_REWIND.equals(action)) {
                listener.onRewind();
            } else {
                listener.onCustomAction(action, extras);
            }
        }"""
        if old_on_custom in content:
            content = content.replace(old_on_custom, new_on_custom)
            print(f"[OK] Patched MediaSessionCallback.onCustomAction in {path}")

        # onStartCommand
        old_on_start = """    @Override
    public int onStartCommand(final Intent intent, int flags, int startId) {
        MediaButtonReceiver.handleIntent(mediaSession, intent);
        return START_NOT_STICKY;
    }"""
        new_on_start = """    @Override
    public int onStartCommand(final Intent intent, int flags, int startId) {
        if (intent != null) {
            String action = intent.getAction();
            if (ACTION_CYCLE_ORDER_MODE.equals(action) || "cycleOrderMode".equals(action) || ACTION_TOGGLE_SHUFFLE.equals(action) || ACTION_TOGGLE_REPEAT.equals(action)) {
                cycleOrderMode();
                return START_NOT_STICKY;
            }
        }
        MediaButtonReceiver.handleIntent(mediaSession, intent);
        return START_NOT_STICKY;
    }"""
        if old_on_start in content:
            content = content.replace(old_on_start, new_on_start)
            print(f"[OK] Patched onStartCommand in {path}")

        # Notification style cancel button
        content = content.replace("style.setShowCancelButton(true);", "style.setShowCancelButton(false);")

        with open(path, "w", encoding="utf-8") as f:
            f.write(content)

    # 7. Patch just_audio_background.dart
    for path in glob.glob(f"{pub_cache}/hosted/pub.dev/just_audio_background-*/lib/just_audio_background.dart"):
        with open(path, "r", encoding="utf-8") as f:
            content = f.read()

        # Wrap around skipToNext and skipToPrevious
        old_next = """  @override
  Future<void> skipToNext() async {
    if (hasNext) {
      await skipToQueueItem(nextIndex!);
    }
  }"""
        new_next = """  @override
  Future<void> skipToNext() async {
    if (hasNext && nextIndex != null) {
      await skipToQueueItem(nextIndex!);
    } else if (effectiveIndices.isNotEmpty) {
      await skipToQueueItem(effectiveIndices.first);
    }
  }"""
        if old_next in content:
            content = content.replace(old_next, new_next)
            print(f"[OK] Patched skipToNext in {path}")

        old_prev = """  @override
  Future<void> skipToPrevious() async {
    if (hasPrevious) {
      await skipToQueueItem(previousIndex!);
    }
  }"""
        new_prev = """  @override
  Future<void> skipToPrevious() async {
    if (hasPrevious && previousIndex != null) {
      await skipToQueueItem(previousIndex!);
    } else if (effectiveIndices.isNotEmpty) {
      await skipToQueueItem(effectiveIndices.last);
    }
  }"""
        if old_prev in content:
            content = content.replace(old_prev, new_prev)
            print(f"[OK] Patched skipToPrevious in {path}")

        # Hook cycleOrderMode and customAction in _PlayerAudioHandler
        old_shuffle_method = """  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) async {
    _shuffleMode = shuffleMode;
    _updateShuffleIndices();
    _broadcastStateIfActive();
    (await _player).setShuffleMode(SetShuffleModeRequest(
        shuffleMode: ShuffleModeMessage.values[
            min(ShuffleModeMessage.values.length - 1, shuffleMode.index)]));
  }"""
        new_shuffle_method = """  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) async {
    _shuffleMode = shuffleMode;
    _updateShuffleIndices();
    _broadcastStateIfActive();
    (await _player).setShuffleMode(SetShuffleModeRequest(
        shuffleMode: ShuffleModeMessage.values[
            min(ShuffleModeMessage.values.length - 1, shuffleMode.index)]));
  }

  Future<void> cycleOrderMode() async {
    if (_shuffleMode == AudioServiceShuffleMode.all) {
      await setShuffleMode(AudioServiceShuffleMode.none);
      await setRepeatMode(AudioServiceRepeatMode.none);
    } else if (_repeatMode == AudioServiceRepeatMode.one) {
      await setRepeatMode(AudioServiceRepeatMode.all);
      await setShuffleMode(AudioServiceShuffleMode.all);
    } else {
      await setShuffleMode(AudioServiceShuffleMode.none);
      await setRepeatMode(AudioServiceRepeatMode.one);
    }
  }

  @override
  Future<dynamic> customAction(String name, [Map<String, dynamic>? extras]) async {
    if (name == "cycleOrderMode" || name == "com.ryanheise.audioservice.action.CYCLE_ORDER_MODE") {
      await cycleOrderMode();
      return true;
    }
    return super.customAction(name, extras);
  }"""
        if old_shuffle_method in content and "Future<void> cycleOrderMode()" not in content:
            content = content.replace(old_shuffle_method, new_shuffle_method)
            print(f"[OK] Patched customAction & cycleOrderMode in {path}")

        # Single combined mode control in controls list
        old_broadcast = """  void _broadcastState() {
    final controls = [
      if (hasPrevious) MediaControl.skipToPrevious,
      if (_playing) MediaControl.pause else MediaControl.play,
      MediaControl.stop,
      if (hasNext) MediaControl.skipToNext,
    ];"""
        new_broadcast = """  void _broadcastState() {
    final orderControl = MediaControl.custom(
      androidIcon: _shuffleMode == AudioServiceShuffleMode.all
          ? 'drawable/ic_shuffle'
          : (_repeatMode == AudioServiceRepeatMode.one
              ? 'drawable/ic_repeat_one'
              : 'drawable/ic_repeat'),
      label: _shuffleMode == AudioServiceShuffleMode.all
          ? 'Mode: Acak (Shuffle)'
          : (_repeatMode == AudioServiceRepeatMode.one
              ? 'Mode: Loop (Ulang 1 Lagu)'
              : 'Mode: Berurutan'),
      name: 'cycleOrderMode',
    );
    final controls = [
      orderControl,
      MediaControl.skipToPrevious,
      if (_playing) MediaControl.pause else MediaControl.play,
      MediaControl.skipToNext,
    ];"""
        if old_broadcast in content:
            content = content.replace(old_broadcast, new_broadcast)
            print(f"[OK] Patched controls in {path}")

        old_state_add = """    playbackState.add(playbackState.nvalue!.copyWith(
      controls: controls,"""
        new_state_add = """    playbackState.add(playbackState.nvalue!.copyWith(
      controls: controls,
      repeatMode: _repeatMode,
      shuffleMode: _shuffleMode,"""
        if old_state_add in content and "repeatMode: _repeatMode," not in content:
            content = content.replace(old_state_add, new_state_add)
            print(f"[OK] Patched repeatMode & shuffleMode in playbackState in {path}")

        old_compact = """      androidCompactActionIndices: List.generate(controls.length, (i) => i)
          .where((i) => controls[i].action != MediaAction.stop)
          .toList(),"""
        new_compact = """      androidCompactActionIndices: const [1, 2, 3],"""
        if old_compact in content:
            content = content.replace(old_compact, new_compact)
            print(f"[OK] Patched compact action indices in {path}")

        with open(path, "w", encoding="utf-8") as f:
            f.write(content)

if __name__ == "__main__":
    patch()
