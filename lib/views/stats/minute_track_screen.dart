import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../services/audio_player_manager.dart';
import '../../../theme/qidu_theme.dart';
import 'widgets/minute_track_backup_card.dart';

class MinuteTrackScreen extends StatelessWidget {
  const MinuteTrackScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final manager = context.watch<AudioPlayerManager>();
    final stats = manager.listeningStats;
    final topTracks = stats.topTracks(limit: 25);
    final totalPlays =
        stats.records.values.fold<int>(0, (sum, r) => sum + r.playCount);

    return Scaffold(
      backgroundColor: QiduTheme.backgroundBlack,
      appBar: AppBar(
        title: const Text(
          "Minute Track",
          style: TextStyle(
            color: QiduTheme.textPrimary,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        leading: IconButton(
          icon: const Icon(CupertinoIcons.back, color: QiduTheme.accentColor),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  QiduTheme.accentColor.withValues(alpha: 0.24),
                  QiduTheme.cardDark,
                ],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: QiduTheme.accentColor.withValues(alpha: 0.35),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "TOTAL LISTENING TIME",
                  style: TextStyle(
                    color: QiduTheme.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  stats.formattedTotal,
                  style: const TextStyle(
                    color: QiduTheme.textPrimary,
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -1.0,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _statPill("${stats.totalMinutes} min"),
                    const SizedBox(width: 8),
                    _statPill("${stats.records.length} tracks"),
                    const SizedBox(width: 8),
                    _statPill("$totalPlays plays"),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          MinuteTrackBackupCard(manager: manager),
          const SizedBox(height: 24),
          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 10),
            child: Text(
              "TOP TRACKS BY MINUTES",
              style: TextStyle(
                color: QiduTheme.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.0,
              ),
            ),
          ),
          if (topTracks.isEmpty)
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: QiduTheme.cardDark,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
              ),
              child: const Column(
                children: [
                  Icon(
                    CupertinoIcons.clock,
                    color: QiduTheme.textSecondary,
                    size: 40,
                  ),
                  SizedBox(height: 12),
                  Text(
                    "No Listening Minutes Yet",
                    style: TextStyle(
                      color: QiduTheme.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    "Play any track and your listening minutes will be tracked automatically.",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: QiduTheme.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            )
          else
            Container(
              decoration: BoxDecoration(
                color: QiduTheme.cardDark,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
              ),
              child: Column(
                children: topTracks.asMap().entries.map((entry) {
                  final rank = entry.key + 1;
                  final rec = entry.value;
                  return Column(
                    children: [
                      ListTile(
                        leading: SizedBox(
                          width: 28,
                          child: Center(
                            child: Text(
                              "#$rank",
                              style: TextStyle(
                                color: rank <= 3
                                    ? QiduTheme.accentColor
                                    : QiduTheme.textSecondary,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ),
                        title: Text(
                          rec.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: QiduTheme.textPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Text(
                          "${rec.artist} - ${rec.playCount} plays",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: QiduTheme.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: QiduTheme.accentColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            rec.formattedDuration,
                            style: const TextStyle(
                              color: QiduTheme.accentColor,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                      if (rank < topTracks.length)
                        Divider(
                          color: Colors.white.withValues(alpha: 0.06),
                          height: 1,
                        ),
                    ],
                  );
                }).toList(),
              ),
            ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _statPill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: QiduTheme.textPrimary,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
