import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:qidu/models/audio_effects_config.dart';
import 'package:qidu/models/listening_stats.dart';
import 'package:qidu/services/qidu_persistence_store.dart';

void main() {
  late Directory tempRoot;
  late Directory internalDir;
  late Directory externalDir;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('qidu_store_test_');
    internalDir = Directory('${tempRoot.path}/internal');
    externalDir = Directory('${tempRoot.path}/external');
    await internalDir.create(recursive: true);
    await externalDir.create(recursive: true);
  });

  tearDown(() async {
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  test('migrates v1.3.2 qidu_store.json cleanly without losing data', () async {
    final v1File = File('${internalDir.path}/qidu_store.json');
    await v1File.writeAsString(jsonEncode({
      'favorites': [11, 22],
      'metadata': {
        '11': {'title': 'Custom Title', 'artist': 'Custom Artist', 'album': 'Album'}
      },
      'settings': {
        'soundCheckEnabled': false,
        'crossfadeEnabled': true,
        'crossfadeSeconds': 6,
        'gaplessPlaybackEnabled': false,
        'qualityTier': 'lossless',
      },
      'equalizer': {
        'enabled': true,
        'presetName': 'Bass Booster',
        'bandGains': [5.0, 3.5, 0.0, 0.0, 0.0],
      },
    }));

    final store = QiduPersistenceStore(
      internalFile: v1File,
      externalMirrorFile: File('${externalDir.path}/qidu_store.json'),
    );

    final loaded = await store.load();
    expect(loaded.favorites, {11, 22});
    expect(loaded.metadataOverrides[11]?['title'], 'Custom Title');
    expect(loaded.settings['crossfadeSeconds'], 6);
    expect(loaded.equalizer['presetName'], 'Bass Booster');
    expect(loaded.audioEffects.spatialMode, SpatialSoundMode.off);
    expect(loaded.listeningStats.totalListeningMs, 0);
  });

  test('restores minute track and settings from external mirror after internal wipe (app update/reinstall)', () async {
    final internalFile = File('${internalDir.path}/qidu_store.json');
    final externalFile = File('${externalDir.path}/qidu_store.json');

    final store = QiduPersistenceStore(
      internalFile: internalFile,
      externalMirrorFile: externalFile,
    );

    final snapshot = QiduStoreSnapshot(
      favorites: {101},
      metadataOverrides: const {},
      settings: const {'soundCheckEnabled': true},
      equalizer: const {'enabled': true, 'presetName': 'Flat', 'bandGains': [0.0]},
      audioEffects: const AudioEffectsConfig(
        bassBoostEnabled: true,
        bassBoostStrength: 750,
        surroundEnabled: true,
        surroundStrength: 900,
        spatialMode: SpatialSoundMode.dolbyAtmos,
      ),
      listeningStats: const ListeningStats(
        totalListeningMs: 900000, // 15 minutes
        records: {
          'file:anthem.flac': TrackListeningRecord(
            trackKey: 'file:anthem.flac',
            title: 'Anthem',
            artist: 'Band',
            totalListeningMs: 900000,
            playCount: 5,
            lastPositionMs: 62000,
            lastPlayedAtMs: 1700000000,
          ),
        },
        lastTrackKey: 'file:anthem.flac',
        lastSongId: 101,
        lastPositionMs: 62000,
        updatedAtMs: 1700000000,
      ),
    );

    await store.save(snapshot);
    expect(await internalFile.exists(), isTrue);
    expect(await externalFile.exists(), isTrue);

    // Simulate APK update with signature change / uninstall wiping internal files
    await internalFile.delete();
    expect(await internalFile.exists(), isFalse);

    final restored = await store.load();
    expect(restored.favorites, {101});
    expect(restored.audioEffects.bassBoostEnabled, isTrue);
    expect(restored.audioEffects.spatialMode, SpatialSoundMode.dolbyAtmos);
    expect(restored.listeningStats.totalListeningMs, 900000);
    expect(restored.listeningStats.totalMinutes, 15);
    expect(restored.listeningStats.records['file:anthem.flac']?.playCount, 5);
    // Loading also self-heals internal file from external mirror
    expect(await internalFile.exists(), isTrue);
  });

  test('persists and restores playlists across internal wipe', () async {
    final internalFile = File('${internalDir.path}/qidu_store.json');
    final externalFile = File('${externalDir.path}/qidu_store.json');

    final store = QiduPersistenceStore(
      internalFile: internalFile,
      externalMirrorFile: externalFile,
    );

    const playlist = QiduPlaylist(
      id: 'pl_1',
      name: 'Night Drive',
      trackKeys: ['file:track_a.flac', 'file:track_b.mp3'],
      createdAtMs: 1700000000,
      updatedAtMs: 1700000100,
    );

    await store.save(const QiduStoreSnapshot(playlists: [playlist]));
    await internalFile.delete();

    final restored = await store.load();
    expect(restored.playlists.length, 1);
    expect(restored.playlists.first.id, 'pl_1');
    expect(restored.playlists.first.name, 'Night Drive');
    expect(restored.playlists.first.trackKeys, ['file:track_a.flac', 'file:track_b.mp3']);
  });
}
