import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import '../../services/audio_player_manager.dart';
import '../../theme/qidu_theme.dart';
import '../player/widgets/mini_player.dart';
import '../playlists/playlist_detail_view.dart';
import '../playlists/playlist_picker_sheet.dart';
import '../playlists/playlists_tab.dart';
import '../settings/settings_screen.dart';
import '../stats/minute_track_screen.dart';
import 'widgets/library_sort_sheet.dart';
import 'widgets/metadata_editor_dialog.dart';
import 'widgets/song_selection_bar.dart';
import 'widgets/song_tile.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final OnAudioQuery _audioQuery = OnAudioQuery();
  bool _hasPermission = false;
  List<SongModel> _allSongs = [];
  List<SongModel> _filteredSongs = [];
  bool _isLoading = true;
  int _selectedTabIndex = 0; // 0: Songs, 1: Favorites, 2: Playlists, 3: Artists, 4: Albums
  String? _selectedArtistFilter;
  String? _selectedAlbumFilter;
  String? _selectedPlaylistId;
  bool _viewingTopPlayed = false;
  LibrarySortOption _sortOption = LibrarySortOption.titleAsc;
  final Set<int> _selectedSongIds = {};
  final TextEditingController _searchController = TextEditingController();
  int _lastLibraryRevision = 0;

  bool get _isSelectionMode => _selectedSongIds.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _checkAndRequestPermissions();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final rev = context.watch<AudioPlayerManager>().libraryRevision;
    if (rev != _lastLibraryRevision) {
      _lastLibraryRevision = rev;
      if (_hasPermission) {
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted) _loadLocalSongs();
        });
      }
    }
  }

  Future<void> _checkAndRequestPermissions() async {
    setState(() => _isLoading = true);

    bool granted = false;
    if (await Permission.audio.status.isGranted ||
        await Permission.storage.status.isGranted) {
      granted = true;
    } else {
      final audioStatus = await Permission.audio.request();
      if (audioStatus.isGranted) {
        granted = true;
      } else {
        final storageStatus = await Permission.storage.request();
        granted = storageStatus.isGranted;
      }
    }

    if (!granted) {
      granted = await _audioQuery.permissionsRequest();
    }

    setState(() {
      _hasPermission = granted;
    });

    if (granted) {
      _loadLocalSongs();
    } else {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _loadLocalSongs() async {
    try {
      final songs = await _audioQuery.querySongs(
        sortType: SongSortType.TITLE,
        orderType: OrderType.ASC_OR_SMALLER,
        uriType: UriType.EXTERNAL,
        ignoreCase: true,
      );

      setState(() {
        _allSongs = songs;
        _filteredSongs = songs;
        _isLoading = false;
      });
      if (mounted) {
        context.read<AudioPlayerManager>().restoreLastPlayedTrack(songs);
      }
    } catch (e) {
      debugPrint("Error querying songs: $e");
      setState(() => _isLoading = false);
    }
  }

  void _filterSongs(String query) {
    if (query.isEmpty) {
      setState(() => _filteredSongs = _allSongs);
      return;
    }

    final lower = query.toLowerCase();
    setState(() {
      _filteredSongs = _allSongs.where((song) {
        final title = song.title.toLowerCase();
        final artist = (song.artist ?? "").toLowerCase();
        final album = (song.album ?? "").toLowerCase();
        return title.contains(lower) || artist.contains(lower) || album.contains(lower);
      }).toList();
    });
  }

  Future<bool> _ensureStorageManagePermission() async {
    if (!Platform.isAndroid) return true;

    // 1. Check MANAGE_EXTERNAL_STORAGE (Android 11+)
    var status = await Permission.manageExternalStorage.status;
    if (status.isGranted) return true;

    // Request MANAGE_EXTERNAL_STORAGE
    status = await Permission.manageExternalStorage.request();
    if (status.isGranted) return true;

    // 2. Check standard storage permission (Android 10 & below)
    var storageStatus = await Permission.storage.status;
    if (!storageStatus.isGranted) {
      storageStatus = await Permission.storage.request();
      if (storageStatus.isGranted) return true;
    }

    if (!mounted) return false;

    // Prompt user to enable in settings if not granted
    final openSettings = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: QiduTheme.cardDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Row(
          children: [
            Icon(CupertinoIcons.folder_badge_minus, color: QiduTheme.accentColor),
            SizedBox(width: 10),
            Text("Izin Kelola Berkas", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
        content: const Text(
          "Untuk menghapus berkas lagu langsung dari memori HP di Android 11 ke atas, sistem Android mewajibkan izin \"Akses semua file\". Buka Pengaturan untuk mengaktifkan izin ini?",
          style: TextStyle(color: QiduTheme.textSecondary, fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
            child: const Text("Batal", style: TextStyle(color: QiduTheme.textSecondary)),
            onPressed: () => Navigator.pop(ctx, false),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: QiduTheme.accentColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text("Buka Pengaturan"),
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );

    if (openSettings == true) {
      await openAppSettings();
    }

    return false;
  }

  void _deleteSong(AudioPlayerManager manager, SongModel song) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: QiduTheme.cardDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text("Hapus Berkas Audio?", style: TextStyle(color: Colors.white)),
        content: Text(
          "Hapus \"${manager.getSongTitle(song)}\" secara permanen dari penyimpanan perangkat?",
          style: const TextStyle(color: QiduTheme.textSecondary, fontSize: 14),
        ),
        actions: [
          TextButton(
            child: const Text("Batal", style: TextStyle(color: QiduTheme.textSecondary)),
            onPressed: () => Navigator.pop(ctx, false),
          ),
          TextButton(
            child: const Text("Hapus", style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final hasPermission = await _ensureStorageManagePermission();
      if (!hasPermission && mounted) return;

      final success = await manager.deleteSong(song);
      if (mounted) {
        if (success) {
          setState(() {
            _allSongs.removeWhere((s) => s.id == song.id);
            _filteredSongs.removeWhere((s) => s.id == song.id);
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("Berhasil menghapus ${manager.getSongTitle(song)}"),
              backgroundColor: QiduTheme.cardLighter,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text("Gagal menghapus berkas. Pastikan izin akses file diberikan."),
              backgroundColor: Colors.redAccent,
              action: SnackBarAction(
                label: "Pengaturan",
                textColor: Colors.white,
                onPressed: () => openAppSettings(),
              ),
            ),
          );
        }
      }
    }
  }

  Widget _buildTabPill(int index, String label, IconData icon) {
    final isSelected = _selectedTabIndex == index;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedTabIndex = index;
          _selectedArtistFilter = null;
          _selectedAlbumFilter = null;
          _selectedPlaylistId = null;
          _viewingTopPlayed = false;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? QiduTheme.accentColor : QiduTheme.cardDark,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? Colors.transparent : Colors.white.withOpacity(0.08),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? Colors.white : QiduTheme.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : QiduTheme.textSecondary,
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _toggleSongSelection(int songId) {
    setState(() {
      if (_selectedSongIds.contains(songId)) {
        _selectedSongIds.remove(songId);
      } else {
        _selectedSongIds.add(songId);
      }
    });
  }

  void _clearSelection() {
    setState(() => _selectedSongIds.clear());
  }

  List<SongModel> _sortedFilteredSongs(AudioPlayerManager manager) {
    return PlaylistLibraryHelpers.sortLibrarySongs(
      songs: _filteredSongs,
      option: _sortOption,
      titleOf: manager.getSongTitle,
      artistOf: manager.getSongArtist,
    );
  }

  QiduPlaylist? _findSelectedPlaylist(AudioPlayerManager manager) {
    final targetId = _selectedPlaylistId;
    if (targetId == null) return null;
    for (final pl in manager.playlists) {
      if (pl.id == targetId) return pl;
    }
    return null;
  }

  List<SongModel> _currentVisibleSongs(AudioPlayerManager manager) {
    switch (_selectedTabIndex) {
      case 1:
        return _allSongs.where((s) => manager.isFavorite(s.id)).toList();
      case 2:
        if (_viewingTopPlayed) {
          return manager.topPlayedSongs(_allSongs);
        }
        final pl = _findSelectedPlaylist(manager);
        if (pl != null) return manager.songsForPlaylist(pl, _allSongs);
        return const [];
      case 3:
        if (_selectedArtistFilter == null) return const [];
        return _allSongs
            .where((s) => manager.getSongArtist(s) == _selectedArtistFilter)
            .toList();
      case 4:
        if (_selectedAlbumFilter == null) return const [];
        return _allSongs
            .where((s) => manager.getSongAlbum(s) == _selectedAlbumFilter)
            .toList();
      case 0:
      default:
        return _sortedFilteredSongs(manager);
    }
  }

  List<SongModel> _resolveSelectedSongs() {
    return _allSongs.where((s) => _selectedSongIds.contains(s.id)).toList();
  }

  void _showSnack(String message, {Color background = QiduTheme.cardLighter}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: background,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _deleteSelectedSongs(
    AudioPlayerManager manager,
    List<SongModel> selected,
  ) async {
    if (selected.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: QiduTheme.cardDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          "Hapus ${selected.length} Berkas Audio?",
          style: const TextStyle(color: Colors.white),
        ),
        content: Text(
          "Hapus ${selected.length} lagu terpilih secara permanen dari penyimpanan perangkat?",
          style: const TextStyle(color: QiduTheme.textSecondary, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("Batal", style: TextStyle(color: QiduTheme.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              "Hapus",
              style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final hasPermission = await _ensureStorageManagePermission();
    if (!hasPermission || !mounted) return;

    final deletedCount = await manager.deleteSongsBatch(selected);
    if (!mounted) return;

    if (deletedCount > 0) {
      final deletedIds = selected.map((s) => s.id).toSet();
      setState(() {
        _allSongs.removeWhere((s) => deletedIds.contains(s.id));
        _filteredSongs.removeWhere((s) => deletedIds.contains(s.id));
        _selectedSongIds.clear();
      });
      _showSnack("Berhasil menghapus $deletedCount berkas audio");
    } else {
      _showSnack(
        "Gagal menghapus berkas. Pastikan izin akses file diberikan.",
        background: Colors.redAccent,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final manager = context.watch<AudioPlayerManager>();
    final visibleSongs = _currentVisibleSongs(manager);
    final allVisibleSelected = visibleSongs.isNotEmpty &&
        visibleSongs.every((s) => _selectedSongIds.contains(s.id));

    return PopScope(
      canPop: !_isSelectionMode &&
          _selectedArtistFilter == null &&
          _selectedAlbumFilter == null &&
          _selectedPlaylistId == null &&
          !_viewingTopPlayed,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_isSelectionMode) {
          _clearSelection();
        } else if (_selectedPlaylistId != null || _viewingTopPlayed) {
          setState(() {
            _selectedPlaylistId = null;
            _viewingTopPlayed = false;
          });
        } else if (_selectedArtistFilter != null) {
          setState(() => _selectedArtistFilter = null);
        } else if (_selectedAlbumFilter != null) {
          setState(() => _selectedAlbumFilter = null);
        }
      },
      child: Scaffold(
      backgroundColor: QiduTheme.backgroundBlack,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Top Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 16, 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    "Qidu",
                    style: TextStyle(
                      color: QiduTheme.textPrimary,
                      fontSize: 34,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.8,
                    ),
                  ),
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(CupertinoIcons.chart_bar_alt_fill, color: QiduTheme.textPrimary, size: 22),
                        tooltip: "Minute Track",
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const MinuteTrackScreen()),
                          );
                        },
                      ),
                      IconButton(
                        icon: const Icon(CupertinoIcons.gear_alt, color: QiduTheme.textPrimary, size: 24),
                        tooltip: "Pengaturan Audio",
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const SettingsScreen()),
                          );
                        },
                      ),
                      IconButton(
                        icon: const Icon(CupertinoIcons.arrow_clockwise, color: QiduTheme.accentColor, size: 22),
                        tooltip: "Pindai Ulang Lagu",
                        onPressed: _checkAndRequestPermissions,
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Search Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
              child: Container(
                height: 38,
                decoration: BoxDecoration(
                  color: QiduTheme.cardDark,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: _filterSongs,
                  style: const TextStyle(
                    color: QiduTheme.textPrimary,
                    fontSize: 15,
                  ),
                  decoration: const InputDecoration(
                    hintText: "Cari lagu, artis, atau album...",
                    hintStyle: TextStyle(
                      color: QiduTheme.textSecondary,
                      fontSize: 14,
                    ),
                    prefixIcon: Icon(
                      CupertinoIcons.search,
                      color: QiduTheme.textSecondary,
                      size: 18,
                    ),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 9),
                  ),
                ),
              ),
            ),

            // Category Tab Pills or Selection Header
            if (_isSelectionMode)
              SongSelectionHeader(
                selectedCount: _selectedSongIds.length,
                allSelected: allVisibleSelected,
                onToggleSelectAll: () {
                  setState(() {
                    if (allVisibleSelected) {
                      for (final song in visibleSongs) {
                        _selectedSongIds.remove(song.id);
                      }
                    } else {
                      for (final song in visibleSongs) {
                        _selectedSongIds.add(song.id);
                      }
                    }
                  });
                },
                onCancel: _clearSelection,
              )
            else
              Container(
                height: 36,
                margin: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  children: [
                    _buildTabPill(0, "Semua Lagu", CupertinoIcons.music_note_list),
                    _buildTabPill(1, "Favorit", CupertinoIcons.heart_fill),
                    _buildTabPill(2, "Playlist", CupertinoIcons.list_bullet),
                    _buildTabPill(3, "Artis", CupertinoIcons.person_2),
                    _buildTabPill(4, "Album", CupertinoIcons.square_stack_3d_down_right),
                  ],
                ),
              ),

            // Main Content Area
            Expanded(
              child: _buildBody(manager),
            ),

            if (_isSelectionMode)
              SongSelectionActionBar(
                onAddToPlaylist: () async {
                  final selected = _resolveSelectedSongs();
                  await showPlaylistPickerSheet(context, selected);
                  if (mounted) _clearSelection();
                },
                onPlayNext: () async {
                  final selected = _resolveSelectedSongs();
                  await manager.playNextSongs(selected);
                  _clearSelection();
                  _showSnack("${selected.length} lagu diputar berikutnya");
                },
                onAddToQueue: () async {
                  final selected = _resolveSelectedSongs();
                  await manager.addSongsToQueue(selected);
                  _clearSelection();
                  _showSnack("${selected.length} lagu ditambahkan ke antrean");
                },
                onToggleFavorite: () async {
                  final selected = _resolveSelectedSongs();
                  final addedFav = await manager.toggleFavoritesBatch(selected);
                  _clearSelection();
                  _showSnack(
                    addedFav
                        ? "${selected.length} lagu ditambahkan ke Favorit"
                        : "${selected.length} lagu dihapus dari Favorit",
                  );
                },
                onDelete: () => _deleteSelectedSongs(manager, _resolveSelectedSongs()),
              ),

            // Docked Mini Player
            const MiniPlayer(),
            const SizedBox(height: 8),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildBody(AudioPlayerManager manager) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          color: QiduTheme.accentColor,
        ),
      );
    }

    if (!_hasPermission) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                CupertinoIcons.folder_badge_minus,
                color: QiduTheme.accentColor,
                size: 64,
              ),
              const SizedBox(height: 16),
              const Text(
                "Izin Akses Audio Diperlukan",
                style: TextStyle(
                  color: QiduTheme.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                "Berikan izin untuk memindai dan memutar berkas audio lokal di memori HP Anda.",
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: QiduTheme.textSecondary,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: QiduTheme.accentColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                onPressed: _checkAndRequestPermissions,
                child: const Text("Beri Izin Akses"),
              ),
            ],
          ),
        ),
      );
    }

    switch (_selectedTabIndex) {
      case 1:
        return _buildFavoritesTab(manager);
      case 2:
        return _buildPlaylistsTab(manager);
      case 3:
        return _buildArtistsTab(manager);
      case 4:
        return _buildAlbumsTab(manager);
      case 0:
      default:
        return _buildSongsTab(manager);
    }
  }

  Widget _buildSongsTab(AudioPlayerManager manager) {
    final songs = _sortedFilteredSongs(manager);
    if (songs.isEmpty) {
      return const Center(
        child: Text(
          "Tidak ada berkas audio ditemukan",
          style: TextStyle(color: QiduTheme.textSecondary, fontSize: 16),
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 14, 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "${songs.length} Lagu",
                style: const TextStyle(color: QiduTheme.textSecondary, fontSize: 12),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: QiduTheme.textSecondary,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(CupertinoIcons.arrow_up_arrow_down, size: 14, color: QiduTheme.accentColor),
                label: Text(
                  _sortOption.label,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                onPressed: () async {
                  final picked = await showLibrarySortSheet(context, _sortOption);
                  if (picked != null && mounted) {
                    setState(() => _sortOption = picked);
                  }
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            physics: const BouncingScrollPhysics(),
            itemCount: songs.length,
            itemBuilder: (context, index) {
              final song = songs[index];
              return _buildSongTile(manager, song, songs, index);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildPlaylistsTab(AudioPlayerManager manager) {
    if (_viewingTopPlayed) {
      final topSongs = manager.topPlayedSongs(_allSongs);
      return PlaylistDetailView(
        manager: manager,
        title: "Paling Sering Diputar",
        songs: topSongs,
        isSelectionMode: _isSelectionMode,
        onBack: () => setState(() => _viewingTopPlayed = false),
        songTileBuilder: (song, ctxSongs, index, {dragHandle, onRemoveFromPlaylist}) =>
            _buildSongTile(
          manager,
          song,
          ctxSongs,
          index,
          dragHandle: dragHandle,
          onRemoveFromPlaylist: onRemoveFromPlaylist,
        ),
      );
    }

    final pl = _findSelectedPlaylist(manager);
    if (pl != null) {
      final plSongs = manager.songsForPlaylist(pl, _allSongs);
      return PlaylistDetailView(
        manager: manager,
        title: pl.name,
        songs: plSongs,
        customPlaylist: pl,
        isSelectionMode: _isSelectionMode,
        onBack: () => setState(() => _selectedPlaylistId = null),
        songTileBuilder: (song, ctxSongs, index, {dragHandle, onRemoveFromPlaylist}) =>
            _buildSongTile(
          manager,
          song,
          ctxSongs,
          index,
          dragHandle: dragHandle,
          onRemoveFromPlaylist: onRemoveFromPlaylist,
        ),
      );
    }

    return PlaylistsTab(
      manager: manager,
      allSongs: _allSongs,
      onOpenPlaylist: (id) => setState(() => _selectedPlaylistId = id),
      onOpenTopPlayed: () => setState(() => _viewingTopPlayed = true),
    );
  }

  Widget _buildFavoritesTab(AudioPlayerManager manager) {
    final favSongs = _allSongs.where((s) => manager.isFavorite(s.id)).toList();

    if (favSongs.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                CupertinoIcons.heart_fill,
                color: Colors.white.withOpacity(0.18),
                size: 64,
              ),
              const SizedBox(height: 16),
              const Text(
                "Belum Ada Lagu Favorit",
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                "Ketuk ikon hati pada lagu yang Anda sukai untuk mengumpulkannya di sini.",
                textAlign: TextAlign.center,
                style: TextStyle(color: QiduTheme.textSecondary, fontSize: 14),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      itemCount: favSongs.length,
      itemBuilder: (context, index) {
        final song = favSongs[index];
        return _buildSongTile(manager, song, favSongs, index);
      },
    );
  }

  Widget _buildArtistsTab(AudioPlayerManager manager) {
    if (_selectedArtistFilter != null) {
      final artistSongs = _allSongs
          .where((s) => manager.getSongArtist(s) == _selectedArtistFilter)
          .toList();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(CupertinoIcons.chevron_back, color: QiduTheme.accentColor),
                  onPressed: () => setState(() => _selectedArtistFilter = null),
                ),
                Expanded(
                  child: Text(
                    _selectedArtistFilter!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  "${artistSongs.length} Lagu",
                  style: const TextStyle(color: QiduTheme.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
          const Divider(color: Colors.white12, height: 1),
          Expanded(
            child: ListView.builder(
              physics: const BouncingScrollPhysics(),
              itemCount: artistSongs.length,
              itemBuilder: (context, index) => _buildSongTile(manager, artistSongs[index], artistSongs, index),
            ),
          ),
        ],
      );
    }

    // Group songs by artist
    final Map<String, List<SongModel>> artistsMap = {};
    for (final song in _filteredSongs) {
      final artist = manager.getSongArtist(song);
      artistsMap.putIfAbsent(artist, () => []).add(song);
    }

    final artistList = artistsMap.keys.toList()..sort();

    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      itemCount: artistList.length,
      itemBuilder: (context, index) {
        final artist = artistList[index];
        final count = artistsMap[artist]?.length ?? 0;

        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          leading: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: QiduTheme.cardDark,
              border: Border.all(color: Colors.white10),
            ),
            child: const Icon(CupertinoIcons.person, color: QiduTheme.accentColor, size: 22),
          ),
          title: Text(
            artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 15),
          ),
          subtitle: Text(
            "$count Lagu",
            style: const TextStyle(color: QiduTheme.textSecondary, fontSize: 13),
          ),
          trailing: const Icon(CupertinoIcons.chevron_forward, color: QiduTheme.textSecondary, size: 16),
          onTap: () {
            setState(() => _selectedArtistFilter = artist);
          },
        );
      },
    );
  }

  Widget _buildAlbumsTab(AudioPlayerManager manager) {
    if (_selectedAlbumFilter != null) {
      final albumSongs = _allSongs
          .where((s) => manager.getSongAlbum(s) == _selectedAlbumFilter)
          .toList();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(CupertinoIcons.chevron_back, color: QiduTheme.accentColor),
                  onPressed: () => setState(() => _selectedAlbumFilter = null),
                ),
                Expanded(
                  child: Text(
                    _selectedAlbumFilter!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  "${albumSongs.length} Lagu",
                  style: const TextStyle(color: QiduTheme.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
          const Divider(color: Colors.white12, height: 1),
          Expanded(
            child: ListView.builder(
              physics: const BouncingScrollPhysics(),
              itemCount: albumSongs.length,
              itemBuilder: (context, index) => _buildSongTile(manager, albumSongs[index], albumSongs, index),
            ),
          ),
        ],
      );
    }

    // Group songs by album
    final Map<String, List<SongModel>> albumsMap = {};
    for (final song in _filteredSongs) {
      final album = manager.getSongAlbum(song);
      albumsMap.putIfAbsent(album, () => []).add(song);
    }

    final albumList = albumsMap.keys.toList()..sort();

    return GridView.builder(
      padding: const EdgeInsets.all(16),
      physics: const BouncingScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 0.8,
        crossAxisSpacing: 14,
        mainAxisSpacing: 14,
      ),
      itemCount: albumList.length,
      itemBuilder: (context, index) {
        final album = albumList[index];
        final songs = albumsMap[album]!;
        final firstSong = songs.first;

        return GestureDetector(
          onTap: () {
            setState(() => _selectedAlbumFilter = album);
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: QueryArtworkWidget(
                    id: firstSong.id,
                    type: ArtworkType.AUDIO,
                    artworkWidth: double.infinity,
                    artworkHeight: double.infinity,
                    artworkFit: BoxFit.cover,
                    nullArtworkWidget: Container(
                      color: QiduTheme.cardDark,
                      child: const Center(
                        child: Icon(
                          CupertinoIcons.square_stack_3d_down_right,
                          color: QiduTheme.textSecondary,
                          size: 40,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                album,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              Text(
                manager.getSongArtist(firstSong),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: QiduTheme.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSongTile(
    AudioPlayerManager manager,
    SongModel song,
    List<SongModel> playlistContext,
    int index, {
    Widget? dragHandle,
    VoidCallback? onRemoveFromPlaylist,
  }) {
    final isSelected = _selectedSongIds.contains(song.id);

    return SongTile(
      manager: manager,
      song: song,
      isSelectionMode: _isSelectionMode,
      isSelected: isSelected,
      trailingDragHandle: dragHandle,
      onRemoveFromPlaylist: onRemoveFromPlaylist,
      onAddToPlaylist: () => showPlaylistPickerSheet(context, [song]),
      onEditAudio: () => showDialog(
        context: context,
        builder: (_) => MetadataEditorDialog(song: song),
      ),
      onDeleteFile: () => _deleteSong(manager, song),
      onLongPress: () => _toggleSongSelection(song.id),
      onTap: () {
        if (_isSelectionMode) {
          _toggleSongSelection(song.id);
          return;
        }
        if (_searchController.text.isNotEmpty &&
            _selectedTabIndex == 0 &&
            _allSongs.isNotEmpty) {
          final fullIndex = _allSongs.indexWhere((s) => s.id == song.id);
          manager.setPlaylist(_allSongs, initialIndex: fullIndex != -1 ? fullIndex : 0);
        } else {
          manager.setPlaylist(playlistContext, initialIndex: index);
        }
      },
    );
  }
}
