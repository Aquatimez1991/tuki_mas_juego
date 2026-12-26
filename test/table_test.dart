import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:tuki_mas_juegos/core/picto.dart';
import 'package:tuki_mas_juegos/core/settings.dart';
import 'package:tuki_mas_juegos/games/activity.dart';
import 'package:tuki_mas_juegos/games/animals.dart';
import 'package:tuki_mas_juegos/games/la_mesa/table.dart';

void main() {
  late List<String> said;
  setUp(() => said = []);

  TableActivity open({Motion motion = Motion.normal, int seed = 1}) =>
      TableActivity(
        ActivitySetup(
          motion: motion,
          random: Random(seed),
          say: (picto) => said.add(picto.text),
        ),
      );

  /// Avanza [limit] segundos o hasta que se detiene.
  double run(TableActivity scene, [double limit = 60]) {
    var time = 0.0;
    while (scene.moving && time < limit) {
      scene.step(1 / 60);
      time += 1 / 60;
    }
    return time;
  }

  /// Cocina [dish] solo con palabras y lo deja hecho.
  void cook(TableActivity scene, Dish dish) {
    scene.ask(Words.kitchen);
    for (var i = 0; i <= dish.needs.length; i++) {
      scene.ask(dish.word);
      run(scene);
    }
  }

  Dish other(Dish dish) => Dish.values.firstWhere((d) => d != dish);

  test('empieza en calma con un animal que pide', () {
    final scene = open();
    expect(scene.moving, isFalse);
    expect(scene.words, [Words.come, Words.kitchen]);
    expect(scene.asking, scene.guests.single);
    expect(scene.hint, Words.kitchen);
  });

  test('pide, se cocina, come, se va contento y llega otro', () {
    final scene = open();
    final guest = scene.asking!, dish = guest.wish;
    scene.ask(Words.kitchen);
    expect(scene.inKitchen, isTrue);
    expect(scene.hint, dish.word);
    expect(scene.ask(dish.word), isNull);
    expect(scene.missing, dish.needs);
    // Lo que toca ahora es tocar los ingredientes.
    expect(scene.hint, isNull);
    for (final need in dish.needs) {
      expect(scene.ready, isFalse);
      scene.drop(need);
      run(scene);
    }
    expect(said, [for (final need in dish.needs) need.text]);
    expect(scene.ready, isTrue);
    expect(scene.hint, Words.give);
    expect(scene.ask(Words.give)!.text, dish.word.text);
    expect(scene.inKitchen, isFalse);

    final happy = <double>[];
    var left = 1.0, bent = 0.0, time = 0.0;
    while (scene.moving) {
      scene.step(1 / 60);
      time += 1 / 60;
      final now = scene.serving?.left ?? left;
      expect(now, lessThanOrEqualTo(left), reason: 'La comida no vuelve');
      left = now;
      bent = max(bent, guest.bend);
      if (guest.fed && scene.talking == guest) happy.add(guest.jump);
    }
    expect(left, 0);
    expect(bent, greaterThan(.9));
    expect(happy.reduce(max), greaterThan(.9));
    expect(time, lessThan(20));
    expect(scene.guests, isNot(contains(guest)));
    expect(scene.asking, scene.guests.single);
    expect(scene.asking!.animal, isNot(guest.animal));
    expect(scene.asking!.wish, isNot(dish));
    expect(scene.serving, isNull);
  });

  test('se puede jugar entero solo con palabras', () {
    final scene = open();
    final dish = scene.asking!.wish;
    scene.ask(Words.kitchen);
    scene.ask(dish.word);
    expect(scene.ask(dish.word)!.text, dish.needs[0].text);
    // Sin esperar a que acabe de caer.
    expect(scene.ask(dish.word)!.text, dish.needs[1].text);
    // «Dar» mientras se cuece no obliga a esperar.
    expect(scene.ask(Words.give)!.text, dish.word.text);
    expect(scene.serving!.dish, dish);
  });

  test('si le da otra cosa se la come y sigue pidiendo la suya', () {
    final scene = open();
    final guest = scene.asking!;
    cook(scene, other(guest.wish));
    scene.ask(Words.give);
    run(scene);
    expect(scene.serving, isNull);
    expect(guest.fed, isFalse);
    expect(scene.asking, guest);
    cook(scene, guest.wish);
    scene.ask(Words.give);
    run(scene);
    expect(scene.guests, isNot(contains(guest)));
  });

  test('«Dar» sin comida señala qué tocar y no cambia nada', () {
    final scene = open();
    scene.ask(Words.kitchen);
    expect(scene.ask(Words.give), isNull);
    expect(scene.pointed, isTrue);
    expect(scene.inKitchen, isTrue);
    final dish = scene.asking!.wish;
    scene.ask(dish.word);
    expect(scene.pointed, isFalse);
    scene.ask(Words.give);
    expect(scene.missing, dish.needs);
    expect(scene.pointed, isTrue);
  });

  test('«Ven» trae hasta tres y come primero quien llegó antes', () {
    final scene = open();
    final first = scene.asking!;
    final names = [for (var i = 0; i < 2; i++) scene.ask(Words.come)!.text];
    run(scene);
    expect(scene.guests, hasLength(3));
    expect({for (final g in scene.guests) g.seat}, hasLength(3));
    expect({for (final g in scene.guests) g.animal}, hasLength(3));
    expect(scene.guests.skip(1).map((g) => g.animal.label), names);
    // No cabe nadie más: responden los que están.
    expect(scene.ask(Words.come), isNull);
    scene.step(.45);
    expect(scene.guests, hasLength(3));
    expect(scene.guests.every((g) => g.jump > .5), isTrue);
    expect(scene.asking, first);
    final second = scene.guests[1];
    cook(scene, first.wish);
    scene.ask(Words.give);
    run(scene);
    expect(scene.guests, hasLength(3));
    expect(scene.asking, second);
  });

  test('«Parar» lo deja todo donde está; tocar lo sigue', () {
    final scene = open();
    final guest = scene.asking!;
    cook(scene, guest.wish);
    scene.ask(Words.give);
    run(scene, 2.2);
    final left = scene.serving!.left, bend = guest.bend;
    expect(left, inExclusiveRange(0, 1));
    scene.stop();
    expect(scene.moving, isFalse);
    scene.step(1);
    expect((scene.serving!.left, guest.bend), (left, bend));
    scene.greet(guest);
    expect(said.last, guest.animal.label);
    run(scene);
    expect(scene.guests, isNot(contains(guest)));
  });

  test('tras «Parar», otra palabra da por hecho lo anterior', () {
    final scene = open();
    final guest = scene.asking!;
    cook(scene, guest.wish);
    scene.ask(Words.give);
    run(scene, 1);
    scene.stop();
    scene.ask(Words.kitchen);
    expect(scene.guests, isNot(contains(guest)));
    expect(scene.asking, isNotNull);
  });

  test('«Parar» en la cocina vuelve a la mesa y la comida espera', () {
    final scene = open();
    final dish = scene.asking!.wish;
    scene
      ..ask(Words.kitchen)
      ..ask(dish.word)
      ..drop(dish.needs[1])
      ..stop();
    expect(scene.inKitchen, isFalse);
    expect(scene.moving, isFalse);
    scene.ask(Words.kitchen);
    expect(scene.cooking, dish);
    expect(scene.missing, [dish.needs[0]]);
    scene
      ..drop(dish.needs[0])
      ..stop()
      ..ask(Words.kitchen);
    expect(scene.ready, isTrue);
    scene.leave();
    expect(scene.inKitchen, isFalse);
  });

  test('sin movimiento se ve que comió antes de que llegue otro', () {
    final scene = open(motion: Motion.still);
    final guest = scene.asking!;
    cook(scene, guest.wish);
    expect(scene.ready, isTrue);
    scene.ask(Words.give);
    expect(scene.moving, isFalse);
    expect(guest.fed, isTrue);
    expect(scene.talking, guest);
    expect(scene.serving!.left, 0);
    expect((guest.bend, guest.jump, guest.way), (0, 0, 0));
    scene.greet(guest);
    expect(scene.guests, contains(guest));
    scene.ask(Words.come);
    expect(scene.guests.single, isNot(guest));
    expect(scene.guests.single.way, 0);
    scene.ask(Words.come);
    expect(scene.guests, hasLength(2));
  });

  test('vienen todos antes de repetir, y no piden dos veces lo mismo', () {
    final scene = open(motion: Motion.still);
    final came = <Animal>[], wishes = <Dish>[];
    for (var i = 0; i < 40; i++) {
      final guest = scene.asking!;
      came.add(guest.animal);
      wishes.add(guest.wish);
      cook(scene, guest.wish);
      scene
        ..ask(Words.give)
        ..ask(Words.come);
    }
    final all = Animal.values.length;
    expect(came.take(all).toSet(), hasLength(all));
    for (var i = 1; i < came.length; i++) {
      expect(came[i], isNot(came[i - 1]));
      expect(wishes[i], isNot(wishes[i - 1]));
    }
  });

  test('usa las palabras y los símbolos del niño', () {
    final scene = TableActivity(
      ActivitySetup(
        random: Random(1),
        say: (picto) => said.add(picto.text),
        picto: (word) => Picto('mi ${word.text}'),
      ),
    );
    final dish = scene.asking!.wish;
    scene.point(scene.asking!);
    scene
      ..ask(Words.kitchen)
      ..use(dish)
      ..use(dish);
    expect(said, [
      'mi ${dish.word.text}',
      'mi ${dish.word.text}',
      'mi ${dish.needs[0].text}',
    ]);
  });

  test('el globo de cada animal apunta a lo alto de su cabeza', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final animal in Animal.values) {
      final file = File('assets/pictograms/${animal.symbol}.png');
      final codec = await ui.instantiateImageCodec(file.readAsBytesSync());
      final image = (await codec.getNextFrame()).image;
      final pixels = (await image.toByteData())!;
      final x = (animal.head.dx * image.width).round();
      var y = 0;
      while (pixels.getUint8((y * image.width + x) * 4 + 3) < 128) {
        y++;
      }
      // Justo encima del dibujo, sin taparlo ni quedarse en el aire.
      expect(
        y / image.height - animal.head.dy,
        inInclusiveRange(-.005, .025),
        reason: animal.label,
      );
    }
  });

  test('tocar cualquier cosa en cualquier momento nunca lo rompe', () {
    for (final motion in Motion.values) {
      for (var seed = 0; seed < 20; seed++) {
        final scene = open(motion: motion, seed: seed), random = Random(seed);
        for (var i = 0; i < 400; i++) {
          switch (random.nextInt(12)) {
            case 0:
              scene.stop();
            case 1:
              scene.help();
            case 2 when !scene.inKitchen:
              scene.greet(scene.guests[random.nextInt(scene.guests.length)]);
            case 3 when !scene.inKitchen && scene.talking != null:
              scene.point(scene.talking!);
            case 4 when scene.inKitchen && scene.ready:
              scene.taste();
            case 5 || 6 when scene.inKitchen && scene.missing.isNotEmpty:
              scene.drop(scene.missing.last);
            case 7 when scene.inKitchen:
              scene.leave();
            default:
              final all = [
                ...scene.words,
                // Ir hacia delante a menudo, para llegar a todas partes.
                ?scene.hint,
                ?scene.hint,
              ];
              scene.ask(all[random.nextInt(all.length)]);
          }
          run(scene, random.nextDouble() * 4);
          expect(scene.guests.length, inInclusiveRange(1, 3));
          expect({
            for (final g in scene.guests) g.seat,
          }, hasLength(scene.guests.length));
          expect({
            for (final g in scene.guests) g.animal,
          }, hasLength(scene.guests.length));
          if (scene.inKitchen) expect(scene.asking, isNotNull);
          expect(scene.ready && scene.missing.isNotEmpty, isFalse);
          expect(scene.description, isNotEmpty);
        }
      }
    }
  });
}
