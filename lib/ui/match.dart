import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../engine/game.dart';
import '../engine/sound_cues.dart';
import '../net/lan_code.dart';
import '../net/session.dart';
import 'app_state.dart';
import 'art.dart';
import 'colony_view.dart';
import 'duel_view.dart';
import 'land_view.dart';
import 'rules.dart';
import 'sounds.dart';
import 'theme.dart';
import 'vault_view.dart';
import 'widgets.dart';
import 'words_view.dart';

/// Hosts a session: the lobby while waiting, the board while playing.
class MatchScreen extends StatefulWidget {
  const MatchScreen(this.session, {super.key});
  final GameSession session;
  @override
  State<MatchScreen> createState() => _MatchScreenState();
}

class _MatchScreenState extends State<MatchScreen> {
  GameSession get s => widget.session;

  /// The state the last sound was chosen for.
  Json? _heard;

  Json? get _state {
    final o = s;
    return o is OnlineSession && !o.playing ? null : s.view;
  }

  void _listen() {
    final before = _heard, after = _state;
    _heard = after;
    if (before == null || after == null || identical(before, after)) return;
    try {
      Sounds.instance.play(soundsBetween(s.gameId, before, after, s.shared ? null : s.seat));
    } catch (_) {
      // A new match of another game: nothing to compare with.
    }
  }

  @override
  void initState() {
    super.initState();
    Sounds.instance.prepare();
    _heard = _state;
    s.addListener(_listen);
    s.onError = (e) {
      if (mounted) toast(context, tx(e.tr, e.en));
    };
  }

  @override
  void dispose() {
    s.removeListener(_listen);
    final x = s;
    if (x is OnlineSession) x.close();
    if (x is LocalSession) x.close();
    super.dispose();
  }

