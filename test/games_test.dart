import 'dart:convert';
import 'dart:math';

import 'package:boardgames/engine/bot.dart';
import 'package:boardgames/engine/catan.dart';
import 'package:boardgames/engine/checkers.dart';
import 'package:boardgames/engine/chess.dart';
import 'package:boardgames/engine/game.dart';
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
      final g = id == 'colony' ? CatanGame(levels.length, random: rng) : gameCatalog[id]!.create(2);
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

    test('medium beats easy at chess and checkers', () {
      for (final id in ['chess', 'checkers']) {
        expect(playOut(id, [0, 1], 1).winner, 1);
        expect(playOut(id, [1, 0], 2).winner, 0);
      }
    });
  });
}
