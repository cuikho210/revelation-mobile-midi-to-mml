import '../conversion.dart';

/// Read a standalone MML track, retaining source offsets for highlighting.
Part parseMml(String source, {int channel = 0, int program = 0}) {
  final code = source.toLowerCase();
  final cues = <Cue>[];
  var pos = 0, octave = 4, volume = 12, tempo = 120, length = 4, count = 0;
  double elapsed = 0;
  Never invalid() => throw FormatException('Invalid MML', source, pos);
  String peek() => pos < code.length ? code[pos] : '';
  bool accept(String symbol) {
    if (peek() != symbol) return false;
    pos++;
    return true;
  }

  int number({int? fallback}) {
    final start = pos;
    while (pos < code.length &&
        code.codeUnitAt(pos) >= 48 &&
        code.codeUnitAt(pos) <= 57) {
      pos++;
    }
    if (start == pos && fallback != null) return fallback;
    return int.tryParse(code.substring(start, pos)) ?? invalid();
  }

  void commands() {
    while (pos < code.length) {
      if (peek().trim().isEmpty) {
        pos++;
        continue;
      }
      switch (peek()) {
        case 't':
          pos++;
          tempo = number();
        case 'l':
          pos++;
          length = number();
        case 'o':
          pos++;
          octave = number();
        case 'v':
          pos++;
          volume = number();
        case '>':
          pos++;
          octave++;
        case '<':
          pos++;
          octave--;
        default:
          return;
      }
      if (tempo < 1 || length < 1 || octave < 0 || octave > 8 || volume > 15) {
        invalid();
      }
    }
  }

  const pitches = {
    'c': 0,
    'd': 2,
    'e': 4,
    'f': 5,
    'g': 7,
    'a': 9,
    'b': 11,
    'r': -1,
  };
  while (pos < code.length) {
    final from = pos;
    commands();
    if (pos == code.length) break;
    final voices = <Voice>[];
    double? duration;
    do {
      commands();
      int? pitch;
      double total = 0;
      do {
        final base = pitches[peek()] ?? invalid();
        pos++;
        final current = base + (accept('+') ? 1 : 0);
        if (pitch != null && pitch != current) invalid();
        pitch = current;
        final divisor = number(fallback: length);
        if (divisor == 0) invalid();
        total += (accept('.') ? 1.5 : 1) / divisor;
        if (base >= 0) count++;
      } while (accept('&'));
      if (duration != null && duration != total) invalid();
      duration = total;
      if (pitch >= 0) {
        voices.add((
          key: 12 * (octave + 1) + pitch,
          volume: volume,
          channel: channel,
          program: program,
        ));
      }
    } while (accept(':'));
    final start = elapsed.round();
    elapsed += duration * 240000 / tempo;
    cues.add((
      startMs: start,
      endMs: elapsed.round(),
      from: from,
      to: pos,
      voices: voices,
    ));
  }
  if (cues.isEmpty) invalid();
  return Part(source, cues, count);
}
