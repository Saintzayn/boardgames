import 'dart:math';

import 'package:flutter/material.dart';

import '../engine/vault.dart';
import '../net/session.dart';
import 'app_state.dart';
import 'art.dart';
import 'match.dart';
import 'retro.dart';
import 'theme.dart';
import 'vault_art.dart';
import 'widgets.dart';

String heroName(int h) => switch (h) {
      0 => tx('Şövalye', 'Knight'),
      1 => tx('Büyücü', 'Mage'),
      2 => tx('İzci', 'Scout'),
      3 => tx('Haydut', 'Rogue'),
      4 => tx('Rahip', 'Cleric'),
      _ => tx('Barbar', 'Barbarian'),
    };

String heroText(int h) => switch (h) {
      0 => tx('Yardımsız dövüşte +1 güç. Kaçamazsa 1 can az kaybeder.',
          '+1 when fighting alone. Loses 1 heart less when caught.'),
      1 => tx('Attığı iksir ve tılsımlar 2 puan daha güçlü.', 'Brews and charms are 2 stronger.'),
      2 => tx('Kapıların arkasını görür. Dövüşte +1, kaçarken +2.',
          'Sees what is behind the doors. +1 in fights, +2 to escape.'),
      3 => tx('5 altın fazla başlar, 2 altın pahalı satar. Tek başına kazanınca 1 ganimet fazla alır.',
          'Starts with 5 extra gold, sells for 2 more, and takes 1 extra loot when winning alone.'),
      4 => tx('Kazandığı her dövüşte 1 can alır. Ölümsüzlere karşı +3.',
          'Heals 1 heart with every win. +3 against the undead.'),
      _ => tx('Eksik her canı için dövüşte +2.', '+2 in fights for every heart lost.'),
    };

String doorName(int d) => tx(kDoors[d].tr, kDoors[d].en);
String lootName(int i) => tx(kLoot[i].tr, kLoot[i].en);
String _coins(int n) => tx('$n altın', '$n gold');

String slotName(String s) => switch (s) {
      'head' => tx('Baş', 'Head'),
      'body' => tx('Gövde', 'Body'),
      'hand' => tx('El', 'Hand'),
      'feet' => tx('Ayak', 'Feet'),
      _ => tx('Takı', 'Charm'),
    };

String lootText(int i) {
  final c = kLoot[i], n = c.power;
  return switch (c.kind) {
    'gear' => [
        if (n > 0) tx('Takınca +$n güç verir.', 'Gives +$n while worn.'),
        if (c.flee > 0) tx('Kaçış zarına +${c.flee}.', '+${c.flee} to escape rolls.'),
        c.slot == 'hand'
            ? (c.hands == 2
                ? tx('İki el ister.', 'Needs both hands.')
                : tx('Tek elle tutulur.', 'Needs one hand.'))
            : tx('Yeri: ${slotName(c.slot)}.', 'Worn on: ${slotName(c.slot)}.'),
      ].join(' '),
    'brew' => tx('Bir dövüşte istediğin tarafa +$n. Başkasının dövüşünde de atabilirsin.',
        '+$n to either side of a fight, even somebody else’s.'),
    'heal' => tx('$n can iyileştirir.', 'Heals $n hearts.'),
    'smoke' => tx('Dövüşten zar atmadan kaçırır.', 'Gets you out of a fight without a roll.'),
    'level' => tx('1 seviye atlatır. Son seviyeyi vermez.', 'Gives 1 level, but not the last one.'),
    'rage' => tx('Dövüşteki canavara +$n. Canavar 1 ganimet fazla bırakır.',
        '+$n to the monster in a fight. It drops 1 more loot.'),
    'horn' => tx('Dövüşe ikinci bir canavar çağırır.', 'Calls a second monster into the fight.'),
    'wound' => tx('Kendi turunda at: seçtiğin rakip 1 can kaybeder.',
        'On your turn: a rival of your choice loses 1 heart.'),
    'decay' => tx('Kendi turunda at: seçtiğin rakip en iyi eşyasını kaybeder.',
        'On your turn: a rival of your choice loses their best item.'),
    _ => tx('Kendi turunda at: seçtiğin rakip 1 seviye kaybeder.',
        'On your turn: a rival of your choice loses 1 level.'),
  };
}

String doorText(int d) {
  final c = kDoors[d];
  if (c.kind != DoorKind.monster) {
    return switch (c.effect) {
      'hurt' => tx('1 can kaybettin.', 'You lost 1 heart.'),
      'rust' => tx('En iyi eşyan çürüdü.', 'Your best item rusted away.'),
      'forget' => tx('1 seviye kaybettin.', 'You lost 1 level.'),
      'steal' => tx('Altınının yarısı gitti.', 'Half your gold is gone.'),
      'burn' => tx('Elindeki 2 kart yandı.', '2 cards of your hand burned.'),
      'heal' => tx('2 can iyileştin.', 'You healed 2 hearts.'),
      'chest' => tx('2 ganimet buldun.', 'You found 2 loot cards.'),
      'gold' => tx('5 altın buldun.', 'You found 5 gold.'),
      _ => tx('1 seviye atladın.', 'You gained 1 level.'),
    };
  }
  return [
    if (c.undead) tx('Ölümsüz.', 'Undead.'),
    if (c.ward) tx('Eldeki silahlar işlemez.', 'Weapons are useless against it.'),
    if (c.harm > 0) tx('Yakalarsa ${c.harm} can alır.', 'Hearts lost if it catches you: ${c.harm}.'),
    switch (c.takes) {
      '' => '',
      'level' => tx('1 seviye de düşürür.', 'Also takes 1 level.'),
      'gold' => tx('Altınının yarısını da alır.', 'Also takes half your gold.'),
      final s => tx('Yakalarsa ${slotName(s).toLowerCase()} eşyanı alır.',
          'Takes your ${slotName(s).toLowerCase()} item if it catches you.'),
    },
  ].where((x) => x.isNotEmpty).join(' ');
}

