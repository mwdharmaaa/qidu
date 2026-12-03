package com.qidu.qidu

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
