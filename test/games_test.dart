import 'dart:convert';
import 'dart:math';

import 'package:boardgames/engine/bot.dart';
import 'package:boardgames/engine/catan.dart';
import 'package:boardgames/engine/checkers.dart';
import 'package:boardgames/engine/chess.dart';
import 'package:boardgames/engine/game.dart';
import 'package:boardgames/engine/hidden_words.dart';
import 'package:boardgames/engine/land.dart';
import 'package:boardgames/engine/vault.dart';
import 'package:boardgames/engine/word_list.dart';
import 'package:boardgames/engine/sound_cues.dart';
import 'package:flutter_test/flutter_test.dart';

int perft(ChessGame g, int depth) {
  final moves = g.legalMoves();
  if (depth == 1) return moves.length;
  var n = 0;
  final (b, c, e, h) = (g.board, g.castling, g.ep, g.halfmoves);
  for (final m in moves) {
    g.board = List.of(b);
    g.play(m);
    n += perft(g, depth - 1);
    g
      ..board = b
      ..castling = c
      ..ep = e
      ..halfmoves = h
      ..turn = 1 - g.turn;
  }
  return n;
}

void chessMoves(ChessGame g, String moves) {
  int sq(String s) => (8 - int.parse(s[1])) * 8 + 'abcdefgh'.indexOf(s[0]);
  for (final m in moves.split(' ')) {
    g.apply(g.turn, {'f': sq(m.substring(0, 2)), 't': sq(m.substring(2, 4))});
  }
}

List<int> put(Map<int, int> pieces) => [for (var i = 0; i < 64; i++) pieces[i] ?? 0];

final Matcher refused = throwsA(isA<GameError>());

/// Settles everyone on the first free spots and returns the game at 'roll'.
CatanGame settled(int players, {int seed = 1}) {
  final g = CatanGame(players, random: Random(seed));
  while (g.inSetup) {
    g.phase == 'settle'
        ? g.apply(g.turn, {'a': 'settle', 'v': g.settlementSpots(g.turn).first})
        : g.apply(g.turn, {'a': 'road', 'e': g.roadSpots(g.turn).first});
  }
  return g;
}

void give(CatanGame g, int p, List<int> r) {
  for (var i = 0; i < 5; i++) {
    g.hands[p]![i] += r[i];
    g.bank[i] -= r[i];
    g.handSizes[p] += r[i];
  }
}

