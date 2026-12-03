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
"""

MAIN_ACTIVITY_KT = """package com.qidu.qidu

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

    # 2b. Inject Kotlin AudioEffectsController and MainActivity after flutter create
    kotlin_dir = "android/app/src/main/kotlin/com/qidu/qidu"
    os.makedirs(kotlin_dir, exist_ok=True)
    with open(os.path.join(kotlin_dir, "AudioEffectsController.kt"), "w", encoding="utf-8") as f:
        f.write(AUDIO_EFFECTS_CONTROLLER_KT)
    with open(os.path.join(kotlin_dir, "MainActivity.kt"), "w", encoding="utf-8") as f:
        f.write(MAIN_ACTIVITY_KT)
    print(f"[OK] Injected Kotlin audio effects bridge into {kotlin_dir}")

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
        if old_state in content:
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
        if old_shuffle_method in content:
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
        if old_state_add in content:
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