String vaultLog(GameSession s, Map<String, dynamic> e) {
  final n = s.names[e['p'] as int];
  final to = e['to'] is int ? s.names[e['to'] as int] : '';
  final x = e['n'];
  final card = e['c'] is int ? lootName(e['c'] as int) : '';
  final door = e['d'] is int ? doorName(e['d'] as int) : '';
  return switch (e['k']) {
    'meet' => tx('$n karşılaştı: $door (şans zarı $x)', '$n met: $door (luck $x)'),
    'join' => tx('$door da dövüşe katıldı', '$door joined the fight'),
    'room' => tx('$n buldu: $door', '$n found: $door'),
    'play' => tx('$n attı: $card (${x == 1 ? 'kahramana' : 'canavara'})',
        '$n played $card (${x == 1 ? 'for the hero' : 'for the monster'})'),
    'smoke' => tx('$n dumanın içinde kayboldu', '$n vanished in smoke'),
    'ask' => tx('$n yardım istedi: $to ($x ganimet)', '$n asked $to for help ($x loot)'),
    'help' => tx('$n, $to oyuncusuna katıldı', '$n joined $to'),
    'refuse' => tx('$n, $to oyuncusuna yardım etmedi', '$n refused to help $to'),
    'beat' => tx('$n yendi: $door (+$x ganimet, +${_coins(e['g'] as int)})',
        '$n beat: $door (+$x loot, +${_coins(e['g'] as int)})'),
    'fled' => tx('$n $x attı ve kaçtı', '$n rolled $x and escaped'),
    'caught' => tx('$n $x attı, kaçamadı', '$n rolled $x and was caught'),
    'lose' => tx('$n kaybetti: $card', '$n lost: $card'),
    'fall' => tx('$n yere düştü, elindeki kartları kaybetti', '$n fell and lost the whole hand'),
    'level' => tx('$n $x. seviyeye çıktı', '$n reached level $x'),
    'heal' => tx('$n $x can iyileşti', '$n healed $x'),
    'sell' => tx('$n sattı: $card (${_coins(x as int)})', '$n sold: $card (${_coins(x)})'),
    'wear' => tx('$n taktı: $card', '$n put on: $card'),
    'curse' => tx('$n, $to oyuncusuna attı: $card', '$n used $card on $to'),
    'win' => tx('$n kazandı!', '$n wins!'),
    _ => '',
  };
}

Color _lootColor(int i) => switch (kLoot[i].kind) {
      'gear' => const Color(0xFF3E7F9A),
      'brew' || 'heal' || 'smoke' => const Color(0xFF3F8A55),
      'level' => const Color(0xFF5B4BB7),
      _ => const Color(0xFFB23A2C),
    };

const double kCardRatio = 1.52;

/// The small facts at the foot of a card.
List<(IconData, String)> _facts(bool door, int i) {
  if (!door) {
    final c = kLoot[i];
    return [
      if (c.hands > 0) (Icons.back_hand, '${c.hands}'),
      if (c.flee > 0) (Icons.directions_run, '+${c.flee}'),
      (Icons.paid, '${c.gold}'),
    ];
  }
  final d = kDoors[i];
  return [
    if (d.loot > 0) (Icons.diamond, '${d.loot}'),
    if (d.harm > 0) (Icons.heart_broken, '${d.harm}'),
    if (d.swift > 0) (Icons.directions_run, '-${d.swift}'),
    if (d.undead) (Icons.nights_stay, ''),
  ];
}

/// A card as it lies on the table: picture, name and what it is worth.
class VaultCard extends StatelessWidget {
  const VaultCard.loot(this.card, {super.key, this.width = 84, this.onTap, this.lit = true}) : door = false;
  const VaultCard.door(this.card, {super.key, this.width = 84, this.onTap, this.lit = true}) : door = true;
  final int card;
  final bool door;
  final double width;
  final VoidCallback? onTap;

  /// Cards that cannot be played right now are dimmed.
  final bool lit;

  @override
  Widget build(BuildContext context) {
    final col = !door
        ? _lootColor(card)
        : switch (kDoors[card].kind) {
            DoorKind.monster => const Color(0xFF4A4468),
            DoorKind.trap => const Color(0xFFB23A2C),
            DoorKind.room => const Color(0xFF3F8A63),
          };
    final power = door ? kDoors[card].power : kLoot[card].power;
    final badge = door
        ? (power > 0 ? '$power' : '')
        : switch (kLoot[card].kind) {
            'gear' || 'brew' || 'rage' when power > 0 => '+$power',
            _ => '',
          };
    final w = width;
    return Opacity(
      opacity: lit ? 1 : .72,
      child: Semantics(
        button: onTap != null,
        label: door ? doorName(card) : lootName(card),
        child: Material(
          color: Color.lerp(col, const Color(0xFF262230), .8),
          shape: BeveledRectangleBorder(
              borderRadius: BorderRadius.circular(w * .07),
              side: BorderSide(color: Color.lerp(col, kSun, .3)!, width: max(1.5, w * .022))),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              width: w,
              height: w * kCardRatio,
              child: Column(
                children: [
                  Expanded(
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                radius: .75,
                                colors: [
                                  Color.lerp(col, kPaper, .3)!,
                                  col,
                                  Color.lerp(col, const Color(0xFF262230), .55)!,
                                ],
                                stops: const [0, .5, 1],
                              ),
                            ),
                          ),
                        ),
                        Positioned.fill(
                          child: Drawing((door, card, w), (c, s) {
                            final o = s.center(Offset.zero);

                            final z = s.shortestSide * .84;
                            door ? drawDoorCard(c, card, o, z) : drawLootArt(c, card, o, z);
                          }),
                        ),
                        if (badge.isNotEmpty)
                          Positioned(
                            left: w * .05,
                            top: w * .05,
                            child: Container(
                              padding: EdgeInsets.symmetric(horizontal: w * .06, vertical: w * .02),
                              decoration: BoxDecoration(color: kSun, borderRadius: cut(w * .07)),
                              child: Text(badge,
                                  style: TextStyle(
                                      color: kInk,
                                      fontWeight: FontWeight.w800,
                                      fontSize: w * (w < 56 ? .27 : .17),
                                      height: 1.1)),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (w >= 56)
                    SizedBox(
                      height: w * .36,
                      child: Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: w * .04),
                          child: Text(
                            door ? doorName(card) : lootName(card),
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: kPaper, fontWeight: FontWeight.w600, fontSize: w * .145, height: 1.1),
                          ),
                        ),
                      ),
                    ),
                  if (w >= 56)
                    Container(
                      height: w * .2,
                      color: const Color(0x40000000),
                      child: Center(
                        child: FittedBox(
                          child: Row(
                            children: [
                              for (final (icon, text) in _facts(door, card)) ...[
                                Icon(icon, size: w * .14, color: kSoft),
                                Text(' $text ',
                                    style: TextStyle(
                                        color: kPaper,
                                        fontWeight: FontWeight.w800,
                                        fontSize: w * .13,
                                        height: 1)),
                              ],
                            ],
                          ),
                        ),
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
}

class HeroIcon extends StatelessWidget {
  const HeroIcon(this.hero, {super.key, required this.size});
  final int hero;
  final double size;
  @override
  Widget build(BuildContext context) =>
      Drawing(('hero', hero, size), (c, s) => drawHero(c, hero, s.center(Offset.zero), size), width: size);
}

class _Hearts extends StatelessWidget {
  const _Hearts(this.n);
  final int n;
  @override
  Widget build(BuildContext context) => Semantics(
        label: tx('$n can', '$n hearts'),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < kHearts; i++)
              Icon(Icons.favorite, size: 13, color: i < n ? kCoral : const Color(0x55888888)),
          ],
        ),
      );
}

