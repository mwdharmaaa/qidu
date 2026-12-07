import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import '../../services/audio_player_manager.dart';
import '../../theme/qidu_theme.dart';

Future<QiduPlaylist?> showCreatePlaylistDialog(
  BuildContext context,
  AudioPlayerManager manager, {
  List<SongModel> initialSongs = const [],
}) async {
  final controller = TextEditingController();
  final name = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: QiduTheme.cardDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: const Row(
        children: [
          Icon(CupertinoIcons.music_note_list, color: QiduTheme.accentColor, size: 22),
          SizedBox(width: 10),
          Text(
            "Playlist Baru",
            style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ],
      ),
      content: TextField(
        controller: controller,
        autofocus: true,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          hintText: "Nama playlist...",
          hintStyle: const TextStyle(color: QiduTheme.textSecondary),
          filled: true,
          fillColor: QiduTheme.cardLighter,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
        ),
        onSubmitted: (val) => Navigator.pop(ctx, val),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text("Batal", style: TextStyle(color: QiduTheme.textSecondary)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: QiduTheme.accentColor,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: () => Navigator.pop(ctx, controller.text),
          child: const Text("Buat"),
        ),
      ],
    ),
  );
  controller.dispose();

  if (name == null || name.trim().isEmpty) return null;
  return manager.createPlaylist(name, initialSongs: initialSongs);
}

Future<void> showRenamePlaylistDialog(
  BuildContext context,
  AudioPlayerManager manager,
  QiduPlaylist playlist,
) async {
  final controller = TextEditingController(text: playlist.name);
  final nextName = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: QiduTheme.cardDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: const Text(
        "Ubah Nama Playlist",
        style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
      ),
      content: TextField(
        controller: controller,
        autofocus: true,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          hintText: "Nama playlist...",
          hintStyle: const TextStyle(color: QiduTheme.textSecondary),
          filled: true,
          fillColor: QiduTheme.cardLighter,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
        ),
        onSubmitted: (val) => Navigator.pop(ctx, val),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text("Batal", style: TextStyle(color: QiduTheme.textSecondary)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: QiduTheme.accentColor,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: () => Navigator.pop(ctx, controller.text),
          child: const Text("Simpan"),
        ),
      ],
    ),
  );
  controller.dispose();

  if (nextName != null && nextName.trim().isNotEmpty) {
    await manager.renamePlaylist(playlist.id, nextName);
  }
}

Future<bool> showDeletePlaylistConfirmDialog(
  BuildContext context,
  AudioPlayerManager manager,
  QiduPlaylist playlist,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: QiduTheme.cardDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text("Hapus Playlist?", style: TextStyle(color: Colors.white)),
      content: Text(
        "Hapus playlist \"${playlist.name}\"? Berkas audio asli di penyimpanan tetap aman.",
        style: const TextStyle(color: QiduTheme.textSecondary, fontSize: 14),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text("Batal", style: TextStyle(color: QiduTheme.textSecondary)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text(
            "Hapus",
            style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    ),
  );

  if (confirmed == true) {
    await manager.deletePlaylist(playlist.id);
    return true;
  }
  return false;
}
