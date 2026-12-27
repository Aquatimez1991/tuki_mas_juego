import 'dart:async';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'voice.dart';

abstract class SoundBackend {
  /// Lo deja listo para sonar.
  Future<void> prepare(Uint8List wav, double volume);

  /// Empieza. Avisa de por dónde va, en segundos.
  Future<void> start(void Function(double seconds) at);
  Future<void> stop();
}

class DeviceSound implements SoundBackend {
  late final AudioPlayer _player = AudioPlayer()
    ..positionUpdater = TimerPositionUpdater(
      interval: const Duration(milliseconds: 200),
      getPosition: () => _player.getCurrentPosition(),
    );
  StreamSubscription<Duration>? _place;

  @override
  Future<void> prepare(Uint8List wav, double volume) async {
    await _player.setReleaseMode(ReleaseMode.stop);
    await _player.setVolume(volume);
    await _player.setSource(BytesSource(wav, mimeType: 'audio/wav'));
  }

  @override
  Future<void> start(void Function(double seconds) at) async {
    await _place?.cancel();
    _place = _player.onPositionChanged.listen(
      (place) => at(place.inMicroseconds / 1e6),
    );
    await _player.resume();
  }

  @override
  Future<void> stop() async {
    await _place?.cancel();
    _place = null;
    await _player.stop();
  }
}

/// Música de los juegos. Nunca suena a la vez que la voz: la espera.
class Sound {
  final SoundBackend? _backend;
  final Voice _voice;
  Sound(this._backend, this._voice);

  Future<void> _queue = Future.value();
  int _turn = 0;
  void Function(double?)? _listener;

  Future<void> _enqueue(Future<void> Function() action) =>
      _queue = _queue.then((_) => action()).catchError((Object _) {});

  /// Toca [wav] cuando la voz termine. Avisa a [at] al empezar (0), de por
  /// dónde va y, con nulo, de que lo han callado desde fuera del juego.
  ///
  /// Sin volumen avisa igual: el juego se mueve en silencio.
  Future<void> play(
    Uint8List wav,
    double volume,
    void Function(double?) at,
  ) async {
    final turn = ++_turn;
    _listener = at;
    // Lo de antes calla ya; esto espera a la palabra que lo pidió.
    await _enqueue(() async => _backend?.stop());
    await _voice.quiet;
    if (turn != _turn) return;
    if (_backend case final backend? when volume > 0) {
      await _enqueue(() async {
        await backend.prepare(wav, volume);
        if (turn != _turn) return;
        await backend.start((seconds) {
          if (turn == _turn && seconds > 0) at(seconds);
        });
      });
    }
    // Aunque el sonido falle, el juego sigue.
    if (turn == _turn) at(0);
  }

  /// Silencio al momento.
  Future<void> stop() {
    ++_turn;
    final listener = _listener;
    _listener = null;
    listener?.call(null);
    return _enqueue(() async => _backend?.stop());
  }
}
