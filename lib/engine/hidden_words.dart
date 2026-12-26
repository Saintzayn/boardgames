import 'dart:math';

import 'game.dart';
import 'word_list.dart';

/// Two teams race to find their own words on a 5x5 grid. One player per team
/// sees which words are whose and gives one-word clues.
///
/// Seats alternate between the teams, and the first seat of each team gives
/// the clues. With two or three players there is one team, and the other
/// side uncovers a word of its own after every turn.
///
/// Card owners: 0 red, 1 blue, 2 nobody, 3 the trap that loses the game.
class HiddenWordsGame extends Game {
  HiddenWordsGame(this.playerCount, String language, {Random? random}) : _rng = random ?? Random.secure() {
    words = (wordList(language)..shuffle(_rng)).take(25).toList();
    turn = solo ? 0 : _rng.nextInt(2);
    key = [...List.filled(9, turn), ...List.filled(8, 1 - turn), ...List.filled(7, 2), 3]..shuffle(_rng);
    open = List.filled(25, false);
  }

  HiddenWordsGame.fromJson(Json j)
      : playerCount = j['n'] as int,
        _rng = Random() {
    words = List<String>.from(j['words'] as List);
    key = List<int>.from(j['key'] as List);
    open = List<bool>.from(j['open'] as List);
    left = List<int>.from(j['left'] as List);
    turn = j['turn'] as int;
    clue = j['clue'] as String?;
    count = j['count'] as int;
    guesses = j['guesses'] as int;
    winnerTeam = j['team'] as int?;
    trapped = j['trapped'] as bool;
    marks = (j['marks'] as Map).map((k, v) => MapEntry(int.parse(k as String), List<int>.from(v as List)));
    log = [for (final e in j['log'] as List) (e as Map).cast<String, dynamic>()];
  }

  @override
  final int playerCount;
  final Random _rng;

  late List<String> words;

  /// Owner of every card; -1 where the viewer may not know.
  late List<int> key;
  late List<bool> open;
  List<int>? left;

  /// The team whose turn it is.
  int turn = 0;

  /// The current clue, or null while the clue giver is thinking.
  String? clue;
  int count = 0;

  /// Words opened since the clue.
  int guesses = 0;
  int? winnerTeam;
  bool trapped = false;

  /// Card -> guessers who are thinking of it.
  Map<int, List<int>> marks = {};

  /// Past turns: {t: team, c: clue, n: count, w: [[word index, owner], ...]}.
  List<Json> log = [];

  bool get solo => playerCount < 4;
  int teamOf(int seat) => solo ? 0 : seat % 2;
  bool isGiver(int seat) => solo ? seat == 0 : seat == 0 || seat == 1;
  List<int> team(int t) => [
        for (var s = 0; s < playerCount; s++)
          if (teamOf(s) == t) s,
      ];

  int remaining(int t) =>
      left?[t] ??
      [
        for (var i = 0; i < 25; i++)
          if (key[i] == t && !open[i]) i,
      ].length;

  @override
  bool get over => winnerTeam != null;

  /// The first seat of the winning team; null also when a lone team lost.
  @override
  int? get winner => winnerTeam == null || (solo && winnerTeam == 1) ? null : winnerTeam;

  @override
  List<int> get waitingFor => over
      ? const []
      : [
          for (final s in team(turn))
            if (isGiver(s) == (clue == null)) s,
        ];

  /// Lower case that knows about the Turkish i's.
  static String fold(String s) =>
      s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase().replaceAll('ı', 'i');

  @override
  void apply(int player, Json move) {
    if (over) throw const GameError('Oyun bitti.', 'The game is over.');
    if (player < 0 || player >= playerCount) {
      throw const GameError('Bu oyunda izleyicisin.', 'You are watching this game.');
    }
    if (!waitingFor.contains(player)) throw const GameError('Sıra sende değil.', 'It is not your turn.');
    switch (move['a']) {
      case 'clue':
        _giveClue(move['w'], move['n']);
      case 'mark':
        final i = _card(move['i']);
        final l = marks.putIfAbsent(i, () => []);
        l.contains(player) ? l.remove(player) : l.add(player);
        if (l.isEmpty) marks.remove(i);
      case 'guess':
        _guess(_card(move['i']));
      case 'pass':
        if (guesses == 0) {
          throw const GameError('Önce en az bir kelime seçin.', 'Choose at least one word first.');
        }
        _endTurn();
      default:
        throw const GameError('Geçersiz istek.', 'Invalid request.');
    }
  }

  int _card(Object? raw) {
    if (clue == null || raw is! int || raw < 0 || raw > 24 || open[raw]) {
      throw const GameError('Bu kart seçilemez.', 'That card cannot be chosen.');
    }
    return raw;
  }

  void _giveClue(Object? word, Object? n) {
    if (clue != null || word is! String || n is! int || n < 1 || n > 9) {
      throw const GameError('Geçersiz istek.', 'Invalid request.');
    }
    final w = word.trim();
    if (w.isEmpty || w.length > 20 || RegExp(r'\s').hasMatch(w)) {
      throw const GameError('İpucu tek kelime olmalı.', 'A clue must be a single word.');
    }
    final f = fold(w);
    for (var i = 0; i < 25; i++) {
      if (open[i]) continue;
      final b = fold(words[i]);
      if (f == b || (b.length > 2 && f.contains(b)) || (f.length > 2 && b.contains(f))) {
        throw GameError(
          'Masadaki "${words[i]}" kelimesine çok benziyor.',
          'That is too close to "${words[i]}" on the table.',
        );
      }
    }
    clue = w;
    count = n;
    guesses = 0;
    log.add({'t': turn, 'c': w, 'n': n, 'w': <List<int>>[]});
  }

  void _guess(int i) {
    open[i] = true;
    marks = {};
    guesses++;
    final owner = key[i];
    (log.last['w'] as List).add([i, owner]);
    if (owner == 3) {
      trapped = true;
      winnerTeam = 1 - turn;
    } else if (owner < 2 && remaining(owner) == 0) {
      winnerTeam = owner;
    } else if (owner != turn || guesses > count) {
      _endTurn();
    }
  }

  void _endTurn() {
    clue = null;
    count = 0;
    guesses = 0;
    marks = {};
    if (!solo) {
      turn = 1 - turn;
      return;
    }
    final theirs = [
      for (var i = 0; i < 25; i++)
        if (key[i] == 1 && !open[i]) i,
    ];
    open[theirs[_rng.nextInt(theirs.length)]] = true;
    if (theirs.length == 1) winnerTeam = 1;
  }

  @override
  Json view(int viewer) {
    final knows = over || (viewer >= 0 && viewer < playerCount && isGiver(viewer));
    return {
      'n': playerCount,
      'words': words,
      'key': [for (var i = 0; i < 25; i++) knows || open[i] ? key[i] : -1],
      'open': open,
      'left': [remaining(0), remaining(1)],
      'turn': turn,
      'clue': clue,
      'count': count,
      'guesses': guesses,
      'team': winnerTeam,
      'winner': winner,
      'trapped': trapped,
      'marks': marks.map((k, v) => MapEntry('$k', v)),
      'log': log,
      'over': over,
    };
  }
}
