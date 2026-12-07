import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../theme/qidu_theme.dart';

class SongSelectionHeader extends StatelessWidget {
  final int selectedCount;
  final bool allSelected;
  final VoidCallback onToggleSelectAll;
  final VoidCallback onCancel;

  const SongSelectionHeader({
    super.key,
    required this.selectedCount,
    required this.allSelected,
    required this.onToggleSelectAll,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: QiduTheme.cardDark,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: QiduTheme.accentColor.withOpacity(0.45)),
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(CupertinoIcons.xmark, color: Colors.white, size: 18),
            tooltip: "Batal Pilih",
            onPressed: onCancel,
          ),
          Expanded(
            child: Text(
              "$selectedCount lagu dipilih",
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          TextButton(
            onPressed: onToggleSelectAll,
            child: Text(
              allSelected ? "Batal Semua" : "Pilih Semua",
              style: const TextStyle(
                color: QiduTheme.accentColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SongSelectionActionBar extends StatelessWidget {
  final VoidCallback onAddToPlaylist;
  final VoidCallback onPlayNext;
  final VoidCallback onAddToQueue;
  final VoidCallback onToggleFavorite;
  final VoidCallback onDelete;

  const SongSelectionActionBar({
    super.key,
    required this.onAddToPlaylist,
    required this.onPlayNext,
    required this.onAddToQueue,
    required this.onToggleFavorite,
    required this.onDelete,
  });

  Widget _buildAction({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color color = Colors.white,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 4, 14, 6),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: QiduTheme.cardDark,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white12),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _buildAction(
              icon: CupertinoIcons.music_note_list,
              label: "Playlist",
              color: QiduTheme.accentColor,
              onTap: onAddToPlaylist,
            ),
            _buildAction(
              icon: CupertinoIcons.text_insert,
              label: "Berikutnya",
              onTap: onPlayNext,
            ),
            _buildAction(
              icon: CupertinoIcons.plus_square_on_square,
              label: "Antrean",
              onTap: onAddToQueue,
            ),
            _buildAction(
              icon: CupertinoIcons.heart_fill,
              label: "Favorit",
              onTap: onToggleFavorite,
            ),
            _buildAction(
              icon: CupertinoIcons.trash,
              label: "Hapus",
              color: Colors.redAccent,
              onTap: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}
