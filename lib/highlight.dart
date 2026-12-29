import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'conversion.dart';

class HighlightedMml extends StatefulWidget {
  const HighlightedMml(this.part, this.ms, {super.key});
  final Part part;
  final int ms;
  @override
  State<HighlightedMml> createState() => _HighlightedMmlState();
}

class _HighlightedMmlState extends State<HighlightedMml> {
  final paragraph = GlobalKey();
  DateTime? manualScroll;
  static const style = TextStyle(
    fontFamily: 'monospace',
    height: 1.65,
    fontSize: 15,
  );

  Cue? current() {
    final cues = widget.part.cues;
    var lo = 0, hi = cues.length;
    while (lo < hi) {
      final mid = (lo + hi) ~/ 2;
      if (cues[mid].endMs <= widget.ms) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return widget.ms >= 0 && lo < cues.length ? cues[lo] : null;
  }

  void reveal(Cue cue) {
    final last = manualScroll;
    if (last != null &&
        DateTime.now().difference(last) < const Duration(seconds: 2)) {
      return;
    }
    final render = paragraph.currentContext?.findRenderObject();
    if (render is! RenderParagraph) return;
    final boxes = render.getBoxesForSelection(
      TextSelection(baseOffset: cue.from, extentOffset: cue.to),
    );
    if (boxes.isNotEmpty) {
      render.showOnScreen(rect: boxes.first.toRect().inflate(5));
    }
  }

  @override
  Widget build(BuildContext context) {
    final code = widget.part.code;
    final cue = current();
    final colors = Theme.of(context).colorScheme;
    if (cue != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) reveal(cue);
      });
    }
    return NotificationListener<UserScrollNotification>(
      onNotification: (event) {
        if (event.direction != ScrollDirection.idle) {
          manualScroll = DateTime.now();
        }
        return false;
      },
      child: SingleChildScrollView(
        child: cue == null
            ? SelectableText(code, style: style)
            : Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: code.substring(0, cue.from)),
                    TextSpan(
                      text: code.substring(cue.from, cue.to),
                      style: TextStyle(
                        backgroundColor: colors.primary,
                        color: colors.onPrimary,
                      ),
                    ),
                    TextSpan(text: code.substring(cue.to)),
                  ],
                ),
                key: paragraph,
                style: style,
              ),
      ),
    );
  }
}
