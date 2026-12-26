import 'dart:math';

import 'package:flutter/material.dart';

import '../engine/hidden_words.dart';
import '../net/session.dart';
import 'app_state.dart';
import 'art.dart';
import 'match.dart';
import 'theme.dart';
import 'widgets.dart';

/// Red, blue, nobody, trap.
const List<Color> kOwnerColors = [
  Color(0xFFD8433B),
  Color(0xFF2F74D0),
  Color(0xFFCDBE9C),
  Color(0xFF1B1B20),
];

String teamName(int t) => t == 0 ? tx('Kırmızı', 'Red') : tx('Mavi', 'Blue');

class WordsView extends StatefulWidget {
  const WordsView(this.session, {super.key});
  final GameSession session;
  @override
  State<WordsView> createState() => _WordsViewState();
}

class _WordsViewState extends State<WordsView> {
  GameSession get s => widget.session;
  late HiddenWordsGame g;
  final _clue = TextEditingController();
  int _count = 2;
  int? _picked;

  /// On a shared device, the turn for which the clue giver said "ready".
  String _ready = '';
  String _stage = '';

  int get me => s.seat;
  bool get mine => me >= 0 && g.waitingFor.contains(me);
  bool get guessing => mine && g.clue != null;
  String get _turnKey => '${g.turn}/${g.log.length}';

  /// The key must not show up while the device is being handed over.
  bool get _covered => s.shared && !g.over && g.clue == null && _ready != _turnKey;

  @override
  void dispose() {
    _clue.dispose();
    super.dispose();
  }

  void _send(Map<String, dynamic> m) => s.send(m);

  void _tap(int i) {
    if (!guessing || g.open[i]) return;
    setState(() => _picked = _picked == i ? null : i);
    if (!s.shared && g.playerCount > (g.solo ? 2 : 4)) _send({'a': 'mark', 'i': i});
  }

  void _giveClue() {
    FocusScope.of(context).unfocus();
    _send({'a': 'clue', 'w': _clue.text, 'n': _count});
  }

