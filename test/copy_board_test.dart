import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tuki_mas_juegos/core/app_state.dart';
import 'package:tuki_mas_juegos/core/garden.dart';
import 'package:tuki_mas_juegos/core/picto.dart';
import 'package:tuki_mas_juegos/core/settings.dart';
import 'package:tuki_mas_juegos/core/tuki_copy.dart';
import 'package:tuki_mas_juegos/core/voice.dart';
import 'package:tuki_mas_juegos/games/el_armario/wardrobe.dart';
import 'package:tuki_mas_juegos/games/el_cohete/rocket.dart';
import 'package:tuki_mas_juegos/games/la_banda/music.dart';
import 'package:tuki_mas_juegos/games/la_tienda/shop.dart';
import 'fakes.dart';

/// Creada por BackupService de Tuki Tuki, no por esta aplicación.
Uint8List realCopy() => File('test/fixtures/copia_tuki.zip').readAsBytesSync();

Uint8List rewrite(void Function(Map json) change) {
  final source = ZipDecoder().decodeBytes(realCopy());
  final json =
      jsonDecode(utf8.decode(source.find('copia.json')!.readBytes()!)) as Map;
  change(json);
  final target = Archive();
  for (final file in source.files) {
    if (file.name == 'copia.json') continue;
    final bytes = file.readBytes()!;
    target.add(ArchiveFile.noCompress(file.name, bytes.length, bytes));
  }
  target.add(ArchiveFile.string('copia.json', jsonEncode(json)));
  return ZipEncoder().encodeBytes(target);
}

