import 'package:flutter_test/flutter_test.dart';
import 'package:midi_to_mml/keymaps.dart';
import 'package:midi_to_mml/player/mml.dart';

void main() {
  test('Keymap compatibility and validation', () {
    expect(decodeKeys({'38': 37}), {38: 37});
    expect(
      decodeKeys([
        {'midiKey': 38, 'value': 37},
      ]),
      {38: 37},
    );
    expect(() => decodeKeys({'38': 128}), throwsFormatException);
  });
  test('Parse dotted ties, octave shifts, chord and tempo', () {
    final part = parseMml('t120o4v8c+4.&c+8:>e2t60r4');
    expect(part.cues.first.voices.map((v) => v.key), [61, 76]);
    expect(part.cues.first.endMs, 1000);
    expect(part.cues.last.endMs, 2000);
    for (final code in ['t0c', 'o9c', 'c4&d4', 'c4:', 'v16r4']) {
      expect(() => parseMml(code), throwsFormatException);
    }
  });
}
