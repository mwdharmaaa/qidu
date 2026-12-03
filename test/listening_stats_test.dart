import 'package:flutter_test/flutter_test.dart';
import 'package:qidu/models/listening_stats.dart';

void main() {
  group('buildStableTrackKey', () {
    test('uses normalized filename stem when filePath is available', () {
      final keyA = buildStableTrackKey(
        title: 'Midnight City',
        artist: 'M83',
        filePath: '/storage/emulated/0/Music/M83 - Midnight City.FLAC',
        fallbackSongId: 101,
      );
      final keyB = buildStableTrackKey(
        title: 'Edited Title',
        artist: 'Edited Artist',
        filePath: '/storage/emulated/0/Music/M83 - Midnight City.flac',
        fallbackSongId: 999,
      );

      expect(keyA, keyB);
      expect(keyA, 'file:m83 - midnight city.flac');
    });

    test('falls back to normalized artist and title when filePath is missing', () {
      final key = buildStableTrackKey(
        title: '  Starboy  ',
        artist: 'The Weeknd',
        filePath: '',
        fallbackSongId: 42,
      );
      expect(key, 'meta:the weeknd::starboy');
    });
  });

  group('ListeningStats monotonic merge', () {
    test('never loses accumulated minutes when merged with older or empty state', () {
      final existing = ListeningStats(
        totalListeningMs: 420000,
        records: {
          'file:track_a.flac': const TrackListeningRecord(
            trackKey: 'file:track_a.flac',
            title: 'Track A',
            artist: 'Artist A',
            totalListeningMs: 300000,
            playCount: 3,
            lastPositionMs: 45000,
            lastPlayedAtMs: 2000,
          ),
          'file:track_b.mp3': const TrackListeningRecord(
            trackKey: 'file:track_b.mp3',
            title: 'Track B',
            artist: 'Artist B',
            totalListeningMs: 120000,
            playCount: 1,
            lastPositionMs: 15000,
            lastPlayedAtMs: 1500,
          ),
        },
        lastTrackKey: 'file:track_a.flac',
        lastSongId: 7,
        lastPositionMs: 45000,
        updatedAtMs: 2000,
      );

      final newerUpdateWithLowerTrackB = ListeningStats(
        totalListeningMs: 480000,
        records: {
          'file:track_a.flac': const TrackListeningRecord(
            trackKey: 'file:track_a.flac',
            title: 'Track A',
            artist: 'Artist A',
            totalListeningMs: 360000,
            playCount: 4,
            lastPositionMs: 80000,
            lastPlayedAtMs: 3000,
          ),
        },
        lastTrackKey: 'file:track_a.flac',
        lastSongId: 7,
        lastPositionMs: 80000,
        updatedAtMs: 3000,
      );

      final merged = existing.mergeWith(newerUpdateWithLowerTrackB);

      expect(merged.totalListeningMs, 480000);
      expect(merged.totalMinutes, 8);
      expect(merged.records.length, 2);
      expect(merged.records['file:track_a.flac']!.totalListeningMs, 360000);
      expect(merged.records['file:track_a.flac']!.playCount, 4);
      expect(merged.records['file:track_b.mp3']!.totalListeningMs, 120000);
      expect(merged.lastPositionMs, 80000);
    });

    test('topTracks sorts descending by totalListeningMs', () {
      const stats = ListeningStats(
        totalListeningMs: 300000,
        records: {
          'k1': TrackListeningRecord(
            trackKey: 'k1',
            title: 'Low',
            artist: 'A',
            totalListeningMs: 60000,
            playCount: 1,
            lastPositionMs: 0,
            lastPlayedAtMs: 1,
          ),
          'k2': TrackListeningRecord(
            trackKey: 'k2',
            title: 'High',
            artist: 'B',
            totalListeningMs: 240000,
            playCount: 2,
            lastPositionMs: 0,
            lastPlayedAtMs: 2,
          ),
        },
      );

      final top = stats.topTracks();
      expect(top.first.title, 'High');
      expect(top.last.title, 'Low');
    });
  });
}
