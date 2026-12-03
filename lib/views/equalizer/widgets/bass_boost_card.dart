import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../services/audio_player_manager.dart';
import '../../../theme/qidu_theme.dart';

class BassBoostCard extends StatelessWidget {
  final AudioPlayerManager manager;

  const BassBoostCard({super.key, required this.manager});

  @override
  Widget build(BuildContext context) {
    final config = manager.audioEffects;
    final enabled = config.bassBoostEnabled;
    final percent = config.bassBoostPercent;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: QiduTheme.cardDark,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: enabled
              ? QiduTheme.accentColor.withValues(alpha: 0.35)
              : Colors.white.withValues(alpha: 0.06),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: enabled
                      ? QiduTheme.accentColor.withValues(alpha: 0.18)
                      : Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  CupertinoIcons.speaker_3_fill,
                  color: enabled ? QiduTheme.accentColor : QiduTheme.textSecondary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Bass Boost",
                      style: TextStyle(
                        color: QiduTheme.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      enabled
                          ? "Active at $percent% low-frequency punch"
                          : "Sub-bass hardware boost off",
                      style: TextStyle(
                        color: enabled
                            ? QiduTheme.accentColor
                            : QiduTheme.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              CupertinoSwitch(
                value: enabled,
                activeTrackColor: QiduTheme.accentColor,
                onChanged: (val) => manager.setBassBoost(enabled: val),
              ),
            ],
          ),
          if (enabled) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                const Text(
                  "0%",
                  style: TextStyle(color: QiduTheme.textSecondary, fontSize: 11),
                ),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 4,
                      thumbColor: Colors.white,
                      activeTrackColor: QiduTheme.accentColor,
                      inactiveTrackColor: QiduTheme.sliderTrackInactive,
                      thumbShape:
                          const RoundSliderThumbShape(enabledThumbRadius: 6),
                    ),
                    child: Slider(
                      min: 0,
                      max: 1000,
                      divisions: 20,
                      value: config.bassBoostStrength.toDouble(),
                      onChanged: (val) => manager.setBassBoost(
                        enabled: true,
                        strength: val.round(),
                      ),
                    ),
                  ),
                ),
                Text(
                  "$percent%",
                  style: const TextStyle(
                    color: QiduTheme.accentColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                _presetChip("Subtle", 350, config.bassBoostStrength),
                const SizedBox(width: 8),
                _presetChip("Deep", 650, config.bassBoostStrength),
                const SizedBox(width: 8),
                _presetChip("Max", 1000, config.bassBoostStrength),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _presetChip(String label, int targetStrength, int currentStrength) {
    final isClose = (currentStrength - targetStrength).abs() <= 50;
    return ChoiceChip(
      label: Text(label),
      selected: isClose,
      selectedColor: QiduTheme.accentColor,
      backgroundColor: QiduTheme.cardLighter,
      labelStyle: TextStyle(
        color: isClose ? Colors.white : QiduTheme.textSecondary,
        fontSize: 12,
        fontWeight: isClose ? FontWeight.w700 : FontWeight.w500,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: isClose
              ? QiduTheme.accentColor
              : Colors.white.withValues(alpha: 0.08),
        ),
      ),
      onSelected: (_) => manager.setBassBoost(
        enabled: true,
        strength: targetStrength,
      ),
    );
  }
}
