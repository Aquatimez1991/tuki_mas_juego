import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'picto.dart';
import 'settings.dart';
import 'tuki_copy.dart';

class BoardPage {
  final String name;

  /// Nulo es un espacio reservado: las palabras no cambian de sitio.
  final List<Picto?> slots;
  const BoardPage(this.name, this.slots);
}

/// Tablero del niño traído de Tuki Tuki.
class Board {
  final String child;
  final bool uppercase;
  final int portraitColumns, landscapeColumns, root;
  final VoiceSettings voice;
  final List<BoardPage> pages;
  Board({
    required this.child,
    required this.uppercase,
    required this.portraitColumns,
    required this.landscapeColumns,
    required this.root,
    required this.voice,
    required this.pages,
  });

  /// Todas las palabras que se dicen, primero las de la página principal.
  late final List<Picto> words = {
    for (final page in [pages[root], ...pages])
      for (final slot in page.slots)
        if (slot != null && slot.opens == null) slot,
  }.toList();
  late final Map<String, Picto> _byText = {
    for (final word in words.reversed) word.text.toLowerCase(): word,
  };
  Picto? find(String text) => _byText[text.toLowerCase()];
  Iterable<Picto> get photos => words.where((w) => w.photo);
  int get recordings => words.where((w) => w.recording != null).length;
}

/// Guarda un solo tablero. Cada importación usa una carpeta nueva; la anterior
/// se borra cuando la nueva ya está completa.
class BoardStore {
  final Directory directory;
  const BoardStore(this.directory);
  Directory get _root => Directory('${directory.path}/tablero');

  Future<Board?> load() async {
    if (!await _root.exists()) return null;
    final folders = await _root
        .list()
        .where((e) => e is Directory)
        .cast<Directory>()
        .toList();
    folders.sort((a, b) => b.path.compareTo(a.path));
    for (final folder in folders) {
      try {
        return await _read(folder);
      } catch (_) {
        // Importación interrumpida: vale la anterior.
      }
    }
    return null;
  }

  Future<Board> save(CopyProfile profile) async {
    final folder = Directory(
      '${_root.path}/${DateTime.now().microsecondsSinceEpoch}',
    );
    await folder.create(recursive: true);
    try {
      final names = Map<Uint8List, String>.identity();
      Future<String?> write(Uint8List? bytes, String extension) async {
        if (bytes == null) return null;
        if (names[bytes] case final name?) return name;
        final name = names[bytes] = '${names.length}.$extension';
        await File('${folder.path}/$name').writeAsBytes(bytes);
        return name;
      }

      final pages = <Map<String, dynamic>>[];
      for (final board in profile.boards) {
        final slots = <Map<String, dynamic>?>[];
        for (final slot in board.slots) {
          slots.add(
            slot == null
                ? null
                : {
                    'text': slot.text,
                    'image': await write(
                      slot.image,
                      slot.photo ? 'jpg' : 'png',
                    ),
                    'photo': slot.photo,
                    'recording': await write(slot.recording, 'm4a'),
                    'color': slot.color,
                    'opens': slot.opens,
                  },
          );
        }
        pages.add({'name': board.name, 'slots': slots});
      }
      // Se escribe al final: sin él, la carpeta no cuenta como tablero.
      await File('${folder.path}/tablero.json').writeAsString(
        jsonEncode({
          'child': profile.name,
          'uppercase': profile.uppercase,
          'portraitColumns': profile.portraitColumns,
          'landscapeColumns': profile.landscapeColumns,
          'root': profile.root,
          'voice': profile.voice.toJson(),
          'pages': pages,
        }),
        flush: true,
      );
      final board = await _read(folder);
      await for (final other in _root.list()) {
        if (other is Directory &&
            !FileSystemEntity.identicalSync(other.path, folder.path)) {
          await other.delete(recursive: true);
        }
      }
      return board;
    } catch (_) {
      if (await folder.exists()) await folder.delete(recursive: true);
      rethrow;
    }
  }

  Future<void> remove() async {
    if (await _root.exists()) await _root.delete(recursive: true);
  }

  Future<Board> _read(Directory folder) async {
    final json =
        jsonDecode(await File('${folder.path}/tablero.json').readAsString())
            as Map;
    String? path(Object? name) => name == null ? null : '${folder.path}/$name';
    return Board(
      child: json['child'] as String,
      uppercase: json['uppercase'] as bool,
      portraitColumns: json['portraitColumns'] as int,
      landscapeColumns: json['landscapeColumns'] as int,
      root: json['root'] as int,
      voice: VoiceSettings.fromJson(json['voice'] as Map),
      pages: [
        for (final page in (json['pages'] as List).cast<Map>())
          BoardPage(page['name'] as String, [
            for (final slot in (page['slots'] as List).cast<Map?>())
              slot == null
                  ? null
                  : Picto(
                      slot['text'] as String,
                      image: switch (path(slot['image'])) {
                        null => null,
                        final file => ResizeImage(
                          FileImage(File(file)),
                          width: 400,
                          height: 400,
                          policy: ResizeImagePolicy.fit,
                        ),
                      },
                      recording: path(slot['recording']),
                      photo: slot['photo'] as bool,
                      color: _color(slot['color'] as String?),
                      opens: slot['opens'] as int?,
                    ),
          ]),
      ],
    );
  }

  static Color _color(String? hex) {
    final value = int.tryParse(hex?.replaceFirst('#', '') ?? '', radix: 16);
    return value == null ? Colors.white : Color(0xFF000000 | value);
  }
}
