import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'picto.dart';
import 'settings.dart';

abstract class VoiceBackend {
  /// Falla si el dispositivo no tiene voz en español.
  Future<void> configure(VoiceSettings settings, double volume);
  Future<void> speak(String text);

  /// Termina al acabar el archivo o al detenerlo.
  Future<void> playFile(String path);
  Future<void> stop();
}

class DeviceVoice implements VoiceBackend {
  final _tts = FlutterTts();
  final _player = AudioPlayer();

  @override
  Future<void> configure(VoiceSettings settings, double volume) async {
    AudioPlayer.preparationTimeout = const Duration(seconds: 5);
    await _player.setVolume(volume);
    await _tts.awaitSpeakCompletion(true);
    var available = false;
    for (final locale in [?settings.locale, 'es-ES', 'es']) {
      if (await _tts.setLanguage(locale) == 1) {
        available = true;
        break;
      }
    }
    if (!available) throw StateError('Sin voz en español');
    if (settings.name != null && settings.locale != null) {
      // Si esa voz no está aquí, sigue la voz en español predeterminada.
      await _tts.setVoice({'name': settings.name!, 'locale': settings.locale!});
    }
    await _tts.setPitch(settings.pitch);
    await _tts.setSpeechRate(settings.rate);
    await _tts.setVolume(volume);
  }

  @override
  Future<void> speak(String text) async {
    if (await _tts.speak(text) != 1) throw StateError('Voz no disponible');
  }

  @override
  Future<void> playFile(String path) async {
    final finished = _player.onPlayerStateChanged.firstWhere(
      (s) => s == PlayerState.completed || s == PlayerState.stopped,
    );
    await _player.play(DeviceFileSource(path));
    // Las grabaciones de Tuki Tuki duran 10 segundos como máximo.
    await finished.timeout(const Duration(seconds: 15));
  }

  @override
  Future<void> stop() => Future.wait([_tts.stop(), _player.stop()]);
}

/// Dice palabras. Una petición nueva interrumpe siempre a la anterior.
class Voice {
  final VoiceBackend _backend;
  Voice(this._backend);

  /// Falso cuando no hay voz en español y falta decir algo sin grabación.
  final ValueNotifier<bool> available = ValueNotifier(true);
  Future<void> _queue = Future.value();
  int _turn = 0;
  (VoiceSettings, double) _wanted = const (VoiceSettings(), 1);
  bool _ready = true;

  Future<void> _enqueue(Future<void> Function() action) =>
      _queue = _queue.then((_) => action()).catchError((Object _) {});

  Future<void> configure(VoiceSettings settings, double volume) {
    _wanted = (settings, volume);
    return _enqueue(_configure);
  }

  Future<void> _configure() async {
    final (settings, volume) = _wanted;
    try {
      await _backend.configure(settings, volume);
      available.value = _ready = true;
    } catch (_) {
      available.value = _ready = false;
    }
  }

  Future<void> say(List<Picto> words) {
    final turn = ++_turn;
    return _enqueue(() async {
      if (turn != _turn) return;
      await _backend.stop();
      // Sin esperar: la cola queda libre para interrumpir.
      unawaited(_sayAll(words, turn));
    });
  }

  Future<void> _sayAll(List<Picto> words, int turn) async {
    for (final word in words) {
      if (turn != _turn) return;
      if (word.recording case final recording?) {
        try {
          await _backend.playFile(recording);
          continue;
        } catch (_) {
          if (turn != _turn) return;
        }
      }
      // La voz pudo instalarse después. Mejor callar que leer español con una
      // voz de otro idioma.
      if (!_ready) await _configure();
      if (turn != _turn) return;
      if (!_ready) continue;
      try {
        await _backend.speak(word.text);
        available.value = true;
      } catch (_) {
        available.value = false;
      }
    }
  }

  Future<void> stop() {
    ++_turn;
    return _enqueue(_backend.stop);
  }
}
