import 'package:flutter_test/flutter_test.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:qidu/models/library_sort_option.dart';
import 'package:qidu/models/listening_stats.dart';
import 'package:qidu/models/qidu_playlist.dart';
import 'package:qidu/services/playlist_library_helpers.dart';

SongModel _fakeSong(
  int id,
  String title, {
  String artist = 'Artist',
  int duration = 180000,
}) {
  return SongModel({
    '_id': id,
    '_data': '/storage/emulated/0/Music/$title.mp3',
    'title': title,
    'artist': artist,
    'album': 'Album',
    'duration': duration,
  });
}

String _keyOf(SongModel song) => buildStableTrackKey(
      title: song.title,
      artist: song.artist ?? '',
      filePath: song.data,
      fallbackSongId: song.id,
    );

void main() {
  test('resolvePlaylistSongs preserves playlist order and skips missing tracks', () {
    final a = _fakeSong(1, 'Alpha');
    final b = _fakeSong(2, 'Beta');
    final c = _fakeSong(3, 'Gamma');
    final playlist = QiduPlaylist(
      id: 'pl_1',
      name: 'Mix',
      trackKeys: [_keyOf(c), 'file:missing.mp3', _keyOf(a)],
    );

    final resolved = PlaylistLibraryHelpers.resolvePlaylistSongs(
      playlist: playlist,
      library: [a, b, c],
      keyBuilder: _keyOf,
    );

    expect(resolved.map((s) => s.id).toList(), [3, 1]);
  });

  test('resolveTopPlayedSongs ranks by listening time then play count', () {
    final a = _fakeSong(1, 'Alpha');
    final b = _fakeSong(2, 'Beta');
    final c = _fakeSong(3, 'Gamma');
    final stats = ListeningStats(
      records: {
        _keyOf(a): TrackListeningRecord(
          trackKey: _keyOf(a),
          title: 'Alpha',
          artist: 'Artist',
          totalListeningMs: 60000,
          playCount: 2,
        ),
        _keyOf(b): TrackListeningRecord(
          trackKey: _keyOf(b),
          title: 'Beta',
          artist: 'Artist',
          totalListeningMs: 240000,
          playCount: 4,
        ),
        _keyOf(c): TrackListeningRecord(
          trackKey: _keyOf(c),
          title: 'Gamma',
          artist: 'Artist',
          totalListeningMs: 0,
          playCount: 0,
        ),
      },
    );

    final top = PlaylistLibraryHelpers.resolveTopPlayedSongs(
      stats: stats,
      library: [a, b, c],
      keyBuilder: _keyOf,
    );

    expect(top.map((s) => s.id).toList(), [2, 1]);
  });

  test('sortLibrarySongs supports title, newest, duration, and artist', () {
    final a = _fakeSong(1, 'Zebra', artist: 'Budi', duration: 100000);
    final b = _fakeSong(3, 'Alpha', artist: 'Andi', duration: 300000);
    final c = _fakeSong(2, 'Middle', artist: 'Cici', duration: 200000);

    final byTitle = PlaylistLibraryHelpers.sortLibrarySongs(
      songs: [a, b, c],
      option: LibrarySortOption.titleAsc,
      titleOf: (s) => s.title,
      artistOf: (s) => s.artist ?? '',
    );
    expect(byTitle.map((s) => s.id).toList(), [3, 2, 1]);

    final byNewest = PlaylistLibraryHelpers.sortLibrarySongs(
      songs: [a, b, c],
      option: LibrarySortOption.newestFirst,
      titleOf: (s) => s.title,
      artistOf: (s) => s.artist ?? '',
    );
    expect(byNewest.map((s) => s.id).toList(), [3, 2, 1]);

    final byDuration = PlaylistLibraryHelpers.sortLibrarySongs(
      songs: [a, b, c],
      option: LibrarySortOption.durationDesc,
      titleOf: (s) => s.title,
      artistOf: (s) => s.artist ?? '',
    );
    expect(byDuration.map((s) => s.id).toList(), [3, 2, 1]);

    final byArtist = PlaylistLibraryHelpers.sortLibrarySongs(
      songs: [a, b, c],
      option: LibrarySortOption.artistAsc,
      titleOf: (s) => s.title,
      artistOf: (s) => s.artist ?? '',
    );
    expect(byArtist.map((s) => s.id).toList(), [3, 1, 2]);
  });
}
