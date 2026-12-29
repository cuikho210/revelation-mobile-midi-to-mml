import 'dart:convert';
import 'dart:typed_data';

import 'package:dart_melty_soundfont/synthesizer.dart';
import 'package:dart_melty_soundfont/synthesizer_settings.dart';

import '../conversion.dart';

typedef RenderJob = ({ByteData font, List<Part> parts});

Uint8List render(RenderJob job) {
  const rate = 22050;
  final events = <({int ms, bool on, Voice voice})>[];
  for (final part in job.parts) {
    for (final cue in part.cues) {
      for (final voice in cue.voices) {
        if (voice.volume == 0) continue;
        events.add((ms: cue.startMs, on: true, voice: voice));
        events.add((ms: cue.endMs, on: false, voice: voice));
      }
    }
  }
  if (events.isEmpty) throw const FormatException('No audible notes.');
  events.sort(
    (a, b) => a.ms != b.ms
        ? a.ms.compareTo(b.ms)
        : a.on == b.on
        ? 0
        : a.on
        ? 1
        : -1,
  );
  if (events.last.ms > 1800000) {
    throw const FormatException('Preview supports up to 30 minutes.');
  }
  final synth = Synthesizer.loadByteData(
    job.font,
    SynthesizerSettings(sampleRate: rate, enableReverbAndChorus: false),
  );
  final samples = (events.last.ms + 500) * rate ~/ 1000;
  final wav = ByteData(44 + 2 * samples);
  void label(int offset, String value) =>
      wav.buffer.asUint8List().setAll(offset, ascii.encode(value));
  void word(int offset, int value) =>
      wav.setUint32(offset, value, Endian.little);
  label(0, 'RIFF');
  word(4, wav.lengthInBytes - 8);
  label(8, 'WAVEfmt ');
  word(16, 16);
  word(20, 0x00010001);
  word(24, rate);
  word(28, rate * 2);
  word(32, 0x00100002);
  label(36, 'data');
  word(40, 2 * samples);
  var cursor = 0;
  void fill(int until) {
    while (cursor < until) {
      final size = (until - cursor).clamp(1, 8192);
      final left = Float32List(size), right = Float32List(size);
      synth.render(left, right);
      for (var i = 0; i < size; i++) {
        final value = ((left[i] + right[i]) * 16384).round().clamp(
          -32768,
          32767,
        );
        wav.setInt16(44 + 2 * cursor++, value, Endian.little);
      }
    }
  }

  // A release on one track must not cut off a longer unison on another.
  final active = List.filled(16 * 128, 0);
  for (final e in events) {
    fill(e.ms * rate ~/ 1000);
    final v = e.voice;
    final id = v.channel * 128 + v.key;
    if (e.on) {
      active[id]++;
      synth.processMidiMessage(
        channel: v.channel,
        command: 192,
        data1: v.program,
        data2: 0,
      );
      synth.noteOn(
        channel: v.channel,
        key: v.key,
        velocity: (v.volume * 127 / 15).round(),
      );
    } else if (--active[id] == 0) {
      synth.noteOff(channel: v.channel, key: v.key);
    }
  }
  fill(samples);
  return wav.buffer.asUint8List();
}
