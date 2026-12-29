import 'package:midi_to_mml/player/mml.dart';

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:midi_to_mml/midi.dart';
import 'package:midi_to_mml/conversion.dart';

void main() {
  for (final file in Directory(
    'assets',
  ).listSync().whereType<File>().where((f) => f.path.endsWith('.mid'))) {
    test('Import and convert ${file.path}', () {
      final song = parseMidi(file.readAsBytesSync());
      final parts = convert(song, const Options());
      expect(parts.length, song.tracks.length);
      for (final part in parts) {
        expect(part.cues.first.startMs, 0);
        expect(part.cues.last.endMs, greaterThan(0));
        expect(part.count, greaterThan(0));
        final decoded = parseMml(part.code);
        expect(decoded.count, part.count);
        expect(decoded.cues.last.endMs, closeTo(part.cues.last.endMs, 1));
        if (file.path.contains('FIRE_BIRD')) {
          // #18 Each track must apply every conductor change up to its last note.
          expect(song.tempos.length, greaterThan(1));
          final tempoUnits = {
            for (final tick in song.tempos.keys) (tick * 16 / song.ppq).round(),
          };
          final last = part.cues.last.endMs;
          double ms = 0;
          var tick = 0, bpm = 120;
          final changes = <int>[];
          for (final e in song.tempos.entries) {
            final unit = (e.key * 16 / song.ppq).round();
            ms += (unit - tick) * 60000 / (16 * bpm);
            tick = unit;
            bpm = e.value;
            if (ms.round() < last && tempoUnits.remove(unit)) {
              changes.add(ms.round());
            }
          }
          expect([
            for (final c in part.cues)
              if (part.code[c.from] == 't') c.startMs,
          ], changes);
        }
      }
    });
  }
}