class VaultView extends StatefulWidget {
  const VaultView(this.session, {super.key});
  final GameSession session;
  @override
  State<VaultView> createState() => _VaultViewState();
}

class _VaultViewState extends State<VaultView> {
  GameSession get s => widget.session;
  late VaultGame g;

  /// On a shared device, the seat that said it is holding the device.
  int _ready = -1;

  int get me => s.seat;
  bool get mine => me >= 0 && g.waitingFor.contains(me);
  bool get _covered => s.shared && !g.over && g.phase != 'hero' && _ready != me;

  void _send(String a, [Map<String, dynamic> more = const {}]) => s.send({'a': a, ...more});

  @override
  Widget build(BuildContext context) {
    g = VaultGame.fromJson(s.view);
    return LayoutBuilder(
      builder: (context, b) {
        final wide = b.maxWidth > b.maxHeight && b.maxWidth > 560;
        final low = b.maxHeight < 560;
        final panel = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _panel(low),
        );
        final table = CustomPaint(
          painter: const _TablePainter(),
          child: DefaultTextStyle.merge(
              // Light words need a dark edge on the bright stones.
              style: const TextStyle(shadows: [
                Shadow(color: Color(0xE6120E1C), blurRadius: 3),
                Shadow(color: Color(0xB3120E1C), blurRadius: 7),
              ]),
              child: Padding(
                padding: EdgeInsets.fromLTRB(low ? 8 : 12, low ? 6 : 10, low ? 8 : 12, low ? 6 : 10),
                child: Column(
                  children: [
                    if (g.phase != 'hero') ...[_LevelPath(g), const SizedBox(height: 6)],
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, t) {
                          final centre = LayoutBuilder(
                            builder: (context, t) => Center(
                              child: SingleChildScrollView(
                                child: ConstrainedBox(
                                    constraints: const BoxConstraints(maxWidth: 620), child: _table(t)),
                              ),
                            ),
                          );
                          if (g.phase == 'hero') return centre;
                          // Decks stand at the sides of a big table and below on a phone.
                          if (t.maxWidth > 600 && t.maxHeight > 330) {
                            return Row(
                              children: [
                                _piles(door: true, w: 78),
                                const SizedBox(width: 8),
                                Expanded(child: centre),
                                const SizedBox(width: 8),
                                _piles(door: false, w: 78),
                              ],
                            );
                          }
                          if (t.maxHeight < 270) return centre;
                          return Column(
                              children: [Expanded(child: centre), const SizedBox(height: 4), _pileRow()]);
                        },
                      ),
                    ),
                  ],
                ),
              )),
        );
        if (wide) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      Expanded(child: table),
                      if (!low) ...[
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 152,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_showsMat) ...[_mat(me, 60), const SizedBox(width: 10)],
                              Expanded(child: _bag(72)),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                SizedBox(
                  width: low ? min(340, b.maxWidth * .42) : min(380, b.maxWidth * .4),
                  child: low
                      ? ListView(
                          children: [
                            _players(2),
                            const SizedBox(height: 8),
                            if (_showsMat) ...[_mat(me, 44), const SizedBox(height: 6)],
                            _bag(64),
                            const SizedBox(height: 8),
                            panel,
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _players(2),
                            const SizedBox(height: 10),
                            Expanded(child: _Log(s, g)),
                            const SizedBox(height: 10),
                            panel,
                          ],
                        ),
                ),
              ],
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
          child: Column(
            children: [
              _players(g.playerCount == 4 ? 2 : min(3, g.playerCount)),
              const SizedBox(height: 6),
              Expanded(child: table),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => showPanel<void>(context, (_) => SizedBox(height: 420, child: _Log(s, g))),
                child: SizedBox(
                  height: 28,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          g.log.isEmpty ? '' : vaultLog(s, g.log.last),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: kMuted, fontSize: 13),
                        ),
                      ),
                      const Icon(Icons.expand_less, size: 18, color: kMuted),
                    ],
                  ),
                ),
              ),
              if (_showsMat) ...[_mat(me, 44), const SizedBox(height: 6)],
              if (g.phase != 'hero') _bag(68),
              const SizedBox(height: 8),
              panel,
            ],
          ),
        );
      },
    );
  }

  // ---- Players ----

  Widget _players(int cols) {
    final n = g.playerCount;
    return Column(
      spacing: 6,
      children: [
        for (var from = 0; from < n; from += cols)
          Row(
            spacing: 6,
            children: [
              for (var p = from; p < from + cols; p++) Expanded(child: p < n ? _player(p) : const SizedBox()),
            ],
          ),
      ],
    );
  }

  Widget _player(int p) {
    final active = g.waitingFor.contains(p) || (g.phase != 'hero' && !g.over && g.turn == p);
    final ink = active ? kInk : kPaper;
    return Material(
      color: active ? kPaper : kPanel,
      borderRadius: cut(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: g.hero[p] < 0 ? null : () => _showPlayer(p),
        child: Container(
          decoration: BoxDecoration(border: Border(left: BorderSide(color: kSeatColors[p], width: 6))),
          padding: const EdgeInsets.fromLTRB(6, 5, 7, 5),
          child: Row(
            children: [
              if (g.hero[p] >= 0) ...[HeroIcon(g.hero[p], size: 34), const SizedBox(width: 6)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            s.names[p],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: ink, fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                        ),
                        if (s.isBot(p)) Icon(Icons.smart_toy, size: 13, color: ink),
                        if (!s.online(p)) Icon(Icons.wifi_off, size: 13, color: ink),
                      ],
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        children: [
                          Text(
                            tx('Sv ${g.level[p]}', 'Lv ${g.level[p]}'),
                            style: TextStyle(color: ink, fontWeight: FontWeight.w800, fontSize: 16),
                          ),
                          const SizedBox(width: 7),
                          Icon(Icons.shield, size: 13, color: ink),
                          Text(' ${g.power(p)}',
                              style: TextStyle(color: ink, fontWeight: FontWeight.w600, fontSize: 14)),
                          const SizedBox(width: 7),
                          _Hearts(g.hearts[p]),
                        ],
                      ),
                    ),
                    if (g.hero[p] < 0)
                      const SizedBox(height: 23)
                    else ...[
                      const SizedBox(height: 3),
                      SizedBox(
                        height: 20,
                        child: FittedBox(
                          alignment: Alignment.centerLeft,
                          child: Row(
                            children: [
                              for (final (icon, n) in [
                                (Icons.paid, g.gold[p]),
                                (Icons.style, g.sizes[p])
                              ]) ...[
                                Icon(icon, size: 13, color: ink),
                                Text(' $n  ',
                                    style: TextStyle(color: ink, fontSize: 13, fontWeight: FontWeight.w600)),
                              ],
                              for (final i in g.gear[p])
                                Container(
                                  margin: const EdgeInsets.only(right: 3),
                                  decoration:
                                      BoxDecoration(color: const Color(0xFF3E7F9A), borderRadius: cut(5)),
                                  child: Drawing(
                                      ('mini', i), (c, s) => drawLootArt(c, i, s.center(Offset.zero), 18),
                                      width: 20),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showPlayer(int p) {
    showPanel<void>(
      context,
      (c) => ListenableBuilder(
        listenable: s,
        builder: (c, _) {
          final h = g.hero[p];
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  HeroIcon(h, size: 72),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.names[p], style: kDisplay.copyWith(fontSize: 24)),
                        Text(
                          '${heroName(h)} · ${_coins(g.gold[p])} · ${tx('${g.sizes[p]} kart', '${g.sizes[p]} cards')}',
                          style: const TextStyle(color: kSoft),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 36),
                ],
              ),
              const SizedBox(height: 10),
              Text(heroText(h), style: const TextStyle(height: 1.35)),
              const SizedBox(height: 14),
              FieldLabel(tx('Üstündekiler', 'Wearing')),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final (slot, i) in _places(p))
                    i == null
                        ? _EmptySlot(slot, 84)
                        : VaultCard.loot(i, onTap: () {
                            Navigator.pop(c);
                            _showLoot(i, worn: p == me);
                          }),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  // ---- The table ----

  Widget _table(BoxConstraints t) {
    if (g.phase == 'hero') return _heroes();
    if (g.fight != null) return _fight(t);
    if (g.phase == 'door') return _doors(t);
    return _outcome(t);
  }

  Widget _title(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text, textAlign: TextAlign.center, style: kDisplay.copyWith(fontSize: 24)),
      );

  Widget _heroes() => LayoutBuilder(
        builder: (context, b) {
          final cols = b.maxWidth > 480 ? 3 : 2;
          return Column(
            children: [
              for (var from = 0; from < kHeroes; from += cols)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 8,
                      children: [for (var h = from; h < from + cols; h++) Expanded(child: _heroTile(h))],
                    ),
                  ),
                ),
            ],
          );
        },
      );

  Widget _heroTile(int h) {
    final by = g.hero.indexOf(h);
    final ink = by == 2 ? kInk : kPaper;
    return Material(
      color: by >= 0 ? kSeatColors[by] : kTile,
      borderRadius: cut(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('hero-$h'),
        onTap: mine && by < 0 ? () => _send('hero', {'i': h}) : null,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            children: [
              HeroIcon(h, size: 54),
              const SizedBox(height: 4),
              Text(by >= 0 ? s.names[by] : heroName(h),
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: ink)),
              const SizedBox(height: 2),
              Text(heroText(h),
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, height: 1.25, color: ink)),
            ],
          ),
        ),
      ),
    );
  }

  static String _hint(int danger) => switch (danger) {
        0 => tx('Sessiz', 'Quiet'),
        1 => tx('Hafif tıkırtı', 'A faint scratching'),
        2 => tx('Hırıltı', 'Growling'),
        _ => tx('Yer titriyor', 'The floor shakes'),
      };

  Widget _doors(BoxConstraints t) {
    final active = mine && !_covered;
    final h = (t.maxHeight - 96).clamp(110.0, 260.0);
    final w = min(h * .72, (min(t.maxWidth, 620) - 24) / 2);
    return Column(
      children: [
        _title(tx('Bir kapı seç', 'Choose a door')),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 24,
          children: [
            for (var i = 0; i < g.hints.length; i++)
              Column(
                children: [
                  Semantics(
                    button: true,
                    label: _hint(g.hints[i]),
                    child: GestureDetector(
                      key: ValueKey('door-$i'),
                      onTap: active ? () => _send('door', {'i': i}) : null,
                      child: Drawing(('door', g.hints[i], w, h),
                          (c, s) => drawVaultDoor(c, (Offset.zero & s).deflate(2), g.hints[i]),
                          width: w, height: h),
                    ),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: w,
                    child: Text(
                      g.doors.isNotEmpty && !_covered ? doorName(g.doors[i]) : _hint(g.hints[i]),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }

  List<(String, int)> _ourSum(Fight f) => [
        if (f.helper == null) ...[
          (tx('Seviye', 'Level'), g.level[g.turn]),
          if (g.gearPower(g.turn) != 0) (tx('Eşya', 'Gear'), g.gearPower(g.turn)),
          if (g.talentPower(g.turn) != 0) (heroName(g.hero[g.turn]), g.talentPower(g.turn)),
        ] else
          for (final p in [g.turn, f.helper!]) (s.names[p], g.side(p)),
        (tx('Şans zarı', 'Luck die'), f.die),
        for (final [p, c, ours] in f.played)
          if (ours == 1) ('${lootName(c)} · ${s.names[p]}', g.playedPower(p, c)),
      ];

  List<(String, int)> _theirSum(Fight f) => [
        for (final m in f.monsters) (doorName(m), g.monsterPower(m)),
        for (final [p, c, ours] in f.played)
          if (ours == 0 && kLoot[c].power > 0) ('${lootName(c)} · ${s.names[p]}', g.playedPower(p, c)),
      ];

  Widget _sum(List<(String, int)> parts, bool ours) => Container(
        width: 142,
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: kTableDeep,
          borderRadius: cut(8),
          border: Border(top: BorderSide(color: ours ? const Color(0xFF55A56B) : kCoral, width: 3)),
        ),
        child: Column(
          children: [
            for (final (text, n) in parts)
              Row(
                children: [
                  Expanded(
                    child: Text(text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, height: 1.4)),
                  ),
                  const SizedBox(width: 6),
                  Text('$n', style: const TextStyle(fontSize: 13, height: 1.4, fontWeight: FontWeight.w800)),
                ],
              ),
          ],
        ),
      );

  Widget _fight(BoxConstraints t) {
    final f = g.fight!;
    final w = (t.maxHeight * .32).clamp(76.0, 190.0);
    final sizes =
        min(w, (min(t.maxWidth, 620) - 90) / (f.monsters.length + (f.helper == null ? 1 : 2)) * .98);
    Widget hero(int p) => Container(
          width: sizes * .92,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(color: kPanel, borderRadius: cut(12)),
          child: Column(
            children: [
              HeroIcon(g.hero[p], size: sizes * .72),
              const SizedBox(height: 4),
              Text(s.names[p],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
        );
    Widget score(int n, bool good) =>
        Text('$n', style: kDisplay.copyWith(fontSize: 42, height: 1.25, color: good ? kSun : kPaper));
    final win = g.winning;
    return Column(
      children: [
        FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    Row(spacing: 6, children: [hero(g.turn), if (f.helper != null) hero(f.helper!)]),
                    const SizedBox(height: 6),
                    score(g.ourPower, win),
                    _sum(_ourSum(f), true),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 60, 10, 0),
                  child: Column(
                    children: [
                      Die(f.die, size: 38),
                      const SizedBox(height: 4),
                      Text(tx('şans', 'luck'), style: const TextStyle(color: kMuted, fontSize: 13)),
                    ],
                  ),
                ),
                Column(
                  children: [
                    Row(spacing: 6, children: [for (final m in f.monsters) VaultCard.door(m, width: sizes)]),
                    const SizedBox(height: 6),
                    score(g.theirPower, !win),
                    _sum(_theirSum(f), false),
                  ],
                ),
              ],
            )),
        const SizedBox(height: 4),
        Text(
          win ? tx('Kahraman önde', 'The hero is ahead') : tx('Canavar önde', 'The monster is ahead'),
          style: TextStyle(fontWeight: FontWeight.w800, color: win ? kSun : kCoral),
        ),
        const SizedBox(height: 6),
        for (final m in f.monsters)
          if (doorText(m).isNotEmpty)
            Text(
              doorText(m),
              textAlign: TextAlign.center,
              style: const TextStyle(color: kSoft, fontSize: 14, height: 1.3),
            ),
        if (!f.guardian)
          Text(
            tx('Ganimet: ${f.loot} kart', 'Loot cards: ${f.loot}'),
            style: const TextStyle(color: kSoft, fontSize: 14, height: 1.3),
          )
        else if (g.scars > 0)
          Text(
            tx('Önceki dövüşlerden ${min(8, g.scars)} yarası var.',
                'Weakened by ${min(8, g.scars)} from earlier fights.'),
            style: const TextStyle(color: kSoft, fontSize: 14, height: 1.3),
          ),
      ],
    );
  }

  /// What came out of the door that was opened last.
  Widget _outcome(BoxConstraints t) {
    final from = g.log.lastIndexWhere((e) => e['k'] == 'meet' || e['k'] == 'room');
    const small = {'wear', 'sell', 'play', 'ask'};
    final lines = [
      if (from >= 0)
        for (final e in g.log.skip(from + 1))
          if (!small.contains(e['k'])) vaultLog(s, e),
    ];
    final d = g.opened;
    return Column(
      children: [
        if (d != null) VaultCard.door(d, width: (t.maxHeight * .42).clamp(76.0, 150.0)),
        const SizedBox(height: 10),
        if (d != null && kDoors[d].kind != DoorKind.monster)
          Text(doorText(d), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
        for (final l in lines.length > 4 ? lines.sublist(lines.length - 4) : lines)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(l, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, height: 1.3)),
          ),
      ],
    );
  }

  // ---- Decks and the hero's mat ----

  /// A deck: its back, or the last card thrown onto a discard pile.
  Widget _pile(String label, int n, double w, {required bool door, bool used = false, int top = -1}) {
    final h = w * kCardRatio;
    final Widget face = used
        ? top < 0
            ? Container(
                decoration: BoxDecoration(
                    borderRadius: cut(w * .1), border: Border.all(color: const Color(0xFF6A638C), width: 2)))
            : door
                ? VaultCard.door(top, width: w, lit: false)
                : VaultCard.loot(top, width: w, lit: false)
        : Drawing(('back', door, w, n > 8), (c, s) {
            for (final k in n > 8 ? const [2.0, 1.0, 0.0] : const [0.0]) {
              drawVaultBack(c, Rect.fromLTWH(k * 1.5, k * 1.5, s.width - 3, s.height - 3), door);
            }
          }, width: w, height: h);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(width: w, height: h, child: face),
        const SizedBox(height: 3),
        SizedBox(
          width: w + 26,
          child: Text('$label $n',
              maxLines: 1,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: kSoft, fontSize: 12.5, fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }

  Widget _guardian(double w) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
                borderRadius: cut(w * .1),
                boxShadow: const [BoxShadow(color: Color(0xAAE8604C), blurRadius: 12)]),
            child: VaultCard.door(g.guardian, width: w),
          ),
          const SizedBox(height: 3),
          Text(tx('Bekçi ${g.monsterPower(g.guardian)}', 'Guardian ${g.monsterPower(g.guardian)}'),
              style: const TextStyle(color: kSun, fontSize: 12.5, fontWeight: FontWeight.w800)),
        ],
      );

  Widget _piles({required bool door, required double w}) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          spacing: 12,
          children: door
              ? [
                  _pile(tx('Kapılar', 'Doors'), g.piles[0], w, door: true),
                  _pile(tx('Açılan', 'Opened'), g.piles[1], w, door: true, used: true, top: g.piles[4]),
                ]
              : [
                  _pile(tx('Ganimet', 'Loot'), g.piles[2], w, door: false),
                  _guardian(w),
                ],
        ),
      );

  Widget _pileRow() => SizedBox(
        height: 86,
        child: FittedBox(
          child: Row(
            spacing: 14,
            children: [
              _pile(tx('Kapılar', 'Doors'), g.piles[0], 46, door: true),
              _pile(tx('Açılan', 'Opened'), g.piles[1], 46, door: true, used: true, top: g.piles[4]),
              _guardian(46),
              _pile(tx('Ganimet', 'Loot'), g.piles[2], 46, door: false),
              _pile(tx('Atılan', 'Used'), g.piles[3], 46, door: false, used: true, top: g.piles[5]),
            ],
          ),
        ),
      );

  bool get _showsMat => me >= 0 && g.hero[me] >= 0 && g.phase != 'hero' && !_covered && !g.over;

  /// Every place on a hero with what is worn there. A big weapon fills both
  /// hands, so then there is only one.
  List<(String, int?)> _places(int p) {
    final hands = g.gear[p].where((i) => kLoot[i].slot == 'hand').toList();
    final used = hands.fold(0, (n, i) => n + kLoot[i].hands);
    int? at(String slot) => g.gear[p].where((i) => kLoot[i].slot == slot).firstOrNull;
    return [
      ('head', at('head')),
      ('body', at('body')),
      for (final i in hands) ('hand', i),
      for (var k = used; k < 2; k++) ('hand', null),
      ('feet', at('feet')),
      ('charm', at('charm')),
    ];
  }

  Widget _mat(int p, double w) => Container(
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: const Color(0xFF3A3650),
          borderRadius: cut(12),
          border: Border.all(color: kSeatColors[p], width: 2),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 5,
            children: [
              GestureDetector(
                onTap: () => _showPlayer(p),
                child: SizedBox(
                  width: w * 1.1,
                  child: Column(
                    children: [
                      HeroIcon(g.hero[p], size: w * 1.05),
                      SizedBox(
                          height: w * .36,
                          child: FittedBox(
                              child: Text(heroName(g.hero[p]),
                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)))),
                    ],
                  ),
                ),
              ),
              for (final (slot, i) in _places(p))
                i == null
                    ? _EmptySlot(slot, w)
                    : VaultCard.loot(i, width: w, onTap: () => _showLoot(i, worn: true)),
            ],
          ),
        ),
      );

  Widget _bag(double w) {
    final hand = _hand(w);
    if (hand is SizedBox && hand.child == null) return hand;
    final n = g.hands[me].length;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 7),
      decoration: BoxDecoration(
        color: const Color(0xFF4A3524),
        borderRadius: cut(12),
        border: Border.all(color: const Color(0xFF8A623C), width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.backpack, size: 14, color: Color(0xFFE9C9A0)),
              Text(tx('  Çantan', '  Your bag'),
                  style:
                      const TextStyle(color: Color(0xFFE9C9A0), fontSize: 13, fontWeight: FontWeight.w600)),
              const Spacer(),
              Text('$n / $kHandLimit',
                  style: TextStyle(
                      color: n > kHandLimit ? kSun : const Color(0xFFE9C9A0),
                      fontSize: 13,
                      fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 3),
          hand,
        ],
      ),
    );
  }

  // ---- The hand ----

  bool _playable(int i) {
    if (!mine) return false;
    final f = g.fight;
    if (f != null) return f.asking == null && g.usable(me, i);
    return switch (kLoot[i].kind) {
      'gear' => true,
      'heal' => g.hearts[me] < kHearts,
      'level' => g.level[me] < kTopLevel,
      'wound' || 'decay' || 'doom' => true,
      _ => false,
    };
  }

  Widget _hand(double w) {
    if (me < 0 || g.phase == 'hero' && s.shared || _covered) return const SizedBox();
    final cards = [...g.hands[me]]..sort();
    if (cards.isEmpty) {
      return SizedBox(
        height: 34,
        child: Center(
            child: Text(tx('Elinde kart yok', 'Your hand is empty'), style: const TextStyle(color: kMuted))),
      );
    }
    return SizedBox(
      height: w * kCardRatio,
      child: Center(
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          shrinkWrap: true,
          itemCount: cards.length,
          separatorBuilder: (_, __) => const SizedBox(width: 6),
          itemBuilder: (_, k) => VaultCard.loot(
            cards[k],
            key: ValueKey('hand-$k'),
            width: w,
            lit: _playable(cards[k]),
            onTap: () => _showLoot(cards[k]),
          ),
        ),
      ),
    );
  }

  void _showLoot(int i, {bool worn = false}) {
    final card = kLoot[i];
    final can = mine && !_covered;
    final f = g.fight;
    showPanel<void>(context, (c) {
      Widget act(String text, String a, Map<String, dynamic> more, {bool main = true}) {
        void go() {
          Navigator.pop(c);
          _send(a, {'c': i, ...more});
        }

        return Padding(
          padding: const EdgeInsets.only(top: 8),
          child: main
              ? FilledButton(onPressed: go, child: Text(text))
              : OutlinedButton(onPressed: go, child: Text(text)),
        );
      }

      final curse = card.kind == 'wound' || card.kind == 'decay' || card.kind == 'doom';
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: VaultCard.loot(i, width: 140)),
          const SizedBox(height: 12),
          Text(lootText(i), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, height: 1.35)),
          const SizedBox(height: 6),
          if (can && f != null && !worn && f.asking == null && g.usable(me, i)) ...[
            if (card.kind == 'brew') ...[
              act(tx('Kahramana ver', 'Help the hero'), 'play', {'side': 1},
                  main: me == g.turn || me == f.helper),
              act(tx('Canavara ver', 'Help the monster'), 'play', {'side': 0},
                  main: me != g.turn && me != f.helper),
            ] else
              act(tx('Oyna', 'Play'), 'play', {'side': 0}),
          ],
          if (can && f == null) ...[
            if (!worn && card.kind == 'gear') act(tx('Tak', 'Put on'), 'wear', {}),
            if (!worn && (card.kind == 'heal' || card.kind == 'level') && _playable(i))
              act(tx('Kullan', 'Use'), 'use', {}),
            if (!worn && curse)
              for (var p = 0; p < g.playerCount; p++)
                if (p != me)
                  act(tx('${s.names[p]} üstünde kullan', 'Use on ${s.names[p]}'), 'use', {'to': p}),
            act(tx('Sat (${_coins(g.sellPrice(me, i))})', 'Sell (${_coins(g.sellPrice(me, i))})'), 'sell',
                {if (worn) 'worn': true},
                main: false),
          ],
        ],
      );
    });
  }

  // ---- What to do now ----

  Widget _say(String text, {bool strong = true}) => Text(
        text,
        style:
            TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: strong ? kSun : kMuted, height: 1.25),
      );

  Widget _buttons(List<Widget> all) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(spacing: 8, children: [for (final w in all) Expanded(child: w)]),
      );

  Widget _big(String text, VoidCallback? go) => FilledButton(
      style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
      onPressed: go,
      child: FittedBox(child: Text(text)));
  Widget _thin(String text, VoidCallback? go) => OutlinedButton(
      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
      onPressed: go,
      child: FittedBox(child: Text(text)));

  List<Widget> _panel(bool low) {
    if (g.over) {
      final w = g.winner!;
      return [
        ResultBar(
          s,
          tx('${s.names[w]} kazandı!', '${s.names[w]} wins!'),
          g.level[w] > kTopLevel
              ? tx('${doorName(g.guardian)} yenildi, hazine onun.', 'The ${doorName(g.guardian)} is beaten.')
              : tx('$kVaultRounds tur doldu, en yüksek seviye kazandı.',
                  'After $kVaultRounds rounds the highest level wins.'),
        ),
      ];
    }
    if (g.phase == 'hero') {
      return [
        _say(
          mine
              ? tx('${s.shared ? '${s.names[me]}, k' : 'K'}ahramanını seç',
                  '${s.shared ? '${s.names[me]}, c' : 'C'}hoose your hero')
              : tx('Diğerleri kahraman seçiyor', 'The others are choosing'),
          strong: mine,
        ),
      ];
    }
    if (_covered) {
      return [
        _say(tx('Sıra ${s.names[me]} oyuncusunda. Cihazı ona ver.', 'Hand the device to ${s.names[me]}.')),
        _buttons([_big(tx('Hazırım', "I'm ready"), () => setState(() => _ready = me))]),
      ];
    }
    if (!mine) {
      final who = g.waitingFor.map((p) => s.names[p]).join(', ');
      return [_say(tx('$who oynuyor', '$who is playing'), strong: false)];
    }
    final f = g.fight;
    if (f != null) return _fightPanel(f);
    final p = me;
    final extras = [
      if (g.hearts[p] < kHearts)
        _thin(tx('İyileş ($kHealCost altın)', 'Heal ($kHealCost gold)'),
            g.gold[p] >= kHealCost ? () => _send('cure') : null),
      if (g.level[p] < kTopLevel)
        _thin(tx('Eğitim ($kTrainCost altın)', 'Train ($kTrainCost gold)'),
            g.gold[p] >= kTrainCost ? () => _send('train') : null),
    ];
    final over = g.hands[p].length - kHandLimit;
    return [
      _say(switch (g.phase) {
        'door' => g.level[p] >= kTopLevel
            ? tx('Bekçiyle dövüşebilirsin: ${doorName(g.guardian)} (${g.monsterPower(g.guardian)})',
                'You may face the ${doorName(g.guardian)} (${g.monsterPower(g.guardian)})')
            : tx('Hazırlan, sonra bir kapı seç', 'Get ready, then choose a door'),
        'after' => tx('Bir kapı daha açabilirsin', 'You may open another door'),
        _ => over > 0
            ? tx('En çok $kHandLimit kart kalabilir: $over kart sat',
                'Keep at most $kHandLimit cards: sell $over')
            : tx('Eşya tak, sat ya da turu bitir', 'Put things on, sell, or end your turn'),
      }),
      Text(tx('Altının: ${g.gold[p]}   Gücün: ${g.power(p)}', 'Gold: ${g.gold[p]}   Power: ${g.power(p)}'),
          style: const TextStyle(color: kSoft)),
      if (extras.isNotEmpty) _buttons(extras),
      if (g.phase == 'door' && g.level[p] >= kTopLevel)
        _buttons([_big(tx('Bekçiyle dövüş', 'Fight the guardian'), () => _send('guardian'))]),
      if (g.phase == 'after')
        _buttons([
          _thin(tx('Odayı ara (1 kart)', 'Search (1 card)'), () => _send('search')),
          _big(tx('Bir kapı daha', 'Another door'), () => _send('again')),
        ]),
      if (g.phase == 'main')
        _buttons([_big(tx('Turu bitir', 'End turn'), over > 0 ? null : () => _send('end'))]),
    ];
  }

  List<Widget> _fightPanel(Fight f) {
    if (f.asking == me) {
      return [
        _say(tx('${s.names[g.turn]} yardım istiyor. Kazanırsanız ${f.share} ganimet senin.',
            '${s.names[g.turn]} asks for help. You get ${f.share} loot if you win.')),
        Text(
          tx('Sen katılırsan: ${g.ourPower + g.side(me)}, canavar: ${g.theirPower}. Kaybederseniz sen de kaçmak zorundasın.',
              'With you: ${g.ourPower + g.side(me)}, monster: ${g.theirPower}. If you lose, you have to escape too.'),
          style: const TextStyle(color: kSoft, height: 1.3),
        ),
        _buttons([
          _thin(tx('Reddet', 'Refuse'), () => _send('answer', {'ok': false})),
          _big(tx('Yardım et', 'Help'), () => _send('answer', {'ok': true})),
        ]),
      ];
    }
    if (me != g.turn) {
      return [
        _say(f.helper == me
            ? tx('Birlikte dövüşüyorsunuz. Kart atacak mısın?', 'You fight together. Play a card?')
            : tx('Dövüşe karışacak mısın?', 'Will you interfere?')),
        _buttons([_big(tx('Kart atmayacağım', 'No card'), () => _send('ready'))]),
      ];
    }
    final canAsk = !f.guardian && f.helper == null && f.refused.length < g.playerCount - 1;
    return [
      _say(g.winning
          ? tx('Öndesin. Hazırsan saldır.', 'You are ahead. Attack when ready.')
          : tx('Gerideysen iksir at, yardım iste ya da kaç.',
              'You are behind: play a brew, ask for help, or run.')),
      _buttons([
        if (canAsk) _thin(tx('Yardım iste', 'Ask for help'), _askPanel),
        g.winning
            ? _big(tx('Saldır', 'Attack'), () => _send('ready'))
            : _big(tx('Kaç (zar ${g.fleeNeed(me)}+)', 'Run (roll ${g.fleeNeed(me)}+)'), () => _send('ready')),
      ]),
    ];
  }

  void _askPanel() {
    final f = g.fight!;
    var share = min(1, f.loot);
    showPanel<void>(
      context,
      (c) => StatefulBuilder(
        builder: (c, set) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tx('Yardım iste', 'Ask for help'), style: kDisplay.copyWith(fontSize: 26)),
            const SizedBox(height: 12),
            FieldLabel(tx('Vereceğin ganimet (${f.loot} karttan)', 'Loot you give away (of ${f.loot})')),
            ChoiceBar<int>(
              options: {for (var i = 0; i <= f.loot; i++) i: '$i'},
              value: share,
              onChanged: (v) => set(() => share = v),
            ),
            const SizedBox(height: 8),
            for (var p = 0; p < g.playerCount; p++)
              if (p != g.turn && !f.refused.contains(p))
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: FilledButton(
                    onPressed: () {
                      Navigator.pop(c);
                      _send('ask', {'p': p, 'n': share});
                    },
                    child: Text(tx('${s.names[p]} (güç ${g.side(p)})', '${s.names[p]} (power ${g.side(p)})')),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _TablePainter extends CustomPainter {
  const _TablePainter();
  @override
  void paint(Canvas canvas, Size size) => Retro.paint(canvas, size, drawVaultTable, facets: .2);
  @override
  bool shouldRepaint(_TablePainter old) => false;
}

/// A place on the mat where nothing is worn yet.
class _EmptySlot extends StatelessWidget {
  const _EmptySlot(this.slot, this.width);
  final String slot;
  final double width;
  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: width * kCardRatio,
        decoration: BoxDecoration(
          color: const Color(0x33000000),
          borderRadius: cut(width * .1),
          border: Border.all(color: const Color(0xFF6A638C), width: 1.5),
        ),
        child: Column(
          children: [
            Expanded(
              child: Drawing(('slot', slot, width),
                  (c, s) => drawSlotHint(c, slot, s.center(Offset.zero), s.shortestSide * .74)),
            ),
            Padding(
              padding: EdgeInsets.only(bottom: width * .1),
              child: Text(slotName(slot),
                  style:
                      TextStyle(color: kSoft, fontSize: max(11, width * .17), fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
}

/// The way down to the guardian: one step per level, with everybody on it.
class _LevelPath extends StatelessWidget {
  const _LevelPath(this.g);
  final VaultGame g;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 44,
        child: Row(
          spacing: 3,
          children: [
            for (var l = 1; l <= kTopLevel + 1; l++)
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: Color.lerp(const Color(0xFF5E7F8A), const Color(0xFF8E2F2F), (l - 1) / kTopLevel),
                    borderRadius: cut(8),
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        left: 5,
                        top: 2,
                        child: l > kTopLevel
                            ? const Icon(Icons.emoji_events, size: 14, color: kSun)
                            : Text('$l',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800, fontSize: 12, color: kPaper)),
                      ),
                      Positioned.fill(
                        left: 3,
                        right: 3,
                        top: 12,
                        bottom: 2,
                        child: FittedBox(
                          child: Row(
                            children: [
                              for (var p = 0; p < g.playerCount; p++)
                                if (g.level[p] == l && g.hero[p] >= 0)
                                  Container(
                                    margin: const EdgeInsets.symmetric(horizontal: 1),
                                    decoration: BoxDecoration(
                                      color: kSeatColors[p],
                                      shape: BoxShape.circle,
                                      border: Border.all(color: g.turn == p ? kSun : kInk, width: 2),
                                    ),
                                    child: HeroIcon(g.hero[p], size: 26),
                                  ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
}

class _Log extends StatelessWidget {
  const _Log(this.s, this.g);
  final GameSession s;
  final VaultGame g;
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: kTableDeep, borderRadius: cut(12)),
        child: ListView(
          reverse: true,
          padding: const EdgeInsets.all(12),
          children: [
            for (final e in g.log.reversed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 4, right: 8),
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(color: kSeatColors[e['p'] as int], shape: BoxShape.circle),
                    ),
                    Expanded(child: Text(vaultLog(s, e), style: const TextStyle(fontSize: 14, height: 1.3))),
                  ],
                ),
              ),
          ],
        ),
      );
}
