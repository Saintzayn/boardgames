import 'dart:math';

import 'package:flutter/material.dart';

import '../engine/game.dart';
import '../net/lan_code.dart';
import '../net/session.dart';
import 'app_state.dart';
import 'art.dart';
import 'match.dart';
import 'rules.dart';
import 'theme.dart';
import 'widgets.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  // Listens to the settings itself, so switching language redraws it at once.
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app,
        builder: (context, _) => Scaffold(
          body: Stack(
            fit: StackFit.expand,
            children: [
              const Drawing('backdrop', drawBackdrop, facets: .15),
              SafeArea(child: LayoutBuilder(builder: _content)),
            ],
          ),
        ),
      );

  Widget _content(BuildContext context, BoxConstraints box) {
    final wide = box.maxWidth >= 980;
    final gap = wide ? 18.0 : 12.0;
    final lids = [for (final id in gameCatalog.keys) _Lid(id, tall: wide)];
    final tiles = [
      OptionTile(
        icon: Icons.login,
        title: tx('Odaya katıl', 'Join a room'),
        subtitle: tx('Arkadaşının verdiği kodu gir.', 'Enter the code a friend gave you.'),
        onTap: () => showPanel<void>(context, (_) => const _JoinPanel()),
      ),
      OptionTile(
        icon: Icons.school,
        title: tx('Kuralları öğren', 'Learn the rules'),
        subtitle: tx('Resimli, kısa dersler.', 'Short lessons with pictures.'),
        onTap: () => showLessonMenu(context),
      ),
    ];
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: wide ? 1280 : 640),
        child: ListView(
          padding: EdgeInsets.fromLTRB(wide ? 40 : 18, wide ? 30 : 12, wide ? 40 : 18, 24),
          children: [
            Row(
              children: [
                Drawing('logo', drawLogo, width: wide ? 76 : 50),
                SizedBox(width: wide ? 14 : 8),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text('Boardgames', style: kDisplay.copyWith(fontSize: wide ? 52 : 34)),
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
            SizedBox(height: wide ? 24 : 12),
            if (wide)
              SizedBox(
                height: (box.maxHeight - 262).clamp(300.0, 540.0),
                child: Row(
                  spacing: gap,
                  children: [for (final l in lids) Expanded(child: l)],
                ),
              )
            else
              for (final l in lids) ...[SizedBox(height: 122, child: l), SizedBox(height: gap)],
            if (wide) SizedBox(height: gap),
            if (wide)
              Row(
                spacing: gap,
                children: [for (final t in tiles) Expanded(child: t)],
              )
            else
              Column(spacing: gap, children: tiles),
          ],
        ),
      ),
    );
  }
}

String _playersText(GameInfo info) => info.minPlayers == info.maxPlayers
    ? tx('${info.minPlayers} kişi', '${info.minPlayers} players')
    : tx('${info.minPlayers}-${info.maxPlayers} kişi', '${info.minPlayers}-${info.maxPlayers} players');

class _Lid extends StatelessWidget {
  const _Lid(this.id, {required this.tall});
  final String id;
  final bool tall;

  @override
  Widget build(BuildContext context) {
    final label = Container(
      width: tall ? null : 150,
      color: kPaper,
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          tall
              ? FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(gameName(id), style: kDisplay.copyWith(color: kInk, fontSize: 30)),
                )
              : Text(gameName(id), style: kDisplay.copyWith(color: kInk, fontSize: 24)),
          const SizedBox(height: 5),
          Text(
            _playersText(gameCatalog[id]!),
            style: const TextStyle(color: Color(0xFF5E5340), fontWeight: FontWeight.w600, fontSize: 15),
          ),
        ],
      ),
    );
    final art = Expanded(child: Drawing((id, tall, app.turkish), (c, s) => drawLid(c, s, id)));
    return Material(
      shape: const BeveledRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(10)), side: BorderSide(color: kLine, width: 3)),
      clipBehavior: Clip.antiAlias,
      elevation: 6,
      child: Stack(
        fit: StackFit.expand,
        children: [
          tall
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [art, label])
              : Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [label, art]),
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: ValueKey('lid-$id'),
              onTap: () => showPanel<void>(context, (_) => _PlayPanel(id), art: id),
            ),
          ),
        ],
      ),
    );
  }
}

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

enum _Page { menu, bots, here }

