import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

import 'instruments.dart';

typedef Note = ({
  int start,
  int end,
  int key,
  int velocity,
  int channel,
  int program,
});

class Track {
  Track(this.name, this.notes);
  final String name;
  final List<Note> notes;
  String get instrument =>
      notes.first.channel == 9 ? 'Drum set' : instruments[notes.first.program];

  Track remap(Map<int, int> keys) => Track(name, [
    for (final n in notes)
      (
        start: n.start,
        end: n.end,
        key: keys[n.key] ?? n.key,
        velocity: n.velocity,
        channel: n.channel,
        program: n.program,
      ),
  ]);

  Track merge(Track other) => Track(
    '$name + ${other.name}',
    [...notes, ...other.notes]..sort(_byStart),
  );

  // Move only the surplus so already balanced parts retain their voices.
  List<Track> equalize(Track other) {
    if (notes.length < other.notes.length) {
      return other.equalize(this).reversed.toList();
    }
    final move = (notes.length - other.notes.length) ~/ 2;
    if (move == 0) return [this, other];
    final cut = notes.length - move;
    return [
      Track(name, notes.sublist(0, cut)),
      Track(other.name, [...other.notes, ...notes.skip(cut)]..sort(_byStart)),
    ];
  }

  List<Track> split({bool balance = false}) {
    if (notes.length < 2) {
      throw StateError('Split requires at least two notes.');
    }
    final a = <Note>[], b = <Note>[];
    for (final n in notes) {
      final overlap = a.isNotEmpty && a.last.end > n.start;
      (balance ? (a.length <= b.length ? a : b) : (overlap ? b : a)).add(n);
    }
    if (b.isEmpty) {
      final cut = a.length ~/ 2;
      b.addAll(a.sublist(cut));
      a.removeRange(cut, a.length);
    }
    return [Track('$name A', a), Track('$name B', b)];
  }
}

int _byStart(Note a, Note b) => a.start.compareTo(b.start);

class Song {
  Song(this.ppq, this.tempos, this.tracks);
  final int ppq;
  final SplayTreeMap<int, int> tempos;
  final List<Track> tracks;
}

class _Reader {
  _Reader(this.bytes);
  final Uint8List bytes;
  int pos = 0;
  int read([int size = 1]) {
    if (pos + size > bytes.length) {
      throw const FormatException('Truncated MIDI event');
    }
    var value = 0;
    while (size-- > 0) {
      value = value * 256 + bytes[pos++];
    }
    return value;
  }

  Uint8List take(int length) {
    if (pos + length > bytes.length) {
      throw const FormatException('Truncated MIDI chunk');
    }
    pos += length;
    return Uint8List.sublistView(bytes, pos - length, pos);
  }

  int variable() {
    var v = 0;
    for (var i = 0; i < 4; i++) {
      final b = read();
      v = v * 128 + (b & 127);
      if (b < 128) return v;
    }
    throw const FormatException('Invalid MIDI variable length');
  }

  _Reader chunk(String id) {
    if (latin1.decode(take(4)) != id) {
      throw FormatException('Expected $id MIDI chunk');
    }
    return _Reader(take(read(4)));
  }
}

Song parseMidi(Uint8List bytes) {
  final reader = _Reader(bytes);
  final header = reader.chunk('MThd');
  final format = header.read(2), count = header.read(2), ppq = header.read(2);
  if (format > 1 || ppq == 0 || ppq >= 32768) {
    throw const FormatException(
      'Choose a format 0 or 1 MIDI with metrical timing.',
    );
  }
  final song = Song(ppq, SplayTreeMap.of({0: 120}), []);
  for (var i = 1; i <= count; i++) {
    final track = _parseTrack(reader.chunk('MTrk'), i, song);
    if (track.notes.isNotEmpty) song.tracks.add(track);
  }
  if (song.tracks.isEmpty) {
    throw const FormatException('No playable MIDI notes found.');
  }
  return song;
}

Track _parseTrack(_Reader r, int index, Song song) {
  var name = 'Track $index', tick = 0, status = 0;
  final programs = List.filled(16, 0);
  final notes = <Note>[];
  final open = <int, Queue<({int start, int velocity, int program})>>{};
  void close(int id) {
    final queue = open[id];
    if (queue == null || queue.isEmpty) return;
    final n = queue.removeFirst();
    notes.add((
      start: n.start,
      end: tick,
      key: id % 128,
      channel: id ~/ 128,
      program: n.program,
      velocity: n.velocity,
    ));
  }

  while (r.pos < r.bytes.length) {
    tick += r.variable();
    if (tick > song.ppq * 100000) {
      throw const FormatException('MIDI timeline too long.');
    }
    if (r.pos == r.bytes.length) {
      throw const FormatException('Missing MIDI status.');
    }
    if (r.bytes[r.pos] >= 128) status = r.read();
    if (status == 255) {
      final type = r.read();
      final data = r.take(r.variable());
      status = 0;
      if (type == 47) break;
      if (type == 3 && data.isNotEmpty) {
        name = utf8.decode(data, allowMalformed: true);
      }
      if (type == 81 && data.length == 3) {
        final micros = _Reader(data).read(3);
        if (micros > 0) song.tempos[tick] = (60000000 / micros).round();
      }
      continue;
    }
    if (status == 240 || status == 247) {
      r.take(r.variable());
      status = 0;
      continue;
    }
    if (status < 128 || status >= 240) {
      throw const FormatException('Invalid MIDI status.');
    }
    final kind = status >> 4, channel = status & 15;
    final key = r.read(), value = kind == 12 || kind == 13 ? 0 : r.read();
    if (key >= 128 || value >= 128) {
      throw const FormatException('Invalid MIDI data.');
    }
    final id = channel * 128 + key;
    if (kind == 12) programs[channel] = key;
    if (kind == 9 && value > 0) {
      (open[id] ??= Queue()).add((
        start: tick,
        velocity: value,
        program: programs[channel],
      ));
    } else if (kind == 8 || kind == 9) {
      close(id);
    }
  }
  for (final id in open.keys) {
    while (open[id]!.isNotEmpty) {
      close(id);
    }
  }
  return Track(name, notes..sort(_byStart));
}
