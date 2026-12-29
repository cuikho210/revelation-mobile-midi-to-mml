import 'dart:collection';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:midi_to_mml/highlight.dart';
import 'package:midi_to_mml/player/mml.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:midi_to_mml/main.dart';
import 'package:midi_to_mml/midi.dart';

void main() {
  test('#19 mobile provider returns bytes without a path', () async {
    final data = Uint8List.fromList([1, 2, 3]);
    expect(
      await readPickedFile(
        PlatformFile(name: 'demo.mid', size: 3, bytes: data),
      ),
      data,
    );
    await expectLater(
      readPickedFile(PlatformFile(name: 'empty.mid', size: 0)),
      throwsFormatException,
    );
  });
  testWidgets('highlight follows the playhead on a long track', (tester) async {
    final part = parseMml('c4' * 200);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 200,
            height: 100,
            child: HighlightedMml(part, 99500),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels,
      greaterThan(0),
    );
  });
  for (final size in [const Size(320, 568), const Size(1200, 720)]) {
    testWidgets('Edit, split and configure on $size', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final song = Song(96, SplayTreeMap.of({0: 120}), [
        Track('Long track name for small screens', [
          for (var i = 0; i < 3; i++)
            (
              start: i * 96,
              end: (i + 1) * 96,
              key: 60,
              velocity: 100,
              channel: 0,
              program: 0,
            ),
        ]),
      ]);
      await tester.pumpWidget(MaterialApp(home: Workspace(initial: song)));
      expect(find.text('Copy'), findsOneWidget);
      await tester.tap(find.byTooltip('Track actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Split'));
      await tester.pumpAndSettle();
      expect(song.tracks.length, 2);
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Conversion settings'), findsOneWidget);
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
