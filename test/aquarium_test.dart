import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tuki_mas_juegos/app/adult_screen.dart';
import 'package:tuki_mas_juegos/core/app_state.dart';
import 'package:tuki_mas_juegos/core/picto.dart';
import 'package:tuki_mas_juegos/core/settings.dart';
import 'package:tuki_mas_juegos/core/tank.dart';
import 'package:tuki_mas_juegos/core/voice.dart';
import 'package:tuki_mas_juegos/games/activity.dart';
import 'package:tuki_mas_juegos/games/mi_pecera/aquarium.dart';
import 'package:tuki_mas_juegos/games/mi_pecera/art.dart';
import 'package:tuki_mas_juegos/games/mi_pecera/views.dart';
import 'package:tuki_mas_juegos/main.dart';
import 'fakes.dart';

void main() {
  late int saves;
  late List<String> said;
  setUp(() {
    saves = 0;
    said = [];
  });

  AquariumActivity open(
    int fish, {
    Motion motion = Motion.normal,
    int seed = 1,
  }) => AquariumActivity(
    ActivitySetup(
      motion: motion,
      random: Random(seed),
      tank: Tank(
        fish: [
          for (var i = 0; i < fish; i++)
            Fish(
              FishKind.values.where((k) => k != FishKind.free).elementAt(i % 7),
            ),
        ],
      ),
      saveTank: () => saves++,
      say: (picto) => said.add(picto.text),
    ),
  );

  double run(AquariumActivity scene, [double limit = 60]) {
    var time = 0.0;
    while (scene.moving && time < limit) {
      scene.step(1 / 60);
      time += 1 / 60;
    }
    return time;
  }

  void paint(AquariumActivity scene) => scene
    ..press(1, const Offset(300, 200))
    ..draw(1, const Offset(400, 220))
    ..lift(1);

  group('Hoja', () {
    test('sin peces empieza en la hoja; con peces, en la pecera quieta', () {
      final first = open(0);
      expect(first.onPaper, isTrue);
      expect(first.words, [Words.go, Words.other]);
      final later = open(2);
      expect(later.onPaper, isFalse);
      expect(later.moving, isFalse);
      expect(later.words, [Words.draw, Words.eat, Words.put]);
      expect(later.hint, Words.eat);
    });

    test('Ir lleva al agua el pez pintado y lo guarda', () {
      final scene = open(0);
      expect(scene.hint, isNull);
      paint(scene);
      expect(scene.hint, Words.go);
      final fish = scene.paper;
      scene.ask(Words.go);
      expect(scene.onPaper, isFalse);
      expect(scene.tank.fish, [fish]);
      expect(saves, 1);
      expect(scene.moving, isTrue);
      expect(run(scene), lessThan(25));
      // La hoja siguiente está limpia.
      scene.ask(Words.draw);
      expect(scene.paper.painted, isFalse);
    });

    test('un pez sin pintar también nada; la hoja en blanco pide un trazo', () {
      final scene = open(0)..ask(Words.go);
      expect(scene.tank.fish, hasLength(1));
      scene
        ..ask(Words.draw)
        ..ask(Words.other);
      expect(scene.paper.kind, FishKind.free);
      scene.ask(Words.go);
      expect(scene.onPaper, isTrue);
      expect(scene.pointed, isTrue);
      expect(scene.tank.fish, hasLength(1));
      paint(scene);
      expect(scene.pointed, isFalse);
      scene.ask(Words.go);
      expect(scene.tank.fish, hasLength(2));
    });

    test('Otro nombra cada pez y no borra lo que está a medias', () {
      final scene = open(0);
      paint(scene);
      final names = {
        for (final _ in FishKind.values) scene.ask(Words.other)!.text,
      };
      expect(names, {for (final shape in FishShape.all.values) shape.name});
      expect(scene.paper.kind, FishKind.round);
      expect(scene.paper.strokes, hasLength(1));
    });

    test('Parar deja de dibujar y lo pintado espera', () {
      final scene = open(1)..ask(Words.draw);
      paint(scene);
      scene.stop();
      expect(scene.onPaper, isFalse);
      expect(scene.tank.fish, hasLength(1));
      scene.ask(Words.draw);
      expect(scene.paper.strokes, hasLength(1));
    });

    test('lo que quede a medio pintar espera también tras Terminé', () {
      final scene = open(1)
        ..ask(Words.draw)
        ..ask(Words.other)
        ..ask(Words.other);
      paint(scene);
      expect(scene.paper.kind, FishKind.angel);
      final before = saves;
      scene.dispose();
      expect(saves, before + 1);
      final kept = Tank.fromJson(jsonDecode(jsonEncode(scene.tank.toJson())));
      final later = AquariumActivity(ActivitySetup(tank: kept));
      expect(later.onPaper, isFalse);
      later.ask(Words.draw);
      expect(later.paper.kind, FishKind.angel);
      expect(later.paper.strokes, hasLength(1));
      later
        ..ask(Words.go)
        ..ask(Words.draw);
      expect(later.paper.painted, isFalse);
      expect(kept.fish, hasLength(2));
    });

    test('el balde cambia el fondo y varios dedos no se mezclan', () {
      final scene = open(0)
        ..press(1, const Offset(100, 100))
        ..press(2, const Offset(500, 300))
        ..draw(1, const Offset(150, 100))
        ..draw(2, const Offset(500, 360));
      expect(scene.paper.strokes, hasLength(2));
      expect(scene.paper.strokes.first.points.last, const Offset(150, 100));
      scene
        ..fill(true)
        ..choose(0xFFE0503F)
        ..press(3, const Offset(300, 200));
      expect(scene.paper.base, 0xFFE0503F);
      expect(scene.paper.strokes, hasLength(2));
    });
  });

  group('Pecera', () {
    for (final motion in Motion.values) {
      test('Comer (${motion.name}): comen todos, crecen y acaba', () {
        final scene = open(8, motion: motion)..ask(Words.eat);
        if (motion == Motion.still) {
          expect(scene.moving, isFalse);
        } else {
          expect(run(scene), inInclusiveRange(8, 25));
          expect(scene.food, isEmpty);
        }
        for (final fish in scene.tank.fish) {
          expect(fish.growth, greaterThan(0), reason: fish.kind.name);
        }
        expect(saves, greaterThan(0));
        for (var i = 0; i < 40; i++) {
          scene.ask(Words.eat);
          run(scene);
        }
        expect(scene.tank.fish.map((f) => f.growth).reduce(max), 1);
      });

      test('Parar (${motion.name}) deja todo quieto al momento', () {
        final scene = open(6, motion: motion)
          ..ask(Words.eat)
          ..toggle(Decor.castle);
        for (var i = 0; i < 90; i++) {
          scene.step(1 / 60);
        }
        scene.stop();
        final places = [for (final s in scene.swimmers) s.place];
        expect(scene.moving, isFalse);
        scene.step(1);
        expect([for (final s in scene.swimmers) s.place], places);
      });
    }

    test('nadie se sale del agua', () {
      final scene = open(12, seed: 5);
      for (final word in [Words.go, Words.eat, Words.go]) {
        scene.ask(word);
        while (scene.moving) {
          scene.step(1 / 30);
          final view = TankView.of(scene);
          for (final s in scene.swimmers) {
            final nose = view.at(view.mouth(s));
            expect(view.water.inflate(1).contains(nose), isTrue);
          }
        }
      }
    });

    test('un pez se lleva de un sitio a otro, y tocarlo da una voltereta', () {
      final scene = open(1);
      final swimmer = scene.swimmers.single;
      final view = TankView.of(scene);
      swimmer.place = const Offset(.4, .4);
      final from = view.at(swimmer.place), to = view.at(const Offset(.7, .6));
      scene
        ..touch(1, from)
        ..drag(1, to);
      expect(swimmer.place.dx, closeTo(.7, .01));
      expect(swimmer.place.dy, closeTo(.6, .01));
      // En la mano no se escapa.
      for (var i = 0; i < 60; i++) {
        scene.step(1 / 60);
      }
      expect(swimmer.place.dx, closeTo(.7, .01));
      scene.release(1);
      expect(swimmer.twirl, 0);
      scene
        ..touch(2, view.at(swimmer.place))
        ..release(2);
      expect(swimmer.twirl, 1);
      expect(run(scene), lessThan(25));
      expect(swimmer.twirl, 0);
    });

    test('los peces acuden al dedo mientras está en el agua', () {
      final scene = open(3);
      final view = TankView.of(scene);
      for (final (i, s) in scene.swimmers.indexed) {
        s.place = Offset(.7, .3 + .2 * i);
      }
      const call = Offset(.25, .5);
      scene.touch(1, view.at(call));
      for (var i = 0; i < 60 * 30; i++) {
        scene.step(1 / 60);
      }
      expect(scene.moving, isTrue);
      for (final s in scene.swimmers) {
        expect(s.place.dx, lessThan(.55));
      }
      scene.release(1);
      expect(run(scene), lessThan(25));
    });

    test('soltar un pez para dibujar no lo deja congelado', () {
      final scene = open(1);
      final swimmer = scene.swimmers.single;
      scene
        ..touch(1, TankView.of(scene).at(swimmer.place))
        ..ask(Words.draw)
        ..release(1)
        ..stop();
      final before = swimmer.place;
      scene.ask(Words.go);
      run(scene);
      expect(swimmer.place, isNot(before));
    });

    test('nadan tranquilos: no dan vueltas de un lado a otro', () {
      for (final word in [Words.go, Words.eat]) {
        var turns = 0, hasty = 0, time = 0.0;
        for (var seed = 0; seed < 6; seed++) {
          final scene = open(10, seed: seed)..ask(word);
          final side = {for (final s in scene.swimmers) s: s.side};
          final since = {for (final s in scene.swimmers) s: -9.0};
          var now = 0.0;
          while (scene.moving) {
            scene.step(1 / 60);
            now += 1 / 60;
            for (final s in scene.swimmers) {
              if (s.side == side[s]) continue;
              turns++;
              if (now - since[s]! < 1) hasty++;
              side[s] = s.side;
              since[s] = now;
            }
          }
          time += now;
        }
        expect(turns / 10 / time * 60, lessThan(14), reason: word.text);
        expect(hasty / turns, lessThan(.18), reason: word.text);
      }
    });

    test('crece con cada pez', () {
      final widths = [
        for (var n = 1; n <= 10; n++) TankView.of(open(n)).glass.width,
      ];
      for (var i = 1; i < widths.length; i++) {
        expect(widths[i], greaterThan(widths[i - 1]));
      }
      final scene = open(3)..ask(Words.draw);
      final before = TankView.of(scene).glass;
      scene.ask(Words.go);
      run(scene);
      expect(TankView.of(scene).glass.width, greaterThan(before.width));
    });

    test('llena, Dibujar trae uno que ya estaba y no se pierde ninguno', () {
      final scene = open(Tank.capacity);
      final all = [...scene.tank.fish];
      final seen = <Fish>{};
      for (var i = 0; i < 5; i++) {
        scene.ask(i.isEven ? Words.draw : Words.other);
        seen.add(scene.paper);
        paint(scene);
        if (i.isOdd) scene.ask(Words.go);
        expect(scene.tank.fish, all);
        expect(scene.swimmers, hasLength(Tank.capacity));
      }
      expect(seen.length, greaterThan(2));
      expect(seen.every((fish) => fish.strokes.isNotEmpty), isTrue);
    });
  });

  group('Adornos', () {
    test('Poner los enseña; tocar uno lo pone y tocarlo otra vez lo quita', () {
      final scene = open(1)..ask(Words.put);
      expect(scene.choosing, isTrue);
      expect(scene.tank.decor, isEmpty);
      expect(scene.hint, isNull);
      scene.toggle(Decor.castle);
      expect(scene.tank.decor.keys, [Decor.castle]);
      scene.toggle(Decor.castle);
      expect(scene.tank.decor, isEmpty);
      expect(said, ['Castillo', 'Castillo']);
      expect(saves, 2);
    });
    test('repetir Poner coloca el siguiente, hasta que están todos', () {
      final scene = open(1)..ask(Words.put);
      final names = [for (final _ in Decor.values) scene.ask(Words.put)!.text];
      expect(names, {for (final d in Decor.values) DecorShape.all[d]!.name});
      expect(scene.absent, isNull);
      expect(scene.ask(Words.put), isNull);
      expect(scene.hint, Words.eat);
    });
    test('se mueven con el dedo sin salirse', () {
      final scene = open(1)..toggle(Decor.star);
      run(scene);
      scene.swimmers.single.place = const Offset(.2, .2);
      final view = TankView.of(scene);
      final from = view
          .decorArea(Decor.star, scene.tank.decor[Decor.star]!)
          .center;
      scene
        ..touch(1, from)
        ..drag(1, from - Offset(view.water.width * .2, 0));
      expect(scene.tank.decor[Decor.star]!.dx, closeTo(.4, .01));
      scene
        ..drag(1, const Offset(-5000, -5000))
        ..release(1);
      expect(scene.tank.decor[Decor.star]!.dx, .05);
      expect(scene.tank.decor[Decor.star]!.dy, 0);
      run(scene);
      expect(saves, greaterThan(1));
    });
  });

  test('la pecera se guarda, vuelve igual y se puede vaciar', () async {
    final folder = Directory.systemTemp.createTempSync('tuki_pecera_');
    addTearDown(() => folder.deleteSync(recursive: true));
    AppState start() => AppState(directory: folder, voice: Voice(FakeVoice()));
    final app = start();
    await app.load();
    expect(app.tank.isEmpty, isTrue);
    app.tank.fish.add(
      Fish(
        FishKind.shark,
        base: 0xFF4E94C4,
        growth: .4,
        strokes: [
          Stroke(0xFFF7CC45, const [Offset(10, 20), Offset(30, 45)]),
        ],
      ),
    );
    final first = app.saveTank();
    app.tank.decor[Decor.ship] = const Offset(.5, .1);
    // Dos seguidas: queda la última.
    await Future.wait([first, app.saveTank()]);
    final again = start();
    await again.load();
    expect(jsonEncode(again.tank.toJson()), jsonEncode(app.tank.toJson()));
    expect(again.tank.fish.single.strokes.single.points.last.dy, 45);
    // Un archivo ilegible se aparta: no se escribe encima de sus peces.
    final file = File('${folder.path}/pecera.json');
    final good = file.readAsStringSync();
    file.writeAsStringSync(good.substring(0, good.length ~/ 2));
    final damaged = start();
    await damaged.load();
    expect(damaged.tank.isEmpty, isTrue);
    await damaged.saveTank();
    expect(
      File('${folder.path}/pecera_apartada.json').readAsStringSync(),
      good.substring(0, good.length ~/ 2),
    );
    await again.emptyTank();
    final empty = start();
    await empty.load();
    expect(empty.tank.isEmpty, isTrue);
  });

  testWidgets('pintar con el dedo, soltarlo y encontrarlo al volver', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(960, 600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final speech = FakeVoice(), app = MemoryApp(speech);
    await tester.pumpWidget(TukiMasJuegos(app: app));
    await tester.pumpAndSettle();
    final tile = find.bySemanticsLabel('Jugar a Mi pecera');
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Para pintar: Pez'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Rojo'));
    await tester.pump();
    expect(find.bySemanticsLabel('Rojo, elegido'), findsOneWidget);
    await tester.drag(find.byType(PaperView), const Offset(80, 30));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('Ir')));
    await tester.pump();
    expect(app.tank.fish.single.strokes.single.color, 0xFFE0503F);
    expect(
      find.bySemanticsLabel('Pecera con 1 pez y 0 adornos, nadando'),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byKey(const ValueKey('Poner')));
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Poner Castillo'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Quitar Castillo'), findsOneWidget);
    expect(speech.spoken, ['Mi pecera', 'Ir', 'Poner', 'Castillo']);
    await tester.tap(find.byKey(const ValueKey('Terminé')));
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel('Pecera con 1 pez y 1 adorno'),
      findsOneWidget,
    );
  });

  testWidgets('el adulto vacía la pecera solo si lo confirma', (tester) async {
    tester.view
      ..physicalSize = const Size(960, 600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = MemoryApp(FakeVoice());
    app.tank.fish.addAll([Fish(FishKind.round), Fish(FishKind.shark)]);
    await tester.pumpWidget(MaterialApp(home: AdultScreen(app: app)));
    Future<void> see(Finder what, double by) async {
      await tester.scrollUntilVisible(
        what,
        by,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
    }

    final empty = find.widgetWithText(OutlinedButton, 'Vaciar la pecera');
    for (final (answer, left) in [('Conservar', 2), ('Vaciar', 0)]) {
      await see(empty, 100);
      await tester.tap(empty);
      await tester.pumpAndSettle();
      await tester.tap(find.text(answer));
      await tester.pumpAndSettle();
      expect(app.tank.fish, hasLength(left));
    }
    expect(app.tankSaves, 1);
    await see(find.textContaining('Todavía no hay peces'), -100);
    expect(empty, findsNothing);
  });
}
