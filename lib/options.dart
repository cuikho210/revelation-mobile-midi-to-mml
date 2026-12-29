import 'package:material_ui/material_ui.dart';

import 'conversion.dart';

Future<Options?> editOptions(BuildContext context, Options initial) {
  var range = RangeValues(initial.low.toDouble(), initial.high.toDouble());
  var unit = initial.unit, gap = initial.gap;
  var boost = initial.boost, balance = initial.balance;
  return showDialog<Options>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, update) => AlertDialog(
        title: const Text('Conversion settings'),
        scrollable: true,
        content: SizedBox(
          width: 370,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<int>(
                initialValue: unit,
                decoration: const InputDecoration(labelText: 'Smallest note'),
                items: [
                  for (final n in [16, 32, 64, 128, 256])
                    DropdownMenuItem(value: n, child: Text('1/$n')),
                ],
                onChanged: (n) => update(() => unit = n!),
              ),
              const SizedBox(height: 24),
              Text('Chord gap  ·  $gap grid steps'),
              Slider(
                value: gap.toDouble(),
                max: 16,
                divisions: 16,
                onChanged: (n) => update(() => gap = n.round()),
              ),
              Text(
                'Velocity  ·  ${range.start.round()} – ${range.end.round()}',
              ),
              RangeSlider(
                values: range,
                max: 15,
                divisions: 15,
                onChanged: (r) => update(() => range = r),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Boost to maximum'),
                value: boost,
                onChanged: (b) => update(() => boost = b),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Balance notes on split'),
                value: balance,
                onChanged: (b) => update(() => balance = b),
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
            onPressed: () => Navigator.pop(
              context,
              Options(
                unit: unit,
                gap: gap,
                low: range.start.round(),
                high: range.end.round(),
                boost: boost,
                balance: balance,
              ),
            ),
            child: const Text('Apply'),
          ),
        ],
      ),
    ),
  );
}

Future<String?> editText(
  BuildContext context,
  String label,
  String value, {
  int lines = 1,
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(label),
      scrollable: true,
      content: TextFormField(
        initialValue: value,
        autofocus: true,
        maxLines: lines,
        onChanged: (v) => value = v,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, value.trim()),
          child: const Text('Apply'),
        ),
      ],
    ),
  );
}
