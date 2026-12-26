import 'package:flutter/material.dart';

import 'app_state.dart';
import 'art.dart';
import 'theme.dart';

/// The one look every menu choice has: icon, name, one line of explanation.
class OptionTile extends StatelessWidget {
  const OptionTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: onTap == null ? .5 : 1,
        child: Material(
          color: kTile,
          shape:
              const BeveledRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(8)), side: kBronze),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(color: kSun, borderRadius: cut(11)),
                    child: Icon(icon, color: kInk, size: 25),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                        const SizedBox(height: 2),
                        Text(subtitle, style: const TextStyle(color: kSoft, fontSize: 14, height: 1.25)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.chevron_right, color: kSoft),
                ],
              ),
            ),
          ),
        ),
      );
}

/// One choice out of a few, side by side.
class ChoiceBar<T> extends StatelessWidget {
  const ChoiceBar({super.key, required this.options, required this.value, required this.onChanged});
  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, b) {
          final entries = options.entries.toList();
          // Long names get two lines rather than tiny letters.
          final long = entries.any((e) => e.value.length > 9);
          final perRow =
              long && entries.length > 3 && b.maxWidth < 620 ? (b.maxWidth < 330 ? 2 : 3) : entries.length;
          return Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: kTableDeep, borderRadius: cut(13)),
            child: Column(
              children: [
                for (var i = 0; i < entries.length; i += perRow)
                  Row(children: [for (final e in entries.skip(i).take(perRow)) Expanded(child: _choice(e))]),
              ],
            ),
          );
        },
      );

  Widget _choice(MapEntry<T, String> e) => Semantics(
        selected: e.key == value,
        button: true,
        child: Material(
          color: e.key == value ? kSun : Colors.transparent,
          borderRadius: cut(10),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onChanged(e.key),
            child: Container(
              height: 42,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              alignment: Alignment.center,
              child: FittedBox(
                child: Text(
                  e.value,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: e.key == value ? kInk : kPaper,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 7, top: 4),
        child: Text(
          text,
          style: const TextStyle(fontWeight: FontWeight.w600, color: kSoft, fontSize: 14),
        ),
      );
}

String levelName(int level) => switch (level) {
      0 => tx('Kolay', 'Easy'),
      1 => tx('Orta', 'Medium'),
      _ => tx('Zor', 'Hard'),
    };

Map<int, String> get levelOptions => {for (var i = 0; i < 3; i++) i: levelName(i)};

/// A panel for menus: a sheet from the bottom on phones, a window on PCs.
/// [art] puts that game's picture on top.
Future<T?> showPanel<T>(BuildContext context, WidgetBuilder builder, {String? art}) {
  final wide = MediaQuery.sizeOf(context).width >= 700;
  Widget body(BuildContext c) => Stack(
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (art != null)
                Drawing(('banner', art, app.turkish), (cv, s) => drawLid(cv, s, art),
                    height: wide ? 150 : 104),
              Flexible(
                child: SingleChildScrollView(
                  padding:
                      EdgeInsets.fromLTRB(20, 20, 20, 20 + (wide ? 0 : MediaQuery.viewInsetsOf(c).bottom)),
                  child: builder(c),
                ),
              ),
            ],
          ),
          Positioned(
            top: 10,
            right: 10,
            child: IconButton(
              tooltip: tx('Kapat', 'Close'),
              style: IconButton.styleFrom(backgroundColor: kTableDeep, foregroundColor: kPaper),
              onPressed: () => Navigator.of(c).pop(),
              icon: const Icon(Icons.close, size: 21),
            ),
          ),
        ],
      );
  if (wide) {
    return showDialog<T>(
      context: context,
      builder: (c) => Dialog(
        backgroundColor: kPanel,
        clipBehavior: Clip.antiAlias,
        shape:
            const BeveledRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(12)), side: kBronze),
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 500), child: body(c)),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    // Leaves a strip of the game visible, which also closes the sheet.
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .92),
    clipBehavior: Clip.antiAlias,
    builder: (c) => SafeArea(top: false, child: body(c)),
  );
}
