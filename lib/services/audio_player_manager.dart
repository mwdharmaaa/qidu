import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:palette_generator/palette_generator.dart';
import '../models/audio_crop_request.dart';
import '../models/audio_effects_config.dart';
import '../models/listening_stats.dart';
import '../models/qidu_playlist.dart';
import 'android_audio_crop_bridge.dart';
import 'android_audio_effects_bridge.dart';
import 'audio_crop_helpers.dart';
import 'minute_tracker.dart';
import 'playlist_library_helpers.dart';
import 'qidu_audio_helpers.dart';
import 'qidu_persistence_store.dart';
export '../models/audio_crop_request.dart';
export '../models/audio_effects_config.dart';
export '../models/library_sort_option.dart';
export '../models/listening_stats.dart';
export '../models/qidu_playlist.dart';
export 'android_audio_crop_bridge.dart';
export 'android_audio_effects_bridge.dart';
export 'audio_crop_helpers.dart';
export 'playlist_library_helpers.dart';
export 'qidu_audio_helpers.dart';

class AudioPlayerManager extends ChangeNotifier {
  late final AudioPlayer _player;
  late final AndroidEqualizer _equalizer;
  final OnAudioQuery _audioQuery = OnAudioQuery();

  ConcatenatingAudioSource? _playlistSource;
  List<SongModel> _playlist = [];
  int _currentIndex = -1;
  int? _lastAutoTrackIndex;
  bool _isGaplessPausing = false;
  double _userVolume = 1.0;
  double _lastAppliedEffectiveVolume = -1.0;
  Color _dominantColor = const Color(0xFF1C1C1E);
  Color _secondaryColor = const Color(0xFF000000);

  // Equalizer State - Instant Pre-cached In-Memory Data
  bool _isEqualizerEnabled = true;
  AndroidEqualizerParameters? _equalizerParameters;
  String _currentPresetName = "Flat";
  double _minDecibels = -15.0;
  double _maxDecibels = 15.0;

  List<EqualizerBandInfo> _bands = [
    EqualizerBandInfo(index: 0, centerFrequency: 60.0),
    EqualizerBandInfo(index: 1, centerFrequency: 230.0),
    EqualizerBandInfo(index: 2, centerFrequency: 910.0),
    EqualizerBandInfo(index: 3, centerFrequency: 3600.0),
    EqualizerBandInfo(index: 4, centerFrequency: 14000.0),
  ];

  // Audio Settings
  bool _isSoundCheckEnabled = true;
  bool _isCrossfadeEnabled = false;
  int _crossfadeSeconds = 4;
  bool _isGaplessPlaybackEnabled = true;
  AudioQualityTier _qualityTier = AudioQualityTier.hiResLossless;

  // Sleep Timer
  Timer? _sleepTimer;
  DateTime? _sleepTimerEndTime;
  bool _sleepTimerAtEndOfTrack = false;

  // Favorites, Playlists & Metadata Overrides
  Set<int> _favoriteIds = {};
  List<QiduPlaylist> _playlists = [];
  Map<int, Map<String, String>> _metadataOverrides = {};

  // Spatial Audio, Bass Boost & Update-Proof Minute Track
  AudioEffectsConfig _audioEffects = const AudioEffectsConfig();
  AudioEffectsCapabilities _audioEffectsCapabilities =
      const AudioEffectsCapabilities();
  final AndroidAudioEffectsBridge _effectsBridge =
      const AndroidAudioEffectsBridge();
  final AndroidAudioCropBridge _cropBridge = const AndroidAudioCropBridge();
  final QiduPersistenceStore _persistenceStore = QiduPersistenceStore();
  late final MinuteTracker _minuteTracker;
  int? _currentAudioSessionId;
  int _lastNotifiedMinutes = -1;
  bool _restoredInitialSession = false;
  int _libraryRevision = 0;
  int? _cropPreviewEndMs;

  static const List<EqualizerPreset> defaultPresets = QiduAudioHelpers.defaultPresets;

  AudioPlayerManager() {
    _minuteTracker = MinuteTracker(
      onPersistRequested: () {
        _saveLocalData();
      },
    );
    _initAudio();
    _loadLocalData();
  }

  AudioPlayer get player => _player;
  AndroidEqualizer get equalizer => _equalizer;
  List<SongModel> get playlist => _playlist;
  int get currentIndex => _currentIndex;
  SongModel? get currentSong =>
      (_currentIndex >= 0 && _currentIndex < _playlist.length)
          ? _playlist[_currentIndex]
          : null;

  Color get dominantColor => _dominantColor;
  Color get secondaryColor => _secondaryColor;

  Set<int> get favoriteIds => _favoriteIds;
  bool isFavorite(int id) => _favoriteIds.contains(id);
  List<QiduPlaylist> get playlists => List.unmodifiable(_playlists);

  double get volume => _player.volume;
  Stream<double> get volumeStream => _player.volumeStream;

  bool get isEqualizerEnabled => _isEqualizerEnabled;
  String get currentPresetName => _currentPresetName;
  List<EqualizerBandInfo> get bands => _bands;
  double get minDecibels => _minDecibels;
  double get maxDecibels => _maxDecibels;

  AudioEffectsConfig get audioEffects => _audioEffects;
  AudioEffectsCapabilities get audioEffectsCapabilities =>
      _audioEffectsCapabilities;
  ListeningStats get listeningStats => _minuteTracker.stats;
  bool get isExternalBackupActive => _persistenceStore.isExternalMirrorActive;
  String? get externalBackupPath => _persistenceStore.externalMirrorPath;
  int get libraryRevision => _libraryRevision;
  bool get isCropPreviewActive => _cropPreviewEndMs != null;