  Future<void> _leave() async {
    final nav = Navigator.of(context);
    final o = s;
    final hosting = o is OnlineSession && o.isHost && o.lanCode != null;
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
              : !s.hasRoom
                  ? tx('Oyun silinir.', 'The game will be lost.')
                  : tx('Aynı kodla geri dönebilirsin.', 'You can come back with the same code.'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tx('Kal', 'Stay'))),
          if (s.hasRoom && s.isHost && running)
            TextButton(
              onPressed: () {
                Navigator.pop(c, false);
                s.backToLobby();
              },
              child: Text(tx('Oyunu bitir, odaya dön', 'End the game, back to the room')),
            ),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tx('Çık', 'Leave'))),
        ],
      ),
    );
    if (yes == true) nav.pop();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (did, _) {
          if (!did) _leave();
        },
        child: Scaffold(
          body: Stack(fit: StackFit.expand, children: [
            const Drawing('wall', drawStoneWall, facets: 0),
            SafeArea(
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
                              tooltip: app.sound ? tx('Sesi kapat', 'Mute') : tx('Sesi aç', 'Unmute'),
                              onPressed: () => setState(() => app.update(sound: !app.sound)),
                              icon: Icon(app.sound ? Icons.volume_up : Icons.volume_off),
                            ),
                            IconButton(
                              tooltip: tx('Nasıl oynanır?', 'How to play'),
                              onPressed: () => showLessons(context, s.gameId),
                              icon: const Icon(Icons.help_outline),
                            ),
                          ],
                        ),
                      ),
                      if (o is OnlineSession && (o.state == LinkState.lost || o.state == LinkState.gone))
                        Container(
                          width: double.infinity,
                          color: kCoral,
                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                          child: Text(
                            o.state == LinkState.gone
                                ? tx(
                                    'Oda kapandı. Çıkıp yeni bir oda açın.',
                                    'The room has closed. Leave and open a new one.',
                                  )
                                : tx('Bağlantı koptu, yeniden bağlanıyor…', 'Connection lost, reconnecting…'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: kInk, fontWeight: FontWeight.w800),
                          ),
                        ),
                      Expanded(
                        child: lobby
                            ? _Lobby(o)
                            : switch (s.gameId) {
                                'colony' => ColonyView(s),
                                'words' => WordsView(s),
                                'land' => LandView(s),
                                'vault' => VaultView(s),
                                _ => DuelView(s),
                              },
                      ),
                    ],
                  );
                },
              ),
            ),
          ]),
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
        decoration: BoxDecoration(color: kSun, borderRadius: cut(14)),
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
                  if (session.hasRoom)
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
    final many = info.minPlayers != info.maxPlayers;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Material(
              color: kTile,
              borderRadius: cut(16),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => _copy(context, s.code),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 16, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tx('Arkadaşların bu kodu girsin', 'Friends join with this code'),
                              style: const TextStyle(color: kSoft, fontSize: 15),
                            ),
                            FittedBox(
                              child: Text(
                                prettyCode(s.code),
                                style: kDisplay.copyWith(fontSize: 50, letterSpacing: 2, color: kSun),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Icon(Icons.copy, color: kSoft, semanticLabel: tx('Kopyala', 'Copy')),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (s.isHost) ...[
              FieldLabel(tx('Oyun', 'Game')),
              ChoiceBar<String>(
                options: {for (final id in gameCatalog.keys) id: gameName(id)},
                value: s.gameId,
                onChanged: s.chooseGame,
              ),
              const SizedBox(height: 14),
            ],
            FieldLabel(
              many
                  ? tx(
                      'Oyuncular: ${members.length} (${info.minPlayers}-${info.maxPlayers} kişi oynanır)',
                      'Players: ${members.length} (for ${info.minPlayers} to ${info.maxPlayers})',
                    )
                  : tx(
                      'Oyuncular: ${members.length}/${info.maxPlayers}',
                      'Players: ${members.length}/${info.maxPlayers}',
                    ),
            ),
            Material(
              color: kTile,
              borderRadius: cut(16),
              clipBehavior: Clip.antiAlias,
              child: Column(children: [for (final (i, m) in members.indexed) _member(i, m, info)]),
            ),
            const SizedBox(height: 10),
            if (s.isHost && info.bots && members.length < info.maxPlayers) ...[
              OptionTile(
                icon: Icons.smart_toy,
                title: tx('Bot ekle', 'Add a bot'),
                subtitle: tx('Boş yere bilgisayar oturur.', 'The computer takes an empty seat.'),
                onTap: () => s.addBot(1),
              ),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 6),
            if (s.isHost)
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                onPressed: enough ? () => s.start(language) : null,
                child: Text(
                  enough
                      ? tx('Oyunu başlat', 'Start the game')
                      : tx('Bir oyuncu daha gerekli', 'One more player needed'),
                ),
              )
            else
              Text(
                tx('Oda sahibinin başlatması bekleniyor.', 'Waiting for the host to start.'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: kSoft),
              ),
          ],
        ),
      ),
    );
  }

  static bool _light(int i, GameInfo info) => info.maxPlayers == 6 ? i == 2 : i == 0;

  static String _role(int i, int players) =>
      i < (players < 4 ? 1 : 2) ? tx('ipucu verir', 'gives clues') : tx('tahmin eder', 'guesses');

  Widget _member(int i, Json m, GameInfo info) {
    final bot = m['bot'] as int?;
    final plays = i < info.maxPlayers;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: !plays
                    ? kLine
                    : info.id == 'words'
                        ? kOwnerColors[s.members.length < 4 ? 0 : i % 2]
                        : info.maxPlayers == 6
                            ? kSeatColors[i]
                            : (i == 0 ? kPaper : const Color(0xFF26262C)),
              ),
              child: bot == null
                  ? null
                  : Icon(Icons.smart_toy, size: 15, color: _light(i, info) ? kInk : kPaper),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                m['name'] as String,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
              ),
            ),
            if (!plays)
              Text(tx('izleyici', 'watching'), style: const TextStyle(color: kSoft))
            else if (info.id == 'words')
              Text(_role(i, s.members.length), style: const TextStyle(color: kSoft))
            else if (m['host'] == true)
              Text(tx('oda sahibi', 'host'), style: const TextStyle(color: kSoft)),
            if (bot != null && s.isHost)
              TextButton.icon(
                onPressed: () => s.setLevel(i, (bot + 1) % 3),
                icon: const Icon(Icons.speed, size: 18),
                label: Text(levelName(bot)),
              )
            else if (bot != null)
              Text(levelName(bot), style: const TextStyle(color: kSoft)),
            if (s.isHost && i > 0)
              IconButton(
                tooltip: tx('Yukarı taşı', 'Move up'),
                onPressed: () => s.moveUp(i),
                icon: const Icon(Icons.arrow_upward, size: 20),
              ),
            if (s.isHost && bot != null)
              IconButton(
                tooltip: tx('Botu çıkar', 'Remove the bot'),
                onPressed: () => s.removeBot(i),
                icon: const Icon(Icons.close, size: 20),
              ),
            const SizedBox(width: 6),
          ],
        ),
      ),
    );
  }
}
