import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'conversion.dart';
import 'highlight.dart';
import 'midi.dart';
import 'keymaps.dart';
import 'options.dart';
import 'player/render.dart';

(Song, List<Part>) _importScore((Uint8List, Options) job) {
  final song = parseMidi(job.$1);
  return (song, convert(song, job.$2));
}

void main() => runApp(const MidiApp());

Future<Uint8List> readPickedFile(PlatformFile file) async {
  if (file.bytes != null) return file.bytes!;
  if (!kIsWeb && file.path != null) return file.xFile.readAsBytes();
  throw const FormatException('Unable to read file.');
}

class MidiApp extends StatelessWidget {
  const MidiApp({super.key});
  @override
  Widget build(BuildContext context) {
    ThemeData theme(Brightness b) =>
        ThemeData(colorSchemeSeed: const Color(0xff17695f), brightness: b);
    return MaterialApp(
      title: 'MIDI to MML',
      debugShowCheckedModeBanner: false,
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      home: const Workspace(),
    );
  }
}

class Workspace extends StatefulWidget {
  const Workspace({super.key, this.initial});
  final Song? initial;
  @override
  State<Workspace> createState() => _WorkspaceState();
}

class _WorkspaceState extends State<Workspace> {
  Song? song;
  String title = 'MIDI to MML';
  List<Part> parts = [];
  Options options = const Options();
  int index = 0;
  String? busy;
  AudioPlayer? player;
  ByteData? font;
  bool playing = false, paused = false;
  final position = ValueNotifier<int>(-1);
  Track get track => song!.tracks[index];

  @override
  void initState() {
    super.initState();
    song = widget.initial;
    if (song != null) parts = convert(song!, options);
  }

  @override
  void dispose() {
    player?.dispose();
    position.dispose();
    super.dispose();
  }

  void message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> run(String label, Future<void> Function() action) async {
    if (busy != null) return;
    setState(() => busy = label);
    try {
      await action();
    } catch (e) {
      message(e.toString());
    } finally {
      if (mounted) setState(() => busy = null);
    }
  }

  Future<void> stop() async {
    final old = player;
    player = null;
    playing = paused = false;
    position.value = -1;
    await old?.dispose();
  }

  Future<void> toggle() async {
    if (playing) {
      await player!.pause();
      playing = false;
      paused = true;
      return;
    }
    if (paused) {
      await player!.resume();
      playing = true;
      paused = false;
      return;
    }
    await stop();
    final data =
        font ?? await rootBundle.load('assets/soundfonts/a320-neo.sf2');
    final wav = await compute(render, (font: data, parts: parts));
    if (!mounted) return;
    final audio = AudioPlayer();
    player = audio;
    audio.onPositionChanged.listen((p) {
      if (mounted && player == audio && (playing || paused)) {
        position.value = p.inMilliseconds;
      }
    });
    audio.onPlayerComplete.listen((_) {
      if (mounted && player == audio) {
        setState(() {
          playing = paused = false;
          position.value = -1;
        });
      }
    });
    await audio.play(BytesSource(wav, mimeType: 'audio/wav'));
    playing = true;
  }

  Future<void> load(String name, Uint8List bytes) async {
    final (result, converted) = await compute(_importScore, (bytes, options));
    if (!mounted) return;
    await stop();
    title = name;
    song = result;
    index = 0;
    parts = converted;
  }

  Future<void> open() async {
    // Mobile providers sometimes omit the MIDI MIME type.
    final result = await FilePicker.platform.pickFiles(withData: true);
    if (result != null) {
      final file = result.files.single;
      await load(file.name, await readPickedFile(file));
    }
  }

  Future<void> save() async {
    final bytes = utf8.encode(exportSong(song!, parts));
    final path = await FilePicker.platform.saveFile(
      fileName: '$title.txt',
      bytes: bytes,
    );
    if (path != null) message('Exported ${parts.length} tracks');
  }