  String trackKeyForSong(SongModel song) {
    return buildStableTrackKey(
      title: getSongTitle(song),
      artist: getSongArtist(song),
      filePath: song.data,
      fallbackSongId: song.id,
    );
  }

  TrackListeningRecord? get currentTrackListeningRecord {
    final song = currentSong;
    if (song == null) return null;
    return _minuteTracker.recordFor(trackKeyForSong(song));
  }

  bool get isSoundCheckEnabled => _isSoundCheckEnabled;
  bool get isCrossfadeEnabled => _isCrossfadeEnabled;
  int get crossfadeSeconds => _crossfadeSeconds;
  bool get isGaplessPlaybackEnabled => _isGaplessPlaybackEnabled;
  AudioQualityTier get qualityTier => _qualityTier;

  DateTime? get sleepTimerEndTime => _sleepTimerEndTime;
  bool get sleepTimerAtEndOfTrack => _sleepTimerAtEndOfTrack;

  Stream<bool> get shuffleModeEnabledStream => _player.shuffleModeEnabledStream;
  bool get isShuffleEnabled => _player.shuffleModeEnabled;

  Stream<LoopMode> get loopModeStream => _player.loopModeStream;
  LoopMode get loopMode => _player.loopMode;
  bool get isLoopEnabled => _player.loopMode != LoopMode.off;
  bool get isLoopOne => _player.loopMode == LoopMode.one;

