import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'board.dart';
import 'garden.dart';
import 'picto.dart';
import 'settings.dart';
import 'sound.dart';
import 'tank.dart';
import 'tuki_copy.dart';
import 'voice.dart';

/// Ajustes, tablero importado y voz, compartidos por todas las pantallas.
class AppState extends ChangeNotifier {
  final Directory directory;
  final Voice voice;
  final Sound sound;
  final BoardStore _boards;
  AppState({required this.directory, required this.voice, SoundBackend? sound})
    : sound = Sound(sound, voice),
      _boards = BoardStore(directory);

  Settings _settings = const Settings();
  Settings get settings => _settings;
  Board? _board;
  Board? get board => _board;
  File get _file => File('${directory.path}/ajustes.json');

  Tank _tank = Tank();
  Tank get tank => _tank;
  File get _tankFile => File('${directory.path}/pecera.json');
  Garden _garden = Garden();
  Garden get garden => _garden;
  File get _gardenFile => File('${directory.path}/huerto.json');
  Future<void> _writing = Future.value();

  Future<void> load() async {
    try {
      _settings = Settings.fromJson(
        jsonDecode(await _file.readAsString()) as Map,
      );
    } catch (_) {
      // Primer uso o archivo ilegible: valen los valores iniciales.
    }
    _tank = await _read(_tankFile, Tank.fromJson) ?? Tank();
    _garden = await _read(_gardenFile, Garden.fromJson) ?? Garden();
    _board = await _boards.load();
    await _configureVoice();
    notifyListeners();
  }

  /// Lo que hizo el niño, o nulo si todavía no hay nada.
  static Future<T?> _read<T>(File file, T Function(Map) decode) async {
    try {
      return decode(jsonDecode(await file.readAsString()) as Map);
    } on PathNotFoundException {
      return null;
    } catch (_) {
      // No se entiende: se aparta en vez de escribir encima.
      try {
        final name = file.path.replaceFirst(RegExp(r'\.json$'), '');
        await file.rename('${name}_apartada.json');
      } on FileSystemException {
        // Tampoco se puede mover.
      }
      return null;
    }
  }

  Future<void> _configureVoice() =>
      voice.configure(board?.voice ?? const VoiceSettings(), settings.volume);

  Future<void> update(Settings value) async {
    final volume = settings.volume;
    _settings = value;
    notifyListeners();
    if (volume != value.volume) await _configureVoice();
    await _write(_file, value.toJson());
  }

  /// Nunca queda a medias: el archivo anterior vale hasta que el nuevo está
  /// completo.
  static Future<void> _write(File file, Map<String, dynamic> json) async {
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsString(jsonEncode(json), flush: true);
    await temporary.rename(file.path);
  }

  /// De una en una, para que la última sea la que queda.
  Future<void> _save(File file, Map<String, dynamic> Function() json) =>
      _writing = _writing
          .then((_) => _write(file, json()))
          // Sin espacio, el juego sigue; se volverá a guardar con lo siguiente.
          .catchError((Object _) {});

  Future<void> saveTank() => _save(_tankFile, () => tank.toJson());
  Future<void> saveGarden() => _save(_gardenFile, () => garden.toJson());

  Future<void> emptyTank() async {
    _tank = Tank();
    await saveTank();
    notifyListeners();
  }

  Future<void> emptyGarden() async {
    _garden = Garden();
    await saveGarden();
    notifyListeners();
  }

  /// Música de un juego, al volumen de la voz.
  void play(Uint8List wav, void Function(double?) at) =>
      sound.play(wav, settings.music ? settings.volume : 0, at);

  /// Ni voz ni música.
  void hush() {
    voice.stop();
    sound.stop();
  }

  Future<void> useBoard(CopyProfile profile) async {
    _board = await _boards.save(profile);
    _settings = settings.copyWith(volume: profile.volume);
    await _configureVoice();
    await update(settings);
  }

  Future<void> removeBoard() async {
    await _boards.remove();
    _board = null;
    await _configureVoice();
    notifyListeners();
  }

  /// La palabra como la conoce el niño: su símbolo, su foto y su voz.
  Picto picto(Word word) {
    final bundled = Picto.bundled(word);
    final own = [
      word.text,
      ...word.also,
    ].map((text) => board?.find(text)).nonNulls.firstOrNull;
    return own == null
        ? bundled
        : Picto(
            own.text,
            image: own.image ?? bundled.image,
            recording: own.recording,
            color: own.color,
            photo: own.photo,
          );
  }

  String label(String text) =>
      board?.uppercase ?? true ? text.toUpperCase() : text;

  Motion motionFor(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context) ? Motion.still : settings.motion;
}