class _PlayPanel extends StatefulWidget {
  const _PlayPanel(this.id);
  final String id;
  @override
  State<_PlayPanel> createState() => _PlayPanelState();
}

class _PlayPanelState extends State<_PlayPanel> {
  late final GameInfo info = gameCatalog[widget.id]!;
  late final bool many = info.minPlayers != info.maxPlayers;
  late final bool words = widget.id == 'words';
  final _name = TextEditingController(text: app.name);
  late final List<TextEditingController> _names = [
    for (var i = 0; i < info.maxPlayers; i++)
      TextEditingController(
        text: i == 0 && app.name.isNotEmpty ? app.name : tx('Oyuncu ${i + 1}', 'Player ${i + 1}'),
      ),
  ];
  _Page _page = _Page.menu;

  /// People on this device, bots included.
  late int _count = min(4, info.maxPlayers);
  int _level = 1;

  /// Colour against a bot: 0 white, 1 black, 2 random.
  int _side = 0;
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

  /// The entered name, or null after asking for one.
  String? _needName() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = tx('Önce adını yaz.', 'Enter your name first.'));
      return null;
    }
    app.update(name: name);
    return name;
  }

  Future<void> _host({required bool internet}) async {
    final name = _needName();
    if (name == null) return;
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

  void _start(LocalSession session) {
    final nav = Navigator.of(context)..pop();
    nav.push(MaterialPageRoute<void>(builder: (_) => MatchScreen(session)));
  }

  void _startBots() {
    final typed = _name.text.trim();
    if (typed.isNotEmpty) app.update(name: typed);
    final me = typed.isEmpty ? tx('Sen', 'You') : typed;
    final seat = many ? Random().nextInt(_count) : (_side == 2 ? Random().nextInt(2) : _side);
    const bots = ['Pixel', 'Robo', 'Turbo', 'Nano', 'Mega'];
    final names = bots.take(_count - 1).toList()..insert(seat, me);
    _start(
      LocalSession(
        widget.id,
        names,
        levels: {
          for (var i = 0; i < _count; i++)
            if (i != seat) i: _level,
        },
      ),
    );
  }

  /// What a name stands for in the word game, where one device is shared by
  /// two clue givers and two groups.
  String _role(int i) {
    final giver = i < _count ~/ 2;
    final what = giver ? tx('ipucu veren', 'clue giver') : tx('tahmin edenler', 'guessers');
    if (_count == 2) return '${what[0].toUpperCase()}${what.substring(1)}'.replaceFirst('Ipucu', 'İpucu');
    return i.isEven ? tx('Kırmızı: $what', 'Red: $what') : tx('Mavi: $what', 'Blue: $what');
  }

  void _startHere() => _start(
        LocalSession(
            widget.id,
            [
              for (var i = 0; i < _count; i++)
                _names[i].text.trim().isEmpty
                    ? tx('Oyuncu ${i + 1}', 'Player ${i + 1}')
                    : _names[i].text.trim(),
            ],
            language: language),
      );

  Widget _title(String text) => Row(
        children: [
          if (_page != _Page.menu)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: IconButton(
                tooltip: tx('Geri', 'Back'),
                onPressed: () => setState(() => _page = _Page.menu),
                icon: const Icon(Icons.arrow_back),
              ),
            ),
          Expanded(child: Text(text, style: kDisplay.copyWith(fontSize: 27))),
        ],
      );

  Widget _startButton(VoidCallback go) => Padding(
        padding: const EdgeInsets.only(top: 18),
        child: FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
          onPressed: go,
          child: Text(tx('Başla', 'Start')),
        ),
      );

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: switch (_page) {
          _Page.menu => _menu(),
          _Page.bots => [
              _title(tx('Botlara karşı', 'Against bots')),
              const SizedBox(height: 14),
              _NameField(_name),
              const SizedBox(height: 12),
              FieldLabel(tx('Zorluk', 'Difficulty')),
              ChoiceBar<int>(
                  options: levelOptions, value: _level, onChanged: (v) => setState(() => _level = v)),
              const SizedBox(height: 12),
              if (many) ...[
                FieldLabel(tx('Bot sayısı', 'Number of bots')),
                ChoiceBar<int>(
                  options: {for (var n = info.minPlayers; n <= info.maxPlayers; n++) n: '${n - 1}'},
                  value: _count,
                  onChanged: (v) => setState(() => _count = v),
                ),
              ] else ...[
                FieldLabel(tx('Rengin', 'Your colour')),
                ChoiceBar<int>(
                  options: {0: tx('Beyaz', 'White'), 1: tx('Siyah', 'Black'), 2: tx('Rastgele', 'Random')},
                  value: _side,
                  onChanged: (v) => setState(() => _side = v),
                ),
              ],
              _startButton(_startBots),
            ],
          _Page.here => [
              _title(tx('Bu cihazda', 'On this device')),
              const SizedBox(height: 14),
              if (words) ...[
                FieldLabel(tx('Nasıl oynanacak?', 'How will you play?')),
                ChoiceBar<int>(
                  options: {4: tx('İki takım', 'Two teams'), 2: tx('Tek takım', 'One team')},
                  value: _count,
                  onChanged: (v) => setState(() => _count = v),
                ),
                const SizedBox(height: 14),
              ] else if (many) ...[
                FieldLabel(tx('Kaç kişi?', 'How many players?')),
                ChoiceBar<int>(
                  options: {for (var n = info.minPlayers; n <= info.maxPlayers; n++) n: '$n'},
                  value: _count,
                  onChanged: (v) => setState(() => _count = v),
                ),
                const SizedBox(height: 14),
              ],
              for (var i = 0; i < _count; i++) ...[
                TextField(
                  controller: _names[i],
                  maxLength: 16,
                  decoration: InputDecoration(
                    labelText: words ? _role(i) : tx('${i + 1}. oyuncu', 'Player ${i + 1}'),
                    counterText: '',
                  ),
                ),
                if (i < _count - 1) const SizedBox(height: 10),
              ],
              _startButton(_startHere),
            ],
        },
      );

  List<Widget> _menu() => [
        _title(gameName(widget.id)),
        const SizedBox(height: 14),
        _NameField(_name),
        const SizedBox(height: 14),
        if (_waking) ...[const _WakingText(), const SizedBox(height: 12)],
        if (_error != null) ...[_ErrorText(_error!), const SizedBox(height: 12)],
        Column(
          spacing: 10,
          children: [
            if (info.bots)
              OptionTile(
                icon: Icons.smart_toy,
                title: tx('Botlara karşı', 'Against bots'),
                subtitle: tx('Tek başına oyna, zorluğu seç.', 'Play alone and pick the difficulty.'),
                onTap: _busy ? null : () => setState(() => _page = _Page.bots),
              ),
            if (app.serverUrl.isNotEmpty)
              OptionTile(
                icon: Icons.public,
                title: tx('İnternetten oyna', 'Play online'),
                subtitle: tx('Oda kur, kodu arkadaşlarına gönder.', 'Open a room and send friends the code.'),
                onTap: _busy ? null : () => _host(internet: true),
              ),
            if (OnlineSession.canHost)
              OptionTile(
                icon: Icons.wifi,
                title: tx('Aynı Wi-Fi’da oyna', 'Play on the same Wi-Fi'),
                subtitle: tx(
                  'Yan yanaysanız, internet gerekmez.',
                  'For when you are together; no internet needed.',
                ),
                onTap: _busy ? null : () => _host(internet: false),
              ),
            OptionTile(
              icon: Icons.people,
              title: tx('Bu cihazda oyna', 'Play on this device'),
              subtitle: tx('Cihaz elden ele geçer.', 'Pass the device around.'),
              onTap: _busy ? null : () => setState(() => _page = _Page.here),
            ),
            OptionTile(
              icon: Icons.school,
              title: tx('Nasıl oynanır?', 'How to play'),
              subtitle: tx('Resimli, kısa dersler.', 'Short lessons with pictures.'),
              onTap: () => showLessons(context, widget.id),
            ),
          ],
        ),
      ];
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
          if (_busy && cleanCode(_code.text).length == 4) ...[
            const _WakingText(),
            const SizedBox(height: 12)
          ],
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
                'Boş bırak. Yalnızca başka bir sunucu için.',
                'Leave empty. Only for using another server.',
              ),
              helperStyle: const TextStyle(color: kMuted),
            ),
          ),
          const SizedBox(height: 14),
          FieldLabel(tx('Ses efektleri', 'Sound effects')),
          ChoiceBar<bool>(
            options: {true: tx('Açık', 'On'), false: tx('Kapalı', 'Off')},
            value: app.sound,
            onChanged: (v) => setState(() => app.update(sound: v)),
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
