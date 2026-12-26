import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:tuki_mas_juegos/core/picto.dart';
import 'package:tuki_mas_juegos/core/settings.dart';
import 'package:tuki_mas_juegos/games/a_dormir/bedtime.dart';
import 'package:tuki_mas_juegos/games/a_dormir/sleeper.dart';
import 'package:tuki_mas_juegos/games/activity.dart';
import 'package:tuki_mas_juegos/games/animals.dart';

const _day = [Words.shower, Words.towel, Words.teeth, Words.sleep];

void main() {
  late List<String> said;
  setUp(() => said = []);

  BedtimeActivity open({Motion motion = Motion.normal, int seed = 1}) =>
      BedtimeActivity(
        ActivitySetup(
          motion: motion,
          random: Random(seed),
          say: (picto) => said.add(picto.text),
        ),
      );

  /// Avanza [limit] segundos o hasta que se detiene.
  double run(BedtimeActivity scene, [double limit = 60]) {
    var time = 0.0;
    while (scene.moving && time < limit) {
      scene.step(1 / 60);
      time += 1 / 60;
    }
    return time;
  }

  /// Los tres en la cama y la luz apagada.
  BedtimeActivity asleep() {
    final scene = open();
    for (var i = 0; i < 3; i++) {
      scene.ask(Words.sleep);
      run(scene);
    }
    return scene;
  }

  test('empieza en calma, en el baño y con alguien lleno de barro', () {
    final scene = open();
    expect(scene.moving, isFalse);
    expect(scene.words, _day);
    expect(scene.room, 0);
    expect(scene.beds, [null, null, null]);
    expect(scene.guest!.mud, 1);
    expect(scene.hint, Words.shower);
    expect(scene.description, '${scene.guest!.animal.label} en el baño sucio');
  });

  test('ducha, toalla, dientes y a la cama', () {
    final scene = open();
    final guest = scene.guest!;

    expect(scene.ask(Words.shower), isNull);
    var foam = 0.0, inside = 0.0, mud = 1.0;
    while (scene.pouring || scene.foam > 0 || guest.tub > 0 || mud == 1) {
      scene.step(1 / 60);
      expect(guest.mud, lessThanOrEqualTo(mud));
      // Solo cae agua con él dentro de la bañera.
      if (scene.pouring) expect(guest.tub, 1);
      foam = max(foam, scene.foam);
      inside = max(inside, guest.tub);
      mud = guest.mud;
    }
    expect((foam, inside, guest.mud, guest.wet), (1, 1, 0, 1));

    expect(scene.hint, Words.towel);
    expect(scene.ask(Words.towel), isNull);
    run(scene, 1.5);
    expect(scene.towel, 1);
    expect(guest.wet, inExclusiveRange(0, 1));
    run(scene);
    expect((scene.towel, guest.wet), (0, 0));

    expect(scene.hint, Words.teeth);
    expect(scene.ask(Words.teeth), isNull);
    run(scene, 1.5);
    expect(scene.brush, 1);
    expect(guest.brushed, isFalse);
    run(scene);
    expect((scene.brush, scene.sparkle), (0, 0));
    expect(guest.brushed, isTrue);

    expect(scene.hint, Words.sleep);
    expect(scene.ask(Words.sleep)!.text, guest.animal.label);
    // El que sigue no entra hasta que este duerme.
    run(scene, 4);
    expect(scene.guest, isNull);
    expect(run(scene), lessThan(15));
    expect(scene.beds, [guest, null, null]);
    expect((guest.tucked, guest.asleep), (1, 1));
    expect(scene.room, 1);
    expect(scene.going, isNull);
    expect(scene.guest!.animal, isNot(guest.animal));
    expect(scene.guest!.mud, 1);
    expect(scene.hint, Words.shower);

    // Se vuelve al baño con quien espera.
    scene.ask(Words.shower);
    run(scene, 1);
    expect(scene.room, 0);
    run(scene);
    expect(scene.guest!.mud, 0);
    expect(scene.beds.first, guest);
  });

  test('nada es obligatorio: vale cualquier orden', () {
    final scene = open();
    final guest = scene.guest!;
    scene.ask(Words.towel);
    run(scene);
    expect((guest.mud, guest.wet), (1, 0));
    scene.ask(Words.teeth);
    run(scene);
    scene.ask(Words.shower);
    run(scene);
    expect(guest.brushed, isTrue);
    // Se acuesta mojado y duerme igual.
    scene.ask(Words.sleep);
    run(scene);
    expect(scene.beds.first, guest);
    expect(guest.asleep, 1);
    // Y otro, lleno de barro.
    scene.ask(Words.sleep);
    run(scene);
    expect(scene.beds[1]!.mud, 1);
    expect(scene.beds[1]!.asleep, 1);
  });

  test('repetir la palabra no se salta lo que pasa', () {
    final scene = open();
    final guest = scene.guest!;
    scene.ask(Words.shower);
    run(scene, 2);
    final mud = guest.mud;
    expect(mud, inExclusiveRange(0, 1));
    scene.ask(Words.shower);
    expect((guest.mud, guest.tub), (mud, 1));
    scene.step(1 / 60);
    expect(guest.mud, closeTo(mud, .03));
    run(scene);

    // «Dormir» muchas veces acuesta a uno, no a los tres.
    expect(scene.ask(Words.sleep), isNotNull);
    for (var i = 0; i < 8; i++) {
      run(scene, .4);
      expect(scene.ask(Words.sleep), isNull);
    }
    run(scene);
    expect(scene.beds, [guest, null, null]);
    expect(scene.over, isFalse);
  });

  test('otra palabra da por hecho lo anterior', () {
    final scene = open();
    final guest = scene.guest!;
    scene.ask(Words.shower);
    run(scene, 1.5);
    scene.ask(Words.towel);
    expect((guest.mud, guest.tub, guest.wet), (0, 0, 1));
    expect((scene.pouring, scene.foam), (false, 0));
    run(scene, 1);
    scene.ask(Words.sleep);
    expect((scene.towel, guest.wet), (0, 0));
    run(scene, 1);
    // La siguiente palabra es ya para quien viene después.
    scene.ask(Words.teeth);
    expect(scene.beds.first, guest);
    expect(guest.asleep, 1);
    expect(scene.guest!.brushed, isFalse);
    run(scene);
    expect(scene.guest!.brushed, isTrue);
    expect(guest.brushed, isFalse);
    expect(scene.room, 0);
  });

  test('«Parar» lo deja todo donde está; la palabra o tocar siguen', () {
    for (final resume in <void Function(BedtimeActivity)>[
      (s) => s.ask(Words.shower),
      (s) => s.use(Words.shower),
      (s) => s.greet(s.guest!),
    ]) {
      final scene = open();
      final guest = scene.guest!;
      scene.ask(Words.shower);
      run(scene, 2);
      scene.stop();
      final mud = guest.mud;
      expect(scene.moving, isFalse);
      scene.step(1);
      expect((guest.mud, guest.tub), (mud, 1));
      resume(scene);
      expect(guest.mud, mud);
      expect(scene.moving, isTrue);
      run(scene);
      expect((guest.mud, guest.tub), (0, 0));
    }
  });

  test('camino de la cama, «Ayuda» y «Parar» no lo pierden', () {
    final scene = open();
    final guest = scene.guest!;
    scene.ask(Words.sleep);
    run(scene, 3);
    scene.stop();
    expect(scene.going, guest);
    expect(scene.hint, Words.sleep);
    scene.ask(Words.sleep);
    run(scene);
    expect(scene.beds.first, guest);
  });

  test('con los tres en la cama es de noche y solo queda despertarse', () {
    final scene = asleep();
    expect(scene.night, 1);
    expect(scene.over, isTrue);
    expect(scene.guest, isNull);
    expect(scene.words, [Words.wake]);
    expect(scene.hint, Words.wake);
    expect({for (final s in scene.beds) s!.animal}, hasLength(3));
    expect(scene.description, startsWith('Todos duermen. En la cama: '));

    // Oscurece poco a poco, y amanece igual.
    expect(scene.ask(Words.wake), isNull);
    expect(scene.words, _day);
    var night = 1.0;
    while (scene.night > 0) {
      scene.step(1 / 60);
      expect(scene.night, inInclusiveRange(night - .02, night));
      night = scene.night;
    }
    run(scene, .5);
    expect(scene.beds.every((s) => s!.asleep == 0 && s.jump > .9), isTrue);
    run(scene);
    expect(scene.beds, [null, null, null]);
    expect(scene.guest!.mud, 1);
    expect(scene.hint, Words.shower);
    scene.ask(Words.sleep);
    run(scene);
    expect(scene.beds.nonNulls, hasLength(1));
  });

  test('dormido, tocarlo lo nombra y no lo despierta', () {
    final scene = asleep();
    final one = scene.beds.first!;
    scene.greet(one);
    run(scene);
    expect(said, [one.animal.label]);
    expect((one.asleep, scene.night), (1, 1));
    // A una palabra que ya no viene al caso no le pasa nada.
    scene.use(Words.shower);
    scene.back();
    run(scene);
    expect((scene.room, scene.night, scene.over), (1, 1, true));
    expect(scene.words, [Words.wake]);
  });

  test('tocar las cosas es pedir su palabra', () {
    final scene = open();
    final guest = scene.guest!;
    for (final word in _day) {
      scene.use(word);
      run(scene);
    }
    expect(said, ['Ducharse', 'Toalla', 'Dientes', 'Dormir']);
    expect(scene.beds.first, guest);
    expect((guest.mud, guest.wet, guest.brushed), (0, 0, true));
    // Por la puerta se vuelve al baño, y se nombra a quien espera.
    said.clear();
    scene.back();
    run(scene);
    expect(said, [scene.guest!.animal.label]);
    expect(scene.room, 0);
    scene.greet(scene.guest!);
    run(scene, .4);
    expect(scene.guest!.jump, greaterThan(.9));
  });

  test('sin movimiento, cada palabra se ve cumplida al momento', () {
    final scene = open(motion: Motion.still);
    final guest = scene.guest!;
    scene.ask(Words.shower);
    expect((guest.mud, guest.wet, guest.tub), (0, 1, 0));
    expect((scene.pouring, scene.foam), (false, 0));
    scene.ask(Words.towel);
    expect((guest.wet, scene.towel), (0, 0));
    scene.ask(Words.teeth);
    expect((guest.brushed, scene.brush), (true, 0));
    scene.ask(Words.sleep);
    expect(scene.beds.first, guest);
    expect((guest.asleep, scene.room, scene.peek), (1, 1, 1));
    scene
      ..ask(Words.sleep)
      ..ask(Words.sleep);
    expect((scene.over, scene.night), (true, 1));
    scene.ask(Words.wake);
    expect((scene.night, scene.guest!.mud), (0, 1));
    expect(scene.moving, isFalse);
  });

  test('en lento todo dura más, pero acaba', () {
    double bedtime(Motion motion) {
      final scene = open(motion: motion);
      scene
        ..ask(Words.sleep)
        ..ask(Words.towel)
        ..ask(Words.sleep)
        ..ask(Words.towel)
        // El último es el más largo: también oscurece.
        ..ask(Words.sleep);
      return run(scene);
    }

    expect(bedtime(Motion.soft), greaterThan(bedtime(Motion.normal) + 3));
    expect(bedtime(Motion.soft), lessThan(25));
  });

  test('van los ocho con dientes, y de todos se sabe dónde está la cara', () {
    expect(BedtimeActivity.animals, hasLength(8));
    expect(BedtimeActivity.animals, isNot(contains(Animal.bird)));
    expect(BedtimeActivity.animals, isNot(contains(Animal.turtle)));
    for (final animal in BedtimeActivity.animals) {
      final face = Face.of[animal]!;
      // Mira a la derecha: la boca, delante y debajo del ojo.
      expect(face.mouth.dx, greaterThan(face.eye.dx), reason: animal.label);
      expect(face.mouth.dy, greaterThan(face.eye.dy), reason: animal.label);
      expect((face.eye - animal.head).distance, lessThan(.25));
    }
  });

  test('jugando al azar nunca se descoloca', () {
    for (var seed = 0; seed < 40; seed++) {
      final random = Random(seed), scene = open(seed: seed);
      for (var turn = 0; turn < 60; turn++) {
        switch (random.nextInt(7)) {
          case 0 || 1:
            scene.ask(scene.words[random.nextInt(scene.words.length)]);
          case 2:
            scene.ask(scene.hint);
          case 3:
            scene.use(_day[random.nextInt(4)]);
          case 4:
            scene.stop();
          case 5:
            scene.back();
          case _:
            final seen = [...scene.beds.nonNulls, ?scene.guest, ?scene.going];
            if (seen.isNotEmpty) scene.greet(seen[random.nextInt(seen.length)]);
        }
        run(scene, random.nextDouble() * 8);
        final all = [...scene.beds.nonNulls, ?scene.guest, ?scene.going];
        expect({for (final s in all) s.animal}, hasLength(all.length));
        expect(scene.words, contains(scene.hint));
        expect(scene.description, isNotEmpty);
        // Solo es de noche con las tres camas llenas.
        if (scene.night > 0) expect(scene.beds.nonNulls, hasLength(3));
      }
      scene.ask(scene.hint);
      expect(run(scene), lessThan(25));
      expect(scene.going, isNull);
      expect((scene.towel, scene.brush, scene.foam), (0, 0, 0));
      expect(scene.over ? scene.guest : null, isNull);
      expect(scene.over || scene.guest != null, isTrue);
      expect(scene.night, scene.over ? 1 : 0);
      expect(scene.beds.nonNulls.every((s) => s.asleep == 1), isTrue);
    }
  });
}
