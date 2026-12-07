import 'dart:convert';
import 'dart:io';
import '../models/qidu_store_snapshot.dart';
export '../models/qidu_store_snapshot.dart';

class QiduPersistenceStore {
  final File? _overrideInternalFile;
  final File? _overrideExternalMirrorFile;

  bool _lastMirrorSucceeded = false;
  String? _lastMirrorPath;

  QiduPersistenceStore({
    File? internalFile,
    File? externalMirrorFile,
  })  : _overrideInternalFile = internalFile,
        _overrideExternalMirrorFile = externalMirrorFile;

  bool get isExternalMirrorActive => _lastMirrorSucceeded;
  String? get externalMirrorPath => _lastMirrorPath;

  File resolveInternalFile() {
    if (_overrideInternalFile != null) return _overrideInternalFile!;
    try {
      final base = Directory.systemTemp.parent.path;
      final dir = Directory('$base/files');
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
      }
      return File('${dir.path}/qidu_store.json');
    } catch (_) {
      return File('${Directory.systemTemp.path}/qidu_store.json');
    }
  }

  File? resolveExternalMirrorFile() {
    if (_overrideExternalMirrorFile != null) return _overrideExternalMirrorFile;
    if (!Platform.isAndroid) return null;
    return File('/storage/emulated/0/Documents/Qidu/qidu_store.json');
  }

  Future<QiduStoreSnapshot> load() async {
    final internal = resolveInternalFile();
    final external = resolveExternalMirrorFile();

    final internalSnapshot = await _readSnapshot(internal);
    final externalSnapshot =
        external != null ? await _readSnapshot(external) : null;

    if (externalSnapshot != null) {
      _lastMirrorSucceeded = true;
      _lastMirrorPath = external!.path;
    }

    if (internalSnapshot == null && externalSnapshot == null) {
      return const QiduStoreSnapshot();
    }

    final merged = (internalSnapshot != null && externalSnapshot != null)
        ? internalSnapshot.mergeWith(externalSnapshot)
        : (internalSnapshot ?? externalSnapshot!);

    if (internalSnapshot == null && externalSnapshot != null) {
      await _writeAtomic(internal, merged.toJson());
    }

    return merged;
  }

  Future<void> save(QiduStoreSnapshot snapshot) async {
    final withTimestamp = QiduStoreSnapshot(
      schemaVersion: QiduStoreSnapshot.currentSchemaVersion,
      favorites: snapshot.favorites,
      metadataOverrides: snapshot.metadataOverrides,
      settings: snapshot.settings,
      equalizer: snapshot.equalizer,
      audioEffects: snapshot.audioEffects,
      listeningStats: snapshot.listeningStats,
      playlists: snapshot.playlists,
      savedAtMs: snapshot.savedAtMs > 0
          ? snapshot.savedAtMs
          : DateTime.now().millisecondsSinceEpoch,
    );

    final internal = resolveInternalFile();
    final existingInternal = await _readSnapshot(internal);
    final safeSnapshot = existingInternal != null
        ? withTimestamp.withMonotonicStats(existingInternal)
        : withTimestamp;

    final payload = safeSnapshot.toJson();
    await _writeAtomic(internal, payload);

    final external = resolveExternalMirrorFile();
    if (external != null) {
      final ok = await _writeAtomic(external, payload);
      _lastMirrorSucceeded = ok;
      if (ok) _lastMirrorPath = external.path;
    }
  }

  Future<QiduStoreSnapshot?> _readSnapshot(File file) async {
    try {
      if (!await file.exists()) return null;
      final content = await file.readAsString();
      if (content.trim().isEmpty) return null;
      final decoded = jsonDecode(content);
      if (decoded is! Map) return null;
      return QiduStoreSnapshot.fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {
      return null;
    }
  }

  Future<bool> _writeAtomic(File target, Map<String, dynamic> payload) async {
    try {
      if (!await target.parent.exists()) {
        await target.parent.create(recursive: true);
      }
      final tmp = File('${target.path}.tmp');
      await tmp.writeAsString(jsonEncode(payload), flush: true);
      await tmp.rename(target.path);
      return true;
    } catch (_) {
      return false;
    }
  }
}
