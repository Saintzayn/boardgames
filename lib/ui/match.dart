import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../engine/game.dart';
import '../net/lan_code.dart';
import '../net/session.dart';
import 'app_state.dart';
import 'colony_view.dart';
import 'duel_view.dart';
import 'rules.dart';
import 'theme.dart';

/// Hosts a session: the lobby while waiting, the board while playing.
class MatchScreen extends StatefulWidget {
  const MatchScreen(this.session, {super.key});
  final GameSession session;
  @override
  State<MatchScreen> createState() => _MatchScreenState();
}

class _MatchScreenState extends State<MatchScreen> {
  GameSession get s => widget.session;

  @override
  void initState() {
    super.initState();
    s.onError = (e) {
      if (mounted) toast(context, tx(e.tr, e.en));
    };
  }

  @override
  void dispose() {
    final x = s;
    if (x is OnlineSession) x.close();
    super.dispose();
  }

  Future<void> _leave() async {
    final nav = Navigator.of(context);
    final o = s;
    final hosting = o is OnlineSession && o.isHost && o.codes.isNotEmpty;
    final running = o is! OnlineSession || o.playing;
    if (!running && !hosting) return nav.pop();
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tx('Çıkılsın mı?', 'Leave?')),
        content: Text(
          hosting
              ? tx(
                  'Oda bu cihazda çalışıyor. Çıkarsan herkes için kapanır.',
                  'The room runs on this device. If you leave, it closes for everyone.',
                )
              : s.shared
              ? tx('Oyun silinir.', 'The game will be lost.')
              : tx('Aynı kodla geri dönebilirsin.', 'You can come back with the same code.'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tx('Kal', 'Stay'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tx('Çık', 'Leave'))),
        ],
      ),
    );
    if (yes == true) nav.pop();
  }

  void _rules() => showPanel<void>(
    context,
    (_) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(gameName(s.gameId), style: kDisplay.copyWith(fontSize: 26)),
        for (final (h, t) in rulesFor(s.gameId)) ...[
          const SizedBox(height: 14),
          Text(
            h,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: kSun),
          ),
          const SizedBox(height: 3),
          Text(t, style: const TextStyle(fontSize: 15, height: 1.45)),
        ],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (did, _) {
      if (!did) _leave();
    },
    child: Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: s,
          builder: (context, _) {
            final o = s;
            final lobby = o is OnlineSession && !o.playing;
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: tx('Geri', 'Back'),
                        onPressed: _leave,
                        icon: const Icon(Icons.arrow_back),
                      ),
                      Expanded(
                        child: Text(
                          gameName(s.gameId),
                          overflow: TextOverflow.ellipsis,
                          style: kDisplay.copyWith(fontSize: 21),
                        ),
                      ),
                      if (o is OnlineSession && !lobby)
                        Text(
                          prettyCode(o.code),
                          style: const TextStyle(color: kMuted, fontWeight: FontWeight.w600),
                        ),
                      IconButton(
                        tooltip: tx('Kurallar', 'Rules'),
                        onPressed: _rules,
                        icon: const Icon(Icons.help_outline),
                      ),
                    ],
                  ),
                ),
                if (o is OnlineSession && o.state == LinkState.lost)
                  Container(
                    width: double.infinity,
                    color: kCoral,
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                    child: Text(
                      tx('Bağlantı koptu, yeniden bağlanıyor…', 'Connection lost, reconnecting…'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: kInk, fontWeight: FontWeight.w800),
                    ),
                  ),
                Expanded(
                  child: lobby
                      ? _Lobby(o)
                      : s.gameId == 'colony'
                      ? ColonyView(s)
                      : DuelView(s),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );
}

