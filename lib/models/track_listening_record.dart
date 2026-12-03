import 'dart:math' as math;

String buildStableTrackKey({
  required String title,
  required String artist,
  String? filePath,
  int? fallbackSongId,
}) {
  final rawPath = filePath?.trim() ?? '';
  if (rawPath.isNotEmpty) {
    final normalizedPath = rawPath.replaceAll('\\', '/');
    final fileName = normalizedPath.split('/').last.trim().toLowerCase();
    if (fileName.isNotEmpty) {
      return 'file:$fileName';
    }
  }
  final cleanArtist = artist.trim().toLowerCase();
  final cleanTitle = title.trim().toLowerCase();
  if (cleanTitle.isNotEmpty || cleanArtist.isNotEmpty) {
    return 'meta:$cleanArtist::$cleanTitle';
  }
  return 'id:${fallbackSongId ?? 0}';
}

String formatListeningDuration(int totalMs) {
  if (totalMs <= 0) return '0m';
  final totalSeconds = totalMs ~/ 1000;
  if (totalSeconds < 60) return '${totalSeconds}s';
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  if (hours > 0) return '${hours}h ${minutes}m';
  return '${minutes}m';
}

class TrackListeningRecord {
  final String trackKey;
  final String title;
  final String artist;
  final int totalListeningMs;
  final int playCount;
  final int lastPositionMs;
  final int lastPlayedAtMs;

  const TrackListeningRecord({
    required this.trackKey,
    required this.title,
    required this.artist,
    this.totalListeningMs = 0,
    this.playCount = 0,
    this.lastPositionMs = 0,
    this.lastPlayedAtMs = 0,
  });

  int get totalMinutes => totalListeningMs ~/ 60000;
  double get totalMinutesExact => totalListeningMs / 60000.0;
  String get formattedDuration => formatListeningDuration(totalListeningMs);

  TrackListeningRecord copyWith({
    String? title,
    String? artist,
    int? totalListeningMs,
    int? playCount,
    int? lastPositionMs,
    int? lastPlayedAtMs,
  }) {
    return TrackListeningRecord(
      trackKey: trackKey,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      totalListeningMs: math.max(0, totalListeningMs ?? this.totalListeningMs),
      playCount: math.max(0, playCount ?? this.playCount),
      lastPositionMs: math.max(0, lastPositionMs ?? this.lastPositionMs),
      lastPlayedAtMs: math.max(0, lastPlayedAtMs ?? this.lastPlayedAtMs),
    );
  }

  TrackListeningRecord mergeWith(TrackListeningRecord other) {
    final useOtherMeta = other.lastPlayedAtMs >= lastPlayedAtMs;
    return TrackListeningRecord(
      trackKey: trackKey,
      title: useOtherMeta && other.title.isNotEmpty ? other.title : title,
      artist: useOtherMeta && other.artist.isNotEmpty ? other.artist : artist,
      totalListeningMs: math.max(totalListeningMs, other.totalListeningMs),
      playCount: math.max(playCount, other.playCount),
      lastPositionMs: useOtherMeta ? other.lastPositionMs : lastPositionMs,
      lastPlayedAtMs: math.max(lastPlayedAtMs, other.lastPlayedAtMs),
    );
  }

  factory TrackListeningRecord.fromJson(Map<String, dynamic> json) {
    return TrackListeningRecord(
      trackKey: json['trackKey']?.toString() ?? '',
      title: json['title']?.toString() ?? 'Unknown Track',
      artist: json['artist']?.toString() ?? 'Qidu Music',
      totalListeningMs: math.max(0, (json['totalListeningMs'] as num?)?.toInt() ?? 0),
      playCount: math.max(0, (json['playCount'] as num?)?.toInt() ?? 0),
      lastPositionMs: math.max(0, (json['lastPositionMs'] as num?)?.toInt() ?? 0),
      lastPlayedAtMs: math.max(0, (json['lastPlayedAtMs'] as num?)?.toInt() ?? 0),
    );
  }

  Map<String, dynamic> toJson() => {
        'trackKey': trackKey,
        'title': title,
        'artist': artist,
        'totalListeningMs': totalListeningMs,
        'playCount': playCount,
        'lastPositionMs': lastPositionMs,
        'lastPlayedAtMs': lastPlayedAtMs,
      };
}
