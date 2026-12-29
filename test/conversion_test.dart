import 'dart:typed_data';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:midi_to_mml/midi.dart';
import 'package:midi_to_mml/conversion.dart';
import 'package:midi_to_mml/player/render.dart';

Uint8List midi(List<List<int>> tracks) => Uint8List.fromList([
  ...'MThd'.codeUnits,
  0,
  0,
  0,
  6,
  0,
  tracks.length > 1 ? 1 : 0,
  0,
  tracks.length,
  0,
  96,
  for (final t in tracks) ...[
    ...'MTrk'.codeUnits,
    0,
    0,
    0,
    t.length + 4,
    ...t,
    0,
    255,
    47,
    0,
  ],
]);
const pulse = [0, 144, 60, 100, 96, 128, 60, 0];
void main() {
  test('#1 #7 #18 tempo inside a rest and a held note, separate tracks', () {
    final song = parseMidi(
      midi([
        [48, 255, 81, 3, 15, 66, 64, 48, 255, 81, 3, 7, 161, 32],
        [...pulse, ...pulse],
        [96, ...pulse.skip(1)],
      ]),
    );
    final parts = convert(song, const Options());
    expect(parts.length, 2);
    expect(parts.last.code, 't120r8t60r8t120o4v12c4');
    expect(parts.first.code, 't120o4v12c8t60c8t120c4');
    for (final part in parts) {
      expect(part.cues.last.startMs, 750);
      expect(part.cues.last.endMs, 1250);
    }
  });
  test('#9 running status, zero velocity, short and overlapping same pitch across channels', () {
    final song = parseMidi(
      midi([
        [
          0,
          144,
          60,
          100,
          0,
          60,
          80,
          0,
          145,
          60,
          90,
          1,
          60,
          0,
          0,
          144,
          60,
          0,
          95,
          60,
          0,
        ],
      ]),
    );
    expect(
      song.tracks.single.notes.map((n) => n.end),
      unorderedEquals([1, 1, 96]),
    );
    final part = convert(song, const Options()).single;
    expect(part.cues.single.voices.length, 3);
    expect(':'.allMatches(part.code).length, 2);
    final tiny = convert(
      parseMidi(
        midi([
          [0, 144, 62, 1, 1, 62, 0],
        ]),
      ),
      const Options(),
    ).single;
    expect(tiny.code, 't120o4v1d64');
  });
  test('#4 boost across tracks preserves dynamics and limits', () {
    final song = parseMidi(
      midi([
        pulse,
        [0, 144, 62, 50, 96, 62, 0],
      ]),
    );
    final parts = convert(song, const Options(low: 2, high: 12, boost: true));
    expect(parts.map((p) => p.cues.first.voices.first.volume), [12, 8]);
  });
  test('#2 #6 splitting and merging retain absolute note positions', () {
    final track = parseMidi(
      midi([
        [...pulse, ...pulse, ...pulse],
      ]),
    ).tracks.single;
    for (final balance in [true, false]) {
      final split = track.split(balance: balance);
      expect(split.first.merge(split.last).notes, track.notes);
    }
    final short = Track("short", [track.notes.first]);
    final equal = short.equalize(track);
    expect(equal.map((t) => t.notes.length), [2, 2]);
    expect(equal.first.notes.first, short.notes.first);
    expect(equal.first.equalize(equal.last), equal);
    expect(track.remap({60: 62}).notes.first.key, 62);
  });
  test('#19 reject malformed files, then accept a fresh import', () {
    for (final bytes in [
      Uint8List(0),
      midi([[]]),
      midi([
        [0, 144, 60],
      ]),
    ]) {
      expect(() => parseMidi(bytes), throwsFormatException);
    }
    expect(parseMidi(midi([pulse])).tracks.length, 1);
  });
  test('render bundled SoundFont into non-silent mono WAV', () {
    final parts = convert(parseMidi(midi([pulse])), const Options());
    final wav = render((
      parts: parts,
      font: ByteData.sublistView(
        File('assets/soundfonts/a320-neo.sf2').readAsBytesSync(),
      ),
    ));
    expect(wav.length, 44144);
    expect(wav.skip(44).any((b) => b != 0), isTrue);
  });
}
