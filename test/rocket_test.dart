import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:tuki_mas_juegos/core/picto.dart';
import 'package:tuki_mas_juegos/core/settings.dart';
import 'package:tuki_mas_juegos/games/activity.dart';
import 'package:tuki_mas_juegos/games/el_cohete/rocket.dart';

void main() {
  late List<String> said;
  setUp(() => said = []);

  RocketActivity start({Motion motion = Motion.normal, int seed = 1}) =>
      RocketActivity(
        ActivitySetup(
          motion: motion,
          random: Random(seed),
          say: (picto) => said.add(picto.text),
        ),
      );

  /// Avanza [limit] segundos o hasta que se detiene.
  double run(RocketActivity scene, [double limit = 60]) {
    var time = 0.0;
    while (scene.moving && time < limit) {
      scene.step(1 / 60);
      time += 1 / 60;
    }
    return time;
  }

  void askAll(RocketActivity scene, List<Word> words) {
    for (final word in words) {
      scene.ask(word);
      run(scene);
    }
  }

  test('empieza en calma, en la Tierra, cerrado y con alguien que espera', () {
    final scene = start();
    expect(scene.moving, isFalse);
    expect(scene.words, [Words.open, Words.close, Words.see, Words.go]);
    expect((scene.here, scene.open, scene.seen), (World.earth, false, null));
    expect((scene.guest.way, scene.guest.inside), (0, 0));
    expect(scene.hint, Words.open);
    expect(
      scene.description,
      'Tierra. Cohete con la puerta cerrada. '
      '${scene.guest.animal.label} fuera',
    );
  });

  test('«Ayuda» lleva por un viaje entero, de ida y vuelta', () {
    final scene = start();
    final first = scene.guest, asked = <String>[], named = <String?>[];
    while (scene.guest == first) {
      final word = scene.hint;
      asked.add(word.text);
      named.add(scene.ask(word)?.text);
      run(scene);
      expect(asked.length, lessThan(30));
    }
    const trip = ['Cerrar', 'Ver', 'Ir', 'Abrir'];
    expect(asked, ['Abrir', ...trip, ...trip, ...trip, ...trip]);
    expect(
      [
        for (final (i, word) in asked.indexed)
          if (word == 'Ir') named[i],
      ],
      ['Luna', 'Marte', 'Saturno', 'Tierra'],
    );
    expect(scene.here, World.earth);
    // Uno se ha ido y ya ha subido otro distinto.
    expect(scene.leaving, isNull);
    expect(scene.guest.animal, isNot(first.animal));
    expect((scene.guest.inside, scene.open, scene.door), (1, true, 1));
    expect(scene.hint, Words.close);
  });

  test('«Abrir» deja pasar: en la Tierra se entra y en la Luna se sale', () {
    final scene = start();
    final who = scene.guest;
    expect(scene.ask(Words.open)!.text, who.animal.label);
    run(scene, .8);
    // Nadie cruza una puerta cerrada.
    expect(scene.door, 1);
    expect(who.inside, 0);
    run(scene);
    expect((who.inside, scene.door), (1, 1));
    expect(scene.ask(Words.close), isNull);
    run(scene);
    expect((who.inside, scene.door), (1, 0));
    askAll(scene, [Words.go]);
    expect(scene.here, World.moon);
    expect(scene.hint, Words.open);
    expect(scene.ask(Words.open)!.text, who.animal.label);
    var high = 0.0;
    while (scene.moving) {
      scene.step(1 / 60);
      high = max(high, who.jump);
    }
    expect((who.inside, who.way), (0, 2));
    expect(high, greaterThan(.95));
    // Al cerrar vuelve dentro antes de que se cierre.
    scene.ask(Words.close);
    while (who.inside < 1) {
      scene.step(1 / 60);
      expect(scene.door, closeTo(1, .01));
    }
    run(scene);
    expect((scene.door, scene.hint), (0, Words.see));
  });

  test('«Ver» enseña los demás sitios, uno detrás de otro', () {
    final scene = start();
    final names = <String>[];
    for (var i = 0; i < 4; i++) {
      names.add(scene.ask(Words.see)!.text);
      run(scene);
      expect((scene.view, scene.sweep), (1, 1));
    }
    expect(names, ['Luna', 'Marte', 'Saturno', 'Luna']);
    scene.ask(Words.see);
    // Va adonde se vio, no al siguiente.
    expect(scene.ask(Words.go)!.text, 'Marte');
    run(scene);
    expect(scene.here, World.mars);
    expect((scene.seen, scene.view), (null, 0));
    expect(scene.ask(Words.see)!.text, 'Saturno');
    expect(scene.ask(Words.see)!.text, 'Tierra');
    expect(scene.description, endsWith('Por el visor se ve: Tierra'));
  });

  test('«Ir» cuenta tres, dos, uno, y solo entonces despega', () {
    final scene = start();
    askAll(scene, [Words.open, Words.close]);
    expect(scene.ask(Words.go)!.text, 'Luna');
    final counted = <int?>[], times = <double>[];
    var time = 0.0;
    while (!scene.flying) {
      scene.step(1 / 60);
      time += 1 / 60;
      if (counted.lastOrNull != scene.count) {
        counted.add(scene.count);
        times.add(time);
      }
      expect(scene.here, World.earth);
    }
    expect(counted, [3, 2, 1, null]);
    expect(said, ['Tres', 'Dos', 'Uno']);
    // Antes da tiempo a oír «Ir, Luna». Después, siempre al mismo paso.
    expect(times.first, greaterThan(1.5));
    for (var i = 1; i < 4; i++) {
      expect(times[i] - times[i - 1], closeTo(RocketActivity.beat, .03));
    }
    expect(scene.view, 1);
    var trip = scene.trip;
    while (scene.heading != null) {
      scene.step(1 / 60);
      if (scene.heading == null) break;
      expect(scene.trip, inInclusiveRange(trip, trip + .01));
      trip = scene.trip;
    }
    run(scene);
    expect(said, hasLength(3));
    expect((scene.here, scene.trip), (World.moon, 0));
  });

  test('«Ir» con alguien fuera o la puerta abierta: entra y cierra antes', () {
    final scene = start();
    final who = scene.guest;
    scene.ask(Words.go);
    while (scene.count == null) {
      scene.step(1 / 60);
    }
    expect((who.inside, scene.door, scene.open), (1, 0, false));
    run(scene);
    askAll(scene, [Words.open]);
    expect(who.inside, 0);
    scene.ask(Words.go);
    while (scene.count == null) {
      scene.step(1 / 60);
    }
    expect((who.inside, scene.door, scene.open), (1, 0, false));
    run(scene);
    expect(scene.here, World.mars);
  });

  test('repetir «Ir», «Ver» o «Cerrar» no se salta la cuenta ni el vuelo', () {
    final scene = start();
    askAll(scene, [Words.open, Words.close]);
    scene.ask(Words.go);
    while (scene.count != 2) {
      scene.step(1 / 60);
    }
    said.clear();
    final tick = scene.tick;
    for (final word in [Words.go, Words.see, Words.close]) {
      expect(scene.ask(word), isNull);
      expect((scene.count, scene.tick), (2, tick));
    }
    // La cuenta sigue, pero no pisa lo que el niño acaba de decir.
    run(scene, .8);
    scene.ask(Words.go);
    while (!scene.flying) {
      scene.step(1 / 60);
    }
    expect(said, isEmpty);
    run(scene, 1);
    final trip = scene.trip;
    expect(scene.ask(Words.go)!.text, 'Luna');
    expect(scene.ask(Words.see)!.text, 'Luna');
    expect(scene.ask(Words.close), isNull);
    expect(scene.trip, trip);
    expect(scene.moving, isTrue);
  });

  test('«Abrir» antes de despegar anula la salida; volando, aterriza', () {
    final scene = start();
    askAll(scene, [Words.open, Words.close]);
    scene.ask(Words.go);
    while (scene.count != 1) {
      scene.step(1 / 60);
    }
    scene.ask(Words.open);
    expect((scene.heading, scene.count), (null, null));
    run(scene);
    expect((scene.here, scene.open, scene.trip), (World.earth, true, 0));
    // Sigue siendo el mismo, y el sitio que se vio se queda en el visor.
    expect(scene.guest.inside, 1);
    expect(scene.seen, World.moon);
    // También si todavía estaba subiendo.
    final other = start();
    other.ask(Words.go);
    run(other, 1.8);
    expect(other.guest.inside, lessThan(1));
    other.ask(Words.open);
    run(other);
    expect(
      (other.here, other.open, other.guest.inside),
      (World.earth, true, 1),
    );
    scene.ask(Words.go);
    while (!scene.flying) {
      scene.step(1 / 60);
    }
    scene.ask(Words.open);
    expect(scene.here, World.moon);
    run(scene);
    expect((scene.open, scene.guest.inside), (true, 0));
  });

  test('«Parar» detiene la cuenta y el vuelo; «Ir» o tocar siguen', () {
    for (final wait in [2.4, 7.0]) {
      for (final resume in <void Function(RocketActivity)>[
        (s) => s.ask(Words.go),
        (s) => s.shake(),
        (s) => s.greet(s.guest),
        (s) => s.knock(),
        (s) => s.point(),
      ]) {
        final scene = start();
        askAll(scene, [Words.open, Words.close]);
        scene.ask(Words.go);
        run(scene, wait);
        scene.stop();
        final (count, tick, trip) = (scene.count, scene.tick, scene.trip);
        said.clear();
        scene.step(5);
        expect((scene.count, scene.tick, scene.trip), (count, tick, trip));
        expect(said, isEmpty);
        expect(scene.hint, Words.go);
        // Mirar o cerrar no la hacen salir.
        scene.ask(Words.see);
        scene.ask(Words.close);
        expect(scene.moving, isFalse);
        resume(scene);
        expect(scene.moving, isTrue);
        run(scene);
        expect(scene.here, World.moon);
      }
    }
  });

  test('lo que ya está así responde y no cambia nada', () {
    final scene = start();
    expect(scene.ask(Words.close), isNull);
    run(scene, .4);
    expect((scene.bob > .9, scene.guest.jump > .9), (true, true));
    run(scene);
    expect((scene.open, scene.guest.inside, scene.bob), (false, 0, 0));
    askAll(scene, [Words.open]);
    expect(scene.ask(Words.open), isNull);
    run(scene);
    expect((scene.open, scene.guest.inside), (true, 1));
  });

  test('en la Tierra, sin haber viajado, abrir no lo echa', () {
    final scene = start();
    final who = scene.guest;
    askAll(scene, [Words.open, Words.close, Words.open]);
    expect(scene.guest, who);
    expect((who.inside, scene.leaving), (1, null));
  });

  test('la puerta se toca; dos veces seguidas no la abre y la cierra', () {
    final scene = start();
    scene.knock();
    expect(said, ['Abrir']);
    run(scene, .2);
    scene.knock();
    expect(said, ['Abrir', 'Abrir']);
    run(scene);
    expect((scene.open, scene.guest.inside), (true, 1));
    scene.knock();
    run(scene);
    expect((scene.open, scene.door), (false, 0));
    scene.ask(Words.go);
    run(scene, 7);
    expect(scene.flying, isTrue);
    said.clear();
    // Volando no se abre: solo dice qué es.
    scene.knock();
    expect(said, ['Cohete']);
    expect(scene.flying, isTrue);
  });

  test('tocar nombra a quien va, el cohete y lo que se ve', () {
    final scene = start();
    scene.greet(scene.guest);
    run(scene, .4);
    expect(scene.guest.jump, greaterThan(.9));
    run(scene);
    scene.shake();
    run(scene);
    askAll(scene, [Words.see]);
    scene.point();
    run(scene, .4);
    expect(scene.nudge, greaterThan(.9));
    expect(said, [scene.guest.animal.label, 'Cohete', 'Luna']);
  });

  test('sin movimiento, cada palabra se ve cumplida al momento', () {
    final scene = start(motion: Motion.still);
    final who = scene.guest;
    scene.ask(Words.open);
    expect((who.inside, scene.door), (1, 1));
    scene.ask(Words.close);
    expect(scene.door, 0);
    scene.ask(Words.see);
    expect((scene.seen, scene.view), (World.moon, 1));
    scene.ask(Words.go);
    expect((scene.here, scene.count), (World.moon, null));
    scene.ask(Words.open);
    expect((who.inside, who.way, who.jump), (0, 2, 0));
    // Vuelve directo a la Tierra.
    for (var i = 0; i < 3; i++) {
      scene.ask(Words.see);
    }
    scene.ask(Words.go);
    expect(scene.here, World.earth);
    scene.ask(Words.open);
    // Se le ve fuera hasta la siguiente palabra.
    expect(scene.leaving, who);
    expect(who.inside, 0);
    scene.ask(Words.close);
    expect(scene.leaving, isNull);
    expect((scene.guest.inside, scene.door), (1, 0));
    expect(scene.moving, isFalse);
    // La voz de la cuenta taparía «Ir, Luna».
    expect(said, isEmpty);
  });

  test('en lento cuenta más despacio y todo acaba a tiempo', () {
    double trip(Motion motion) {
      final scene = start(motion: motion);
      scene.ask(Words.go);
      while (scene.count != 3) {
        scene.step(1 / 60);
      }
      var number = 0.0;
      while (scene.count == 3) {
        scene.step(1 / 60);
        number += 1 / 60;
      }
      expect(number, closeTo(motion == Motion.soft ? 1.83 : 1.1, .05));
      return run(scene);
    }

    expect(trip(Motion.soft), greaterThan(trip(Motion.normal) + 3));
    // Lo más largo: sube, cierra, cuenta, vuela y llega.
    final scene = start(motion: Motion.soft)..ask(Words.go);
    var time = 0.0;
    while (!scene.landed) {
      scene.step(1 / 60);
      time += 1 / 60;
    }
    expect(time, lessThan(25));
  });

  test('jugando al azar nunca se descoloca', () {
    for (var seed = 0; seed < 40; seed++) {
      final random = Random(seed), scene = start(seed: seed);
      for (var turn = 0; turn < 60; turn++) {
        switch (random.nextInt(8)) {
          case 0 || 1 || 2:
            scene.ask(scene.words[random.nextInt(4)]);
          case 3:
            scene.ask(scene.hint);
          case 4:
            scene.stop();
          case 5:
            scene.knock();
          case 6:
            scene.greet(scene.guest);
          case _:
            if (scene.seen != null) scene.point();
        }
        run(scene, random.nextDouble() * 9);
        expect(scene.seen, isNot(scene.here));
        // El visor nunca está puesto sin nada que enseñar.
        if (scene.view > 0) expect(scene.seen, isNotNull);
        expect(scene.leaving?.animal, isNot(scene.guest.animal));
        if (scene.flying) {
          expect((scene.guest.inside, scene.door), (1, 0));
        }
        expect(scene.description, isNotEmpty);
      }
      scene.ask(Words.see);
      run(scene);
      expect(scene.leaving, isNull);
      expect(scene.heading, isNull);
      expect(scene.door, scene.open ? 1 : 0);
      // Con la puerta abierta, en la Tierra se está dentro y allí, fuera.
      if (scene.open) {
        expect(scene.guest.inside, scene.here == World.earth ? 1 : 0);
      }
      expect({0, 1, 2}, contains(scene.guest.way));
    }
  });
}
