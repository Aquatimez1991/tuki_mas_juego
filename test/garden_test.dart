import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tuki_mas_juegos/core/app_state.dart';
import 'package:tuki_mas_juegos/core/garden.dart';
import 'package:tuki_mas_juegos/core/picto.dart';
import 'package:tuki_mas_juegos/core/settings.dart';
import 'package:tuki_mas_juegos/core/voice.dart';
import 'package:tuki_mas_juegos/games/activity.dart';
import 'package:tuki_mas_juegos/games/el_huerto/garden_activity.dart';
import 'package:tuki_mas_juegos/main.dart';
import 'fakes.dart';

void main() {
  late List<String> said;
  late int saves;
  setUp(() {
    said = [];
    saves = 0;
  });

  GardenActivity open({
    Motion motion = Motion.normal,
    int seed = 1,
    Garden? garden,
  }) => GardenActivity(
    ActivitySetup(
      motion: motion,
      random: Random(seed),
      say: (picto) => said.add(picto.text),
      garden: garden,
      saveGarden: () => saves++,
    ),
  );

  /// Avanza [limit] segundos o hasta que se detiene.
  double run(GardenActivity scene, [double limit = 60]) {
    var time = 0.0;
    while (scene.moving && time < limit) {
      scene.step(1 / 60);
      time += 1 / 60;
    }
    return time;
  }

  String state(GardenActivity scene) => jsonEncode(scene.garden.toJson());

  test('empieza vacío, en calma y con una palabra para seguir', () {
    final scene = open();
    expect(scene.moving, isFalse);
    expect(scene.garden.isEmpty, isTrue);
    expect(scene.words, [Words.sow, Words.irrigate, Words.wait, Words.harvest]);
    expect(scene.hint, Words.sow);
  });

  test('siguiendo «Ayuda» se llega de la semilla a la cesta', () {
    final scene = open();
    final used = <Word>[];
    Picto? extra;
    while (scene.garden.basket.isEmpty && used.length < 20) {
      used.add(scene.hint);
      extra = scene.ask(scene.hint);
      run(scene);
    }
    expect(used, [
      Words.sow,
      Words.irrigate,
      Words.wait,
      Words.irrigate,
      Words.wait,
      Words.harvest,
    ]);
    expect(extra!.text, scene.garden.basket.single.word.text);
    // La tierra queda libre para volver a empezar.
    expect(scene.hint, Words.sow);
    expect(saves, greaterThan(4));
  });

  test('se puede jugar entero tocando', () {
    final scene = open();
    final plot = scene.plots[1];
    scene.tend(plot);
    run(scene);
    final crop = plot.crop!.word.text;
    for (var i = 0; i < 2; i++) {
      scene.tend(plot);
      run(scene);
      expect(plot.wet, isTrue);
      scene.shine();
      run(scene);
      expect(plot.wet, isFalse);
    }
    expect(plot.ready, isTrue);
    scene.tend(plot);
    run(scene);
    expect(scene.garden.basket.single.word.text, crop);
    expect(said, [crop, 'Regar', 'Esperar', 'Regar', 'Esperar', crop]);
  });

  test('la planta solo crece regada, y nunca se seca ni encoge', () {
    final scene = open();
    final plot = scene.plots.first;
    scene.ask(Words.sow);
    for (var i = 0; i < 4; i++) {
      scene.ask(Words.wait);
      run(scene);
    }
    expect((plot.grown, plot.thirsty), (0, true));
    scene
      ..ask(Words.irrigate)
      ..ask(Words.wait);
    run(scene);
    expect(plot.grown, 1);
    // Muchos días sin agua después, sigue igual.
    for (var i = 0; i < 4; i++) {
      scene.ask(Words.wait);
      run(scene);
    }
    expect(plot.grown, 1);
  });

  test('las palabras que no vienen al caso no estropean nada', () {
    final scene = open();
    final empty = state(scene);
    scene.ask(Words.harvest);
    run(scene);
    expect(state(scene), empty);
    for (var i = 0; i < 3; i++) {
      scene.ask(Words.sow);
      run(scene);
    }
    final full = state(scene);
    // No cabe otra y no hay nada que cosechar: ninguna se pierde.
    expect(scene.ask(Words.sow), isNull);
    run(scene);
    expect(scene.ask(Words.harvest), isNull);
    run(scene);
    expect(state(scene), full);
  });

  test('se puede regar antes de sembrar', () {
    final scene = open();
    scene
      ..ask(Words.irrigate)
      ..ask(Words.sow)
      ..ask(Words.wait);
    run(scene);
    expect(scene.plots.first.grown, 1);
  });

  test('regar moja solo lo que tiene sed, si algo la tiene', () {
    final scene = open(
      garden: Garden(
        plots: [
          Plot(crop: Crop.apple, grown: 2),
          Plot(crop: Crop.corn),
        ],
      ),
    )..ask(Words.irrigate);
    run(scene);
    expect(scene.plots.map((p) => p.wet), [false, true, false]);
  });

  test('esperar es esperar: pedirlo otra vez no se lo salta', () {
    final scene = open()
      ..ask(Words.sow)
      ..ask(Words.irrigate)
      ..ask(Words.wait);
    run(scene, 3);
    final day = scene.day;
    expect(day, closeTo(.5, .02));
    scene
      ..ask(Words.wait)
      ..shine()
      ..tend(scene.plots.first);
    expect(scene.day, day);
    expect(scene.waiting, isTrue);
    run(scene);
    // Ha pasado un solo día.
    expect(scene.plots.first.grown, 1);
    expect(scene.day, 0);
  });

  test('«Parar» detiene el sol donde está; esperar o tocar lo sigue', () {
    final scene = open()
      ..ask(Words.sow)
      ..ask(Words.irrigate)
      ..ask(Words.wait);
    run(scene, 4);
    scene.stop();
    final day = scene.day, grown = scene.plots.first.grown;
    expect(scene.moving, isFalse);
    expect(grown, inExclusiveRange(0, 1));
    scene.step(1);
    expect((scene.day, scene.plots.first.grown), (day, grown));
    scene.tend(scene.plots.first);
    expect(scene.moving, isTrue);
    run(scene, .5);
    expect(scene.day, greaterThan(day));
    // Otra palabra da por hecho el día.
    scene
      ..stop()
      ..ask(Words.irrigate);
    expect(scene.waiting, isFalse);
    expect(scene.plots.first.grown, 1);
  });

  test('tocar dos veces seguidas no hace dos cosas', () {
    final scene = open(
      garden: Garden(plots: [Plot(crop: Crop.tomato, grown: 2)]),
    );
    final plot = scene.plots.first;
    for (var i = 0; i < 5; i++) {
      scene.tend(plot);
      run(scene, .2);
    }
    run(scene);
    expect(scene.garden.basket, [Crop.tomato]);
    expect(plot.crop, isNull);
    for (var i = 0; i < 3; i++) {
      scene.tend(plot);
      run(scene, .1);
    }
    expect(plot.crop, isNotNull);
    expect(plot.wet, isFalse);
  });

  test('salen todas las semillas antes de repetir, sin dos iguales', () {
    final scene = open();
    final seen = <Crop>[];
    for (var round = 0; round < 8; round++) {
      for (var i = 0; i < 3; i++) {
        scene.ask(Words.sow);
      }
      final crops = [for (final plot in scene.plots) plot.crop!];
      expect(crops.toSet(), hasLength(3));
      seen.addAll(crops);
      for (final plot in scene.plots) {
        plot.grown = 2;
      }
      for (var i = 0; i < 3; i++) {
        scene.ask(Words.harvest);
      }
      run(scene);
    }
    expect(seen.take(6).toSet(), Crop.values.toSet());
    expect(scene.garden.basket, unorderedEquals(seen));
  });

  test('sin movimiento, cada palabra se ve hecha al momento', () {
    final scene = open(motion: Motion.still)..ask(Words.sow);
    expect(scene.sowing, isNull);
    for (var i = 0; i < 2; i++) {
      scene.ask(Words.irrigate);
      expect((scene.can, scene.plots.first.wet), (null, true));
      scene.ask(Words.wait);
      expect(scene.plots.first.grown, i + 1);
    }
    scene.ask(Words.harvest);
    expect(scene.garden.basket, hasLength(1));
    expect(scene.moving, isFalse);
  });

  test('si se va a mitad de algo, queda hecho y guardado', () {
    final scene = open()
      ..ask(Words.sow)
      ..ask(Words.irrigate)
      ..ask(Words.wait);
    run(scene, 2);
    final garden = scene.garden, before = saves;
    scene.dispose();
    expect(garden.plots.first.grown, 1);
    expect(garden.plots.first.wet, isFalse);
    expect(saves, before + 1);
  });

  test('usa las palabras y los símbolos del niño', () {
    final scene = GardenActivity(
      ActivitySetup(
        random: Random(1),
        say: (picto) => said.add(picto.text),
        picto: (word) => Picto('mi ${word.text}'),
      ),
    );
    final plot = scene.plots.first;
    scene.tend(plot);
    final crop = 'mi ${plot.crop!.word.text}';
    scene.shake();
    expect(said, [crop, 'mi Cesta']);
    expect(scene.description, contains(crop.toLowerCase()));
  });

  test('tocar cualquier cosa en cualquier momento nunca lo rompe', () {
    for (final motion in Motion.values) {
      for (var seed = 0; seed < 12; seed++) {
        final random = Random(seed);
        final scene = open(motion: motion, seed: seed);
        var harvested = 0;
        for (var i = 0; i < 120; i++) {
          switch (random.nextInt(8)) {
            case 0:
              scene.stop();
            case 1:
              scene.shine();
            case 2:
              scene.shake();
            case 3 || 4:
              scene.tend(scene.plots[random.nextInt(3)]);
            default:
              scene.ask(scene.words[random.nextInt(4)]);
          }
          run(scene, random.nextDouble() * 4);
          for (final plot in scene.plots) {
            expect(plot.grown, inInclusiveRange(0, Plot.ripe));
            expect(plot.water, inInclusiveRange(0, 1));
          }
          expect(scene.garden.basket.length, greaterThanOrEqualTo(harvested));
          harvested = scene.garden.basket.length;
          expect(scene.words, contains(scene.hint));
          expect(scene.description, isNotEmpty);
          final json = jsonDecode(state(scene)) as Map;
          expect(jsonEncode(Garden.fromJson(json).toJson()), jsonEncode(json));
        }
      }
    }
  });

  test('el huerto se guarda, vuelve igual y se puede vaciar', () async {
    final folder = Directory.systemTemp.createTempSync('tuki_huerto_');
    addTearDown(() => folder.deleteSync(recursive: true));
    Future<AppState> start() async {
      final app = AppState(directory: folder, voice: Voice(FakeVoice()));
      await app.load();
      return app;
    }

    final app = await start();
    expect(app.garden.isEmpty, isTrue);
    app.garden.plots[1]
      ..crop = Crop.banana
      ..grown = 1
      ..water = 1;
    app.garden.basket.addAll([Crop.carrot, Crop.corn]);
    await app.saveGarden();
    final again = await start();
    expect(again.garden.plots[1].crop, Crop.banana);
    expect(again.garden.plots[1].wet, isTrue);
    expect(again.garden.plots[0].crop, isNull);
    expect(again.garden.basket, [Crop.carrot, Crop.corn]);
    // Un archivo ilegible se aparta: no se escribe encima.
    final file = File('${folder.path}/huerto.json');
    final good = file.readAsStringSync();
    file.writeAsStringSync('{"version":1,"plots":');
    final damaged = await start();
    expect(damaged.garden.isEmpty, isTrue);
    expect(
      File('${folder.path}/huerto_apartada.json').readAsStringSync(),
      '{"version":1,"plots":',
    );
    file.writeAsStringSync(good);
    await (await start()).emptyGarden();
    expect((await start()).garden.isEmpty, isTrue);
  });

  testWidgets('sembrar, irse, volver, cosechar y cocinar con ello', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(960, 600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final speech = FakeVoice(), app = MemoryApp(speech);
    await tester.pumpWidget(TukiMasJuegos(app: app));
    await tester.pumpAndSettle();
    Finder scene(String text) => find.bySemanticsLabel(RegExp(text));
    Finder word(String text) => find.byKey(ValueKey(text));
    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap(scene('^Jugar a El huerto'));
    await tap(scene('^Tierra libre').first);
    await tap(word('Regar'));
    // Se va mientras pasa el día: al volver, ha crecido.
    await tester.tap(word('Esperar'));
    await tester.pump(const Duration(milliseconds: 500));
    await tap(word('Terminé'));
    expect(app.garden.plots.first.grown, 1);
    app.garden.plots.first
      ..crop = Crop.carrot
      ..grown = 2;
    await tap(scene('^Jugar a El huerto'));
    expect(scene('^Huerto: zanahoria para cosechar'), findsOneWidget);
    await tap(scene('^Cosechar Zanahoria'));
    expect(app.garden.basket, [Crop.carrot]);
    expect(speech.spoken.last, 'Zanahoria');
    await tap(word('Terminé'));

    await tap(scene('^Jugar a La mesa'));
    await tap(word('Cocina'));
    await tap(word('Sopa'));
    expect(scene(r'^Echar Agua$'), findsOneWidget);
    expect(scene(r'^Echar Zanahoria de tu huerto$'), findsOneWidget);
    // Cocinar no vacía la cesta.
    await tap(scene('^Echar Zanahoria'));
    expect(app.garden.basket, [Crop.carrot]);
  });
}
