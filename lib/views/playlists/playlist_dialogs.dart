import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import '../../services/audio_player_manager.dart';
import '../../theme/qidu_theme.dart';

class _PlaylistNameDialog extends StatefulWidget {
  final String title;
  final String submitLabel;
  final String initialValue;
  final bool showIcon;

  const _PlaylistNameDialog({
    required this.title,
    required this.submitLabel,
    this.initialValue = '',
    this.showIcon = false,
  });

  @override
  State<_PlaylistNameDialog> createState() => _PlaylistNameDialogState();
}

class _PlaylistNameDialogState extends State<_PlaylistNameDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: QiduTheme.cardDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Row(
        children: [
          if (widget.showIcon) ...[
            const Icon(CupertinoIcons.music_note_list, color: QiduTheme.accentColor, size: 22),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Text(
              widget.title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
      content: TextField(
        controller: _controller,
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
        onSubmitted: (val) => Navigator.pop(context, val),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text("Batal", style: TextStyle(color: QiduTheme.textSecondary)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: QiduTheme.accentColor,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: () => Navigator.pop(context, _controller.text),
          child: Text(widget.submitLabel),
        ),
      ],
    );
  }
}

Future<QiduPlaylist?> showCreatePlaylistDialog(
  BuildContext context,
  AudioPlayerManager manager, {
  List<SongModel> initialSongs = const [],
}) async {
  final name = await showDialog<String>(
    context: context,
    builder: (_) => const _PlaylistNameDialog(
      title: "Playlist Baru",
      submitLabel: "Buat",
      showIcon: true,
    ),
  );
  if (name == null || name.trim().isEmpty) return null;
  return manager.createPlaylist(name, initialSongs: initialSongs);
}

Future<void> showRenamePlaylistDialog(
  BuildContext context,
  AudioPlayerManager manager,
  QiduPlaylist playlist,
) async {
  final nextName = await showDialog<String>(
    context: context,
    builder: (_) => _PlaylistNameDialog(
      title: "Ubah Nama Playlist",
      submitLabel: "Simpan",
      initialValue: playlist.name,
    ),
  );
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
