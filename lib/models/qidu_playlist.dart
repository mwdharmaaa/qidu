class QiduPlaylist {
  final String id;
  final String name;
  final List<String> trackKeys;
  final int createdAtMs;
  final int updatedAtMs;

  const QiduPlaylist({
    required this.id,
    required this.name,
    this.trackKeys = const [],
    this.createdAtMs = 0,
    this.updatedAtMs = 0,
  });

  QiduPlaylist copyWith({
    String? name,
    List<String>? trackKeys,
    int? createdAtMs,
    int? updatedAtMs,
  }) {
    return QiduPlaylist(
      id: id,
      name: name ?? this.name,
      trackKeys: trackKeys ?? this.trackKeys,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  factory QiduPlaylist.fromJson(Map<String, dynamic> json) {
    final keys = <String>[];
    if (json['trackKeys'] is List) {
      for (final item in (json['trackKeys'] as List)) {
        final key = item?.toString().trim() ?? '';
        if (key.isNotEmpty) {
          keys.add(key);
        }
      }
    }

    return QiduPlaylist(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Playlist',
      trackKeys: keys,
      createdAtMs: (json['createdAtMs'] as num?)?.toInt() ?? 0,
      updatedAtMs: (json['updatedAtMs'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'trackKeys': trackKeys,
        'createdAtMs': createdAtMs,
        'updatedAtMs': updatedAtMs,
      };
}
