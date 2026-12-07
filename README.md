# Qidu - Offline Audio Player (Flutter Android)

Qidu is a local offline audio player for Android built with Flutter, featuring ambient cover-derived gradients, queue management, `.lrc` synced lyrics, tag overrides, and native Android hardware equalizer control.

## Key Features

### 1. Audio Quality Detection and Tiers
- Detects lossless containers (`FLAC`, `ALAC`, `WAV`, `AIFF`, `DSD`) and lossy formats (`MP3`, `AAC`).
- Supports selectable playback quality tiers (`Hi-Res Lossless`, `Lossless`, `High Quality`).

### 2. Audio Processing and Playback
- **Sound Check**: Volume normalization scaling across tracks.
- **Crossfade**: Smooth volume fade-out and fade-in transition across track boundaries (1-12 seconds).
- **Gapless Playback**: Seamless `ConcatenatingAudioSource` transitions with optional inter-track gap pause when disabled.
- **Sleep Timer**: Automatic pause after 15 minutes, 30 minutes, 1 hour, or at the end of the current track.
- **Unified Playback Order**: Single control cycling through sequential, loop-one, and shuffle modes.

### 3. Hardware Equalizer, Bass Boost, and Spatial Surround Sound
- Connects to Android native `AudioPipeline` and `AndroidEqualizer` (dynamically adapts to the device's hardware equalizer bands, typically 5-band from 60 Hz to 14 kHz, -15 dB to +15 dB).
- Includes calibrated presets (`Flat`, `Bass Booster`, `Bass Reducer`, `Classical`, `Electronic`, `Hip-Hop`, `Pop`, `Rock`, `Vocal Booster`) and persistent custom gains.
- **Bass Boost**: Native Android `BassBoost` DSP attached directly to the ExoPlayer audio session with 0% to 100% strength control and quick presets (`Subtle`, `Deep`, `Max`).
- **Spatial & Surround Sound**: Apple Music style spatial modes (`Off`, `Spatial Fixed`, `Surround Stage`, `Dolby Atmos`) powered by Android `Virtualizer` and room ambience DSP with depth adjustment.

### 4. Queue, Library, Playlists, Multi-Select, Lyrics, Audio Crop, Minute Track, and Persistence
- **Custom & Smart Playlists**: Create, rename, reorder (drag-and-drop), play all, and shuffle custom playlists, plus an automatic **Paling Sering Diputar** smart playlist driven by `MinuteTracker` stats.
- **Hold-to-Select & Tap Multi-Select**: Long-press any track to enter selection mode and tap additional tracks to batch-add to playlists, Play Next, Add to Queue, Favorite, or Delete.
- **Library Sorting & Queue Export**: Sort library tracks by Title, Newest, Duration, or Artist, and save the active queue directly as a new playlist.
- Synchronized queue reordering and removal backed by `ConcatenatingAudioSource`.
- Synchronized `.lrc` lyrics loader, local tag editor overrides, favorites, and file deletion support.
- **Audio Crop in Edit Audio**: Trim tracks using a range slider with 1-second fine nudging, live preview playback, and lossless slicing for `WAV`, `MP3`, and `M4A/AAC` (plus `MediaCodec` AAC trim for `FLAC`/`OGG`).
- **Update-Proof Minute Track**: Accurately tracks active playback minutes, play counts, and last track resume position using stable track keys.
- Persists playlists, favorites, metadata overrides, audio settings, equalizer, spatial/bass boost configuration, and minute track stats atomically in `qidu_store.json` with a monotonic external mirror in `/storage/emulated/0/Documents/Qidu/qidu_store.json` so data survives app updates.

## Project Structure

```
qidu/
├── android/
│   └── app/src/main/
│       ├── AndroidManifest.xml
│       └── kotlin/com/qidu/qidu/
│           ├── AudioEffectsController.kt
│           └── MainActivity.kt
├── lib/
│   ├── main.dart
│   ├── models/
│   │   ├── audio_effects_config.dart
│   │   └── listening_stats.dart
│   ├── theme/qidu_theme.dart
│   ├── services/
│   │   ├── android_audio_effects_bridge.dart
│   │   ├── audio_player_manager.dart
│   │   ├── minute_tracker.dart
│   │   ├── qidu_audio_helpers.dart
│   │   └── qidu_persistence_store.dart
│   └── views/
│       ├── equalizer/
│       ├── home/
│       ├── player/
│       ├── settings/
│       └── stats/
├── test/
│   ├── android_audio_effects_bridge_test.dart
│   ├── audio_effects_config_test.dart
│   ├── listening_stats_test.dart
│   ├── minute_tracker_test.dart
│   ├── qidu_audio_helpers_test.dart
│   └── qidu_persistence_store_test.dart
└── pubspec.yaml
```

## Running and Testing

```bash
flutter pub get
flutter test
flutter run
```