  Future<void> edit(String action) async {
    await stop();
    if (!mounted) return;
    final tracks = song!.tracks;
    switch (action) {
      case 'Settings':
        final result = await editOptions(context, options);
        if (result != null) options = result;
      case 'Rename':
        final name = await editText(context, 'Track name', track.name);
        if (name != null && name.isNotEmpty) {
          tracks[index] = Track(name, track.notes);
        }
      case 'Split':
        tracks.replaceRange(
          index,
          index + 1,
          track.split(balance: options.balance),
        );
      case 'Merge' || 'Equalize':
        final target = await showDialog<int>(
          context: context,
          builder: (context) => SimpleDialog(
            title: Text('$action with'),
            children: [
              for (var i = 0; i < tracks.length; i++)
                if (i != index)
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(context, i),
                    child: Text('${i + 1}  ${tracks[i].name}'),
                  ),
            ],
          ),
        );
        if (target == null) return;
        if (action == 'Merge') {
          tracks[index] = track.merge(tracks[target]);
          tracks.removeAt(target);
          if (index > target) index--;
        } else {
          final pair = track.equalize(tracks[target]);
          tracks[index] = pair.first;
          tracks[target] = pair.last;
        }
      case 'Apply keymap':
        final keys = await selectKeymap(
          context,
          track.notes.map((n) => n.key).toSet(),
        );
        if (keys != null) tracks[index] = track.remap(keys);
      case 'Load SoundFont':
        final result = await FilePicker.platform.pickFiles(
          withData: true,
          type: FileType.custom,
          allowedExtensions: ['sf2'],
        );
        if (result != null) {
          font = ByteData.sublistView(
            await readPickedFile(result.files.single),
          );
        }
      case 'Reset SoundFont':
        font = null;
    }
    parts = convert(song!, options);
  }

  Widget icon(String label, IconData glyph, Future<void> Function() action) =>
      IconButton(
        tooltip: label,
        icon: Icon(glyph),
        onPressed: () => run(label, action),
      );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(title, overflow: TextOverflow.ellipsis),
        actions: [
          if (song != null) ...[
            icon('Open MIDI', Icons.folder_open, open),
            icon('Settings', Icons.tune, () => edit('Settings')),
            icon('Export all tracks', Icons.download_outlined, save),
          ],
        ],
      ),
      body: SafeArea(
        child: DropTarget(
          onDragDone: (d) {
            if (d.files.isNotEmpty) {
              run(
                'Opening MIDI',
                () async =>
                    load(d.files.first.name, await d.files.first.readAsBytes()),
              );
            }
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              IgnorePointer(
                ignoring: busy != null,
                child: song == null
                    ? Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            children: [
                              Icon(
                                Icons.graphic_eq_rounded,
                                size: 80,
                                color: colors.primary,
                              ),
                              const SizedBox(height: 24),
                              Text(
                                'Convert a MIDI score',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'Preview and copy tracks for Revelation Mobile.',
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 28),
                              FilledButton.icon(
                                onPressed: () => run('Opening MIDI', open),
                                icon: const Icon(Icons.upload_file),
                                label: const Text('Open MIDI'),
                              ),
                              const SizedBox(height: 12),
                              const Text('Or drop a .mid or .midi file here'),
                            ],
                          ),
                        ),
                      )
                    : editor(colors),
              ),
              if (busy == 'Play all' ||
                  busy == 'Opening MIDI' ||
                  busy == 'Open MIDI')
                Center(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CircularProgressIndicator(),
                          const SizedBox(width: 16),
                          Text(busy!),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget editor(ColorScheme colors) {
    final part = parts[index];
    final tracks = song!.tracks;
    final detail = Column(
      children: [
        Row(
          children: [
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                '${part.count} notes · ${part.code.length} chars',
                style: TextStyle(
                  color: part.count > 3000 ? colors.error : null,
                ),
              ),
            ),
            TextButton.icon(
              icon: const Icon(Icons.copy, size: 18),
              label: const Text('Copy'),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: part.code));
                message('Copied MML');
              },
            ),
            PopupMenuButton<String>(
              tooltip: 'Track actions',
              onSelected: (s) => run(s, () => edit(s)),
              itemBuilder: (_) => [
                for (final s in [
                  'Rename',
                  if (track.notes.length > 1) 'Split',
                  if (parts.length > 1) ...['Merge', 'Equalize'],
                  'Apply keymap',
                  'Load SoundFont',
                  if (font != null) 'Reset SoundFont',
                ])
                  PopupMenuItem(value: s, child: Text(s)),
              ],
            ),
          ],
        ),
        Expanded(
          child: Container(
            width: double.infinity,
            margin: const EdgeInsets.symmetric(horizontal: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(16),
            ),
            child: ValueListenableBuilder(
              valueListenable: position,
              builder: (context, ms, _) =>
                  HighlightedMml(part, ms, key: ObjectKey(part)),
            ),
          ),
        ),
        Row(
          children: [
            icon(
              playing
                  ? 'Pause'
                  : paused
                  ? 'Resume'
                  : 'Play all',
              playing ? Icons.pause : Icons.play_arrow,
              toggle,
            ),
            icon('Stop', Icons.stop, stop),
            Expanded(
              child: ValueListenableBuilder(
                valueListenable: position,
                builder: (context, ms, _) {
                  final duration = parts
                      .map((p) => p.cues.last.endMs)
                      .reduce((a, b) => a > b ? a : b);
                  return Row(
                    children: [
                      Expanded(
                        child: LinearProgressIndicator(
                          value: (ms / duration).clamp(0, 1),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text('${clock(ms < 0 ? 0 : ms)} / ${clock(duration)}'),
                      const SizedBox(width: 16),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, size) {
        if (size.maxWidth >= 760) {
          return Row(
            children: [
              SizedBox(
                width: 268,
                child: ListView.builder(
                  itemCount: tracks.length,
                  itemBuilder: (context, i) => ListTile(
                    selected: i == index,
                    selectedTileColor: colors.secondaryContainer,
                    leading: Text('${i + 1}'),
                    title: Text(
                      tracks[i].name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(tracks[i].instrument),
                    onTap: () => setState(() => index = i),
                  ),
                ),
              ),
              Expanded(child: detail),
            ],
          );
        }
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: DropdownButton<int>(
                isExpanded: true,
                value: index,
                items: [
                  for (var i = 0; i < tracks.length; i++)
                    DropdownMenuItem(
                      value: i,
                      child: Text(
                        '${i + 1}. ${tracks[i].name} · ${tracks[i].instrument}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => index = v!),
              ),
            ),
            Expanded(child: detail),
          ],
        );
      },
    );
  }
}

String clock(int ms) =>
    '${ms ~/ 60000}:${(ms ~/ 1000 % 60).toString().padLeft(2, '0')}';
