import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../services/audio_player_manager.dart';
import '../../../theme/qidu_theme.dart';

class MinuteTrackBackupCard extends StatelessWidget {
  final AudioPlayerManager manager;

  const MinuteTrackBackupCard({super.key, required this.manager});

  Future<void> _handleSync(BuildContext context) async {
    if (Platform.isAndroid && !manager.isExternalBackupActive) {
      var granted = await Permission.manageExternalStorage.isGranted;
      if (!granted) {
        final status = await Permission.manageExternalStorage.request();
        granted = status.isGranted;
      }
      if (!granted) {
        final storageStatus = await Permission.storage.request();
        granted = storageStatus.isGranted;
      }
    }

    final mirrorOk = await manager.syncPersistentBackup();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          mirrorOk
              ? "Minute Track synced to internal store and Documents/Qidu backup."
              : "Minute Track saved internally. Grant file access to enable Documents backup across reinstalls.",
        ),
        backgroundColor: QiduTheme.cardLighter,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mirrorActive = manager.isExternalBackupActive;
    final mirrorPath =
        manager.externalBackupPath ?? "/storage/emulated/0/Documents/Qidu/qidu_store.json";

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: QiduTheme.cardDark,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                CupertinoIcons.shield_lefthalf_fill,
                color: mirrorActive ? QiduTheme.hiResGold : QiduTheme.accentColor,
                size: 20,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  "Update-Proof Storage",
                  style: TextStyle(
                    color: QiduTheme.textPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: (mirrorActive ? QiduTheme.hiResGold : QiduTheme.accentColor)
                      .withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  mirrorActive ? "DUAL MIRROR" : "INTERNAL",
                  style: TextStyle(
                    color: mirrorActive ? QiduTheme.hiResGold : QiduTheme.accentColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            mirrorActive
                ? "Listening minutes are monotonically persisted to app files and mirrored to $mirrorPath so APK updates never reset your history."
                : "Listening minutes are persisted atomically across app updates. Enable file permission to mirror backups to Documents/Qidu.",
            style: const TextStyle(
              color: QiduTheme.textSecondary,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              icon: const Icon(CupertinoIcons.refresh, size: 16),
              label: const Text("Sync Persistent Backup"),
              style: OutlinedButton.styleFrom(
                foregroundColor: QiduTheme.textPrimary,
                side: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => _handleSync(context),
            ),
          ),
        ],
      ),
    );
  }
}
