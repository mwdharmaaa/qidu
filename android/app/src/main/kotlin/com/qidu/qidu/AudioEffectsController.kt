package com.qidu.qidu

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
                    if (virt.isVirtualizationModeSupported(targetMode)) {
                        virt.forceVirtualizationMode(targetMode)
                    }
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
