import 'package:on_audio_query/on_audio_query.dart';
import '../models/library_sort_option.dart';
import '../models/listening_stats.dart';
import '../models/qidu_playlist.dart';

class PlaylistLibraryHelpers {
  static List<SongModel> resolvePlaylistSongs({
    required QiduPlaylist playlist,
    required List<SongModel> library,
    required String Function(SongModel) keyBuilder,
  }) {
    if (playlist.trackKeys.isEmpty || library.isEmpty) return const [];
    final byKey = <String, SongModel>{};
    for (final song in library) {
      byKey.putIfAbsent(keyBuilder(song), () => song);
    }

    final resolved = <SongModel>[];
    for (final key in playlist.trackKeys) {
      final match = byKey[key];
      if (match != null) {
        resolved.add(match);
      }
    }
    return resolved;
  }

  static List<SongModel> resolveTopPlayedSongs({
    required ListeningStats stats,
    required List<SongModel> library,
    required String Function(SongModel) keyBuilder,
    int limit = 25,
  }) {
    if (stats.records.isEmpty || library.isEmpty) return const [];
    final byKey = <String, SongModel>{};
    for (final song in library) {
      byKey.putIfAbsent(keyBuilder(song), () => song);
    }

    final ranked = stats.records.values
        .where((r) => r.playCount > 0 || r.totalListeningMs > 0)
        .toList()
      ..sort((a, b) {
        final msCmp = b.totalListeningMs.compareTo(a.totalListeningMs);
        if (msCmp != 0) return msCmp;
        return b.playCount.compareTo(a.playCount);
      });

    final result = <SongModel>[];
    for (final record in ranked) {
      final song = byKey[record.trackKey];
      if (song != null) {
        result.add(song);
        if (result.length >= limit) break;
      }
    }
    return result;
  }

  static List<SongModel> sortLibrarySongs({
    required List<SongModel> songs,
    required LibrarySortOption option,
    required String Function(SongModel) titleOf,
    required String Function(SongModel) artistOf,
  }) {
    final copy = List<SongModel>.from(songs);
    switch (option) {
      case LibrarySortOption.titleAsc:
        copy.sort((a, b) =>
            titleOf(a).toLowerCase().compareTo(titleOf(b).toLowerCase()));
        break;
      case LibrarySortOption.newestFirst:
        copy.sort((a, b) => b.id.compareTo(a.id));
        break;
      case LibrarySortOption.durationDesc:
        copy.sort((a, b) => (b.duration ?? 0).compareTo(a.duration ?? 0));
        break;
      case LibrarySortOption.artistAsc:
        copy.sort((a, b) {
          final artistCmp =
              artistOf(a).toLowerCase().compareTo(artistOf(b).toLowerCase());
          if (artistCmp != 0) return artistCmp;
          return titleOf(a).toLowerCase().compareTo(titleOf(b).toLowerCase());
        });
        break;
    }
    return copy;
  }

  static String formatTotalDuration(List<SongModel> songs) {
    final totalMs = songs.fold<int>(0, (sum, s) => sum + (s.duration ?? 0));
    return formatListeningDuration(totalMs);
  }
}
