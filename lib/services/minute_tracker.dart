import 'dart:math' as math;
import '../models/listening_stats.dart';

class MinuteTracker {
  final Duration persistInterval;
  final int playThresholdMs;
  final void Function()? onPersistRequested;

  ListeningStats _stats;
  String? _currentTrackKey;
  String _currentTitle = '';
  String _currentArtist = '';
  int? _currentSongId;
  bool _isPlaying = false;
  DateTime? _lastTickAt;
  DateTime _lastPersistAt;
  int _sessionPlayedMs = 0;
  bool _countedPlayForSession = false;

  MinuteTracker({
    ListeningStats? initialStats,
    this.persistInterval = const Duration(seconds: 10),
    this.playThresholdMs = 5000,
    this.onPersistRequested,
    DateTime? clockNow,
  })  : _stats = initialStats ?? const ListeningStats(),
        _lastPersistAt = clockNow ?? DateTime.now();

  ListeningStats get stats => _stats;
  String? get currentTrackKey => _currentTrackKey;

  TrackListeningRecord? recordFor(String trackKey) => _stats.records[trackKey];

  void mergeExternalStats(ListeningStats external) {
    _stats = _stats.mergeWith(external);
  }

  void onTrackSelected({
    required String trackKey,
    required String title,
    required String artist,
    int? songId,
    int initialPositionMs = 0,
    DateTime? now,
  }) {
    final ts = now ?? DateTime.now();
    if (_isPlaying && _currentTrackKey != null) {
      _accumulateElapsed(ts, positionMs: null);
    }

    final changedTrack = _currentTrackKey != trackKey;
    _currentTrackKey = trackKey;
    _currentTitle = title;
    _currentArtist = artist;
    _currentSongId = songId;
    if (changedTrack) {
      _sessionPlayedMs = 0;
      _countedPlayForSession = false;
    }
    if (_isPlaying) {
      _lastTickAt = ts;
    }

    final existing = _stats.records[trackKey];
    final updatedRecord = (existing ??
            TrackListeningRecord(
              trackKey: trackKey,
              title: title,
              artist: artist,
            ))
        .copyWith(
      title: title,
      artist: artist,
      lastPositionMs:
          initialPositionMs > 0 ? initialPositionMs : existing?.lastPositionMs ?? 0,
      lastPlayedAtMs: ts.millisecondsSinceEpoch,
    );

    final nextRecords = Map<String, TrackListeningRecord>.from(_stats.records)
      ..[trackKey] = updatedRecord;

    _stats = _stats.copyWith(
      records: nextRecords,
      lastTrackKey: trackKey,
      lastSongId: songId,
      lastPositionMs: updatedRecord.lastPositionMs,
      updatedAtMs: ts.millisecondsSinceEpoch,
    );
  }

  void onPlaybackStateChanged(
    bool isPlaying, {
    int? currentPositionMs,
    DateTime? now,
  }) {
    final ts = now ?? DateTime.now();
    if (_isPlaying && !isPlaying) {
      _accumulateElapsed(ts, positionMs: currentPositionMs);
      _isPlaying = false;
      _lastTickAt = null;
      _lastPersistAt = ts;
      onPersistRequested?.call();
      return;
    }

    if (!_isPlaying && isPlaying) {
      _isPlaying = true;
      _lastTickAt = ts;
      if (currentPositionMs != null && _currentTrackKey != null) {
        _updateCursor(currentPositionMs, ts);
      }
    }
  }

  void onPositionTick(int positionMs, {DateTime? now}) {
    final ts = now ?? DateTime.now();
    if (_currentTrackKey == null) return;

    if (!_isPlaying) {
      if (positionMs > 0) {
        _updateCursor(positionMs, ts);
      }
      return;
    }

    _accumulateElapsed(ts, positionMs: positionMs);

    if (ts.difference(_lastPersistAt) >= persistInterval) {
      _lastPersistAt = ts;
      onPersistRequested?.call();
    }
  }

  void _accumulateElapsed(DateTime ts, {required int? positionMs}) {
    final key = _currentTrackKey;
    if (key == null) return;

    var deltaMs = 0;
    if (_lastTickAt != null) {
      deltaMs = ts.difference(_lastTickAt!).inMilliseconds.clamp(0, 5000);
    }
    _lastTickAt = ts;

    final existing = _stats.records[key] ??
        TrackListeningRecord(
          trackKey: key,
          title: _currentTitle,
          artist: _currentArtist,
        );

    _sessionPlayedMs += deltaMs;
    var nextPlayCount = existing.playCount;
    if (!_countedPlayForSession && _sessionPlayedMs >= playThresholdMs) {
      nextPlayCount += 1;
      _countedPlayForSession = true;
    }

    final resolvedPos = positionMs != null
        ? math.max(0, positionMs)
        : existing.lastPositionMs;

    final updated = existing.copyWith(
      title: _currentTitle.isNotEmpty ? _currentTitle : existing.title,
      artist: _currentArtist.isNotEmpty ? _currentArtist : existing.artist,
      totalListeningMs: existing.totalListeningMs + deltaMs,
      playCount: nextPlayCount,
      lastPositionMs: resolvedPos,
      lastPlayedAtMs: ts.millisecondsSinceEpoch,
    );

    final nextRecords = Map<String, TrackListeningRecord>.from(_stats.records)
      ..[key] = updated;

    _stats = _stats.copyWith(
      totalListeningMs: _stats.totalListeningMs + deltaMs,
      records: nextRecords,
      lastTrackKey: key,
      lastSongId: _currentSongId,
      lastPositionMs: resolvedPos,
      updatedAtMs: ts.millisecondsSinceEpoch,
    );
  }

  void _updateCursor(int positionMs, DateTime ts) {
    final key = _currentTrackKey;
    if (key == null) return;
    final cleanPos = math.max(0, positionMs);
    final existing = _stats.records[key];
    if (existing != null) {
      final nextRecords = Map<String, TrackListeningRecord>.from(_stats.records)
        ..[key] = existing.copyWith(
          lastPositionMs: cleanPos,
          lastPlayedAtMs: ts.millisecondsSinceEpoch,
        );
      _stats = _stats.copyWith(
        records: nextRecords,
        lastTrackKey: key,
        lastSongId: _currentSongId,
        lastPositionMs: cleanPos,
        updatedAtMs: ts.millisecondsSinceEpoch,
      );
    }
  }
}