  @override
  Widget build(BuildContext context) {
    g = HiddenWordsGame.fromJson(s.view);
    final stage = '$_turnKey${g.clue}${g.guesses}';
    if (stage != _stage) {
      _stage = stage;
      _picked = null;
      if (g.clue != null) {
        _clue.clear();
        _count = 2;
      }
    }
    return LayoutBuilder(
      builder: (context, b) {
        final wide = b.maxWidth > b.maxHeight && b.maxWidth > 760;
        final teams = [_team(0), if (!g.solo) _team(1) else _rival()];
        final panel = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _panel(),
        );
        if (wide) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
            child: Row(
              children: [
                Expanded(child: _grid()),
                const SizedBox(width: 16),
                SizedBox(
                  width: min(360, b.maxWidth * .38),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ...teams.expand((t) => [t, const SizedBox(height: 8)]),
                      Expanded(child: _ClueLog(g)),
                      const SizedBox(height: 10),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxHeight: b.maxHeight * .55),
                        child: SingleChildScrollView(child: panel),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 10),
          child: Column(
            children: [
              Row(spacing: 6, children: [for (final t in teams) Expanded(child: t)]),
              const SizedBox(height: 8),
              Expanded(child: _grid()),
              TextButton.icon(
                onPressed: g.log.isEmpty
                    ? null
                    : () => showPanel<void>(context, (_) => SizedBox(height: 380, child: _ClueLog(g))),
                icon: const Icon(Icons.history, size: 18),
                label: Text(tx('Önceki ipuçları', 'Earlier clues')),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: b.maxHeight * .5),
                child: SingleChildScrollView(child: SizedBox(width: double.infinity, child: panel)),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _grid() => LayoutBuilder(
        builder: (context, b) {
          const gap = 6.0;
          final w = (b.maxWidth - 4 * gap) / 5;
          final h = min((b.maxHeight - 4 * gap) / 5, w * .92);
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: gap,
              children: [
                for (var r = 0; r < 5; r++)
                  Row(
                    spacing: gap,
                    children: [
                      for (var c = 0; c < 5; c++) SizedBox(width: w, height: h, child: _card(r * 5 + c))
                    ],
                  ),
              ],
            ),
          );
        },
      );

  Widget _card(int i) {
    final open = g.open[i];
    final owner = _covered && !open ? -1 : g.key[i];
    final color = owner < 0 ? null : kOwnerColors[owner];
    final picked = _picked == i;
    final marks = g.marks[i] ?? const <int>[];
    final solid = open || (owner == 3);
    final face = solid && color != null ? color : (color == null ? kPaper : Color.lerp(kPaper, color, .28)!);
    final ink = solid && owner != 2 ? kPaper : kInk;
    return Semantics(
      button: guessing && !open,
      label: owner < 0
          ? g.words[i]
          : '${g.words[i]}, ${switch (owner) {
              0 || 1 => teamName(owner),
              2 => tx('boş', 'nobody'),
              _ => tx('tuzak', 'trap'),
            }}',
      child: ExcludeSemantics(
        child: AnimatedContainer(
          key: ValueKey('word-$i'),
          duration: const Duration(milliseconds: 250),
          decoration: BoxDecoration(
            color: face,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: picked ? kSun : (color != null && !open ? color : Colors.transparent),
              width: picked ? 4 : 2.5,
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: guessing && !open ? () => _tap(i) : null,
              child: Stack(
                children: [
                  if (owner >= 0)
                    Positioned(
                        right: 3, top: 3, child: _OwnerMark(owner, solid ? ink : color!, open ? 15 : 12)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          g.words[i],
                          style: TextStyle(
                            color: open ? ink.withValues(alpha: .85) : ink,
                            fontWeight: FontWeight.w800,
                            fontSize: 19,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (marks.isNotEmpty)
                    Positioned(
                      left: 4,
                      right: 4,
                      bottom: 2,
                      child: Text(
                        marks.map((m) => s.names[m]).join(', '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Color(0xFF4A6166), fontSize: 11, fontWeight: FontWeight.w600),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _box(int t, String title, String detail, {required bool active}) => Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: BoxDecoration(
          color: kOwnerColors[t].withValues(alpha: active ? 1 : .38),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: active ? kPaper : Colors.transparent, width: 2),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  Text(
                    detail,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, height: 1.25),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text('${g.remaining(t)}', style: kDisplay.copyWith(fontSize: 30)),
          ],
        ),
      );

  Widget _team(int t) => _box(
        t,
        teamName(t),
        [
          for (final p in g.team(t))
            '${s.names[p]}${g.isGiver(p) ? tx(' (ipucu)', ' (clues)') : ''}${s.online(p) ? '' : tx(' (koptu)', ' (offline)')}',
        ].join(', '),
        active: !g.over && g.turn == t,
      );

  Widget _rival() =>
      _box(1, tx('Rakip', 'Rival'), tx('Her tur bir kelime açar', 'Opens a word each turn'), active: false);

  List<Widget> _panel() {
    if (g.over) {
      final lost = g.solo && g.winnerTeam == 1;
      return [
        ResultBar(
          s,
          lost
              ? tx('Bu sefer olmadı', 'Not this time')
              : g.solo
                  ? tx('Kazandınız!', 'You win!')
                  : tx('${teamName(g.winnerTeam!)} takım kazandı!', '${teamName(g.winnerTeam!)} team wins!'),
          g.trapped
              ? tx('Tuzak kelime seçildi.', 'The trap word was chosen.')
              : tx('Bütün kelimeleri açıldı.', 'All of their words are open.'),
        ),
      ];
    }
    final giver = s.names[g.team(g.turn).firstWhere(g.isGiver)];
    if (_covered) {
      return [
        _hint(
          tx(
            'Cihazı $giver alsın. Diğerleri ekrana bakmasın.',
            'Hand the device to $giver. Everyone else, look away.',
          ),
        ),
        const SizedBox(height: 10),
        FilledButton(
          onPressed: () => setState(() => _ready = _turnKey),
          child: Text(tx('Hazırım, renkleri göster', 'Ready, show the colours')),
        ),
      ];
    }
    if (g.clue == null) {
      if (!mine) return [_hint(tx('$giver ipucu düşünüyor…', '$giver is thinking of a clue…'), soft: true)];
      return [
        _hint(tx('Takımına tek kelimelik ipucu ver', 'Give your team a one-word clue')),
        const SizedBox(height: 8),
        TextField(
          controller: _clue,
          maxLength: 20,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _giveClue(),
          decoration: InputDecoration(labelText: tx('İpucu', 'Clue'), counterText: ''),
        ),
        FieldLabel(tx('Kaç kelime için?', 'For how many words?')),
        ChoiceBar<int>(
          options: {for (var i = 1; i <= 9; i++) i: '$i'},
          value: _count,
          onChanged: (v) => setState(() => _count = v),
        ),
        const SizedBox(height: 10),
        FilledButton(
          onPressed: _clue.text.trim().isEmpty ? null : _giveClue,
          child: Text(tx('İpucunu ver', 'Give the clue')),
        ),
      ];
    }
    final picked = _picked;
    return [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(color: kPaper, borderRadius: BorderRadius.circular(12)),
        child: Row(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(g.clue!, style: kDisplay.copyWith(color: kInk, fontSize: 28)),
              ),
            ),
            const SizedBox(width: 12),
            Text('${g.count}', style: kDisplay.copyWith(color: kOwnerColors[g.turn], fontSize: 32)),
          ],
        ),
      ),
      const SizedBox(height: 8),
      if (!mine)
        _hint(
            tx('${teamName(g.turn)} takım tahmin ediyor',
                'The ${teamName(g.turn).toLowerCase()} team is guessing'),
            soft: true)
      else ...[
        _hint(
          g.guesses < g.count
              ? tx('Bir kelimeye dokun (${g.guesses}/${g.count})', 'Tap a word (${g.guesses}/${g.count})')
              : tx('İstersen bir kelime daha seçebilirsin', 'You may try one extra word'),
        ),
        const SizedBox(height: 8),
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: g.guesses == 0 ? null : () => _send({'a': 'pass'}),
                child: Text(tx('Turu bitir', 'End turn')),
              ),
            ),
            Expanded(
              flex: 2,
              child: FilledButton(
                onPressed: picked == null ? null : () => _send({'a': 'guess', 'i': picked}),
                child: FittedBox(
                  child: Text(
                    picked == null
                        ? tx('Kelimeyi aç', 'Open the word')
                        : tx('Aç: ${g.words[picked]}', 'Open: ${g.words[picked]}'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    ];
  }

  Widget _hint(String text, {bool soft = false}) => Text(
        text,
        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: soft ? kSoft : kSun),
      );
}

/// A shape per owner, so that the colours are not the only sign.
class _OwnerMark extends StatelessWidget {
  const _OwnerMark(this.owner, this.color, this.size);
  final int owner;
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => Drawing(
        (owner, color, size),
        (c, s) => drawOwnerMark(c, owner, s.center(Offset.zero), size, color),
        width: size,
      );
}

class _ClueLog extends StatelessWidget {
  const _ClueLog(this.g);
  final HiddenWordsGame g;
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: kTableDeep, borderRadius: BorderRadius.circular(12)),
        child: g.log.isEmpty
            ? Center(
                child: Text(
                  tx('İpuçları burada görünecek.', 'Clues will appear here.'),
                  style: const TextStyle(color: kMuted),
                ),
              )
            : ListView(
                reverse: true,
                padding: const EdgeInsets.all(12),
                children: [
                  for (final e in g.log.reversed)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 11,
                                height: 11,
                                decoration:
                                    BoxDecoration(color: kOwnerColors[e['t'] as int], shape: BoxShape.circle),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  '${e['c']}, ${e['n']}',
                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                                ),
                              ),
                            ],
                          ),
                          Padding(
                            padding: const EdgeInsets.only(left: 19, top: 3),
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                for (final w in e['w'] as List)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: kOwnerColors[(w as List)[1] as int],
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      g.words[w[0] as int],
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: w[1] == 2 ? kInk : kPaper,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
      );
}
