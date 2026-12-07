import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import '../../services/audio_player_manager.dart';
import '../../theme/qidu_theme.dart';
import 'playlist_dialogs.dart';

class PlaylistsTab extends StatelessWidget {
  final AudioPlayerManager manager;
  final List<SongModel> allSongs;
  final void Function(String playlistId) onOpenPlaylist;
  final VoidCallback onOpenTopPlayed;

  const PlaylistsTab({
    super.key,
    required this.manager,
    required this.allSongs,
    required this.onOpenPlaylist,
    required this.onOpenTopPlayed,
  });

  @override
  Widget build(BuildContext context) {
    final playlists = manager.playlists;
    final topSongs = manager.topPlayedSongs(allSongs);
    final topDuration = PlaylistLibraryHelpers.formatTotalDuration(topSongs);

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 16, 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "${playlists.length} Playlist",
                style: const TextStyle(color: QiduTheme.textSecondary, fontSize: 13),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  backgroundColor: QiduTheme.accentColor.withOpacity(0.16),
                  foregroundColor: QiduTheme.accentColor,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                ),
                icon: const Icon(CupertinoIcons.add, size: 16),
                label: const Text("Buat Playlist", style: TextStyle(fontWeight: FontWeight.w600)),
                onPressed: () => showCreatePlaylistDialog(context, manager),
              ),
            ],
          ),
        ),
        // Smart Playlist: Paling Sering Diputar
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          child: InkWell(
            onTap: onOpenTopPlayed,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    QiduTheme.accentColor.withOpacity(0.24),
                    QiduTheme.cardDark,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: QiduTheme.accentColor.withOpacity(0.35)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: QiduTheme.accentColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(CupertinoIcons.flame_fill, color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Paling Sering Diputar",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          topSongs.isEmpty
                              ? "Smart Playlist - Putar lagu untuk mengisi"
                              : "${topSongs.length} Lagu - $topDuration",
                          style: const TextStyle(color: QiduTheme.textSecondary, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const Icon(CupertinoIcons.chevron_forward, color: Colors.white54, size: 18),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (playlists.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 36),
            child: Column(
              children: [
                Icon(
                  CupertinoIcons.music_note_list,
                  color: Colors.white.withOpacity(0.18),
                  size: 58,
                ),
                const SizedBox(height: 14),
                const Text(
                  "Belum Ada Playlist Custom",
                  style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                const Text(
                  "Buat playlist baru atau tekan tahan lagu untuk memilih beberapa lagu sekaligus.",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: QiduTheme.textSecondary, fontSize: 13),
                ),
              ],
            ),
          )
        else
          ...playlists.map((playlist) {
            final resolved = manager.songsForPlaylist(playlist, allSongs);
            final durationText = PlaylistLibraryHelpers.formatTotalDuration(resolved);
            final firstSong = resolved.isNotEmpty ? resolved.first : null;

            return ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: firstSong != null
                    ? QueryArtworkWidget(
                        id: firstSong.id,
                        type: ArtworkType.AUDIO,
                        artworkWidth: 50,
                        artworkHeight: 50,
                        artworkFit: BoxFit.cover,
                        nullArtworkWidget: _fallbackCover(),
                      )
                    : _fallbackCover(),
              ),
              title: Text(
                playlist.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 15),
              ),
              subtitle: Text(
                resolved.isEmpty ? "0 Lagu" : "${resolved.length} Lagu - $durationText",
                style: const TextStyle(color: QiduTheme.textSecondary, fontSize: 13),
              ),
              trailing: PopupMenuButton<String>(
                icon: const Icon(CupertinoIcons.ellipsis, color: QiduTheme.textSecondary, size: 18),
                color: QiduTheme.cardDark,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                onSelected: (val) {
                  if (val == 'play' && resolved.isNotEmpty) {
                    manager.playSongs(resolved);
                  } else if (val == 'shuffle' && resolved.isNotEmpty) {
                    manager.playSongs(resolved, shuffle: true);
                  } else if (val == 'rename') {
                    showRenamePlaylistDialog(context, manager, playlist);
                  } else if (val == 'delete') {
                    showDeletePlaylistConfirmDialog(context, manager, playlist);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'play',
                    child: Row(
                      children: [
                        Icon(CupertinoIcons.play_fill, color: QiduTheme.accentColor, size: 16),
                        SizedBox(width: 8),
                        Text("Putar Semua", style: TextStyle(color: Colors.white, fontSize: 14)),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'shuffle',
                    child: Row(
                      children: [
                        Icon(CupertinoIcons.shuffle, color: Colors.white70, size: 16),
                        SizedBox(width: 8),
                        Text("Putar Acak", style: TextStyle(color: Colors.white, fontSize: 14)),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'rename',
                    child: Row(
                      children: [
                        Icon(CupertinoIcons.pencil, color: Colors.white70, size: 16),
                        SizedBox(width: 8),
                        Text("Ubah Nama", style: TextStyle(color: Colors.white, fontSize: 14)),
                      ],
                    ),
                  ),
                  PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(CupertinoIcons.trash, color: Colors.redAccent, size: 16),
                        SizedBox(width: 8),
                        Text("Hapus Playlist", style: TextStyle(color: Colors.redAccent, fontSize: 14)),
                      ],
                    ),
                  ),
                ],
              ),
              onTap: () => onOpenPlaylist(playlist.id),
            );
          }),
      ],
    );
  }

  Widget _fallbackCover() {
    return Container(
      width: 50,
      height: 50,
      color: QiduTheme.cardDark,
      child: const Icon(CupertinoIcons.music_note_list, color: QiduTheme.accentColor, size: 22),
    );
  }
}
