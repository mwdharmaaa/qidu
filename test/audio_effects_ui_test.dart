import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:provider/provider.dart';
import 'package:qidu/services/audio_player_manager.dart';
import 'package:qidu/views/equalizer/equalizer_screen.dart';
import 'package:qidu/views/equalizer/widgets/bass_boost_card.dart';
import 'package:qidu/views/equalizer/widgets/spatial_audio_card.dart';
import 'package:qidu/views/home/widgets/metadata_editor_dialog.dart';
import 'package:qidu/views/stats/minute_track_screen.dart';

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
        'bassBoostActive': true,
        'virtualizerActive': true,
      };
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(justAudioChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(effectsChannel, null);
  });

  testWidgets('BassBoostCard and SpatialAudioCard update AudioPlayerManager state',
      (tester) async {
    final manager = AudioPlayerManager();

    await tester.pumpWidget(
      ChangeNotifierProvider<AudioPlayerManager>.value(
        value: manager,
        child: MaterialApp(
          home: Scaffold(
            body: Consumer<AudioPlayerManager>(
              builder: (_, watched, __) => ListView(
                children: [
                  BassBoostCard(manager: watched),
                  SpatialAudioCard(manager: watched),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Bass Boost'), findsOneWidget);
    expect(find.text('Spatial & Surround Sound'), findsOneWidget);
    expect(find.text('Dolby Atmos'), findsOneWidget);

    await tester.tap(find.text('Dolby Atmos'));
    await tester.pumpAndSettle();

    expect(manager.audioEffects.surroundEnabled, isTrue);
    expect(manager.audioEffects.spatialMode, SpatialSoundMode.dolbyAtmos);
    expect(find.text('Depth'), findsOneWidget);

    await tester.tap(find.byType(CupertinoSwitch).first);
    await tester.pumpAndSettle();

    expect(manager.audioEffects.bassBoostEnabled, isTrue);
    expect(find.text('Deep'), findsOneWidget);
  });

  testWidgets('MinuteTrackScreen renders empty state and update-proof backup card',
      (tester) async {
    final manager = AudioPlayerManager();

    await tester.pumpWidget(
      ChangeNotifierProvider<AudioPlayerManager>.value(
        value: manager,
        child: const MaterialApp(
          home: MinuteTrackScreen(),
        ),
      ),
    );

    expect(find.text('Minute Track'), findsOneWidget);
    expect(find.text('TOTAL LISTENING TIME'), findsOneWidget);
    expect(find.text('Update-Proof Storage'), findsOneWidget);
    expect(find.text('Sync Persistent Backup'), findsOneWidget);
  });

  testWidgets('MetadataEditorDialog switches to Crop Audio tab and renders range controls',
      (tester) async {
    final manager = AudioPlayerManager();
    final song = SongModel({
      '_id': 123,
      '_data': '/storage/emulated/0/Music/Sample.mp3',
      'title': 'Sample Track',
      'artist': 'Sample Artist',
      'album': 'Sample Album',
      'duration': 120000,
    });

    await tester.pumpWidget(
      ChangeNotifierProvider<AudioPlayerManager>.value(
        value: manager,
        child: MaterialApp(
          home: Scaffold(
            body: MetadataEditorDialog(song: song),
          ),
        ),
      ),
    );

    expect(find.text('Edit Audio'), findsOneWidget);
    expect(find.text('Tag Info'), findsOneWidget);
    expect(find.text('Crop Audio'), findsOneWidget);

    await tester.tap(find.text('Crop Audio'));
    await tester.pumpAndSettle();

    expect(find.byType(RangeSlider), findsOneWidget);
    expect(find.text('START'), findsOneWidget);
    expect(find.text('CLIP'), findsOneWidget);
    expect(find.text('END'), findsOneWidget);
    expect(find.text('Preview'), findsOneWidget);
  });

  testWidgets('EqualizerScreen renders BassBoostCard and SpatialAudioCard once below equalizer',
      (tester) async {
    final manager = AudioPlayerManager();

    await tester.pumpWidget(
      ChangeNotifierProvider<AudioPlayerManager>.value(
        value: manager,
        child: const MaterialApp(
          home: EqualizerScreen(),
        ),
      ),
    );

    expect(find.byType(BassBoostCard, skipOffstage: false), findsOneWidget);
    expect(find.byType(SpatialAudioCard, skipOffstage: false), findsOneWidget);
  });
}