/// Winner line plus what to do next; shown by every game when it is over.
class ResultBar extends StatelessWidget {
  const ResultBar(this.session, this.title, this.detail, {super.key});
  final GameSession session;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: kSun, borderRadius: BorderRadius.circular(14)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: kDisplay.copyWith(color: kInk, fontSize: 26)),
        if (detail.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              detail,
              style: const TextStyle(color: kInk, fontWeight: FontWeight.w600),
            ),
          ),
        const SizedBox(height: 12),
        if (session.isHost)
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: kInk, foregroundColor: kPaper),
                onPressed: session.rematch,
                child: Text(tx('Tekrar oyna', 'Play again')),
              ),
              if (!session.shared)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: kInk,
                    side: const BorderSide(color: kInk, width: 1.5),
                  ),
                  onPressed: session.backToLobby,
                  child: Text(tx('Odaya dön', 'Back to the room')),
                ),
            ],
          )
        else
          Text(
            tx('Oda sahibi yeni oyunu başlatabilir.', 'The host can start another game.'),
            style: const TextStyle(color: kInk),
          ),
      ],
    ),
  );
}

class _Lobby extends StatelessWidget {
  const _Lobby(this.s);
  final OnlineSession s;

  void _copy(BuildContext context, String code) {
    Clipboard.setData(ClipboardData(text: prettyCode(code)));
    toast(context, tx('Kod kopyalandı.', 'Code copied.'));
  }

  @override
  Widget build(BuildContext context) {
    final info = gameCatalog[s.gameId]!;
    final members = s.members;
    final enough = members.length >= info.minPlayers;
    final alternatives = s.codes.skip(1).toList();
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            Text(
              tx('Arkadaşların bu kodu girsin', 'Friends join with this code'),
              style: const TextStyle(color: kMuted, fontSize: 15),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: SelectableText(
                      prettyCode(s.code),
                      style: kDisplay.copyWith(fontSize: 54, letterSpacing: 2, color: kSun),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: tx('Kopyala', 'Copy'),
                  onPressed: () => _copy(context, s.code),
                  icon: const Icon(Icons.copy),
                ),
              ],
            ),
            if (alternatives.isNotEmpty)
              Text(
                tx('Bağlanamıyorlarsa şunu denesinler: ', "If it doesn't connect, try: ") +
                    alternatives.map(prettyCode).join(', '),
                style: const TextStyle(color: kMuted),
              ),
            const SizedBox(height: 22),
            if (s.isHost) ...[
              Row(
                spacing: 8,
                children: [
                  for (final id in gameCatalog.keys)
                    Expanded(
                      child: id == s.gameId
                          ? FilledButton(
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 6),
                              ),
                              onPressed: () {},
                              child: FittedBox(child: Text(gameName(id))),
                            )
                          : OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 6),
                              ),
                              onPressed: () => s.chooseGame(id),
                              child: FittedBox(child: Text(gameName(id))),
                            ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
            ],
            Container(
              decoration: BoxDecoration(color: kPanel, borderRadius: BorderRadius.circular(14)),
              child: Column(
                children: [
                  for (final (i, m) in members.indexed)
                    ListTile(
                      leading: CircleAvatar(
                        radius: 13,
                        backgroundColor: i >= info.maxPlayers
                            ? kLine
                            : info.id == 'colony'
                            ? kSeatColors[i]
                            : (i == 0 ? kPaper : const Color(0xFF26262C)),
                      ),
                      title: Text(m['name'] as String, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: i >= info.maxPlayers
                          ? Text(tx('izleyici', 'watching'))
                          : m['host'] == true
                          ? Text(tx('oda sahibi', 'host'))
                          : null,
                      trailing: s.isHost && i > 0
                          ? IconButton(
                              tooltip: tx('Yukarı taşı', 'Move up'),
                              onPressed: () => s.moveUp(i),
                              icon: const Icon(Icons.arrow_upward),
                            )
                          : null,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (s.isHost)
              FilledButton(
                onPressed: enough ? s.start : null,
                child: Text(
                  enough
                      ? tx('Oyunu başlat', 'Start the game')
                      : tx(
                          'Oyuncu bekleniyor (${members.length}/${info.minPlayers})',
                          'Waiting for players (${members.length}/${info.minPlayers})',
                        ),
                ),
              )
            else
              Text(
                tx('Oda sahibinin başlatması bekleniyor.', 'Waiting for the host to start.'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: kMuted),
              ),
          ],
        ),
      ),
    );
  }
}
