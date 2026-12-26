import 'dart:convert';

import 'game.dart';

/// Every sound the app can play; each is assets/sounds/<name>.wav.
const List<String> kSounds = [
  'move', 'capture', 'check', 'promote', //
  'slide', 'hop', 'crown',
  'dice', 'road', 'house', 'city', 'card', 'trade', 'robber',
  'right', 'wrong', 'cash',
  'turn', 'win', 'lose',
];

/// What to play when the state goes from [before] to [after], in order.
/// Working from the states alone makes other players' and bots' moves sound
/// the same as one's own. [seat] is the listener, or null on a shared device.
List<String> soundsBetween(String game, Json before, Json after, int? seat) {
  final out = switch (game) {
    'chess' => _chess(before, after),
    'checkers' => _checkers(before, after),
    'words' => _words(before, after, seat),
    'land' => _land(before, after, seat),
    'vault' => _vault(before, after, seat),
    _ => _colony(before, after, seat),
  };
  if (game != 'words' && before['over'] != true && after['over'] == true) {
    final winner = after['winner'];
    out.add(winner != null && seat != null && seat >= 0 && winner != seat ? 'lose' : 'win');
  }
  return out;
}

String? _newMove(Json a, Json b) {
  final before = a['hist'] as List, after = b['hist'] as List;
  return after.length > before.length ? after.last as String : null;
}

List<String> _chess(Json a, Json b) {
  final m = _newMove(a, b);
  if (m == null) return [];
  if (m.contains('+') || m.contains('#')) return ['check'];
  if (m.contains('=')) return ['promote'];
  return [m.contains('x') ? 'capture' : 'move'];
}

List<String> _checkers(Json a, Json b) {
  final m = _newMove(a, b);
  if (m == null) return [];
  int kings(Json j) => (j['board'] as List).where((p) => p == 2 || p == -2).length;
  // A king can appear and another vanish in one move, so look at the piece.
  final to = (b['last'] as List).last as int;
  final crowned = !m.startsWith('K') && ((b['board'] as List)[to] as int).abs() == 2;
  if (crowned && kings(b) > 0) return ['crown'];
  return [m.contains('x') ? 'hop' : 'slide'];
}

List<String> _colony(Json a, Json b, int? seat) {
  final out = <String>[];
  int size(Json j, String k) => (j[k] as Map).length;
  if (b['dice'] != null && (a['dice'] == null || a['turn'] != b['turn'])) out.add('dice');
  if (size(b, 'cities') > size(a, 'cities')) {
    out.add('city');
  } else if (size(b, 'settlements') > size(a, 'settlements')) {
    out.add('house');
  }
  if (size(b, 'roads') > size(a, 'roads')) out.add('road');
  if (a['robber'] != b['robber']) out.add('robber');
  int sum(Json j, String k) => (j[k] as List).fold(0, (x, y) => x + (y as int));
  if (sum(a, 'cardSizes') != sum(b, 'cardSizes')) out.add('card');
  final old = a['log'] as List, log = b['log'] as List;
  if (log.isNotEmpty) {
    final kind = (log.last as Map)['k'];
    final fresh = old.isEmpty || jsonEncode(old.last) != jsonEncode(log.last);
    if (fresh && (kind == 'trade' || kind == 'bank')) out.add('trade');
  }
  bool mine(Json j) =>
      j['over'] != true &&
      (j['phase'] == 'discard' ? (j['discards'] as Map).containsKey('$seat') : j['turn'] == seat);
  final offered = a['offer'] == null && b['offer'] != null && b['turn'] != seat;
  if (seat != null && seat >= 0 && ((!mine(a) && mine(b)) || offered)) out.add('turn');
  return out;
}

List<String> _words(Json a, Json b, int? seat) {
  final out = <String>[];
  final old = a['open'] as List, open = b['open'] as List, key = b['key'] as List;
  final team = a['turn'] as int;
  final log = b['log'] as List;
  final tried = log.isEmpty ? const [] : (log.last as Map)['w'] as List;
  for (var i = 0; i < open.length; i++) {
    if (open[i] == true && old[i] != true && tried.any((w) => (w as List)[0] == i)) {
      out.add(key[i] == team ? 'right' : 'wrong');
    }
  }
  final mine = seat == null || seat < 0 ? null : ((b['n'] as int) < 4 ? 0 : seat % 2);
  if (b['over'] == true && a['over'] != true) {
    final lost = mine == null ? (b['n'] as int) < 4 && b['team'] == 1 : b['team'] != mine;
    out.add(lost ? 'lose' : 'win');
  } else if (a['clue'] != b['clue'] && b['clue'] != null && (mine == null || b['turn'] == mine)) {
    out.add('turn');
  } else if (b['clue'] == null && a['turn'] != b['turn'] && b['turn'] == mine) {
    out.add('turn');
  }
  return out;
}

List<String> _land(Json a, Json b, int? seat) {
  final out = <String>[];
  void add(String s) {
    if (!out.contains(s) && out.length < 3) out.add(s);
  }

  // Everything logged since the last state.
  final old = a['log'] as List, log = b['log'] as List;
  final mark = old.isEmpty ? null : jsonEncode(old.last);
  final keep = old.isEmpty ? 0 : log.lastIndexWhere((e) => jsonEncode(e) == mark) + 1;
  for (final e in log.skip(keep)) {
    switch ((e as Map)['k']) {
      case 'roll':
        add('dice');
      case 'buy' || 'won' || 'trade':
        add('trade');
      case 'build':
        add(e['l'] == 5 ? 'city' : 'house');
      case 'card':
        add('card');
      case 'jail':
        add('robber');
      case 'pay' || 'salary' || 'pledge' || 'sell':
        add('cash');
      case 'out':
        add('wrong');
    }
  }
  bool mine(Json j) {
    if (j['over'] == true) return false;
    final debts = j['debts'] as List, offer = j['offer'] as Map?, auction = j['auction'] as Map?;
    if (debts.isNotEmpty) return (debts.first as Map)['from'] == seat;
    if (offer != null) return offer['to'] == seat;
    if (auction != null) return auction['turn'] == seat;
    return j['turn'] == seat;
  }

  if (seat != null && seat >= 0 && !mine(a) && mine(b)) add('turn');
  return out;
}

List<String> _vault(Json a, Json b, int? seat) {
  final out = <String>[];
  void add(String s) {
    if (!out.contains(s) && out.length < 3) out.add(s);
  }

  final old = a['log'] as List;
  final seen = old.isEmpty ? -1 : (old.last as Map)['i'] as int;
  for (final e in (b['log'] as List).where((e) => (e as Map)['i'] as int > seen)) {
    switch ((e as Map)['k']) {
      case 'meet' || 'join':
        add('robber');
      case 'room' || 'play' || 'smoke':
        add('card');
      case 'fled':
        add('dice');
      case 'beat':
        add('capture');
      case 'caught' || 'fall' || 'curse':
        add('wrong');
      case 'level' || 'heal' || 'help':
        add('right');
      case 'sell':
        add('cash');
      case 'wear':
        add('house');
    }
  }
  bool mine(Json j) => (j['waiting'] as List).contains(seat);
  if (seat != null && seat >= 0 && !mine(a) && mine(b)) add('turn');
  return out;
}
