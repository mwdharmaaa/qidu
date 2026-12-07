import 'audio_effects_config.dart';
import 'listening_stats.dart';
import 'qidu_playlist.dart';
export 'qidu_playlist.dart';

class QiduStoreSnapshot {
  static const int currentSchemaVersion = 3;

  final int schemaVersion;
  final Set<int> favorites;
  final Map<int, Map<String, String>> metadataOverrides;
  final Map<String, dynamic> settings;
  final Map<String, dynamic> equalizer;
  final AudioEffectsConfig audioEffects;
  final ListeningStats listeningStats;
  final List<QiduPlaylist> playlists;
  final int savedAtMs;

  const QiduStoreSnapshot({
    this.schemaVersion = currentSchemaVersion,
    this.favorites = const {},
    this.metadataOverrides = const {},
    this.settings = const {},
    this.equalizer = const {},
    this.audioEffects = const AudioEffectsConfig(),
    this.listeningStats = const ListeningStats(),
    this.playlists = const [],
    this.savedAtMs = 0,
  });

  factory QiduStoreSnapshot.fromJson(Map<String, dynamic> json) {
    final favs = <int>{};
    if (json['favorites'] is List) {
      for (final item in (json['favorites'] as List)) {
        if (item is num) favs.add(item.toInt());
      }
    }

    final meta = <int, Map<String, String>>{};
    if (json['metadata'] is Map) {
      for (final entry in (json['metadata'] as Map).entries) {
        final id = int.tryParse(entry.key.toString());
        if (id != null && entry.value is Map) {
          meta[id] = (entry.value as Map).map(
            (k, v) => MapEntry(k.toString(), v.toString()),
          );
        }
      }
    }

    final settingsMap = json['settings'] is Map
        ? Map<String, dynamic>.from(json['settings'] as Map)
        : <String, dynamic>{};

    final eqMap = json['equalizer'] is Map
        ? Map<String, dynamic>.from(json['equalizer'] as Map)
        : <String, dynamic>{};

    final effects = json['audioEffects'] is Map
        ? AudioEffectsConfig.fromJson(
            Map<String, dynamic>.from(json['audioEffects'] as Map),
          )
        : const AudioEffectsConfig();

    final stats = json['listeningStats'] is Map
        ? ListeningStats.fromJson(
            Map<String, dynamic>.from(json['listeningStats'] as Map),
          )
        : const ListeningStats();

    final parsedPlaylists = <QiduPlaylist>[];
    if (json['playlists'] is List) {
      for (final item in (json['playlists'] as List)) {
        if (item is Map) {
          final parsed = QiduPlaylist.fromJson(Map<String, dynamic>.from(item));
          if (parsed.id.isNotEmpty) {
            parsedPlaylists.add(parsed);
          }
        }
      }
    }

    return QiduStoreSnapshot(
      schemaVersion:
          (json['schemaVersion'] as num?)?.toInt() ?? currentSchemaVersion,
      favorites: favs,
      metadataOverrides: meta,
      settings: settingsMap,
      equalizer: eqMap,
      audioEffects: effects,
      listeningStats: stats,
      playlists: parsedPlaylists,
      savedAtMs: (json['savedAtMs'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'schemaVersion': schemaVersion,
        'savedAtMs': savedAtMs,
        'favorites': favorites.toList(),
        'metadata': metadataOverrides.map((k, v) => MapEntry(k.toString(), v)),
        'settings': settings,
        'equalizer': equalizer,
        'audioEffects': audioEffects.toJson(),
        'listeningStats': listeningStats.toJson(),
        'playlists': playlists.map((p) => p.toJson()).toList(),
      };

  QiduStoreSnapshot mergeWith(QiduStoreSnapshot other) {
    final useOtherPrefs = other.savedAtMs > savedAtMs;
    final mergedPlaylists = useOtherPrefs
        ? other.playlists
        : (playlists.isNotEmpty || savedAtMs > 0 ? playlists : other.playlists);
    return QiduStoreSnapshot(
      schemaVersion: QiduStoreSnapshot.currentSchemaVersion,
      favorites: <int>{...favorites, ...other.favorites},
      metadataOverrides: <int, Map<String, String>>{
        ...metadataOverrides,
        ...other.metadataOverrides,
      },
      settings: useOtherPrefs && other.settings.isNotEmpty
          ? other.settings
          : (settings.isNotEmpty ? settings : other.settings),
      equalizer: useOtherPrefs && other.equalizer.isNotEmpty
          ? other.equalizer
          : (equalizer.isNotEmpty ? equalizer : other.equalizer),
      audioEffects: useOtherPrefs ? other.audioEffects : audioEffects,
      listeningStats: listeningStats.mergeWith(other.listeningStats),
      playlists: mergedPlaylists,
      savedAtMs: savedAtMs >= other.savedAtMs ? savedAtMs : other.savedAtMs,
    );
  }

  QiduStoreSnapshot withMonotonicStats(QiduStoreSnapshot existing) {
    return QiduStoreSnapshot(
      schemaVersion: QiduStoreSnapshot.currentSchemaVersion,
      favorites: favorites,
      metadataOverrides: metadataOverrides,
      settings: settings,
      equalizer: equalizer,
      audioEffects: audioEffects,
      listeningStats: existing.listeningStats.mergeWith(listeningStats),
      playlists: playlists,
      savedAtMs: savedAtMs,
    );
  }
}
