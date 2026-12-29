import 'dart:collection';
import 'dart:math';

import 'midi.dart';

class Options {
  const Options({
    this.unit = 64,
    this.gap = 0,
    this.low = 0,
    this.high = 15,
    this.boost = false,
    this.balance = false,
  });
  final int unit, gap, low, high;
  final bool boost, balance;
}

typedef Voice = ({int key, int channel, int program, int volume});
typedef Cue = ({int startMs, int endMs, int from, int to, List<Voice> voices});

class Part {
  Part(this.code, this.cues, this.count);
  final String code;
  final List<Cue> cues;
  final int count;
}

const _names = [
  'c',
  'c+',
  'd',
  'd+',
  'e',
  'f',
  'f+',
  'g',
  'g+',
  'a',
  'a+',
  'b',
];

String _duration(String pitch, int length, int unit) {
  final out = StringBuffer();
  for (var size = unit; size > 0; size >>= 1) {
    while (length >= size) {
      if (out.isNotEmpty && pitch != 'r') out.write('&');
      out.write('$pitch${unit ~/ size}');
      length -= size;
      if (size > 1 && length >= size ~/ 2) {
        out.write('.');
        length -= size ~/ 2;
      }
    }
  }
  return out.toString();
}

List<Part> convert(Song song, Options options) {
  final grid = options.unit;
  if (grid < 4 ||
      grid > 256 ||
      (grid & (grid - 1)) != 0 ||
      options.gap < 0 ||
      options.low < 0 ||
      options.low > options.high ||
      options.high > 15) {
    throw ArgumentError('Invalid conversion options');
  }
  int position(int tick) => (tick * grid / (4 * song.ppq)).round();
  final tempos = SplayTreeMap<int, int>();
  for (final e in song.tempos.entries) {
    tempos[position(e.key)] = e.value;
  }
  int volume(int velocity) => max(
    options.low == 0 && options.high > 0 ? 1 : options.low,
    options.low + (velocity * (options.high - options.low) / 127).round(),
  );
  final peak = song.tracks
      .expand((t) => t.notes)
      .map((n) => volume(n.velocity))
      .fold(0, max);
  final gain = options.boost ? options.high - peak : 0;

  Part encode(Track track) {
    final text = StringBuffer(), cues = <Cue>[];
    var cursor = 0, bpm = 120, octave = -1, velocity = -1, count = 0;
    double time = 0;
    // Advance rests and chords through the very same tempo boundaries.
    void advance(int end, List<Voice> voices) {
      while (cursor < end) {
        final from = text.length;
        if (tempos.containsKey(cursor)) {
          bpm = tempos[cursor]!;
          text.write('t$bpm');
        }
        final next = min(end, tempos.firstKeyAfter(cursor) ?? end);
        final length = next - cursor;
        if (voices.isEmpty) text.write(_duration('r', length, grid));
        for (var i = 0; i < voices.length; i++) {
          final v = voices[i];
          if (i > 0) text.write(':');
          final o = v.key ~/ 12 - 1;
          if (o != octave) {
            text.write('o$o');
            octave = o;
          }
          if (velocity != v.volume) {
            velocity = v.volume;
            text.write('v$velocity');
          }
          final token = _duration(_names[v.key % 12], length, grid);
          count += 1 + '&'.allMatches(token).length;
          text.write(token);
        }
        final start = time.round();
        time += length * 240000 / (grid * bpm);
        cues.add((
          startMs: start,
          endMs: time.round(),
          from: from,
          to: text.length,
          voices: voices,
        ));
        cursor = next;
      }
    }

    final notes = track.notes;
    for (var i = 0; i < notes.length;) {
      final start = position(notes[i].start);
      advance(start, []);
      var end = start + 1;
      final voices = <Voice>[];
      do {
        final n = notes[i++];
        end = max(end, position(n.end));
        // Fold out-of-range octaves without changing the pitch class.
        final key = n.key < 12
            ? n.key + 12
            : n.key >= 120
            ? n.key - 12
            : n.key;
        voices.add((
          key: key,
          channel: n.channel,
          program: n.program,
          volume: volume(n.velocity) + gain,
        ));
      } while (i < notes.length &&
          position(notes[i].start) <= start + options.gap &&
          position(notes[i].start) < end);
      if (i < notes.length) end = min(end, position(notes[i].start));
      advance(end, voices);
    }
    return Part(text.toString(), cues, count);
  }

  return song.tracks.map(encode).toList();
}

String exportSong(Song song, List<Part> parts) => [
  for (var i = 0; i < parts.length; i++)
    '${song.tracks[i].name} • ${song.tracks[i].instrument}\n${parts[i].code}',
].join('\n\n');
