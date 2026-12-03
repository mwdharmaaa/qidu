import 'dart:math' as math;
import 'track_listening_record.dart';
export 'track_listening_record.dart';

class ListeningStats {
  final int totalListeningMs;
  final Map<String, TrackListeningRecord> records;
  final String? lastTrackKey;
  final int? lastSongId;
  final int lastPositionMs;
  final int updatedAtMs;

  const ListeningStats({
    this.totalListeningMs = 0,
    this.records = const {},
    this.lastTrackKey,
    this.lastSongId,
    this.lastPositionMs = 0,
    this.updatedAtMs = 0,
  });

  int get totalMinutes => totalListeningMs ~/ 60000;
  String get formattedTotal => formatListeningDuration(totalListeningMs);

  List<TrackListeningRecord> topTracks({int limit = 25}) {
    final sorted = records.values.toList()
      ..sort((a, b) => b.totalListeningMs.compareTo(a.totalListeningMs));
    return sorted.take(limit).toList();
  }

  ListeningStats copyWith({
    int? totalListeningMs,
    Map<String, TrackListeningRecord>? records,
    String? lastTrackKey,
    int? lastSongId,
    int? lastPositionMs,
    int? updatedAtMs,
  }) {
    return ListeningStats(
      totalListeningMs: math.max(0, totalListeningMs ?? this.totalListeningMs),
      records: records ?? this.records,
      lastTrackKey: lastTrackKey ?? this.lastTrackKey,
      lastSongId: lastSongId ?? this.lastSongId,
      lastPositionMs: math.max(0, lastPositionMs ?? this.lastPositionMs),
      updatedAtMs: math.max(0, updatedAtMs ?? this.updatedAtMs),
    );
  }

  ListeningStats mergeWith(ListeningStats other) {
    final mergedRecords = Map<String, TrackListeningRecord>.from(records);
    for (final entry in other.records.entries) {
      final existing = mergedRecords[entry.key];
      mergedRecords[entry.key] =
          existing == null ? entry.value : existing.mergeWith(entry.value);
    }
    final recordsSumMs = mergedRecords.values
        .fold<int>(0, (sum, record) => sum + record.totalListeningMs);
    final monotonicTotal = math.max(
      math.max(totalListeningMs, other.totalListeningMs),
      recordsSumMs,
    );
    final useOtherCursor = other.updatedAtMs >= updatedAtMs;
    return ListeningStats(
      totalListeningMs: monotonicTotal,
      records: mergedRecords,
      lastTrackKey: useOtherCursor
          ? (other.lastTrackKey ?? lastTrackKey)
          : (lastTrackKey ?? other.lastTrackKey),
      lastSongId: useOtherCursor
          ? (other.lastSongId ?? lastSongId)
          : (lastSongId ?? other.lastSongId),
      lastPositionMs: useOtherCursor ? other.lastPositionMs : lastPositionMs,
      updatedAtMs: math.max(updatedAtMs, other.updatedAtMs),
    );
  }

  factory ListeningStats.fromJson(Map<String, dynamic> json) {
    final rawRecords = json['records'];
    final parsed = <String, TrackListeningRecord>{};
    if (rawRecords is Map) {
      for (final entry in rawRecords.entries) {
        if (entry.value is Map) {
          final rec = TrackListeningRecord.fromJson(
              Map<String, dynamic>.from(entry.value as Map));
          final key =
              rec.trackKey.isNotEmpty ? rec.trackKey : entry.key.toString();
          parsed[key] = rec;
        }
      }
    }
    return ListeningStats(
      totalListeningMs:
          math.max(0, (json['totalListeningMs'] as num?)?.toInt() ?? 0),
      records: parsed,
      lastTrackKey: json['lastTrackKey']?.toString(),
      lastSongId: (json['lastSongId'] as num?)?.toInt(),
      lastPositionMs: math.max(0, (json['lastPositionMs'] as num?)?.toInt() ?? 0),
      updatedAtMs: math.max(0, (json['updatedAtMs'] as num?)?.toInt() ?? 0),
    );
  }

  Map<String, dynamic> toJson() => {
        'totalListeningMs': totalListeningMs,
        'records': records.map((k, v) => MapEntry(k, v.toJson())),
        'lastTrackKey': lastTrackKey,
        'lastSongId': lastSongId,
        'lastPositionMs': lastPositionMs,
        'updatedAtMs': updatedAtMs,
      };
}
