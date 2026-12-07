import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:on_audio_query/on_audio_query.dart';
import '../../../services/audio_player_manager.dart';
import '../../../theme/qidu_theme.dart';

class SongTile extends StatelessWidget {
  final AudioPlayerManager manager;
  final SongModel song;
  final bool isSelectionMode;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onAddToPlaylist;
  final VoidCallback onEditAudio;
  final VoidCallback onDeleteFile;
  final VoidCallback? onRemoveFromPlaylist;
  final Widget? trailingDragHandle;

  const SongTile({
    super.key,
    required this.manager,
    required this.song,
    required this.isSelectionMode,
    required this.isSelected,
    required this.onTap,
    required this.onLongPress,
    required this.onAddToPlaylist,
    required this.onEditAudio,
    required this.onDeleteFile,
    this.onRemoveFromPlaylist,
    this.trailingDragHandle,
  });

  String _formatDuration(int? milliseconds) {
    if (milliseconds == null || milliseconds <= 0) return "--:--";
    final duration = Duration(milliseconds: milliseconds);
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, "0");
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, "0");
    return "$minutes:$seconds";
  }

  @override
  Widget build(BuildContext context) {
    final title = manager.getSongTitle(song);
    final artist = manager.getSongArtist(song);
    final isFav = manager.isFavorite(song.id);

    return Container(
      color: isSelected ? QiduTheme.accentColor.withOpacity(0.14) : Colors.transparent,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isSelectionMode) ...[
              Icon(
                isSelected ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle,
                color: isSelected ? QiduTheme.accentColor : Colors.white38,
                size: 22,
              ),
              const SizedBox(width: 12),
            ],
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: QueryArtworkWidget(
                id: song.id,
                type: ArtworkType.AUDIO,
                artworkWidth: 48,
                artworkHeight: 48,
                artworkFit: BoxFit.cover,
                nullArtworkWidget: Container(
                  width: 48,
                  height: 48,
                  color: QiduTheme.cardDark,
                  child: const Icon(
                    CupertinoIcons.music_note,
                    color: QiduTheme.textSecondary,
                    size: 24,
                  ),
                ),
              ),
            ),
          ],
        ),
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: isSelected ? QiduTheme.accentColor : QiduTheme.textPrimary,
            fontWeight: FontWeight.w600,
            fontSize: 15,
          ),
        ),
        subtitle: Text(
          artist,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: QiduTheme.textSecondary, fontSize: 13),
        ),
        trailing: isSelectionMode
            ? Text(
                _formatDuration(song.duration),
                style: const TextStyle(color: QiduTheme.textSecondary, fontSize: 12),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(
                      isFav ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
                      color: isFav ? QiduTheme.accentColor : Colors.white24,
                      size: 20,
                    ),
                    tooltip: "Favorit",
                    onPressed: () => manager.toggleFavorite(song.id),
                  ),
                  Text(
                    _formatDuration(song.duration),
                    style: const TextStyle(color: QiduTheme.textSecondary, fontSize: 12),
                  ),
                  if (trailingDragHandle != null) trailingDragHandle!,
                  PopupMenuButton<String>(
                    icon: const Icon(
                      CupertinoIcons.ellipsis,
                      color: QiduTheme.textSecondary,
                      size: 18,
                    ),
                    color: QiduTheme.cardDark,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    onSelected: (val) {
                      if (val == 'playlist') {
                        onAddToPlaylist();
                      } else if (val == 'play_next') {
                        manager.playNextSongs([song]);
                      } else if (val == 'add_queue') {
                        manager.addSongsToQueue([song]);
                      } else if (val == 'fav') {
                        manager.toggleFavorite(song.id);
                      } else if (val == 'edit_tag') {
                        onEditAudio();
                      } else if (val == 'remove_playlist') {
                        onRemoveFromPlaylist?.call();
                      } else if (val == 'delete') {
                        onDeleteFile();
                      }
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: 'playlist',
                        child: Row(
                          children: [
                            Icon(CupertinoIcons.music_note_list, color: QiduTheme.accentColor, size: 16),
                            SizedBox(width: 8),
                            Text("Tambah ke Playlist", style: TextStyle(color: Colors.white, fontSize: 14)),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'play_next',
                        child: Row(
                          children: [
                            Icon(CupertinoIcons.text_insert, color: Colors.white70, size: 16),
                            SizedBox(width: 8),
                            Text("Putar Berikutnya", style: TextStyle(color: Colors.white, fontSize: 14)),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'add_queue',
                        child: Row(
                          children: [
                            Icon(CupertinoIcons.plus_square_on_square, color: Colors.white70, size: 16),
                            SizedBox(width: 8),
                            Text("Tambah ke Antrean", style: TextStyle(color: Colors.white, fontSize: 14)),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'fav',
                        child: Row(
                          children: [
                            Icon(
                              isFav ? CupertinoIcons.heart_slash : CupertinoIcons.heart,
                              color: QiduTheme.accentColor,
                              size: 16,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              isFav ? "Hapus dari Favorit" : "Tambah ke Favorit",
                              style: const TextStyle(color: Colors.white, fontSize: 14),
                            ),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'edit_tag',
                        child: Row(
                          children: [
                            Icon(CupertinoIcons.scissors, color: Colors.white70, size: 16),
                            SizedBox(width: 8),
                            Text("Edit Audio", style: TextStyle(color: Colors.white, fontSize: 14)),
                          ],
                        ),
                      ),
                      if (onRemoveFromPlaylist != null)
                        const PopupMenuItem(
                          value: 'remove_playlist',
                          child: Row(
                            children: [
                              Icon(CupertinoIcons.minus_circle, color: Colors.orangeAccent, size: 16),
                              SizedBox(width: 8),
                              Text("Keluarkan dari Playlist", style: TextStyle(color: Colors.orangeAccent, fontSize: 14)),
                            ],
                          ),
                        ),
                      const PopupMenuDivider(),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(CupertinoIcons.trash, color: Colors.redAccent, size: 16),
                            SizedBox(width: 8),
                            Text("Hapus Berkas", style: TextStyle(color: Colors.redAccent, fontSize: 14)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
        onTap: onTap,
        onLongPress: () {
          HapticFeedback.mediumImpact();
          onLongPress();
        },
      ),
    );
  }
}