Matcher failsWith(String text) => throwsA(
  isA<CopyException>().having((e) => e.message, 'message', contains(text)),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory folder;
  late FakeVoice speech;
  Future<AppState> open() async {
    final app = AppState(directory: folder, voice: Voice(speech));
    await app.load();
    return app;
  }

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('tuki_mas_juegos_');
    speech = FakeVoice();
  });
  tearDown(() => folder.delete(recursive: true));

  test('lee una copia real de Tuki Tuki', () {
    final profiles = readTukiCopy(realCopy());
    expect(profiles.map((p) => p.name), ['Leo', 'Ana']);
    final leo = profiles.first;
    expect(leo.uppercase, isFalse);
    expect((leo.portraitColumns, leo.landscapeColumns), (2, 4));
    expect(leo.volume, .6);
    // Sin voz elegida, Tuki Tuki usa un tono grave o agudo según el perfil.
    expect((leo.voice.rate, leo.voice.pitch), (.4, .7));
    expect(profiles.last.voice.pitch, 1.2);
    // Mismo orden que ve el niño, con su hueco.
    final root = leo.boards[leo.root].slots;
    expect(root.map((s) => s?.text), ['Comida', null, 'Más', 'Quiero']);
    expect(leo.boards[root[0]!.opens!].slots.single!.text, 'Mi vaso');
    expect(leo.boards[root[0]!.opens!].slots.single!.photo, isTrue);
    expect(root[2]!.recording, [7, 8, 9]);
    expect(root[2]!.photo, isFalse);
    // Una locución .mp3 antigua no suena en Tuki Tuki; aquí tampoco.
    expect(root[3]!.recording, isNull);
  });

  test('rechaza archivos dañados, ajenos o de una versión posterior', () {
    final bytes = realCopy();
    expect(() => readTukiCopy(Uint8List(0)), failsWith('dañado'));
    expect(
      () => readTukiCopy(Uint8List.fromList('hola'.codeUnits)),
      failsWith('dañado'),
    );
    expect(
      () => readTukiCopy(bytes.sublist(0, bytes.length ~/ 2)),
      failsWith('dañado'),
    );
    expect(
      () => readTukiCopy(rewrite((j) => j['version'] = 2)),
      failsWith('más nueva'),
    );
    expect(
      () => readTukiCopy(rewrite((j) => j['profiles'][0]['rootBoard'] = 9)),
      failsWith('dañado'),
    );
    expect(
      () => readTukiCopy(
        rewrite(
          (j) => j['profiles'][0]['boards'][0]['pictures'][0]['image'] =
              'media/no-existe.png',
        ),
      ),
      failsWith('dañado'),
    );
  });

  test('las palabras del juego usan el símbolo y la voz del niño', () async {
    final app = await open();
    expect(app.picto(Words.more).recording, isNull);
    expect(app.label('Más'), 'MÁS');
    await app.useBoard(readTukiCopy(realCopy()).first);

    final more = app.picto(Words.more);
    expect(File(more.recording!).readAsBytesSync(), [7, 8, 9]);
    expect(more.image, isA<ResizeImage>());
    expect(more.color, const Color(0xFFA9DDF9));
    // «Parar» no está en su tablero: vale el símbolo incluido.
    expect(app.picto(Words.stop).image, isA<AssetImage>());
    expect(app.label('Más'), 'Más');
    expect(app.settings.volume, .6);
    expect(speech.configured.last.$1.rate, .4);
    expect(speech.configured.last.$2, .6);
    expect(app.board!.photos.map((p) => p.text), ['Mi vaso']);
  });

  test('reconoce otras formas de la palabra en el tablero del niño', () async {
    final app = await open();
    expect(app.picto(Words.draw).text, 'Dibujar');
    final copy = rewrite((json) {
      final pictures = json['profiles'][0]['boards'][0]['pictures'];
      pictures[0]['text'] = 'PINTAR';
    });
    await app.useBoard(readTukiCopy(copy).first);
    final draw = app.picto(Words.draw);
    expect(draw.text, 'PINTAR');
    expect(File(draw.recording!).readAsBytesSync(), [7, 8, 9]);
    expect(app.picto(Words.eat).text, 'Comer');
  });

  test('el tablero y los ajustes siguen al volver a abrir', () async {
    var app = await open();
    await app.useBoard(readTukiCopy(realCopy()).first);
    await app.update(app.settings.copyWith(motion: Motion.soft));
    app = await open();
    expect(app.board!.child, 'Leo');
    expect(app.settings.motion, Motion.soft);
    expect(File(app.picto(Words.more).recording!).existsSync(), isTrue);

    // Traer otra copia sustituye a la anterior y no deja restos.
    await app.useBoard(readTukiCopy(realCopy()).last);
    app = await open();
    expect(app.board!.child, 'Ana');
    final saved = Directory('${folder.path}/tablero');
    expect(saved.listSync(), hasLength(1));
    await app.removeBoard();
    expect(saved.existsSync(), isFalse);
    expect((await open()).board, isNull);
  });

  test('una importación interrumpida conserva el tablero anterior', () async {
    final app = await open();
    await app.useBoard(readTukiCopy(realCopy()).first);
    await Directory(
      '${folder.path}/tablero/9999999999999999',
    ).create(recursive: true);
    expect((await open()).board!.child, 'Leo');
  });

  test('unos ajustes ilegibles no impiden jugar', () async {
    await File('${folder.path}/ajustes.json').writeAsString('{roto');
    expect((await open()).settings.motion, Motion.normal);
  });

  test('todos los símbolos incluidos existen y están atribuidos', () {
    final catalog =
        jsonDecode(File('assets/pictograms/catalog.json').readAsStringSync())
            as Map;
    final ids = {for (final e in catalog.values) e['id']};
    for (final word in [
      Words.stop,
      Words.go,
      Words.help,
      Words.done,
      Words.other,
      Words.draw,
      Words.eat,
      Words.put,
      Words.sow,
      Words.irrigate,
      Words.wait,
      Words.harvest,
      Words.basket,
      Words.come,
      Words.bye,
      Words.home,
      Words.school,
      Words.park,
      Words.shop,
      Words.bus,
      Words.shower,
      Words.towel,
      Words.teeth,
      Words.sleep,
      Words.wake,
      Words.take,
      Words.cold,
      Words.hot,
      Words.search,
      Words.want,
      Words.thanks,
      Words.music,
      Words.fast,
      Words.slow,
      for (final instrument in Instrument.values) instrument.word,
      Words.open,
      Words.close,
      Words.see,
      Words.rocket,
      Words.one,
      Words.two,
      Words.three,
      for (final world in World.values) world.word,
      for (final product in Product.values) product.word,
      for (final garment in Garment.values) garment.word,
      for (final weather in Weather.values) weather.word,
      for (final crop in Crop.values) crop.word,
      ...Words.basics,
      const Word('Mis palabras', 6517),
    ]) {
      expect(ids, contains(word.symbol), reason: word.text);
      expect(
        File('assets/pictograms/${word.symbol}.png').existsSync(),
        isTrue,
        reason: word.text,
      );
    }
    // Todo lo que se reparte con la aplicación tiene su procedencia.
    final files = [
      for (final file in Directory('assets/pictograms').listSync())
        if (RegExp(r'(\d+)\.png$').firstMatch(file.path) case final match?)
          int.parse(match[1]!),
    ];
    expect(files, unorderedEquals(ids));
  });
}
