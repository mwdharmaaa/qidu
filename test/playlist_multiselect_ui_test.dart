import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:provider/provider.dart';
import 'package:qidu/services/audio_player_manager.dart';
import 'package:qidu/views/home/widgets/song_selection_bar.dart';
import 'package:qidu/views/home/widgets/song_tile.dart';
import 'package:qidu/views/playlists/playlist_detail_view.dart';
import 'package:qidu/views/playlists/playlists_tab.dart';

SongModel _song(int id, String title) => SongModel({
      '_id': id,
      '_data': '/storage/emulated/0/Music/$title.mp3',
      'title': title,
      'artist': 'Artist $id',
      'album': 'Album $id',
      'duration': 180000,
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const justAudioChannel = MethodChannel('com.ryanheise.just_audio.methods');
  const effectsChannel = MethodChannel('com.qidu.app/audio_effects');

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(justAudioChannel, (call) async {
      if (call.method == 'init') return null;
      return <String, dynamic>{};
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(effectsChannel, (call) async {
      return {
        'bassBoostSupported': true,
        'virtualizerSupported': true,
        'bassBoostActive': false,
        'virtualizerActive': false,
      };
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(justAudioChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(effectsChannel, null);
  });

  testWidgets('hold song enters selection mode and tap selects additional songs',
      (tester) async {
    final manager = AudioPlayerManager();
    final songs = [_song(1, 'First Track'), _song(2, 'Second Track')];
    final selected = <int>{};
    var playedCount = 0;

    await tester.pumpWidget(
      ChangeNotifierProvider<AudioPlayerManager>.value(
        value: manager,
        child: MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) {
              final isSelection = selected.isNotEmpty;
              return Scaffold(
                body: Column(
                  children: [
                    if (isSelection)
                      SongSelectionHeader(
                        selectedCount: selected.length,
                        allSelected: selected.length == songs.length,
                        onToggleSelectAll: () => setState(() {
                          if (selected.length == songs.length) {
                            selected.clear();
                          } else {
                            selected.addAll(songs.map((s) => s.id));
                          }
                        }),
                        onCancel: () => setState(() => selected.clear()),
                      ),
                    Expanded(
                      child: ListView(
                        children: songs
                            .map(
                              (s) => SongTile(
                                manager: manager,
                                song: s,
                                isSelectionMode: isSelection,
                                isSelected: selected.contains(s.id),
                                onLongPress: () => setState(() => selected.add(s.id)),
                                onTap: () {
                                  if (isSelection) {
                                    setState(() {
                                      if (!selected.add(s.id)) {
                                        selected.remove(s.id);
                                      }
                                    });
                                  } else {
                                    playedCount++;
                                  }
                                },
                                onAddToPlaylist: () {},
                                onEditAudio: () {},
                                onDeleteFile: () {},
                              ),
                            )
                            .toList(),
                      ),
                    ),
                    if (isSelection)
                      SongSelectionActionBar(
                        onAddToPlaylist: () {},
                        onPlayNext: () {},
                        onAddToQueue: () {},
                        onToggleFavorite: () {},
                        onDelete: () {},
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );

    // Long press first track enters selection mode
    await tester.longPress(find.text('First Track'));
    await tester.pumpAndSettle();

    expect(find.text('1 lagu dipilih'), findsOneWidget);
    expect(find.text('Playlist'), findsOneWidget);
    expect(find.text('Berikutnya'), findsOneWidget);
    expect(playedCount, 0);

    // Tap second track adds it to selection instead of playing
    await tester.tap(find.text('Second Track'));
    await tester.pumpAndSettle();

    expect(find.text('2 lagu dipilih'), findsOneWidget);
    expect(playedCount, 0);

    // Tap second track again deselects it
    await tester.tap(find.text('Second Track'));
    await tester.pumpAndSettle();

    expect(find.text('1 lagu dipilih'), findsOneWidget);
  });

  testWidgets('PlaylistsTab creates playlist and PlaylistDetailView displays tracks',
      (tester) async {
    final manager = AudioPlayerManager();
    final songs = [_song(10, 'Night Song'), _song(11, 'Dawn Song')];
    final created = await manager.createPlaylist('Chill Mix', initialSongs: songs);
    expect(created, isNotNull);

    String? openedId;
    await tester.pumpWidget(
      ChangeNotifierProvider<AudioPlayerManager>.value(
        value: manager,
        child: MaterialApp(
          home: Scaffold(
            body: PlaylistsTab(
              manager: manager,
              allSongs: songs,
              onOpenPlaylist: (id) => openedId = id,
              onOpenTopPlayed: () {},
            ),
          ),
        ),
      ),
    );

    expect(find.text('Chill Mix'), findsOneWidget);
    expect(find.text('Paling Sering Diputar'), findsOneWidget);

    await tester.tap(find.text('Chill Mix'));
    await tester.pumpAndSettle();
    expect(openedId, created!.id);

    final resolved = manager.songsForPlaylist(created, songs);
    await tester.pumpWidget(
      ChangeNotifierProvider<AudioPlayerManager>.value(
        value: manager,
        child: MaterialApp(
          home: Scaffold(
            body: PlaylistDetailView(
              manager: manager,
              title: created.name,
              songs: resolved,
              customPlaylist: created,
              isSelectionMode: false,
              onBack: () {},
              songTileBuilder: (song, _, __, {dragHandle, onRemoveFromPlaylist}) =>
                  SongTile(
                manager: manager,
                song: song,
                isSelectionMode: false,
                isSelected: false,
                onTap: () {},
                onLongPress: () {},
                onAddToPlaylist: () {},
                onEditAudio: () {},
                onDeleteFile: () {},
                trailingDragHandle: dragHandle,
                onRemoveFromPlaylist: onRemoveFromPlaylist,
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Putar Semua'), findsOneWidget);
    expect(find.text('Acak'), findsOneWidget);
    expect(find.text('Night Song'), findsOneWidget);
    expect(find.text('Dawn Song'), findsOneWidget);
  });
}
