import 'package:audioplayers/audioplayers.dart';

import '../engine/sound_cues.dart';
import 'app_state.dart';

/// Plays the short effects. Sound must never get in the way of the game, so
/// every problem here is ignored.
class Sounds {
  Sounds._();
  static final Sounds instance = Sounds._();

  final Map<String, AudioPlayer> _players = {};
  Future<void>? _loading;

  /// Loads all effects once, so that the first one is not late.
  Future<void> prepare() => _loading ??= _load();

  Future<void> _load() async {
    try {
      // Leaves the music that is already playing on the phone alone.
      await AudioPlayer.global.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            contentType: AndroidContentType.sonification,
            usageType: AndroidUsageType.game,
            audioFocus: AndroidAudioFocus.none,
          ),
          iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
        ),
      );
    } catch (_) {
      // Not every platform has this setting.
    }
    for (final name in kSounds) {
      try {
        final p = AudioPlayer();
        await p.setPlayerMode(PlayerMode.lowLatency);
        await p.setReleaseMode(ReleaseMode.stop);
        await p.setSource(AssetSource('sounds/$name.wav'));
        _players[name] = p;
      } catch (_) {
        // This one stays silent.
      }
    }
  }

  Future<void> play(List<String> names) async {
    for (final (i, name) in names.indexed) {
      if (i > 0) await Future<void>.delayed(const Duration(milliseconds: 320));
      if (!app.sound) return;
      final p = _players[name];
      if (p == null) continue;
      try {
        await p.stop();
        await p.resume();
      } catch (_) {
        // Missed one effect; the next will try again.
      }
    }
  }
}
