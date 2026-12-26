import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'settings.dart';

/// Error con un mensaje listo para mostrar al adulto.
class CopyException implements Exception {
  final String message;
  const CopyException(this.message);
  @override
  String toString() => message;
}

class CopyPicture {
  final String text;
  final Uint8List? image, recording;
  final String? color;
  final int? opens;
  const CopyPicture(
    this.text,
    this.image,
    this.recording,
    this.color,
    this.opens,
  );

  /// Tuki Tuki guarda las fotos en JPG y los símbolos de ARASAAC en PNG.
  bool get photo => image != null && image![0] == 0xFF;
}

class CopyBoard {
  final String name;

  /// En el orden del tablero; nulo es un espacio reservado.
  final List<CopyPicture?> slots;
  const CopyBoard(this.name, this.slots);
}

class CopyProfile {
  final String name;
  final bool uppercase;
  final int portraitColumns, landscapeColumns, root;
  final double volume;
  final VoiceSettings voice;
  final List<CopyBoard> boards;
  const CopyProfile({
    required this.name,
    required this.uppercase,
    required this.portraitColumns,
    required this.landscapeColumns,
    required this.root,
    required this.volume,
    required this.voice,
    required this.boards,
  });
}

const _damaged = CopyException(
  'Este archivo no es una copia de Tuki Tuki o está dañado. No se cambió nada.',
);
const _maxBytes = 100 * 1024 * 1024;

/// Lee la copia que crea Tuki Tuki en «Copia y PIN».
///
/// El formato se describe en su documento 11_copia_y_recuperacion.md. Una
/// prueba lo comprueba con una copia creada por el propio Tuki Tuki.
List<CopyProfile> readTukiCopy(Uint8List bytes) {
  try {
    final archive = ZipDecoder().decodeBytes(bytes);
    Uint8List content(String name) {
      final entry = archive.find(name);
      if (entry == null || !entry.isFile || entry.size > _maxBytes) {
        throw _damaged;
      }
      final data = entry.readBytes();
      // archive 4.0.9 no comprueba la integridad por sí mismo.
      if (data == null || data.isEmpty || getCrc32(data) != entry.crc32) {
        throw _damaged;
      }
      return data;
    }

    final json = jsonDecode(utf8.decode(content('copia.json'))) as Map;
    if (json['format'] != 'tuki-tuki-copia') throw _damaged;
    if ((json['version'] as int) > 1) {
      throw const CopyException(
        'La copia se hizo con una versión más nueva de Tuki Tuki. '
        'Actualiza Tuki Más Juegos para usarla.',
      );
    }
    final media = <String, Uint8List>{};
    Uint8List? load(Object? name) =>
        name == null ? null : media[name as String] ??= content(name);
    Uint8List? loadImage(Object? name) {
      final data = load(name);
      if (data == null) return null;
      final png = data[0] == 0x89, jpg = data[0] == 0xFF;
      return png || jpg ? data : throw _damaged;
    }

    // Las locuciones .mp3 antiguas nunca sonaron en Tuki Tuki.
    Uint8List? loadVoice(Object? name) =>
        name is String && name.endsWith('.m4a') ? load(name) : null;

    int within(Object? value, int length) {
      final index = value as int;
      return index >= 0 && index < length ? index : throw _damaged;
    }

    final profiles = [
      for (final profile in (json['profiles'] as List).cast<Map>())
        () {
          final settings = profile['settings'] as Map;
          final boards = (profile['boards'] as List).cast<Map>();
          final voiceName = settings['voiceName'] as String?;
          return CopyProfile(
            name: profile['name'] as String,
            uppercase: settings['uppercase'] as bool? ?? true,
            portraitColumns: (settings['portraitColumns'] as int? ?? 3).clamp(
              2,
              6,
            ),
            landscapeColumns: (settings['landscapeColumns'] as int? ?? 5).clamp(
              2,
              8,
            ),
            volume: (settings['voiceVolume'] as num? ?? 1).toDouble().clamp(
              0,
              1,
            ),
            voice: VoiceSettings(
              name: voiceName,
              locale: settings['voiceLocale'] as String?,
              rate: (settings['speechRate'] as num? ?? .5).toDouble().clamp(
                .2,
                .8,
              ),
              // Mismo tono que da Tuki Tuki cuando no se eligió una voz.
              pitch:
                  voiceName == null &&
                      (settings['legacyVoice'] as bool? ?? true)
                  ? (profile['femaleVoice'] as bool ? 1.2 : .7)
                  : 1,
            ),
            root: within(profile['rootBoard'], boards.length),
            boards: [
              for (final board in boards)
                () {
                  final pictures = [
                    for (final picture
                        in (board['pictures'] as List).cast<Map>())
                      CopyPicture(
                        picture['text'] as String,
                        loadImage(picture['image']),
                        loadVoice(picture['audio']),
                        picture['color'] as String?,
                        picture['opens'] == null
                            ? null
                            : within(picture['opens'], boards.length),
                      ),
                  ];
                  final order = [
                    for (final i in board['order'] as List? ?? const [])
                      i == null ? null : within(i, pictures.length),
                  ];
                  return CopyBoard(board['name'] as String, [
                    for (final i in order) i == null ? null : pictures[i],
                    for (var i = 0; i < pictures.length; i++)
                      if (!order.contains(i)) pictures[i],
                  ]);
                }(),
            ],
          );
        }(),
    ];
    return profiles.isEmpty ? throw _damaged : profiles;
  } on CopyException {
    rethrow;
  } catch (_) {
    // Formato ajeno, tipos inesperados o ZIP truncado.
    throw _damaged;
  }
}
