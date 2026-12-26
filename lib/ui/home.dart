import 'package:flutter/material.dart';

import '../engine/game.dart';
import '../net/lan_code.dart';
import '../net/session.dart';
import 'app_state.dart';
import 'art.dart';
import 'rules.dart';
import 'match.dart';
import 'theme.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  // Listens to the settings itself, so switching language redraws it at once.
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: app,
    builder: (context, _) => Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= 820;
            final lids = [for (final id in gameCatalog.keys) _Lid(id, tall: wide)];
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),
                child: ListView(
                  padding: EdgeInsets.fromLTRB(wide ? 40 : 18, wide ? 36 : 14, wide ? 40 : 18, 24),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text('Boardgames', style: kDisplay.copyWith(fontSize: wide ? 56 : 38)),
                          ),
                        ),
                        TextButton(
                          onPressed: () => app.update(turkish: !app.turkish),
                          child: Text(app.turkish ? 'EN' : 'TR'),
                        ),
                        IconButton(
                          tooltip: tx('Ayarlar', 'Settings'),
                          onPressed: () => showPanel<void>(context, (_) => const _Settings()),
                          icon: const Icon(Icons.settings),
                        ),
                      ],
                    ),
                    SizedBox(height: wide ? 28 : 12),
                    if (wide)
                      SizedBox(
                        height: (box.maxHeight - 260).clamp(300.0, 560.0),
                        child: Row(spacing: 18, children: [for (final l in lids) Expanded(child: l)]),
                      )
                    else
                      ...lids.expand((l) => [SizedBox(height: 148, child: l), const SizedBox(height: 12)]),
                    SizedBox(height: wide ? 28 : 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: SizedBox(
                        width: wide ? 300 : double.infinity,
                        child: FilledButton.icon(
                          onPressed: () => showPanel<void>(context, (_) => const _JoinPanel()),
                          icon: const Icon(Icons.login),
                          label: Text(tx('Odaya katıl', 'Join a room')),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}

class _Lid extends StatelessWidget {
  const _Lid(this.id, {required this.tall});
  final String id;
  final bool tall;

  @override
  Widget build(BuildContext context) {
    final info = gameCatalog[id]!;
    final players = info.minPlayers == info.maxPlayers
        ? tx('${info.minPlayers} kişi', '${info.minPlayers} players')
        : tx('${info.minPlayers}-${info.maxPlayers} kişi', '${info.minPlayers}-${info.maxPlayers} players');
    return Material(
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      elevation: 6,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Drawing((id, tall), (c, s) => drawLid(c, s, id)),
          Positioned(
            left: 0,
            bottom: tall ? 0 : null,
            top: tall ? null : 0,
            right: tall ? 0 : null,
            height: tall ? null : 148,
            child: Container(
              width: tall ? null : 158,
              color: kPaper,
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    gameName(id),
                    style: kDisplay.copyWith(color: kInk, fontSize: tall ? 30 : 25),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    players,
                    style: const TextStyle(
                      color: Color(0xFF4A6166),
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: ValueKey('lid-$id'),
              onTap: () => showPanel<void>(context, (_) => _PlayPanel(id)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Asks for a name when it is missing; used by both online panels.
class _NameField extends StatelessWidget {
  const _NameField(this.controller);
  final TextEditingController controller;
  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    maxLength: 16,
    textCapitalization: TextCapitalization.words,
    decoration: InputDecoration(labelText: tx('Adın', 'Your name'), counterText: ''),
  );
}

Future<void> _open(BuildContext context, Future<OnlineSession> Function() connect) async {
  final nav = Navigator.of(context);
  final session = await connect();
  if (nav.canPop()) nav.pop();
  await nav.push(MaterialPageRoute<void>(builder: (_) => MatchScreen(session)));
}

class _PlayPanel extends StatefulWidget {
  const _PlayPanel(this.id);
  final String id;
  @override
  State<_PlayPanel> createState() => _PlayPanelState();
}

class _PlayPanelState extends State<_PlayPanel> {
  final _name = TextEditingController(text: app.name);
  late int _count = gameCatalog[widget.id]!.maxPlayers;
  late final List<TextEditingController> _names = [
    for (var i = 0; i < 4; i++)
      TextEditingController(
        text: i == 0 && app.name.isNotEmpty ? app.name : tx('Oyuncu ${i + 1}', 'Player ${i + 1}'),
      ),
  ];
  bool _local = false;
  bool _busy = false;
  bool _waking = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    for (final n in _names) {
      n.dispose();
    }
    super.dispose();
  }

  Future<void> _host({required bool internet}) async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = tx('Önce adını yaz.', 'Enter your name first.'));
      return;
    }
    app.update(name: name);
    setState(() {
      _busy = true;
      _waking = internet;
      _error = null;
    });
    try {
      await _open(
        context,
        () => internet
            ? OnlineSession.create(app.serverUrl, name, app.token, widget.id)
            : OnlineSession.host(name, app.token, widget.id),
      );
    } on GameError catch (e) {
      if (mounted) setState(() => _error = tx(e.tr, e.en));
    } catch (_) {
      if (mounted) setState(() => _error = tx('Oda açılamadı.', 'Could not open a room.'));
    }
    if (mounted) setState(() => _busy = _waking = false);
  }

  void _playHere() {
    final names = [
      for (var i = 0; i < _count; i++)
        _names[i].text.trim().isEmpty ? tx('Oyuncu ${i + 1}', 'Player ${i + 1}') : _names[i].text.trim(),
    ];
    final nav = Navigator.of(context)..pop();
    nav.push(MaterialPageRoute<void>(builder: (_) => MatchScreen(LocalSession(widget.id, names))));
  }

  @override
  Widget build(BuildContext context) {
    final info = gameCatalog[widget.id]!;
    final title = Text(gameName(widget.id), style: kDisplay.copyWith(fontSize: 28));
    if (_local) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          title,
          const SizedBox(height: 14),
          if (info.minPlayers != info.maxPlayers) ...[
            Row(
              spacing: 8,
              children: [
                for (var n = info.minPlayers; n <= info.maxPlayers; n++)
                  Expanded(
                    child: n == _count
                        ? FilledButton(onPressed: () {}, child: Text(tx('$n kişi', '$n players')))
                        : OutlinedButton(
                            style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
                            onPressed: () => setState(() => _count = n),
                            child: Text(tx('$n kişi', '$n players')),
                          ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          for (var i = 0; i < _count; i++) ...[
            TextField(
              controller: _names[i],
              maxLength: 16,
              decoration: InputDecoration(
                labelText: tx('${i + 1}. oyuncu', 'Player ${i + 1}'),
                counterText: '',
              ),
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 6),
          FilledButton(onPressed: _playHere, child: Text(tx('Başla', 'Start'))),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        title,
        const SizedBox(height: 16),
        if (OnlineSession.canHost || app.serverUrl.isNotEmpty) ...[
          _NameField(_name),
          const SizedBox(height: 12),
        ],
        if (_waking) ...[const _WakingText(), const SizedBox(height: 12)],
        if (_error != null) ...[_ErrorText(_error!), const SizedBox(height: 12)],
        if (OnlineSession.canHost)
          FilledButton.icon(
            onPressed: _busy ? null : () => _host(internet: false),
            icon: const Icon(Icons.wifi),
            label: Text(tx('Oda kur (aynı Wi-Fi)', 'Open a room (same Wi-Fi)')),
          ),
        if (app.serverUrl.isNotEmpty) ...[
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _busy ? null : () => _host(internet: true),
            icon: const Icon(Icons.public),
            label: Text(tx('Oda kur (internet)', 'Open a room (internet)')),
          ),
        ],
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _busy ? null : () => setState(() => _local = true),
          icon: const Icon(Icons.people),
          label: Text(tx('Bu cihazda birlikte oyna', 'Play together on this device')),
        ),
        const SizedBox(height: 6),
        TextButton.icon(
          onPressed: () => showLessons(context, widget.id),
          icon: const Icon(Icons.school),
          label: Text(tx('Nasıl oynanır?', 'How to play')),
        ),
      ],
    );
  }
}

class _WakingText extends StatelessWidget {
  const _WakingText();
  @override
  Widget build(BuildContext context) => Text(
    tx(
      'Bağlanıyor… Sunucu uykudaysa bir dakika sürebilir.',
      'Connecting… This can take a minute if the server was asleep.',
    ),
    style: const TextStyle(color: kMuted, fontWeight: FontWeight.w600),
  );
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(color: Color(0xFFFFB3A7), fontWeight: FontWeight.w600),
  );
}

class _JoinPanel extends StatefulWidget {
  const _JoinPanel();
  @override
  State<_JoinPanel> createState() => _JoinPanelState();
}

class _JoinPanelState extends State<_JoinPanel> {
  final _name = TextEditingController(text: app.name);
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = tx('Önce adını yaz.', 'Enter your name first.'));
      return;
    }
    app.update(name: name);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _open(context, () => OnlineSession.join(_code.text, app.serverUrl, name, app.token));
    } on GameError catch (e) {
      if (mounted) setState(() => _error = tx(e.tr, e.en));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(tx('Odaya katıl', 'Join a room'), style: kDisplay.copyWith(fontSize: 28)),
      const SizedBox(height: 16),
      _NameField(_name),
      const SizedBox(height: 12),
      TextField(
        controller: _code,
        autocorrect: false,
        textCapitalization: TextCapitalization.characters,
        onSubmitted: (_) => _join(),
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: 2),
        decoration: InputDecoration(labelText: tx('Oda kodu', 'Room code')),
      ),
      const SizedBox(height: 14),
      if (_error != null) ...[_ErrorText(_error!), const SizedBox(height: 12)],
      if (_busy && cleanCode(_code.text).length == 4) ...[const _WakingText(), const SizedBox(height: 12)],
      FilledButton(
        onPressed: _busy ? null : _join,
        child: Text(_busy ? tx('Bağlanıyor…', 'Connecting…') : tx('Katıl', 'Join')),
      ),
    ],
  );
}

class _Settings extends StatefulWidget {
  const _Settings();
  @override
  State<_Settings> createState() => _SettingsState();
}

class _SettingsState extends State<_Settings> {
  final _name = TextEditingController(text: app.name);
  final _server = TextEditingController(text: app.server);

  @override
  void dispose() {
    _name.dispose();
    _server.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(tx('Ayarlar', 'Settings'), style: kDisplay.copyWith(fontSize: 28)),
      const SizedBox(height: 16),
      _NameField(_name),
      const SizedBox(height: 12),
      TextField(
        controller: _server,
        autocorrect: false,
        keyboardType: TextInputType.url,
        decoration: InputDecoration(
          labelText: tx('Sunucu adresi (isteğe bağlı)', 'Server address (optional)'),
          helperText: tx(
            'Yalnızca farklı ağlardan oynamak için gerekir.',
            'Only needed to play from different networks.',
          ),
          helperStyle: const TextStyle(color: kMuted),
        ),
      ),
      const SizedBox(height: 16),
      FilledButton(
        onPressed: () {
          app.update(name: _name.text.trim(), server: _server.text.trim());
          Navigator.of(context).pop();
        },
        child: Text(tx('Kaydet', 'Save')),
      ),
    ],
  );
}
