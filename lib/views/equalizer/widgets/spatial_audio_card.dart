import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../services/audio_player_manager.dart';
import '../../../theme/qidu_theme.dart';

class SpatialAudioCard extends StatelessWidget {
  final AudioPlayerManager manager;

  const SpatialAudioCard({super.key, required this.manager});

  @override
  Widget build(BuildContext context) {
    final config = manager.audioEffects;
    final isEnabled =
        config.surroundEnabled && config.spatialMode != SpatialSoundMode.off;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: QiduTheme.cardDark,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isEnabled
              ? QiduTheme.hiResGold.withValues(alpha: 0.35)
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
                  color: isEnabled
                      ? QiduTheme.hiResGold.withValues(alpha: 0.16)
                      : Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.surround_sound_rounded,
                  color: isEnabled ? QiduTheme.hiResGold : QiduTheme.textSecondary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Spatial & Surround Sound",
                      style: TextStyle(
                        color: QiduTheme.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      config.spatialMode.subtitle,
                      style: TextStyle(
                        color: isEnabled
                            ? QiduTheme.hiResGold
                            : QiduTheme.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              CupertinoSwitch(
                value: isEnabled,
                activeTrackColor: QiduTheme.accentColor,
                onChanged: (val) => manager.setSurroundSound(enabled: val),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: SpatialSoundMode.values.map((mode) {
              final selected = config.spatialMode == mode &&
                  (mode == SpatialSoundMode.off ? !isEnabled : isEnabled);
              return ChoiceChip(
                label: Text(mode.label),
                selected: selected,
                selectedColor: mode == SpatialSoundMode.off
                    ? QiduTheme.cardLighter
                    : QiduTheme.accentColor,
                backgroundColor: QiduTheme.backgroundBlack.withValues(alpha: 0.5),
                labelStyle: TextStyle(
                  color: selected ? Colors.white : QiduTheme.textSecondary,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: BorderSide(
                    color: selected
                        ? (mode == SpatialSoundMode.off
                            ? Colors.white24
                            : QiduTheme.accentColor)
                        : Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                onSelected: (_) => manager.setSpatialMode(mode),
              );
            }).toList(),
          ),
          if (isEnabled) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                const Text(
                  "Depth",
                  style: TextStyle(color: QiduTheme.textSecondary, fontSize: 11),
                ),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 4,
                      thumbColor: Colors.white,
                      activeTrackColor: QiduTheme.hiResGold,
                      inactiveTrackColor: QiduTheme.sliderTrackInactive,
                      thumbShape:
                          const RoundSliderThumbShape(enabledThumbRadius: 6),
                    ),
                    child: Slider(
                      min: 100,
                      max: 1000,
                      divisions: 18,
                      value: config.surroundStrength.clamp(100, 1000).toDouble(),
                      onChanged: (val) => manager.setSurroundSound(
                        enabled: true,
                        strength: val.round(),
                      ),
                    ),
                  ),
                ),
                Text(
                  "${config.surroundPercent}%",
                  style: const TextStyle(
                    color: QiduTheme.hiResGold,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
