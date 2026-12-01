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

### 3. Hardware Equalizer
- Connects to Android native `AudioPipeline` and `AndroidEqualizer` (dynamically adapts to the device's hardware equalizer bands, typically 5-band from 60 Hz to 14 kHz, -15 dB to +15 dB).
- Includes calibrated presets (`Flat`, `Bass Booster`, `Bass Reducer`, `Classical`, `Electronic`, `Hip-Hop`, `Pop`, `Rock`, `Vocal Booster`) and persistent custom gains.

### 4. Queue, Library, Lyrics, and Persistence
- Synchronized queue reordering and removal backed by `ConcatenatingAudioSource`.
- Synchronized `.lrc` lyrics loader, local tag editor overrides, favorites, and file deletion support.
- Persists favorites, metadata overrides, audio settings, and equalizer configuration in `qidu_store.json`.

## Project Structure

```
qidu/
├── android/
│   └── app/src/main/AndroidManifest.xml
├── lib/
│   ├── main.dart
│   ├── theme/qidu_theme.dart
│   ├── services/
│   │   ├── audio_player_manager.dart
│   │   └── qidu_audio_helpers.dart
│   └── views/
│       ├── equalizer/equalizer_screen.dart
│       ├── home/
│       ├── player/
│       └── settings/settings_screen.dart
├── test/
│   └── qidu_audio_helpers_test.dart
└── pubspec.yaml
```

## Running and Testing

```bash
flutter pub get
flutter test
flutter run
```
