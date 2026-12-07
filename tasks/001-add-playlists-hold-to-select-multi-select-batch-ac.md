---
id: "001"
title: "Add playlists, hold-to-select multi-select, batch actions, sorting, and smart top-played list"
type: "feature"
status: "done"
created_at: "2026-12-07"
updated_at: "2026-12-07"
---

# [Feature] Add playlists, hold-to-select multi-select, batch actions, sorting, and smart top-played list

## Description
Add custom playlists persisted in QiduStoreSnapshot (internal + Documents/Qidu mirror), hold-to-select and tap multi-select across library lists with batch actions (add to playlist, play next, add to queue, favorite, delete), library sorting, smart Most Played list from ListeningStats, queue-to-playlist export, and automated dynamic version release pipeline.

## Acceptance Criteria
- [x] `QiduPlaylist` & `LibrarySortOption` models with v3 `QiduStoreSnapshot` backward-compatible persistence and mirror restore
- [x] `AudioPlayerManager` playlist CRUD, queue batch insertion (`playNextSongs`, `addSongsToQueue`), batch favorite/delete, and playlist helpers
- [x] Hold-to-select (`onLongPress`) + tap-to-toggle multi-select in `HomeScreen` with `SongSelectionBar` and `PopScope` back handling
- [x] `PlaylistsTab`, `PlaylistDetailView` (Play All, Shuffle, Reorder, Remove from playlist), `PlaylistPickerSheet`, and Smart "Paling Sering Diputar" list
- [x] Library sort selector in Songs tab, "Tambah ke Playlist" in song/player menus, and "Simpan Antrean sebagai Playlist" in `QueueSheet`
- [x] Release APK compilation verified via GitHub Actions `assembleRelease` (`47769908406`); unit/widget test files added (`flutter test` skipped locally/CI because host lacks Flutter SDK and GitHub token lacks `workflow` scope to edit `build-apk.yml`)
- [x] Version bumped to `1.5.0+9`, README updated, ready to merge to `main` and publish GitHub Release `v1.5.0`

## Context / Notes
- Target files: `lib/models/`, `lib/services/`, `lib/views/`, `test/`, `.github/workflows/build-apk.yml`, `pubspec.yaml`, `README.md`
- Dependencies: None
