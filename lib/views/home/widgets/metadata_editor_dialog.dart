import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:provider/provider.dart';
import '../../../services/audio_player_manager.dart';
import '../../../theme/qidu_theme.dart';
import 'audio_crop_tab.dart';

class MetadataEditorDialog extends StatefulWidget {
  final SongModel song;
  final int initialTab;

  const MetadataEditorDialog({
    super.key,
    required this.song,
    this.initialTab = 0,
  });

  @override
  State<MetadataEditorDialog> createState() => _MetadataEditorDialogState();
}

class _MetadataEditorDialogState extends State<MetadataEditorDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _artistController;
  late final TextEditingController _albumController;
  late int _activeTab;

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab;
    final manager = context.read<AudioPlayerManager>();
    _titleController = TextEditingController(text: manager.getSongTitle(widget.song));
    _artistController = TextEditingController(text: manager.getSongArtist(widget.song));
    _albumController = TextEditingController(text: manager.getSongAlbum(widget.song));
  }

  @override
  void dispose() {
    _titleController.dispose();
    _artistController.dispose();
    _albumController.dispose();
    super.dispose();
  }

  Widget _buildField({
    required String label,
    required TextEditingController controller,
    required IconData icon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            color: QiduTheme.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.white10),
          ),
          child: TextField(
            controller: controller,
            style: const TextStyle(color: Colors.white, fontSize: 14),
            decoration: InputDecoration(
              prefixIcon: Icon(icon, color: Colors.white60, size: 18),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            ),
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _buildTabButton(int index, String label, IconData icon) {
    final selected = _activeTab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _activeTab = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? QiduTheme.accentColor : Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 14,
                color: selected ? Colors.white : QiduTheme.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : QiduTheme.textSecondary,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final manager = context.read<AudioPlayerManager>();

    return AlertDialog(
      backgroundColor: QiduTheme.cardDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: QiduTheme.accentColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              _activeTab == 0 ? CupertinoIcons.pencil : CupertinoIcons.scissors,
              color: QiduTheme.accentColor,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          const Text(
            "Edit Audio",
            style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _buildTabButton(0, "Tag Info", CupertinoIcons.tag),
                  const SizedBox(width: 8),
                  _buildTabButton(1, "Crop Audio", CupertinoIcons.scissors),
                ],
              ),
              const SizedBox(height: 16),
              if (_activeTab == 0) ...[
                const Text(
                  "Edit title, artist, and album metadata for this track:",
                  style: TextStyle(color: QiduTheme.textSecondary, fontSize: 12),
                ),
                const SizedBox(height: 14),
                _buildField(
                  label: "Song Title",
                  controller: _titleController,
                  icon: CupertinoIcons.music_note,
                ),
                _buildField(
                  label: "Artist",
                  controller: _artistController,
                  icon: CupertinoIcons.person,
                ),
                _buildField(
                  label: "Album",
                  controller: _albumController,
                  icon: CupertinoIcons.square_stack_3d_down_right,
                ),
              ] else
                AudioCropTab(song: widget.song),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          child: const Text("Close", style: TextStyle(color: QiduTheme.textSecondary)),
          onPressed: () {
            manager.stopCropPreview();
            Navigator.pop(context);
          },
        ),
        if (_activeTab == 0)
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: QiduTheme.accentColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text("Save"),
            onPressed: () async {
              await manager.updateSongMetadata(
                widget.song.id,
                title: _titleController.text,
                artist: _artistController.text,
                album: _albumController.text,
              );
              if (context.mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("Audio metadata updated!"),
                    backgroundColor: QiduTheme.cardLighter,
                  ),
                );
              }
            },
          ),
      ],
    );
  }
}
