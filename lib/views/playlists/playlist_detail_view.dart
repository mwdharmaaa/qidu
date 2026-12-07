import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import '../../services/audio_player_manager.dart';
import '../../theme/qidu_theme.dart';
import 'playlist_dialogs.dart';

class PlaylistDetailView extends StatelessWidget {
  final AudioPlayerManager manager;
  final String title;
  final List<SongModel> songs;
  final QiduPlaylist? customPlaylist;
  final bool isSelectionMode;
  final VoidCallback onBack;
  final Widget Function(SongModel song, List<SongModel> contextSongs, int index,
      {Widget? dragHandle, VoidCallback? onRemoveFromPlaylist}) songTileBuilder;

  const PlaylistDetailView({
    super.key,
    required this.manager,
    required this.title,
    required this.songs,
    required this.isSelectionMode,
    required this.onBack,
    required this.songTileBuilder,
    this.customPlaylist,
  });

  @override
  Widget build(BuildContext context) {
    final totalDuration = PlaylistLibraryHelpers.formatTotalDuration(songs);
    final canReorder = customPlaylist != null && !isSelectionMode;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(CupertinoIcons.chevron_back, color: QiduTheme.accentColor),
                onPressed: onBack,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      songs.isEmpty ? "0 Lagu" : "${songs.length} Lagu - $totalDuration",
                      style: const TextStyle(color: QiduTheme.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
              if (customPlaylist != null && !isSelectionMode)
                PopupMenuButton<String>(
                  icon: const Icon(CupertinoIcons.ellipsis_circle, color: QiduTheme.textSecondary),
                  color: QiduTheme.cardDark,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  onSelected: (val) async {
                    if (val == 'rename') {
                      await showRenamePlaylistDialog(context, manager, customPlaylist!);
                    } else if (val == 'delete') {
                      final deleted = await showDeletePlaylistConfirmDialog(
                        context,
                        manager,
                        customPlaylist!,
                      );
                      if (deleted) onBack();
                    }
                  },
                  itemBuilder: (_) => const [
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
            ],
          ),
        ),
        if (songs.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: QiduTheme.accentColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(CupertinoIcons.play_fill, size: 17),
                    label: const Text("Putar Semua", style: TextStyle(fontWeight: FontWeight.bold)),
                    onPressed: () => manager.playSongs(songs),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: QiduTheme.cardDark,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: const BorderSide(color: Colors.white12),
                      ),
                    ),
                    icon: const Icon(CupertinoIcons.shuffle, color: QiduTheme.accentColor, size: 17),
                    label: const Text("Acak", style: TextStyle(fontWeight: FontWeight.bold)),
                    onPressed: () => manager.playSongs(songs, shuffle: true),
                  ),
                ),
              ],
            ),
          ),
        const Divider(color: Colors.white12, height: 1),
        Expanded(
          child: songs.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Text(
                      customPlaylist != null
                          ? "Playlist masih kosong. Tambahkan lagu dari menu lagu atau mode select."
                          : "Belum ada riwayat pemutaran lagu.",
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: QiduTheme.textSecondary, fontSize: 14),
                    ),
                  ),
                )
              : canReorder
                  ? ReorderableListView.builder(
                      buildDefaultDragHandles: false,
                      physics: const BouncingScrollPhysics(),
                      itemCount: songs.length,
                      onReorder: (oldIdx, newIdx) => manager.reorderPlaylistSong(
                        customPlaylist!.id,
                        oldIdx,
                        newIdx,
                      ),
                      itemBuilder: (context, index) {
                        final song = songs[index];
                        return KeyedSubtree(
                          key: ValueKey("${customPlaylist!.id}_${song.id}_$index"),
                          child: songTileBuilder(
                            song,
                            songs,
                            index,
                            dragHandle: ReorderableDragStartListener(
                              index: index,
                              child: const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 6),
                                child: Icon(
                                  CupertinoIcons.line_horizontal_3,
                                  color: Colors.white38,
                                  size: 18,
                                ),
                              ),
                            ),
                            onRemoveFromPlaylist: () => manager.removeSongFromPlaylistAt(
                              customPlaylist!.id,
                              index,
                            ),
                          ),
                        );
                      },
                    )
                  : ListView.builder(
                      physics: const BouncingScrollPhysics(),
                      itemCount: songs.length,
                      itemBuilder: (context, index) {
                        final song = songs[index];
                        return songTileBuilder(
                          song,
                          songs,
                          index,
                          onRemoveFromPlaylist: customPlaylist != null
                              ? () => manager.removeSongFromPlaylistAt(
                                    customPlaylist!.id,
                                    index,
                                  )
                              : null,
                        );
                      },
                    ),
        ),
      ],
    );
  }
}