  Future<void> _initAudio() async {
    _equalizer = AndroidEqualizer();
    final pipeline = AudioPipeline(androidAudioEffects: [_equalizer]);
    _player = AudioPlayer(audioPipeline: pipeline);
    _player.setLoopMode(LoopMode.off);
    _player.setShuffleModeEnabled(false);

    // Asynchronously connect to hardware equalizer parameters without blocking UI
    _equalizer.setEnabled(_isEqualizerEnabled).then((_) {
      return _equalizer.parameters;
    }).then((params) async {
      _equalizerParameters = params;
      _minDecibels = params.minDecibels;
      _maxDecibels = params.maxDecibels;
      if (params.bands.isNotEmpty) {
        final previousBands = _bands;
        _bands = params.bands.asMap().entries.map((entry) {
          final preservedGain = (entry.key < previousBands.length)
              ? previousBands[entry.key].gain.clamp(_minDecibels, _maxDecibels)
              : entry.value.gain;
          return EqualizerBandInfo(
            index: entry.key,
            centerFrequency: entry.value.centerFrequency,
            gain: preservedGain,
          );
        }).toList();
        for (int i = 0; i < params.bands.length && i < _bands.length; i++) {
          await params.bands[i].setGain(_bands[i].gain);
        }
        notifyListeners();
      }
    }).catchError((e) {
      debugPrint("Hardware equalizer non-blocking init: $e");
    });

    _player.androidAudioSessionIdStream.listen((sessionId) {
      if (sessionId != null && sessionId > 0) {
        _currentAudioSessionId = sessionId;
        _syncNativeAudioEffects(sessionId);
      }
    });

    _player.playingStream.listen((playing) {
      _minuteTracker.onPlaybackStateChanged(
        playing,
        currentPositionMs: _player.position.inMilliseconds,
      );
      notifyListeners();
    });

    _player.currentIndexStream.listen((index) {
      if (index != null && index >= 0 && index < _playlist.length) {
        final previousTrack = _lastAutoTrackIndex;
        _lastAutoTrackIndex = index;
        _currentIndex = index;
        final activeSong = _playlist[index];
        _extractPalette(activeSong);
        _minuteTracker.onTrackSelected(
          trackKey: trackKeyForSong(activeSong),
          title: getSongTitle(activeSong),
          artist: getSongArtist(activeSong),
          songId: activeSong.id,
          initialPositionMs: _player.position.inMilliseconds,
        );
        if (_sleepTimerAtEndOfTrack) {
          _player.pause();
          _cancelSleepTimer();
        } else if (!_isGaplessPlaybackEnabled &&
            previousTrack != null &&
            previousTrack != index &&
            _player.playing &&
            !_isGaplessPausing) {
          _isGaplessPausing = true;
          _player.pause().then((_) async {
            await Future.delayed(const Duration(milliseconds: 350));
            if (_currentIndex == index) {
              await _player.play();
            }
          }).whenComplete(() {
            _isGaplessPausing = false;
          });
        }
        notifyListeners();
      }
    });

    _player.positionStream.listen((pos) {
      _applyCrossfadeForPosition(pos);
      if (_cropPreviewEndMs != null && pos.inMilliseconds >= _cropPreviewEndMs!) {
        _cropPreviewEndMs = null;
        _player.pause();
        notifyListeners();
      }
      _minuteTracker.onPositionTick(pos.inMilliseconds);
      final currentMinutes = _minuteTracker.stats.totalMinutes;
      if (currentMinutes != _lastNotifiedMinutes) {
        _lastNotifiedMinutes = currentMinutes;
        notifyListeners();
      }
    });

    _player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed &&
          _sleepTimerAtEndOfTrack) {
        _player.pause();
        _cancelSleepTimer();
      }
      notifyListeners();
    });

    _player.loopModeStream.listen((_) => notifyListeners());
    _player.shuffleModeEnabledStream.listen((_) => notifyListeners());
  }

  // --- PLAYBACK CONTROLS ---

  Future<void> setPlaylist(
    List<SongModel> songs, {
    int initialIndex = 0,
    Duration initialPosition = Duration.zero,
    bool autoPlay = true,
  }) async {
    _playlist = List.from(songs);
    _currentIndex = initialIndex;
    if (initialIndex >= 0 && initialIndex < songs.length) {
      final activeSong = songs[initialIndex];
      _minuteTracker.onTrackSelected(
        trackKey: trackKeyForSong(activeSong),
        title: getSongTitle(activeSong),
        artist: getSongArtist(activeSong),
        songId: activeSong.id,
        initialPositionMs: initialPosition.inMilliseconds,
      );
    }

    // Immediately cache artwork for target song to ensure notification has artwork instantly
    if (initialIndex >= 0 && initialIndex < songs.length) {
      final initialSong = songs[initialIndex];
      final artFile = File('${Directory.systemTemp.path}/art_${initialSong.id}.jpg');
      if (!artFile.existsSync()) {
        try {
          final artBytes = await _audioQuery.queryArtwork(
            initialSong.id,
            ArtworkType.AUDIO,
            format: ArtworkFormat.JPEG,
            size: 300,
          );
          if (artBytes != null && artBytes.isNotEmpty) {
            await artFile.writeAsBytes(artBytes);
          }
        } catch (_) {}
      }
    }

    final audioSources = songs.map(_buildAudioSourceForSong).toList();

    try {
      _playlistSource = ConcatenatingAudioSource(children: audioSources);
      await _player.setAudioSource(
        _playlistSource!,
        initialIndex: initialIndex,
        initialPosition: initialPosition,
      );
      if (autoPlay) {
        await _player.play();
      }
      final sid = _player.androidAudioSessionId ?? _currentAudioSessionId;
      if (sid != null && sid > 0) {
        _syncNativeAudioEffects(sid);
      }
      if (_currentIndex >= 0 && _currentIndex < _playlist.length) {
        _extractPalette(_playlist[_currentIndex]);
      }
      Future.microtask(() async {
        for (final s in songs) {
          final f = File('${Directory.systemTemp.path}/art_${s.id}.jpg');
          if (!f.existsSync()) {
            try {
              final bytes = await _audioQuery.queryArtwork(
                s.id,
                ArtworkType.AUDIO,
                format: ArtworkFormat.JPEG,
                size: 300,
              );
              if (bytes != null && bytes.isNotEmpty) {
                await f.writeAsBytes(bytes);
              }
            } catch (_) {}
          }
        }
      });
    } catch (e) {
      debugPrint("Error loading playlist: $e");
    }
    notifyListeners();
  }

  void playPause() {
    if (_player.playing) {
      _player.pause();
    } else {
      _player.play();
    }
  }

  void skipToNext() {
    if (_player.hasNext) {
      _player.seekToNext();
    } else if (_playlist.isNotEmpty) {
      playAtIndex(0);
    }
  }

  void skipToPrevious() {
    if ((_player.position).inSeconds > 3) {
      _player.seek(Duration.zero);
    } else if (_player.hasPrevious) {
      _player.seekToPrevious();
    } else if (_playlist.isNotEmpty) {
      playAtIndex(_playlist.length - 1);
    }
  }

  void seek(Duration position) {
    _player.seek(position);
  }

  // --- SHUFFLE & LOOP CONTROLS (SINGLE UNIFIED MODE) ---

  PlaybackOrderMode get playbackOrderMode {
    if (_player.shuffleModeEnabled) {
      return PlaybackOrderMode.shuffle;
    }
    if (_player.loopMode == LoopMode.one) {
      return PlaybackOrderMode.loop;
    }
    return PlaybackOrderMode.sequential;
  }

  String get playbackOrderModeDescription {
    switch (playbackOrderMode) {
      case PlaybackOrderMode.sequential:
        return "Mode: Berurutan";
      case PlaybackOrderMode.loop:
        return "Mode: Loop (Ulang 1 Lagu)";
      case PlaybackOrderMode.shuffle:
        return "Mode: Acak (Shuffle)";
    }
  }

  String get loopModeDescription => playbackOrderModeDescription;
  String get shuffleModeDescription => playbackOrderModeDescription;

  Future<String> cyclePlaybackOrderMode() async {
    final current = playbackOrderMode;
    String message;
    switch (current) {
      case PlaybackOrderMode.sequential:
        // Berurutan -> Loop (Ulang 1 Lagu)
        await _player.setShuffleModeEnabled(false);
        await _player.setLoopMode(LoopMode.one);
        message = "Mode Putar: Loop (Ulang 1 Lagu)";
        break;
      case PlaybackOrderMode.loop:
        // Loop -> Shuffle
        await _player.setLoopMode(LoopMode.all);
        await _player.shuffle();
        await _player.setShuffleModeEnabled(true);
        message = "Mode Putar: Acak (Shuffle)";
        break;
      case PlaybackOrderMode.shuffle:
        // Shuffle -> Berurutan
        await _player.setShuffleModeEnabled(false);
        await _player.setLoopMode(LoopMode.off);
        message = "Mode Putar: Berurutan";
        break;
    }
    notifyListeners();
    return message;
  }

  Future<String> toggleShuffle() => cyclePlaybackOrderMode();
  Future<String> toggleLoopMode() => cyclePlaybackOrderMode();

  // --- DELETE AUDIO FILE ---

  Future<bool> deleteSong(SongModel song) async {
    try {
      final indexToRemove = _playlist.indexWhere((s) => s.id == song.id);
      final isCurrent = indexToRemove != -1 && indexToRemove == _currentIndex;

      if (isCurrent) {
        await _player.stop();
      }

      final file = File(song.data);
      if (await file.exists()) {
        await file.delete();
      }

      // Clean up companion .lrc file if present
      final dot = song.data.lastIndexOf('.');
      if (dot != -1) {
        final lrc = File('${song.data.substring(0, dot)}.lrc');
        if (await lrc.exists()) {
          try {
            await lrc.delete();
          } catch (_) {}
        }
      }

      // Remove from local cache
      _favoriteIds.remove(song.id);
      _metadataOverrides.remove(song.id);
      await _saveLocalData();

      if (indexToRemove != -1) {
        _playlist.removeAt(indexToRemove);
        if (_playlistSource != null && indexToRemove < _playlistSource!.length) {
          await _playlistSource!.removeAt(indexToRemove);
        }

        _currentIndex = QiduAudioHelpers.computeIndexAfterRemove(
          currentIndex: _currentIndex,
          removedIndex: indexToRemove,
          remainingLength: _playlist.length,
        );

        if (_playlist.isNotEmpty && isCurrent) {
          final nextSong = _playlist[_currentIndex];
          await _player.seek(Duration.zero, index: _currentIndex);
          _extractPalette(nextSong);
        }
      }

      notifyListeners();
      return true;
    } catch (e) {
      debugPrint("Error deleting audio file: $e");
      return false;
    }
  }

  // --- QUALITY & FORMAT DETECTION ---

  AudioQualityInfo getAudioQualityInfo(SongModel? song) {
    return QiduAudioHelpers.resolveAudioQuality(
      filePath: song?.data,
      durationMs: song?.duration,
      sizeBytes: song?.size ?? 0,
      maxTier: _qualityTier,
    );
  }

  // --- AUDIO SETTINGS ---

  double _targetBaseVolume() {
    return (_userVolume * (_isSoundCheckEnabled ? 0.92 : 1.0)).clamp(0.0, 1.0);
  }

  void _applyBaseVolume() {
    final target = _targetBaseVolume();
    _lastAppliedEffectiveVolume = target;
    _player.setVolume(target);
  }

  void _applyCrossfadeForPosition(Duration position) {
    final baseVolume = _targetBaseVolume();
    if (!_isCrossfadeEnabled || !_player.playing) {
      if ((_lastAppliedEffectiveVolume - baseVolume).abs() > 0.01) {
        _applyBaseVolume();
      }
      return;
    }

    final duration = _player.duration;
    if (duration == null) return;
    final fadeWindowMs = _crossfadeSeconds * 1000;
    if (duration.inMilliseconds <= fadeWindowMs * 2) return;

    double factor = 1.0;
    final remainingMs = duration.inMilliseconds - position.inMilliseconds;
    if (remainingMs > 0 && remainingMs <= fadeWindowMs) {
      factor = (remainingMs / fadeWindowMs).clamp(0.08, 1.0);
    } else if (position.inMilliseconds < fadeWindowMs) {
      factor = (position.inMilliseconds / fadeWindowMs).clamp(0.15, 1.0);
    }

    final desired = (baseVolume * factor).clamp(0.0, 1.0);
    if ((_lastAppliedEffectiveVolume - desired).abs() > 0.02) {
      _lastAppliedEffectiveVolume = desired;
      _player.setVolume(desired);
    }
  }

  void setSoundCheck(bool enabled) {
    _isSoundCheckEnabled = enabled;
    _applyBaseVolume();
    notifyListeners();
    _saveLocalData();
  }

  void setCrossfade(bool enabled, [int? seconds]) {
    _isCrossfadeEnabled = enabled;
    if (seconds != null) _crossfadeSeconds = seconds.clamp(1, 12);
    if (!enabled) {
      _applyBaseVolume();
    }
    notifyListeners();
    _saveLocalData();
  }

  void setGaplessPlayback(bool enabled) {
    _isGaplessPlaybackEnabled = enabled;
    notifyListeners();
    _saveLocalData();
  }

  void setQualityTier(AudioQualityTier tier) {
    _qualityTier = tier;
    notifyListeners();
    _saveLocalData();
  }

  // --- SLEEP TIMER ---

  void setSleepTimer(Duration? duration, {bool endOfTrack = false}) {
    _cancelSleepTimer();

    if (endOfTrack) {
      _sleepTimerAtEndOfTrack = true;
      _sleepTimerEndTime = null;
      notifyListeners();
      return;
    }

    if (duration != null) {
      _sleepTimerEndTime = DateTime.now().add(duration);
      _sleepTimer = Timer(duration, () {
        _player.pause();
        _cancelSleepTimer();
        notifyListeners();
      });
    }

    notifyListeners();
  }

  void cancelSleepTimer() {
    _cancelSleepTimer();
    notifyListeners();
  }

  void _cancelSleepTimer() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepTimerEndTime = null;
    _sleepTimerAtEndOfTrack = false;
  }

  // --- PALETTE EXTRACTION ---

  Future<void> _extractPalette(SongModel song) async {
    try {
      final artworkBytes = await _audioQuery.queryArtwork(
        song.id,
        ArtworkType.AUDIO,
        format: ArtworkFormat.JPEG,
        size: 300,
      );

      if (artworkBytes != null && artworkBytes.isNotEmpty) {
        try {
          final artFile = File('${Directory.systemTemp.path}/art_${song.id}.jpg');
          await artFile.writeAsBytes(artworkBytes);
        } catch (_) {}

        final palette = await PaletteGenerator.fromImageProvider(
          MemoryImage(artworkBytes),
          maximumColorCount: 16,
        );

        _dominantColor = palette.dominantColor?.color ??
            palette.darkVibrantColor?.color ??
            const Color(0xFF2C2C2E);

        _secondaryColor = palette.darkMutedColor?.color ??
            palette.mutedColor?.color ??
            const Color(0xFF000000);
      } else {
        _dominantColor = const Color(0xFF202028);
        _secondaryColor = const Color(0xFF0A0A0D);
      }
    } catch (e) {
      _dominantColor = const Color(0xFF202028);
      _secondaryColor = const Color(0xFF0A0A0D);
    }
    notifyListeners();
  }

  // --- INSTANT EQUALIZER METHODS ---

  Future<void> toggleEqualizer(bool enabled) async {
    _isEqualizerEnabled = enabled;
    notifyListeners();
    try {
      await _equalizer.setEnabled(enabled);
    } catch (e) {
      debugPrint("Error toggling equalizer: $e");
    }
    await _saveLocalData();
  }

  void setBandGain(int bandIndex, double gain) {
    if (bandIndex >= 0 && bandIndex < _bands.length) {
      _bands[bandIndex].gain = gain.clamp(_minDecibels, _maxDecibels);
      _currentPresetName = "Custom";
      notifyListeners();
    }

    if (_equalizerParameters != null &&
        bandIndex < _equalizerParameters!.bands.length) {
      _equalizerParameters!.bands[bandIndex].setGain(gain).catchError((e) {
        debugPrint("Background setGain error: $e");
      });
    }
    _saveLocalData();
  }

  void applyPreset(EqualizerPreset preset) {
    _currentPresetName = preset.name;
    for (int i = 0; i < _bands.length; i++) {
      final gain = (i < preset.gains.length) ? preset.gains[i] : 0.0;
      final clampedGain = gain.clamp(_minDecibels, _maxDecibels);
      _bands[i].gain = clampedGain;

      if (_equalizerParameters != null &&
          i < _equalizerParameters!.bands.length) {
        _equalizerParameters!.bands[i].setGain(clampedGain).catchError((e) {
          debugPrint("Background applyPreset error: $e");
        });
      }
    }
    notifyListeners();
    _saveLocalData();
  }

  void resetToFlat() {
    final flatPreset = defaultPresets.firstWhere(
      (p) => p.name == "Flat",
      orElse: () => const EqualizerPreset("Flat", [0.0]),
    );
    applyPreset(flatPreset);
  }

  // --- BASS BOOST & SURROUND SOUND (SPATIAL AUDIO) ---

  Future<void> _syncNativeAudioEffects([int? overrideSessionId]) async {
    final sessionId = overrideSessionId ??
        _player.androidAudioSessionId ??
        _currentAudioSessionId;
    if (sessionId == null || sessionId <= 0) return;

    _audioEffectsCapabilities = await _effectsBridge.applyEffects(
      sessionId: sessionId,
      config: _audioEffects,
    );
    notifyListeners();
  }

  Future<void> setBassBoost({bool? enabled, int? strength}) async {
    _audioEffects = _audioEffects.copyWith(
      bassBoostEnabled: enabled,
      bassBoostStrength: strength,
    );
    notifyListeners();
    await _syncNativeAudioEffects();
    await _saveLocalData();
  }

  Future<void> setSurroundSound({
    bool? enabled,
    int? strength,
    SpatialSoundMode? mode,
  }) async {
    final nextMode = mode ??
        (enabled == false
            ? SpatialSoundMode.off
            : (_audioEffects.spatialMode == SpatialSoundMode.off &&
                    enabled == true
                ? SpatialSoundMode.fixed
                : _audioEffects.spatialMode));

    final nextEnabled = enabled ?? (nextMode != SpatialSoundMode.off);

    _audioEffects = _audioEffects.copyWith(
      surroundEnabled: nextEnabled,
      surroundStrength: strength,
      spatialMode: nextEnabled ? nextMode : SpatialSoundMode.off,
    );
    notifyListeners();
    await _syncNativeAudioEffects();
    await _saveLocalData();
  }

  Future<void> setSpatialMode(SpatialSoundMode mode) async {
    await setSurroundSound(
      enabled: mode != SpatialSoundMode.off,
      mode: mode,
    );
  }

  Future<void> restoreLastPlayedTrack(List<SongModel> songs) async {
    if (_restoredInitialSession || _playlist.isNotEmpty || songs.isEmpty) {
      return;
    }
    _restoredInitialSession = true;
    final stats = _minuteTracker.stats;
    final targetKey = stats.lastTrackKey;
    final targetId = stats.lastSongId;
    if (targetKey == null && targetId == null) return;

    int matchIndex = -1;
    if (targetKey != null) {
      matchIndex = songs.indexWhere((s) => trackKeyForSong(s) == targetKey);
    }
    if (matchIndex == -1 && targetId != null) {
      matchIndex = songs.indexWhere((s) => s.id == targetId);
    }
    if (matchIndex == -1) return;

    final resumeMs = stats.lastPositionMs;
    await setPlaylist(
      songs,
      initialIndex: matchIndex,
      initialPosition: Duration(milliseconds: resumeMs),
      autoPlay: false,
    );
  }

  // --- VOLUME CONTROL ---

  void setVolume(double val) {
    _userVolume = val.clamp(0.0, 1.0);
    _applyBaseVolume();
    notifyListeners();
  }

  // --- QUEUE MANAGEMENT ---

  void playAtIndex(int index) {
    if (index >= 0 && index < _playlist.length) {
      _player.seek(Duration.zero, index: index);
      _player.play();
    }
  }

  Future<void> removeFromQueue(int index) async {
    if (index >= 0 && index < _playlist.length) {
      final wasCurrent = index == _currentIndex;
      _playlist.removeAt(index);
      if (_playlistSource != null && index < _playlistSource!.length) {
        await _playlistSource!.removeAt(index);
      }
      _currentIndex = QiduAudioHelpers.computeIndexAfterRemove(
        currentIndex: _currentIndex,
        removedIndex: index,
        remainingLength: _playlist.length,
      );
      if (wasCurrent && _playlist.isNotEmpty) {
        await _player.seek(Duration.zero, index: _currentIndex);
        _extractPalette(_playlist[_currentIndex]);
      } else if (_playlist.isEmpty) {
        await _player.stop();
      }
      notifyListeners();
    }
  }

  Future<void> reorderQueue(int oldIndex, int newIndex) async {
    if (oldIndex < 0 || oldIndex >= _playlist.length ||
        newIndex < 0 || newIndex > _playlist.length) return;
    if (oldIndex < newIndex) {
      newIndex -= 1;
    }
    if (oldIndex == newIndex) return;
    final song = _playlist.removeAt(oldIndex);
    _playlist.insert(newIndex, song);

    if (_playlistSource != null &&
        oldIndex < _playlistSource!.length &&
        newIndex < _playlistSource!.length) {
      await _playlistSource!.move(oldIndex, newIndex);
    }

    _currentIndex = QiduAudioHelpers.computeIndexAfterReorder(
      currentIndex: _currentIndex,
      oldIndex: oldIndex,
      adjustedNewIndex: newIndex,
    );
    notifyListeners();
  }

  AudioSource _buildAudioSourceForSong(SongModel song) {
    final title = getSongTitle(song);
    final artist = getSongArtist(song);
    final album = getSongAlbum(song);

    Uri? artUri;
    final cachedArt = File('${Directory.systemTemp.path}/art_${song.id}.jpg');
    if (cachedArt.existsSync()) {
      artUri = Uri.file(cachedArt.path);
    } else if (song.albumId != null) {
      artUri = Uri.parse("content://media/external/audio/albumart/${song.albumId}");
    }

    return AudioSource.uri(
      Uri.parse(song.uri ?? song.data),
      tag: MediaItem(
        id: song.id.toString(),
        album: album,
        title: title,
        artist: artist,
        artUri: artUri,
      ),
    );
  }

  // --- FAVORITES & PLAYLISTS ---

  Future<void> playSongs(List<SongModel> songs, {bool shuffle = false}) async {
    if (songs.isEmpty) return;
    if (shuffle) {
      await setPlaylist(songs, initialIndex: 0, autoPlay: false);
      await _player.setLoopMode(LoopMode.all);
      await _player.shuffle();
      await _player.setShuffleModeEnabled(true);
      await _player.play();
      notifyListeners();
      return;
    }
    await _player.setShuffleModeEnabled(false);
    await setPlaylist(songs, initialIndex: 0, autoPlay: true);
  }

  Future<int> deleteSongsBatch(List<SongModel> songs) async {
    var deleted = 0;
    for (final song in songs) {
      if (await deleteSong(song)) {
        deleted++;
      }
    }
    return deleted;
  }

  Future<void> playNextSongs(List<SongModel> songs) async {
    if (songs.isEmpty) return;
    if (_playlist.isEmpty || _playlistSource == null) {
      await setPlaylist(songs, initialIndex: 0, autoPlay: true);
      return;
    }
    final insertIndex =
        (_currentIndex >= 0 ? _currentIndex + 1 : 0).clamp(0, _playlist.length);
    _playlist.insertAll(insertIndex, songs);
    final sources = songs.map(_buildAudioSourceForSong).toList();
    try {
      await _playlistSource!.insertAll(insertIndex, sources);
    } catch (e) {
      debugPrint("Error inserting play-next songs: $e");
    }
    notifyListeners();
  }

  Future<void> addSongsToQueue(List<SongModel> songs) async {
    if (songs.isEmpty) return;
    if (_playlist.isEmpty || _playlistSource == null) {
      await setPlaylist(songs, initialIndex: 0, autoPlay: true);
      return;
    }
    _playlist.addAll(songs);
    final sources = songs.map(_buildAudioSourceForSong).toList();
    try {
      await _playlistSource!.addAll(sources);
    } catch (e) {
      debugPrint("Error appending songs to queue: $e");
    }
    notifyListeners();
  }

  Future<void> toggleFavorite(int songId) async {
    if (_favoriteIds.contains(songId)) {
      _favoriteIds.remove(songId);
    } else {
      _favoriteIds.add(songId);
    }
    notifyListeners();
    await _saveLocalData();
  }

  Future<bool> toggleFavoritesBatch(List<SongModel> songs) async {
    if (songs.isEmpty) return false;
    final allFav = songs.every((s) => _favoriteIds.contains(s.id));
    if (allFav) {
      for (final song in songs) {
        _favoriteIds.remove(song.id);
      }
    } else {
      for (final song in songs) {
        _favoriteIds.add(song.id);
      }
    }
    notifyListeners();
    await _saveLocalData();
    return !allFav;
  }

  Future<QiduPlaylist?> createPlaylist(
    String name, {
    List<SongModel> initialSongs = const [],
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return null;
    final now = DateTime.now().millisecondsSinceEpoch;
    final uniqueKeys = <String>[];
    for (final song in initialSongs) {
      final key = trackKeyForSong(song);
      if (!uniqueKeys.contains(key)) {
        uniqueKeys.add(key);
      }
    }
    final playlist = QiduPlaylist(
      id: 'pl_${now}_${_playlists.length}',
      name: trimmed,
      trackKeys: uniqueKeys,
      createdAtMs: now,
      updatedAtMs: now,
    );
    _playlists = [playlist, ..._playlists];
    notifyListeners();
    await _saveLocalData();
    return playlist;
  }

  Future<void> renamePlaylist(String playlistId, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx == -1) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    _playlists[idx] = _playlists[idx].copyWith(name: trimmed, updatedAtMs: now);
    notifyListeners();
    await _saveLocalData();
  }

  Future<void> deletePlaylist(String playlistId) async {
    final before = _playlists.length;
    _playlists.removeWhere((p) => p.id == playlistId);
    if (_playlists.length == before) return;
    notifyListeners();
    await _saveLocalData();
  }

  Future<int> addSongsToPlaylist(String playlistId, List<SongModel> songs) async {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx == -1 || songs.isEmpty) return 0;
    final current = _playlists[idx];
    final nextKeys = List<String>.from(current.trackKeys);
    var added = 0;
    for (final song in songs) {
      final key = trackKeyForSong(song);
      if (!nextKeys.contains(key)) {
        nextKeys.add(key);
        added++;
      }
    }
    if (added == 0) return 0;
    _playlists[idx] = current.copyWith(
      trackKeys: nextKeys,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    notifyListeners();
    await _saveLocalData();
    return added;
  }

  Future<void> removeSongFromPlaylistAt(String playlistId, int index) async {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx == -1) return;
    final current = _playlists[idx];
    if (index < 0 || index >= current.trackKeys.length) return;
    final nextKeys = List<String>.from(current.trackKeys)..removeAt(index);
    _playlists[idx] = current.copyWith(
      trackKeys: nextKeys,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    notifyListeners();
    await _saveLocalData();
  }

  Future<void> reorderPlaylistSong(
    String playlistId,
    int oldIndex,
    int newIndex,
  ) async {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx == -1) return;
    final current = _playlists[idx];
    if (oldIndex < 0 ||
        oldIndex >= current.trackKeys.length ||
        newIndex < 0 ||
        newIndex > current.trackKeys.length) return;
    var adjusted = newIndex;
    if (oldIndex < adjusted) adjusted -= 1;
    if (oldIndex == adjusted) return;
    final nextKeys = List<String>.from(current.trackKeys);
    final moved = nextKeys.removeAt(oldIndex);
    nextKeys.insert(adjusted, moved);
    _playlists[idx] = current.copyWith(
      trackKeys: nextKeys,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    notifyListeners();
    await _saveLocalData();
  }

  List<SongModel> songsForPlaylist(
    QiduPlaylist playlist,
    List<SongModel> library,
  ) {
    return PlaylistLibraryHelpers.resolvePlaylistSongs(
      playlist: playlist,
      library: library,
      keyBuilder: trackKeyForSong,
    );
  }

  List<SongModel> topPlayedSongs(List<SongModel> library, {int limit = 25}) {
    return PlaylistLibraryHelpers.resolveTopPlayedSongs(
      stats: _minuteTracker.stats,
      library: library,
      keyBuilder: trackKeyForSong,
      limit: limit,
    );
  }

  // --- METADATA OVERRIDES (TAG EDITOR) ---

  String getSongTitle(SongModel song) {
    if (_metadataOverrides.containsKey(song.id) &&
        _metadataOverrides[song.id]!['title']?.isNotEmpty == true) {
      return _metadataOverrides[song.id]!['title']!;
    }
    var title = song.title.trim();
    // Strip common audio extensions
    title = title.replaceAll(RegExp(r'\.(mp3|m4a|flac|wav|aac|ogg)$', caseSensitive: false), '');
    // If format is "Artist - Song", extract the song title
    if (title.contains(' - ')) {
      final parts = title.split(' - ');
      if (parts.length >= 2 && parts[1].trim().isNotEmpty) {
        return parts.sublist(1).join(' - ').trim();
      }
    }
    // Clean downloader prefixes like [yt1s.com]
    title = title.replaceAll(RegExp(r'^\[.*?\]\s*'), '');
    return title.isNotEmpty ? title : "Lagu Tanpa Judul";
  }

  String getSongArtist(SongModel song) {
    if (_metadataOverrides.containsKey(song.id) &&
        _metadataOverrides[song.id]!['artist']?.isNotEmpty == true) {
      return _metadataOverrides[song.id]!['artist']!;
    }
    final rawArtist = song.artist?.trim() ?? '';
    if (rawArtist.isNotEmpty &&
        rawArtist.toLowerCase() != '<unknown>' &&
        rawArtist.toLowerCase() != 'unknown' &&
        rawArtist.toLowerCase() != 'unknown artist') {
      return rawArtist;
    }
    // Try extracting from title if "Artist - Song"
    final rawTitle = song.title.trim();
    if (rawTitle.contains(' - ')) {
      final parts = rawTitle.split(' - ');
      if (parts[0].trim().isNotEmpty) {
        return parts[0].trim();
      }
    }
    return "Qidu Music";
  }

  String getSongAlbum(SongModel song) {
    if (_metadataOverrides.containsKey(song.id) &&
        _metadataOverrides[song.id]!['album']?.isNotEmpty == true) {
      return _metadataOverrides[song.id]!['album']!;
    }
    final rawAlbum = song.album?.trim() ?? '';
    if (rawAlbum.isNotEmpty &&
        rawAlbum.toLowerCase() != '<unknown>' &&
        rawAlbum.toLowerCase() != 'unknown') {
      return rawAlbum;
    }
    return "Koleksi Lagu";
  }

  Future<void> updateSongMetadata(int songId, {
    required String title,
    required String artist,
    required String album,
  }) async {
    _metadataOverrides[songId] = {
      'title': title.trim(),
      'artist': artist.trim(),
      'album': album.trim(),
    };
    notifyListeners();
    await _saveLocalData();
  }

  // --- AUDIO CROP / TRIM ---

  Future<void> previewCropSelection(
    SongModel song, {
    required int startMs,
    required int endMs,
  }) async {
    _cropPreviewEndMs = endMs;
    final startPos = Duration(milliseconds: startMs < 0 ? 0 : startMs);
    if (currentSong?.id == song.id) {
      await _player.seek(startPos);
      await _player.play();
    } else {
      await setPlaylist(
        [song],
        initialIndex: 0,
        initialPosition: startPos,
        autoPlay: true,
      );
    }
    notifyListeners();
  }

  Future<void> stopCropPreview() async {
    _cropPreviewEndMs = null;
    if (_player.playing) {
      await _player.pause();
    }
    notifyListeners();
  }

  Future<AudioCropResult> cropSongAudio({
    required SongModel song,
    required int startMs,
    required int endMs,
    bool replaceOriginal = false,
  }) async {
    _cropPreviewEndMs = null;
    if (replaceOriginal && currentSong?.id == song.id) {
      await _player.stop();
    }

    final outputPath = AudioCropHelpers.buildCroppedOutputPath(
      song.data,
      replaceOriginal: replaceOriginal,
    );
    final request = AudioCropRequest(
      inputPath: song.data,
      startMs: startMs,
      endMs: endMs,
      totalDurationMs: song.duration ?? 0,
      replaceOriginal: replaceOriginal,
    );

    final res = await _cropBridge.cropAudio(
      request: request,
      outputPath: outputPath,
    );

    if (res.success) {
      _libraryRevision++;
      notifyListeners();
    }
    return res;
  }

  // --- PERSISTENCE ---

  Future<void> _loadLocalData() async {
    try {
      final snapshot = await _persistenceStore.load();
      _favoriteIds = Set<int>.from(snapshot.favorites);
      _playlists = List<QiduPlaylist>.from(snapshot.playlists);
      _metadataOverrides = snapshot.metadataOverrides.map(
        (k, v) => MapEntry(k, Map<String, String>.from(v)),
      );

      final settings = snapshot.settings;
      if (settings['soundCheckEnabled'] is bool) {
        _isSoundCheckEnabled = settings['soundCheckEnabled'] as bool;
      }
      if (settings['crossfadeEnabled'] is bool) {
        _isCrossfadeEnabled = settings['crossfadeEnabled'] as bool;
      }
      if (settings['crossfadeSeconds'] is int) {
        _crossfadeSeconds = (settings['crossfadeSeconds'] as int).clamp(1, 12);
      }
      if (settings['gaplessPlaybackEnabled'] is bool) {
        _isGaplessPlaybackEnabled = settings['gaplessPlaybackEnabled'] as bool;
      }
      if (settings['qualityTier'] is String) {
        final tierName = settings['qualityTier'] as String;
        _qualityTier = AudioQualityTier.values.firstWhere(
          (t) => t.name == tierName,
          orElse: () => AudioQualityTier.hiResLossless,
        );
      }
      _applyBaseVolume();

      final eq = snapshot.equalizer;
      if (eq['enabled'] is bool) {
        _isEqualizerEnabled = eq['enabled'] as bool;
        _equalizer.setEnabled(_isEqualizerEnabled).catchError((_) {});
      }
      if (eq['presetName'] is String) {
        _currentPresetName = eq['presetName'] as String;
      }
      if (eq['bandGains'] is List) {
        final gains =
            (eq['bandGains'] as List).map((e) => (e as num).toDouble()).toList();
        for (int i = 0; i < _bands.length && i < gains.length; i++) {
          _bands[i].gain = gains[i].clamp(_minDecibels, _maxDecibels);
          if (_equalizerParameters != null &&
              i < _equalizerParameters!.bands.length) {
            _equalizerParameters!.bands[i]
                .setGain(_bands[i].gain)
                .catchError((_) {});
          }
        }
      }

      _audioEffects = snapshot.audioEffects;
      _minuteTracker.mergeExternalStats(snapshot.listeningStats);
      await _syncNativeAudioEffects();
      notifyListeners();
    } catch (e) {
      debugPrint("Error loading Qidu local data: $e");
    }
  }

  Future<void> _saveLocalData() async {
    try {
      final snapshot = QiduStoreSnapshot(
        favorites: _favoriteIds,
        metadataOverrides: _metadataOverrides,
        settings: {
          'soundCheckEnabled': _isSoundCheckEnabled,
          'crossfadeEnabled': _isCrossfadeEnabled,
          'crossfadeSeconds': _crossfadeSeconds,
          'gaplessPlaybackEnabled': _isGaplessPlaybackEnabled,
          'qualityTier': _qualityTier.name,
        },
        equalizer: {
          'enabled': _isEqualizerEnabled,
          'presetName': _currentPresetName,
          'bandGains': _bands.map((b) => b.gain).toList(),
        },
        audioEffects: _audioEffects,
        listeningStats: _minuteTracker.stats,
        playlists: _playlists,
      );
      await _persistenceStore.save(snapshot);
    } catch (e) {
      debugPrint("Error saving Qidu local data: $e");
    }
  }

  Future<bool> syncPersistentBackup() async {
    await _saveLocalData();
    notifyListeners();
    return _persistenceStore.isExternalMirrorActive;
  }

  Future<void> reloadPersistentBackup() async {
    await _loadLocalData();
  }

  // --- LYRICS LOADER (.lrc) ---

  Future<List<LyricLine>> loadLyrics(SongModel song) async {
    try {
      final filePath = song.data;
      final dotIndex = filePath.lastIndexOf('.');
      final lrcPath = dotIndex != -1 ? '${filePath.substring(0, dotIndex)}.lrc' : '$filePath.lrc';

      final lrcFile = File(lrcPath);
      if (await lrcFile.exists()) {
        final content = await lrcFile.readAsString();
        return parseLrc(content);
      }

      final dir = File(filePath).parent;
      if (await dir.exists()) {
        final songTitleClean = song.title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
        await for (final entity in dir.list()) {
          if (entity is File && entity.path.toLowerCase().endsWith('.lrc')) {
            final fileNameClean = entity.path.split('/').last.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
            if (fileNameClean.contains(songTitleClean) || songTitleClean.contains(fileNameClean.replaceAll('lrc', ''))) {
              final content = await entity.readAsString();
              return parseLrc(content);
            }
          }
        }
      }
    } catch (e) {
      debugPrint("Error loading lyrics: $e");
    }
    return [];
  }

  static List<LyricLine> parseLrc(String content) =>
      QiduAudioHelpers.parseLrc(content);

  @override
  void dispose() {
    _minuteTracker.onPlaybackStateChanged(
      false,
      currentPositionMs: _player.position.inMilliseconds,
    );
    _effectsBridge.release();
    _cancelSleepTimer();
    _player.dispose();
    super.dispose();
  }
}
