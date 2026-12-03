enum SpatialSoundMode {
  off,
  fixed,
  wide,
  dolbyAtmos,
}

extension SpatialSoundModeMeta on SpatialSoundMode {
  String get label {
    switch (this) {
      case SpatialSoundMode.off:
        return 'Off';
      case SpatialSoundMode.fixed:
        return 'Spatial Fixed';
      case SpatialSoundMode.wide:
        return 'Surround Stage';
      case SpatialSoundMode.dolbyAtmos:
        return 'Dolby Atmos';
    }
  }

  String get subtitle {
    switch (this) {
      case SpatialSoundMode.off:
        return 'Direct Stereo 2.0 output';
      case SpatialSoundMode.fixed:
        return 'Apple Music studio binaural stage';
      case SpatialSoundMode.wide:
        return '360-degree immersive stereo expansion';
      case SpatialSoundMode.dolbyAtmos:
        return 'Deep spatial separation and warm depth';
    }
  }
}

class AudioEffectsConfig {
  final bool bassBoostEnabled;
  final int bassBoostStrength;
  final bool surroundEnabled;
  final int surroundStrength;
  final SpatialSoundMode spatialMode;

  const AudioEffectsConfig({
    this.bassBoostEnabled = false,
    this.bassBoostStrength = 550,
    this.surroundEnabled = false,
    this.surroundStrength = 700,
    this.spatialMode = SpatialSoundMode.off,
  });

  int get effectiveBassStrength =>
      bassBoostEnabled ? bassBoostStrength.clamp(0, 1000) : 0;

  int get effectiveSurroundStrength =>
      (surroundEnabled && spatialMode != SpatialSoundMode.off)
          ? surroundStrength.clamp(0, 1000)
          : 0;

  int get bassBoostPercent => (bassBoostStrength.clamp(0, 1000) / 10).round();

  int get surroundPercent => (surroundStrength.clamp(0, 1000) / 10).round();

  AudioEffectsConfig copyWith({
    bool? bassBoostEnabled,
    int? bassBoostStrength,
    bool? surroundEnabled,
    int? surroundStrength,
    SpatialSoundMode? spatialMode,
  }) {
    return AudioEffectsConfig(
      bassBoostEnabled: bassBoostEnabled ?? this.bassBoostEnabled,
      bassBoostStrength:
          (bassBoostStrength ?? this.bassBoostStrength).clamp(0, 1000),
      surroundEnabled: surroundEnabled ?? this.surroundEnabled,
      surroundStrength:
          (surroundStrength ?? this.surroundStrength).clamp(0, 1000),
      spatialMode: spatialMode ?? this.spatialMode,
    );
  }

  factory AudioEffectsConfig.fromJson(Map<String, dynamic> json) {
    final modeName = json['spatialMode']?.toString() ?? 'off';
    final mode = SpatialSoundMode.values.firstWhere(
      (m) => m.name == modeName,
      orElse: () => SpatialSoundMode.off,
    );

    return AudioEffectsConfig(
      bassBoostEnabled: json['bassBoostEnabled'] == true,
      bassBoostStrength:
          ((json['bassBoostStrength'] as num?)?.toInt() ?? 550).clamp(0, 1000),
      surroundEnabled: json['surroundEnabled'] == true,
      surroundStrength:
          ((json['surroundStrength'] as num?)?.toInt() ?? 700).clamp(0, 1000),
      spatialMode: mode,
    );
  }

  Map<String, dynamic> toJson() => {
        'bassBoostEnabled': bassBoostEnabled,
        'bassBoostStrength': bassBoostStrength.clamp(0, 1000),
        'surroundEnabled': surroundEnabled,
        'surroundStrength': surroundStrength.clamp(0, 1000),
        'spatialMode': spatialMode.name,
      };
}
