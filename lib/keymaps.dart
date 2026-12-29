import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:get_storage/get_storage.dart';
import 'package:material_ui/material_ui.dart';

Map<int, int> decodeKeys(dynamic entries) {
  if (entries is List) {
    entries = <String, dynamic>{
      for (final item in entries) item['midiKey'].toString(): item['value'],
    };
  }
  if (entries is! Map) throw const FormatException('Invalid keymap.');
  final result = <int, int>{};
  for (final entry in entries.entries) {
    final key = int.tryParse(entry.key.toString()), value = entry.value;
    if (key == null ||
        key < 0 ||
        key > 127 ||
        value is! int ||
        value < 0 ||
        value > 127) {
      throw const FormatException('MIDI keys must be between 0 and 127.');
    }
    result[key] = value;
  }
  return result;
}

Future<Map<int, int>?> selectKeymap(
  BuildContext context,
  Set<int> pitches,
) async {
  await GetStorage.init();
  final storage = GetStorage();
  // Keep the existing preference key and schema so upgrades retain user maps.
  final saved = List<Map<String, dynamic>>.from(
    storage.read<List>('userKeymaps') ?? [],
  );
  final percussion = decodeKeys(
    jsonDecode(
      await rootBundle.loadString('assets/keymap/default-percussion.json'),
    ),
  );
  if (!context.mounted) return null;
  return showDialog<Map<int, int>>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, refresh) {
        Future<void> edit([Map<String, dynamic>? item]) async {
          final keys = item == null
              ? <int, int>{}
              : decodeKeys(item['entries']);
          var name = item?['name'] as String? ?? 'Keymap ${saved.length + 1}';
          final sources = {...pitches, ...keys.keys}.toList()..sort();
          final apply = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Map MIDI keys'),
              content: SizedBox(
                width: 320,
                height: 360,
                child: Column(
                  children: [
                    TextFormField(
                      initialValue: name,
                      decoration: const InputDecoration(
                        labelText: 'Keymap name',
                      ),
                      onChanged: (v) => name = v.trim(),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: ListView.builder(
                        itemCount: sources.length,
                        itemBuilder: (context, i) {
                          final key = sources[i];
                          return Row(
                            children: [
                              Expanded(child: Text('Key $key →')),
                              SizedBox(
                                width: 95,
                                child: TextFormField(
                                  key: ValueKey(key),
                                  initialValue: (keys[key] ?? key).toString(),
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(3),
                                  ],
                                  autovalidateMode:
                                      AutovalidateMode.onUserInteraction,
                                  validator: (v) =>
                                      (int.tryParse(v ?? '') ?? 128) > 127
                                      ? '0–127'
                                      : null,
                                  onChanged: (v) =>
                                      keys[key] = int.tryParse(v) ?? -1,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    if (name.isEmpty ||
                        keys.values.any((v) => v < 0 || v > 127)) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Check keymap name and MIDI key range.',
                          ),
                        ),
                      );
                      return;
                    }
                    Navigator.pop(context, true);
                  },
                  child: const Text('Save and apply'),
                ),
              ],
            ),
          );
          if (apply != true) return;
          final record =
              item ??
              {
                'id': DateTime.now().microsecondsSinceEpoch.toString(),
                'isDefault': false,
              };
          record['name'] = name;
          record['entries'] = {
            for (final e in keys.entries) e.key.toString(): e.value,
          };
          if (item == null) saved.add(record);
          await storage.write('userKeymaps', saved);
          if (context.mounted) Navigator.pop(context, keys);
        }

        return SimpleDialog(
          title: const Text('Apply keymap'),
          children: [
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, percussion),
              child: const Text('Default percussion'),
            ),
            for (final item in saved)
              ListTile(
                title: Text(item['name']),
                onTap: () =>
                    Navigator.pop(context, decodeKeys(item['entries'])),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Edit',
                      onPressed: () => edit(item),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    IconButton(
                      tooltip: 'Delete',
                      onPressed: () async {
                        final remove = await showDialog<bool>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: Text('Delete ${item['name']}?'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: const Text('Cancel'),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(context, true),
                                child: const Text('Delete'),
                              ),
                            ],
                          ),
                        );
                        if (remove == true && context.mounted) {
                          refresh(() => saved.remove(item));
                          await storage.write('userKeymaps', saved);
                        }
                      },
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ),
              ),
            SimpleDialogOption(
              onPressed: edit,
              child: const Text('Create keymap'),
            ),
          ],
        );
      },
    ),
  );
}
