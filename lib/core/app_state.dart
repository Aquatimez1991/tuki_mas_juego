import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'board.dart';
import 'picto.dart';
import 'settings.dart';
import 'tank.dart';
import 'tuki_copy.dart';
import 'voice.dart';

/// Ajustes, tablero importado y voz, compartidos por todas las pantallas.
class AppState extends ChangeNotifier {
  final Directory directory;
  final Voice voice;
  final BoardStore _boards;
  AppState({required this.directory, required this.voice})
    : _boards = BoardStore(directory);

  Settings _settings = const Settings();
  Settings get settings => _settings;
  Board? _board;
  Board? get board => _board;
  File get _file => File('${directory.path}/ajustes.json');

  Tank _tank = Tank();
  Tank get tank => _tank;
  File get _tankFile => File('${directory.path}/pecera.json');
  Future<void> _writing = Future.value();

  Future<void> load() async {
    try {
      _settings = Settings.fromJson(
        jsonDecode(await _file.readAsString()) as Map,
      );
    } catch (_) {
      // Primer uso o archivo ilegible: valen los valores iniciales.
    }
    try {
      _tank = Tank.fromJson(jsonDecode(await _tankFile.readAsString()) as Map);
    } on PathNotFoundException {
      // Todavía no hay pecera.
    } catch (_) {
      // No se entiende: se aparta en vez de escribir encima de sus peces.
      try {
        await _tankFile.rename('${directory.path}/pecera_apartada.json');
      } on FileSystemException {
        // Tampoco se puede mover.
      }
    }
    _board = await _boards.load();
    await _configureVoice();
    notifyListeners();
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
  Future<void> saveTank() => _writing = _writing
      .then((_) => _write(_tankFile, tank.toJson()))
      // Sin espacio, el juego sigue; se volverá a guardar con lo siguiente.
      .catchError((Object _) {});

  Future<void> emptyTank() async {
    _tank = Tank();
    await saveTank();
    notifyListeners();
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
