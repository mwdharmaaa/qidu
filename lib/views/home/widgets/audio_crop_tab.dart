import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import '../../../services/audio_player_manager.dart';
import '../../../theme/qidu_theme.dart';

class AudioCropTab extends StatefulWidget {
  final SongModel song;

  const AudioCropTab({super.key, required this.song});

  @override
  State<AudioCropTab> createState() => _AudioCropTabState();
}

class _AudioCropTabState extends State<AudioCropTab> {
  late final int _totalMs;
  late double _startMs;
  late double _endMs;
  bool _replaceOriginal = false;
  bool _isCropping = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _totalMs = (widget.song.duration ?? 0) > 1000
        ? widget.song.duration!
        : 60000;
    _startMs = 0;
    _endMs = _totalMs.toDouble();
  }

  Future<bool> _ensureWritePermission() async {
    if (!Platform.isAndroid) return true;
    var manage = await Permission.manageExternalStorage.status;
    if (manage.isGranted) return true;
    manage = await Permission.manageExternalStorage.request();
    if (manage.isGranted) return true;

    var storage = await Permission.storage.status;
    if (!storage.isGranted) {
      storage = await Permission.storage.request();
    }
    return storage.isGranted;
  }

  void _nudgeStart(int deltaMs) {
    final next = (_startMs + deltaMs).clamp(0.0, _endMs - 1000.0);
    setState(() {
      _startMs = next;
      _errorText = null;
    });
  }

  void _nudgeEnd(int deltaMs) {
    final next = (_endMs + deltaMs).clamp(_startMs + 1000.0, _totalMs.toDouble());
    setState(() {
      _endMs = next;
      _errorText = null;
    });
  }

  Future<void> _executeCrop(AudioPlayerManager manager) async {
    setState(() {
      _isCropping = true;
      _errorText = null;
    });

    final permitted = await _ensureWritePermission();
    if (!permitted) {
      if (mounted) {
        setState(() {
          _isCropping = false;
          _errorText = 'Storage permission is required to save cropped audio.';
        });
      }
      return;
    }

    final result = await manager.cropSongAudio(
      song: widget.song,
      startMs: _startMs.round(),
      endMs: _endMs.round(),
      replaceOriginal: _replaceOriginal,
    );

    if (!mounted) return;
    setState(() => _isCropping = false);

    if (result.success) {
      final savedName = (result.outputPath ?? 'audio').split('/').last;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Cropped audio saved: $savedName'),
          backgroundColor: QiduTheme.cardLighter,
        ),
      );
    } else {
      setState(() {
        _errorText = result.errorMessage ?? 'Unable to crop this audio file.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final manager = context.watch<AudioPlayerManager>();
    final hasKnownDuration = (widget.song.duration ?? 0) > 1000;
    final selectedMs = (_endMs - _startMs).round();

    if (!hasKnownDuration) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Text(
          'Audio duration metadata is unavailable for trimming.',
          style: TextStyle(color: QiduTheme.textSecondary, fontSize: 13),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Select the segment to keep from ${manager.getSongTitle(widget.song)}:',
          style: const TextStyle(color: QiduTheme.textSecondary, fontSize: 12),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white10),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _timeBadge('START', AudioCropHelpers.formatCropTimestamp(_startMs.round())),
                  _timeBadge(
                    'CLIP',
                    AudioCropHelpers.formatCropTimestamp(selectedMs),
                    highlight: true,
                  ),
                  _timeBadge('END', AudioCropHelpers.formatCropTimestamp(_endMs.round())),
                ],
              ),
              const SizedBox(height: 8),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: QiduTheme.accentColor,
                  inactiveTrackColor: QiduTheme.sliderTrackInactive,
                  thumbColor: Colors.white,
                  rangeThumbShape: const RoundRangeSliderThumbShape(enabledThumbRadius: 7),
                  trackHeight: 4,
                ),
                child: RangeSlider(
                  min: 0,
                  max: _totalMs.toDouble(),
                  values: RangeValues(_startMs, _endMs),
                  onChanged: _isCropping
                      ? null
                      : (values) {
                          if (values.end - values.start < 1000) return;
                          setState(() {
                            _startMs = values.start;
                            _endMs = values.end;
                            _errorText = null;
                          });
                        },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      _nudgeChip('-1s', () => _nudgeStart(-1000)),
                      const SizedBox(width: 4),
                      _nudgeChip('+1s', () => _nudgeStart(1000)),
                    ],
                  ),
                  Row(
                    children: [
                      _nudgeChip('-1s', () => _nudgeEnd(-1000)),
                      const SizedBox(width: 4),
                      _nudgeChip('+1s', () => _nudgeEnd(1000)),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: Icon(
                  manager.isCropPreviewActive
                      ? CupertinoIcons.stop_fill
                      : CupertinoIcons.play_fill,
                  size: 16,
                ),
                label: Text(manager.isCropPreviewActive ? 'Stop' : 'Preview'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: QiduTheme.textPrimary,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.16)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: _isCropping
                    ? null
                    : () {
                        if (manager.isCropPreviewActive) {
                          manager.stopCropPreview();
                        } else {
                          manager.previewCropSelection(
                            widget.song,
                            startMs: _startMs.round(),
                            endMs: _endMs.round(),
                          );
                        }
                      },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton.icon(
                icon: _isCropping
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(CupertinoIcons.scissors, size: 16),
                label: Text(_isCropping ? 'Saving' : 'Crop Audio'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: QiduTheme.accentColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: _isCropping ? null : () => _executeCrop(manager),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text(
                'Replace original file',
                style: TextStyle(color: QiduTheme.textSecondary, fontSize: 12),
              ),
            ),
            CupertinoSwitch(
              value: _replaceOriginal,
              activeTrackColor: QiduTheme.accentColor,
              onChanged: _isCropping
                  ? null
                  : (val) => setState(() => _replaceOriginal = val),
            ),
          ],
        ),
        if (_errorText != null) ...[
          const SizedBox(height: 8),
          Text(
            _errorText!,
            style: const TextStyle(color: Colors.redAccent, fontSize: 12),
          ),
        ],
      ],
    );
  }

  Widget _timeBadge(String label, String value, {bool highlight = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: QiduTheme.textSecondary,
            fontSize: 9,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            color: highlight ? QiduTheme.accentColor : QiduTheme.textPrimary,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _nudgeChip(String label, VoidCallback onTap) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: _isCropping ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: QiduTheme.textPrimary,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
