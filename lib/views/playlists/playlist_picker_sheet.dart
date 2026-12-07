import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:provider/provider.dart';
import '../../services/audio_player_manager.dart';
import '../../theme/qidu_theme.dart';
import 'playlist_dialogs.dart';

Future<void> showPlaylistPickerSheet(
  BuildContext context,
  List<SongModel> songs, {
  String? heading,
}) async {
  if (songs.isEmpty) return;

  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (sheetCtx) => _PlaylistPickerSheet(
      songs: songs,
      heading: heading ?? "Tambah ke Playlist (${songs.length} Lagu)",
    ),
  );
}

class _PlaylistPickerSheet extends StatelessWidget {
  final List<SongModel> songs;
  final String heading;

  const _PlaylistPickerSheet({
    required this.songs,
    required this.heading,
  });

  void _showFeedback(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: QiduTheme.cardLighter,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final manager = context.watch<AudioPlayerManager>();
    final playlists = manager.playlists;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.65,
      ),
      decoration: const BoxDecoration(
        color: QiduTheme.cardDark,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 10, bottom: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 12, 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      heading,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(CupertinoIcons.xmark_circle_fill, color: Colors.white54),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            const Divider(color: Colors.white12, height: 1),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
              leading: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: QiduTheme.accentColor.withOpacity(0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(CupertinoIcons.add, color: QiduTheme.accentColor),
              ),
              title: const Text(
                "Buat Playlist Baru",
                style: TextStyle(
                  color: QiduTheme.accentColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                "Simpan ${songs.length} lagu ke playlist baru",
                style: const TextStyle(color: QiduTheme.textSecondary, fontSize: 12),
              ),
              onTap: () async {
                final created = await showCreatePlaylistDialog(
                  context,
                  manager,
                  initialSongs: songs,
                );
                if (created != null && context.mounted) {
                  Navigator.pop(context);
                  _showFeedback(
                    context,
                    "Playlist \"${created.name}\" dibuat (${created.trackKeys.length} lagu)",
                  );
                }
              },
            ),
            if (playlists.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 24, vertical: 24),
                child: Text(
                  "Belum ada playlist. Buat playlist baru di atas.",
                  style: TextStyle(color: QiduTheme.textSecondary, fontSize: 13),
                ),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: playlists.length,
                  itemBuilder: (_, idx) {
                    final playlist = playlists[idx];
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
                      leading: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: QiduTheme.cardLighter,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          CupertinoIcons.music_note_list,
                          color: Colors.white70,
                          size: 20,
                        ),
                      ),
                      title: Text(
                        playlist.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        "${playlist.trackKeys.length} Lagu",
                        style: const TextStyle(color: QiduTheme.textSecondary, fontSize: 12),
                      ),
                      onTap: () async {
                        final added = await manager.addSongsToPlaylist(playlist.id, songs);
                        if (context.mounted) {
                          Navigator.pop(context);
                          _showFeedback(
                            context,
                            added > 0
                                ? "Ditambahkan $added lagu ke \"${playlist.name}\""
                                : "Semua lagu sudah ada di \"${playlist.name}\"",
                          );
                        }
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
