import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:tuki_mas_juegos/core/app_state.dart';
import 'package:tuki_mas_juegos/core/settings.dart';
import 'package:tuki_mas_juegos/core/sound.dart';
import 'package:tuki_mas_juegos/core/voice.dart';

class FakeVoice implements VoiceBackend {
  /// Lo que sonó; las grabaciones llevan ▶ y el nombre del archivo.
  final List<String> spoken = [];
  final List<Completer<void>> pending = [];
  final List<(VoiceSettings, double)> configured = [];
  bool noSpanish = false, brokenSpeech = false;
  bool brokenFiles = false, manual = false;

  /// Android reinició la voz: no habla hasta que se vuelve a preparar.
  bool disconnected = false;
  int stops = 0;
  @override
  Future<void> configure(VoiceSettings settings, double volume) async {
    if (noSpanish) throw StateError('Sin voz');
    configured.add((settings, volume));
    disconnected = false;
  }

  Future<void> _sound(String entry) {
    spoken.add(entry);
    if (!manual) return Future.value();
    pending.add(Completer());
    return pending.last.future;
  }

  @override
  Future<void> speak(String text) => brokenSpeech || disconnected
      ? Future.error(StateError('Sin voz'))
      : _sound(text);
  @override
  Future<void> playFile(String path) => brokenFiles
      ? Future.error(StateError('Dañado'))
      : _sound('▶ ${path.split(RegExp(r'[/\\]')).last}');
  @override
  Future<void> stop() async => stops++;
}

class FakeSound implements SoundBackend {
  final List<String> log = [];
  final List<double> volumes = [];
  void Function(double)? at;
  Completer<void>? wait;
  bool broken = false;
  @override
  Future<void> prepare(Uint8List wav, double volume) async {
    if (broken) throw StateError('Sin sonido');
    log.add('listo');
    volumes.add(volume);
    await wait?.future;
  }

  @override
  Future<void> start(void Function(double seconds) at) async {
    log.add('suena');
    this.at = at;
  }

  @override
  Future<void> stop() async => log.add('calla');
}

/// No escribe en disco: las pruebas de pantalla usan un reloj simulado.
class MemoryApp extends AppState {
  final FakeVoice speech;
  final FakeSound player;
  MemoryApp(FakeVoice speech) : this._(speech, FakeSound());
  MemoryApp._(this.speech, this.player)
    : super(
        directory: Directory('no-existe'),
        voice: Voice(speech),
        sound: player,
      );
  Settings _value = const Settings();
  @override
  Settings get settings => _value;
  @override
  Future<void> update(Settings value) async {
    _value = value;
    notifyListeners();
  }

  int tankSaves = 0, gardenSaves = 0;
  @override
  Future<void> saveTank() async => tankSaves++;
  @override
  Future<void> saveGarden() async => gardenSaves++;
}
