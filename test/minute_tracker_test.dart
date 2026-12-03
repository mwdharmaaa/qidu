import 'package:flutter_test/flutter_test.dart';
import 'package:qidu/models/listening_stats.dart';
import 'package:qidu/services/minute_tracker.dart';

void main() {
  group('MinuteTracker', () {
    test('accumulates elapsed playing time accurately and ignores paused intervals', () {
      var persistCount = 0;
      final tracker = MinuteTracker(
        onPersistRequested: () => persistCount++,
      );

      final t0 = DateTime(2026, 12, 3, 12, 0, 0);
      tracker.onTrackSelected(
        trackKey: 'file:song1.flac',
        title: 'Song 1',
        artist: 'Artist 1',
        songId: 10,
      );
      tracker.onPlaybackStateChanged(true, currentPositionMs: 0, now: t0);

      // Tick 3 seconds later while playing
      tracker.onPositionTick(3000, now: t0.add(const Duration(seconds: 3)));
      // Tick another 4 seconds later -> crosses 5s play threshold
      tracker.onPositionTick(7000, now: t0.add(const Duration(seconds: 7)));

      expect(tracker.stats.totalListeningMs, 7000);
      expect(tracker.stats.records['file:song1.flac']!.playCount, 1);
      expect(tracker.stats.lastPositionMs, 7000);

      // Pause playback -> triggers persist
      tracker.onPlaybackStateChanged(
        false,
        currentPositionMs: 7000,
        now: t0.add(const Duration(seconds: 8)),
      );
      final afterPauseTotal = tracker.stats.totalListeningMs;
      expect(afterPauseTotal, 8000);
      expect(persistCount, greaterThanOrEqualTo(1));

      // Long pause (5 minutes) should NOT count toward listening minutes
      tracker.onPositionTick(
        7000,
        now: t0.add(const Duration(minutes: 5)),
      );
      expect(tracker.stats.totalListeningMs, afterPauseTotal);
    });

    test('clamps abnormal tick deltas and ignores large seek jumps', () {
      final tracker = MinuteTracker();
      final t0 = DateTime(2026, 12, 3, 12, 0, 0);

      tracker.onTrackSelected(
        trackKey: 'file:song2.mp3',
        title: 'Song 2',
        artist: 'Artist 2',
        songId: 20,
      );
      tracker.onPlaybackStateChanged(true, currentPositionMs: 0, now: t0);

      // Simulate user seeking to 03:00 immediately after 1 second of wall time
      tracker.onPositionTick(180000, now: t0.add(const Duration(seconds: 1)));

      // Only 1000ms wall time should be counted, not 180000ms
      expect(tracker.stats.totalListeningMs, 1000);
      expect(tracker.stats.lastPositionMs, 180000);
    });

    test('hydrateFromStorage merges monotonically without losing active minutes', () {
      final tracker = MinuteTracker(
        initialStats: const ListeningStats(
          totalListeningMs: 60000,
          records: {
            'file:a.flac': TrackListeningRecord(
              trackKey: 'file:a.flac',
              title: 'A',
              artist: 'Artist',
              totalListeningMs: 60000,
              playCount: 1,
              lastPositionMs: 10000,
              lastPlayedAtMs: 5000,
            ),
          },
        ),
      );

      tracker.mergeExternalStats(const ListeningStats(
        totalListeningMs: 120000,
        records: {
          'file:b.flac': TrackListeningRecord(
            trackKey: 'file:b.flac',
            title: 'B',
            artist: 'Artist B',
            totalListeningMs: 120000,
            playCount: 2,
            lastPositionMs: 20000,
            lastPlayedAtMs: 6000,
          ),
        },
      ));

      expect(tracker.stats.totalListeningMs, 180000);
      expect(tracker.stats.records.containsKey('file:a.flac'), isTrue);
      expect(tracker.stats.records.containsKey('file:b.flac'), isTrue);

      // Merging the same track takes the max (120000), not double-counting
      tracker.mergeExternalStats(const ListeningStats(
        totalListeningMs: 180000,
        records: {
          'file:a.flac': TrackListeningRecord(
            trackKey: 'file:a.flac',
            title: 'A',
            artist: 'Artist',
            totalListeningMs: 90000,
            playCount: 2,
            lastPositionMs: 12000,
            lastPlayedAtMs: 7000,
          ),
        },
      ));
      expect(tracker.stats.records['file:a.flac']?.totalListeningMs, 90000);
      expect(tracker.stats.totalListeningMs, 210000);
    });

    test('preserves restored resume position when paused tick emits zero', () {
      final tracker = MinuteTracker(
        initialStats: const ListeningStats(
          totalListeningMs: 60000,
          records: {
            'file:resume.flac': TrackListeningRecord(
              trackKey: 'file:resume.flac',
              title: 'Resume Song',
              artist: 'Artist',
              totalListeningMs: 60000,
              playCount: 1,
              lastPositionMs: 95000,
              lastPlayedAtMs: 5000,
            ),
          },
          lastTrackKey: 'file:resume.flac',
          lastSongId: 77,
          lastPositionMs: 95000,
          updatedAtMs: 5000,
        ),
      );

      tracker.onTrackSelected(
        trackKey: 'file:resume.flac',
        title: 'Resume Song',
        artist: 'Artist',
        songId: 77,
        initialPositionMs: 95000,
      );
      tracker.onPositionTick(0);

      expect(tracker.stats.lastPositionMs, 95000);
      expect(tracker.stats.records['file:resume.flac']?.lastPositionMs, 95000);
    });
  });
}