void main() {
  group('chess', () {
    test('move generator matches the published node counts', () {
      const cases = {
        'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1': (3, 8902),
        'r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1': (3, 97862),
        '8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1': (4, 43238),
        'r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1': (3, 9467),
      };
      cases.forEach((fen, x) => expect(perft(ChessGame.fen(fen), x.$1), x.$2));
    });

    test('checkmate, stalemate and repetition end the game', () {
      final mate = ChessGame();
      chessMoves(mate, 'f2f3 e7e5 g2g4 d8h4');
      expect((mate.over, mate.winner, mate.history.last), (true, 1, 'Qh4#'));

      final stale = ChessGame.fen('7k/8/5KQ1/8/8/8/8/8 w - - 0 1');
      chessMoves(stale, 'g6f7');
      expect((stale.over, stale.winner, stale.reason), (true, null, 'stalemate'));

      final rep = ChessGame();
      chessMoves(rep, 'g1f3 g8f6 f3g1 f6g8 g1f3 g8f6 f3g1 f6g8');
      expect(rep.reason, 'repetition');
    });

    test('only the player to move can move', () {
      expect(() => ChessGame().apply(1, {'f': 12, 't': 28}), refused);
      expect(() => ChessGame().apply(0, {'f': 52, 't': 28}), refused);
    });
  });

  group('checkers', () {
    test('each side starts with 12 men on dark squares', () {
      final g = CheckersGame();
      expect((g.count(0), g.count(1)), (12, 12));
      expect(g.legalMoves().length, 7);
    });

    test('men move one square diagonally forwards', () {
      final g = CheckersGame.position(put({35: 1, 1: -1}), 0);
      expect(g.legalMoves().map((m) => m[1]).toSet(), {26, 28});
    });

    test('capturing is mandatory, must be finished, but the choice is free', () {
      // 58 can take two pieces, 40 can take one; 63-side pieces may not idle.
      final g = CheckersGame.position(put({58: 1, 51: -1, 37: -1, 40: 1, 33: -1, 62: 1}), 0);
      expect(g.legalMoves().map((m) => m.join('-')).toSet(), {'58-44-30', '40-26'});
      expect(
        () => g.apply(0, {
          'path': [58, 44],
        }),
        refused,
      );
      expect(
        () => g.apply(0, {
          'path': [62, 53],
        }),
        refused,
      );
      g.apply(0, {
        'path': [58, 44, 30],
      });
      expect(g.count(1), 1);
    });

    test('men become kings on the last row, and kings move backwards', () {
      final g = CheckersGame.position(put({10: 1, 62: -2}), 0);
      g.apply(0, {
        'path': [10, 1],
      });
      expect(g.board[1], 2);
      final k = CheckersGame.position(put({28: 2, 35: -1, 7: -1}), 0);
      expect(k.legalMoves(), [
        [28, 42],
      ]);
    });

    test('a player without moves loses', () {
      final g = CheckersGame.position(put({24: -1, 40: 1, 42: 1, 60: 1}), 0);
      // 24 is stuck once 33 is filled and 42 backs it up.
      g.apply(0, {
        'path': [40, 33],
      });
      expect((g.over, g.winner), (true, 0));
    });
  });

  group('colony', () {
    test('the island has 54 corners, 72 edges and no touching 6s and 8s', () {
      final t = Topology.small;
      expect((t.vx.length, t.edges.length, t.coast.length), (54, 72, 30));
      for (var s = 0; s < 30; s++) {
        final g = CatanGame(4, random: Random(s));
        for (var a = 0; a < 19; a++) {
          for (var b = 0; b < 19; b++) {
            if (t.hexesTouch(a, b)) {
              expect([6, 8].contains(g.numbers[a]) && [6, 8].contains(g.numbers[b]), false);
            }
          }
        }
      }
    });

    test('five and six players get the larger island', () {
      final t = Topology.large;
      expect((t.hexX.length, t.vx.length, t.edges.length, t.coast.length), (30, 80, 109, 38));
      for (var s = 0; s < 10; s++) {
        final g = CatanGame(6, random: Random(s));
        expect((g.terrain.length, g.numbers.where((n) => n > 0).length, g.harbors.length), (30, 28, 11));
        final corners = [for (final e in g.harbors.keys) ...t.edges[e]];
        expect(corners.toSet().length, 22); // no corner has two harbours
      }
    });

    test('settlements keep their distance and setup snakes', () {
      final g = CatanGame(3, random: Random(1));
      final order = <int>[];
      while (g.inSetup) {
        if (g.phase == 'settle') {
          order.add(g.turn);
          final v = g.settlementSpots(g.turn).first;
          g.apply(g.turn, {'a': 'settle', 'v': v});
          expect(g.settlementSpots(g.turn).any(Topology.small.neighbours(v).contains), false);
        } else {
          g.apply(g.turn, {'a': 'road', 'e': g.roadSpots(g.turn).first});
        }
      }
      expect(order, [0, 1, 2, 2, 1, 0]);
      expect(g.phase, 'roll');
    });

    test('other hands, cards and stolen resources stay hidden', () {
      final g = settled(3);
      give(g, 1, [1, 0, 0, 0, 0]);
      g.log.add({'k': 'steal', 'p': 0, 'from': 1, 'secret': 2});
      final v = jsonDecode(jsonEncode(g.view(2))) as Json;
      expect((v['hands'] as List)[0], null);
      expect((v['cards'] as List)[1], null);
      expect((v['hands'] as List)[2] != null, true);
      expect(((v['log'] as List).last as Map).containsKey('secret'), false);
      expect(((g.view(1)['log'] as List).last as Map).containsKey('secret'), true);
      expect((g.view(-1)['hands'] as List).every((h) => h == null), true);
    });

    test('trades need agreement and move the right cards', () {
      final g = settled(2);
      g
        ..phase = 'main'
        ..rolled = true;
      give(g, 0, [2, 0, 0, 0, 0]);
      give(g, 1, [0, 0, 0, 0, 1]);
      final before = (g.hands[0]![4], g.hands[1]![0]);
      g.apply(0, {
        'a': 'offer',
        'give': [2, 0, 0, 0, 0],
        'get': [0, 0, 0, 0, 1],
      });
      expect(() => g.apply(0, {'a': 'accept', 'p': 1}), refused);
      g.apply(1, {'a': 'answer', 'ok': true});
      g.apply(0, {'a': 'accept', 'p': 1});
      expect((g.hands[0]![4], g.hands[1]![0]), (before.$1 + 1, before.$2 + 2));
    });

    test('a card bought this turn cannot be played', () {
      final g = settled(2);
      g
        ..phase = 'main'
        ..rolled = true;
      give(g, 0, [0, 0, 1, 1, 1]);
      g.apply(0, {'a': 'buy'});
      for (final k in ['knight', 'roads', 'plenty', 'mono']) {
        expect(() => g.apply(0, {'a': k}), refused);
      }
    });

    test('an opponent settlement cuts the longest road', () {
      final g = CatanGame(2, random: Random(1));
      // Six neighbouring edges along the coast form one straight road.
      final t = Topology.small;
      final used = t.coast.sublist(0, 6);
      final middle = t.edges[used[2]].firstWhere(t.edges[used[3]].contains);
      for (final e in used) {
        g.roads[e] = 0;
      }
      expect(g.roadLength(0), 6);
      g.settlements[middle] = 1;
      expect(g.roadLength(0), 3);
    });
  });

  group('bots', () {
    /// Plays one whole game; every bot move must be legal.
    Game playOut(String id, List<int> levels, int seed) {
      final rng = Random(seed);
      final g = id == 'colony' ? CatanGame(levels.length, random: rng) : gameCatalog[id]!.create(2, 'en');
      for (var i = 0; !g.over; i++) {
        if (i > 9000) throw StateError('the game does not end');
        final p = g.waitingFor.first;
        final view = jsonDecode(jsonEncode(botView(g, p))) as Json;
        g.apply(p, botMove(id, view, p, levels[p], const Duration(milliseconds: 15), rng));
      }
      return g;
    }

    test('finish colony games of every size', () {
      for (var n = 2; n <= 6; n++) {
        playOut('colony', [for (var i = 0; i < n; i++) i % 3], n);
      }
    });

    test('finish property games without anybody going below zero', () {
      for (var n = 2; n <= 6; n++) {
        final g = playOut('land', [for (var i = 0; i < n; i++) i % 3], n) as LandGame;
        expect(g.cash.every((c) => c >= 0), true);
      }
    });

    test('finish vault games of every size', () {
      for (var n = 2; n <= 6; n++) {
        final g = playOut('vault', [for (var i = 0; i < n; i++) i % 3], n) as VaultGame;
        expect(g.winner != null, true);
        expect(g.gold.every((x) => x >= 0) && g.hearts.every((x) => x > 0 && x <= kHearts), true);
      }
    });

    test('medium beats easy at chess and checkers', () {
      for (final id in ['chess', 'checkers']) {
        expect(playOut(id, [0, 1], 1).winner, 1);
        expect(playOut(id, [1, 0], 2).winner, 0);
      }
    });
  });

  group('hidden words', () {
    int find(HiddenWordsGame g, int owner) =>
        [for (var i = 0; i < 25; i++) i].firstWhere((i) => g.key[i] == owner && !g.open[i]);
    int giver(HiddenWordsGame g) => g.waitingFor.single;
    void clue(HiddenWordsGame g, [int n = 1]) => g.apply(giver(g), {'a': 'clue', 'w': 'qwxz', 'n': n});

    test('has enough words in both languages', () {
      for (final l in ['tr', 'en']) {
        expect(wordList(l).length > 240, true);
        expect(wordList(l).every((w) => w.length > 1 && w.length < 12), true);
      }
    });

    test('only the clue givers see the key', () {
      final g = HiddenWordsGame(5, 'tr', random: Random(1));
      for (var seat = -1; seat < 5; seat++) {
        final seen = (g.view(seat)['key'] as List).where((k) => k != -1).length;
        expect(seen, seat == 0 || seat == 1 ? 25 : 0);
      }
      expect((g.remaining(g.turn), g.remaining(1 - g.turn)), (9, 8));
    });

    test('clues must be one word that is not on the table', () {
      final g = HiddenWordsGame(4, 'tr', random: Random(2));
      final s = giver(g);
      for (final bad in ['iki kelime', '', g.words[3], g.words[3].toUpperCase(), '${g.words[4]}lar']) {
        expect(() => g.apply(s, {'a': 'clue', 'w': bad, 'n': 2}), refused);
      }
      expect(() => g.apply(s + 2, {'a': 'clue', 'w': 'qwxz', 'n': 2}), refused);
      clue(g);
      expect(g.waitingFor, [s + 2]);
    });

    test('a team may go on while it is right, up to one extra word', () {
      final g = HiddenWordsGame(4, 'en', random: Random(3));
      final t = g.turn;
      clue(g, 1);
      final p = g.waitingFor.single;
      expect(() => g.apply(p, {'a': 'pass'}), refused);
      g.apply(p, {'a': 'guess', 'i': find(g, t)});
      expect(g.turn, t);
      g.apply(p, {'a': 'guess', 'i': find(g, t)});
      expect((g.turn, g.clue), (1 - t, null));
      clue(g, 3);
      g.apply(g.waitingFor.single, {'a': 'guess', 'i': find(g, 2)});
      expect(g.turn, t);
    });

    test('the trap loses and the last word wins', () {
      final trap = HiddenWordsGame(4, 'en', random: Random(4));
      final t = trap.turn;
      clue(trap);
      trap.apply(trap.waitingFor.single, {'a': 'guess', 'i': find(trap, 3)});
      expect((trap.over, trap.winnerTeam, trap.trapped), (true, 1 - t, true));

      final g = HiddenWordsGame(4, 'en', random: Random(5));
      final w = g.turn;
      clue(g, 9);
      while (!g.over) {
        g.apply(g.waitingFor.single, {'a': 'guess', 'i': find(g, w)});
      }
      expect(g.winnerTeam, w);
    });

    test('a lone team races against the other side', () {
      final g = HiddenWordsGame(2, 'tr', random: Random(6));
      while (!g.over) {
        g.apply(0, {'a': 'clue', 'w': 'qwxz', 'n': 1});
        g.apply(1, {'a': 'guess', 'i': find(g, 2)});
        if (g.remaining(1) == 1) break;
      }
      expect(g.remaining(1), 1);
      g.apply(0, {'a': 'clue', 'w': 'qwxz', 'n': 1});
      g.apply(1, {'a': 'guess', 'i': find(g, 0)});
      g.apply(1, {'a': 'pass'});
      expect((g.over, g.winnerTeam, g.winner), (true, 1, null));
    });
  });

  group('property game', () {
    LandGame start([int n = 3]) {
      final g = LandGame(n, random: Random(1));
      for (var p = 0; p < n; p++) {
        g.apply(p, {'a': 'piece', 'i': p});
      }
      return g;
    }

    void own(LandGame g, int p, List<int> squares) {
      for (final s in squares) {
        g.owner[s] = p;
      }
    }

    test('the board has 22 cities in eight colours', () {
      expect(kSquares.length, kBoardSize);
      expect(
          [for (var c = 0; c < 8; c++) kSquares.where((q) => q.group == c).length], [2, 3, 3, 3, 3, 3, 3, 2]);
      expect(kSquares.where((q) => q.kind == SquareKind.station).length, 4);
      expect(kSquares.where((q) => q.kind == SquareKind.utility).length, 2);
      for (final (i, k) in [
        (0, SquareKind.start),
        (kJailSquare, SquareKind.jail),
        (20, SquareKind.rest),
        (30, SquareKind.toJail),
      ]) {
        expect(kSquares[i].kind, k);
      }
    });

    test('everybody chooses a different piece, in any order', () {
      final g = LandGame(3, random: Random(1));
      g.apply(2, {'a': 'piece', 'i': 5});
      expect(() => g.apply(0, {'a': 'piece', 'i': 5}), refused);
      expect(() => g.apply(0, {'a': 'roll'}), refused);
      g.apply(0, {'a': 'piece', 'i': 1});
      g.apply(1, {'a': 'piece', 'i': 0});
      expect((g.phase, g.waitingFor.single), ('roll', 0));
    });

    test('rent grows with the set, houses and stations', () {
      final g = start();
      own(g, 0, [1]);
      final single = g.rent(1);
      own(g, 0, [2]);
      expect(g.rent(1), single * 2);
      g.level[1] = 1;
      expect(g.rent(1), single * 5);
      own(g, 1, [5, 15]);
      expect(g.rent(5), 50);
      g.pledged.add(5);
      expect(g.rent(5), 0);
    });

    test('houses need the whole colour and go up evenly', () {
      final g = start();
      own(g, 0, [4, 6]);
      expect(() => g.apply(0, {'a': 'build', 's': 4}), refused);
      own(g, 0, [7]);
      g.apply(0, {'a': 'build', 's': 4});
      expect(() => g.apply(0, {'a': 'build', 's': 4}), refused);
      g.apply(0, {'a': 'build', 's': 6});
      expect(g.cash[0], kStartMoney - 100);
      expect(() => g.apply(0, {'a': 'pledge', 's': 7}), refused);
    });

    test('an unwanted property goes to the highest bidder', () {
      final g = start()
        ..phase = 'buy'
        ..dice = [1, 0];
      g.pos[0] = 1;
      g.apply(0, {'a': 'skip'});
      expect(g.waitingFor, [0]);
      g.apply(0, {'a': 'bid', 'n': 10});
      g.apply(1, {'a': 'bid', 'n': 30});
      expect(() => g.apply(2, {'a': 'bid', 'n': 35}), refused);
      g.apply(2, {'a': 'fold'});
      g.apply(0, {'a': 'fold'});
      expect((g.owner[1], g.cash[1], g.phase), (1, kStartMoney - 30, 'end'));
    });

    test('trades swap property and money', () {
      final g = start();
      own(g, 0, [1]);
      own(g, 1, [6]);
      g.apply(0, {
        'a': 'offer',
        'to': 1,
        'give': [1],
        'get': [6],
        'cash': 40
      });
      expect(g.waitingFor, [1]);
      g.apply(1, {'a': 'answer', 'ok': true});
      expect((g.owner[1], g.owner[6], g.cash[0], g.cash[1]), (1, 0, kStartMoney - 40, kStartMoney + 40));
    });

    test('debts are paid when money comes in, or end in bankruptcy', () {
      final g = start(2);
      own(g, 0, [31]);
      g
        ..cash[0] = 10
        ..debts = [Debt(0, 1, 150)];
      expect(() => g.apply(0, {'a': 'roll'}), refused);
      g.apply(0, {'a': 'pledge', 's': 31});
      expect((g.debts.length, g.cash[0], g.cash[1]), (0, 10, kStartMoney + 150));
      g.debts = [Debt(0, 1, 5000)];
      g.apply(0, {'a': 'quit'});
      expect((g.over, g.winner, g.owner[31]), (true, 1, 1));
    });
  });

  group('dark vault', () {
    int loot(String en) => kLoot.indexWhere((c) => c.en == en);
    int door(String en) => kDoors.indexWhere((c) => c.en == en);
    VaultGame start(List<int> heroes, {int seed = 1}) {
      final g = VaultGame(heroes.length, random: Random(seed));
      for (var p = 0; p < heroes.length; p++) {
        g.apply(p, {'a': 'hero', 'i': heroes[p]});
        g.hands[p].clear();
      }
      return g;
    }

    /// Opens a door with a known monster behind it.
    void meet(VaultGame g, String monster) {
      g.doors = [door(monster), door(monster)];
      g.apply(g.turn, {'a': 'door', 'i': 0});
    }

    void rejects(void Function() f) {
      var failed = false;
      try {
        f();
      } on GameError {
        failed = true;
      }
      expect(failed, true);
    }

    test('every hero is taken once and hands stay secret', () {
      final g = VaultGame(3, random: Random(2));
      g.apply(1, {'a': 'hero', 'i': 2});
      rejects(() => g.apply(0, {'a': 'hero', 'i': 2}));
      g.apply(0, {'a': 'hero', 'i': 0});
      g.apply(2, {'a': 'hero', 'i': 5});
      expect(g.phase, 'door');
      final v = VaultGame.fromJson(jsonDecode(jsonEncode(g.view(1))) as Json);
      expect(v.hands[1].length, 4);
      expect(v.hands[0].isEmpty && v.hands[2].isEmpty, true);
      expect(v.sizes[0], 4);
      expect(v.doors.isEmpty, true); // not the scout's turn
    });

    test('two hands hold two small weapons or a big one', () {
      final g = start([1, 4]);
      g.hands[0].addAll([loot('Dagger'), loot('Oak Shield'), loot('Rune Sword'), loot('Longbow')]);
      g.apply(0, {'a': 'wear', 'c': loot('Dagger')});
      g.apply(0, {'a': 'wear', 'c': loot('Oak Shield')});
      expect(g.power(0), 4);
      g.apply(0, {'a': 'wear', 'c': loot('Rune Sword')});
      expect(g.power(0), 7); // the dagger went back to the hand
      expect(g.hands[0].contains(loot('Dagger')), true);
      g.apply(0, {'a': 'wear', 'c': loot('Longbow')});
      expect(g.power(0), 5);
    });

    test('a win gives a level and loot, and a draw is no win', () {
      final g = start([1, 4]);
      meet(g, 'Cellar Rat');
      final die = g.fight!.die;
      expect(g.ourPower, 1 + die);
      g.apply(0, {'a': 'ready'});
      expect(g.phase, 'main');
      expect(g.level[0], die > 1 ? 2 : 1);
      expect(g.hands[0].length, die > 1 ? 1 : 0);
    });

    test('helpers share the loot and others can spoil it', () {
      final g = start([1, 4, 5]);
      g.level[1] = 6;
      g.hands[2].add(loot('Ancient Power'));
      meet(g, 'Black Wolf');
      g.fight!.extraLoot = 1;
      g.apply(0, {'a': 'ask', 'p': 1, 'n': 2});
      expect(g.waitingFor.single, 1);
      g.apply(1, {'a': 'answer', 'ok': true});
      final before = g.theirPower;
      g.apply(0, {'a': 'ready'});
      expect(g.waitingFor.single, 2);
      g.apply(2, {'a': 'play', 'c': loot('Ancient Power'), 'side': 0});
      expect(g.theirPower, before + 7);
      // The fighter may answer, and brings what is missing.
      expect(g.waitingFor.single, 0);
      g.fight!.ours = 30;
      g.apply(0, {'a': 'ready'});
      expect(g.hands[1].length, 2);
      expect(g.hands[0].length, 2);
      expect(g.level[0], 2);
      expect(g.level[1], 6);
    });

    test('losing the last heart costs the hand but not the level', () {
      final g = start([1, 4]);
      g.level[1] = 4;
      g.hearts[1] = 1;
      g.gear[1].add(loot('Steel Plate'));
      g.hands[1].add(loot('Dagger'));
      g.hands[0].add(loot('Open Wound'));
      g.apply(0, {'a': 'use', 'c': loot('Open Wound'), 'to': 1});
      expect(g.hearts[1], kHearts);
      expect(g.hands[1].isEmpty && g.gear[1].isEmpty, true);
      expect(g.level[1], 4);
    });

    test('only the guardian gives the last level, and it weakens', () {
      final g = start([1, 4]);
      rejects(() => g.apply(0, {'a': 'guardian'}));
      g.level[0] = kTopLevel;
      g.gold[0] = 50;
      rejects(() => g.apply(0, {'a': 'train'}));
      final full = g.monsterPower(g.guardian);
      g.apply(0, {'a': 'guardian'});
      rejects(() => g.apply(0, {'a': 'ask', 'p': 1, 'n': 0}));
      g.apply(0, {'a': 'ready'});
      expect(g.monsterPower(g.guardian), full - 1);
      g.apply(0, {'a': 'end'});
      g.level[1] = kTopLevel;
      g.apply(1, {'a': 'guardian'});
      g.fight!.ours = 40;
      g.apply(1, {'a': 'ready'});
      expect(g.over && g.winner == 1, true);
    });

    test('nobody ends a turn with more than six cards', () {
      final g = start([1, 4]);
      meet(g, 'Cellar Rat');
      g.fight!.ours = 9;
      g.apply(0, {'a': 'ready'});
      g.hands[0] = List.filled(7, loot('Dagger'), growable: true);
      rejects(() => g.apply(0, {'a': 'end'}));
      g.apply(0, {'a': 'sell', 'c': loot('Dagger')});
      g.apply(0, {'a': 'end'});
      expect(g.turn, 1);
    });
  });

  group('sounds', () {
    /// Plays bots against each other and collects (move, sounds) pairs.
    List<(Json, List<String>)> listen(String id, int players, int seed, {int? seat}) {
      final rng = Random(seed);
      final g = id == 'colony' ? CatanGame(players, random: rng) : gameCatalog[id]!.create(2, 'en');
      final out = <(Json, List<String>)>[];
      Json look() => jsonDecode(jsonEncode(g.view(seat ?? 0))) as Json;
      while (!g.over) {
        final p = g.waitingFor.first;
        final before = look();
        final m = botMove(id, botView(g, p), p, 1, Duration.zero, rng);
        g.apply(p, m);
        out.add((m, soundsBetween(id, before, look(), seat)));
      }
      return out;
    }

    test('every chess and checkers move is heard', () {
      for (final (id, quiet, take) in [('chess', 'move', 'capture'), ('checkers', 'slide', 'hop')]) {
        final all = listen(id, 2, 5);
        expect(all.every((x) => x.$2.isNotEmpty), true);
        final heard = {for (final x in all) x.$2.first};
        expect(heard.contains(quiet) && heard.contains(take), true);
        expect(all.last.$2.last, 'win');
      }
    });

    test('colony actions have their own sounds', () {
      final all = listen('colony', 3, 4, seat: 1);
      const wanted = {
        'roll': 'dice',
        'road': 'road',
        'settle': 'house',
        'city': 'city',
        'robber': 'robber',
        'bank': 'trade',
        'buy': 'card',
      };
      for (final (m, sounds) in all) {
        final w = wanted[m['a']];
        if (w != null) expect(sounds.contains(w), true);
        expect(sounds.every(kSounds.contains), true);
      }
      expect(all.any((x) => x.$2.contains('turn')), true);
    });
  });
}
