---
id: "001"
title: "Add playlists, hold-to-select multi-select, batch actions, sorting, and smart top-played list"
type: "feature"
status: "in-progress"
created_at: "2026-12-07"
updated_at: "2026-12-07"
---

# [Feature] Add playlists, hold-to-select multi-select, batch actions, sorting, and smart top-played list

## Description
Add custom playlists persisted in QiduStoreSnapshot (internal + Documents/Qidu mirror), hold-to-select and tap multi-select across library lists with batch actions (add to playlist, play next, add to queue, favorite, delete), library sorting, smart Most Played list from ListeningStats, queue-to-playlist export, and automated dynamic version release pipeline.

## Acceptance Criteria
- [x] `QiduPlaylist` & `LibrarySortOption` models with v3 `QiduStoreSnapshot` backward-compatible persistence and mirror restore
- [x] `AudioPlayerManager` playlist CRUD, queue batch insertion (`playNextSongs`, `addSongsToQueue`), batch favorite/delete, and playlist helpers
- [ ] Hold-to-select (`onLongPress`) + tap-to-toggle multi-select in `HomeScreen` with `SongSelectionBar` and `PopScope` back handling
- [ ] `PlaylistsTab`, `PlaylistDetailView` (Play All, Shuffle, Reorder, Remove from playlist), `PlaylistPickerSheet`, and Smart "Paling Sering Diputar" list
- [ ] Library sort selector in Songs tab, "Tambah ke Playlist" in song/player menus, and "Simpan Antrean sebagai Playlist" in `QueueSheet`
- [ ] Unit & widget tests passing via `flutter analyze` and `flutter test`
- [ ] Version bumped to `1.5.0+9`, `build-apk.yml` updated for dynamic version + tests, README updated, merged to `main`, and released as `v1.5.0`

## Context / Notes
- Target files: `lib/models/`, `lib/services/`, `lib/views/`, `test/`, `.github/workflows/build-apk.yml`, `pubspec.yaml`, `README.md`
- Dependencies: None
