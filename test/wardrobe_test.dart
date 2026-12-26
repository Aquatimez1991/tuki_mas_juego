import 'dart:math';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tuki_mas_juegos/core/picto.dart';
import 'package:tuki_mas_juegos/core/settings.dart';
import 'package:tuki_mas_juegos/games/activity.dart';
import 'package:tuki_mas_juegos/games/el_armario/bear.dart';
import 'package:tuki_mas_juegos/games/el_armario/wardrobe.dart';

const _home = [Words.put, Words.take, Words.go];
const _street = [Words.cold, Words.hot, Words.home];

void main() {
  late List<String> said;
  setUp(() => said = []);

  WardrobeActivity open({
    Weather? weather,
    Motion motion = Motion.normal,
    int seed = 1,
  }) {
    final scene = WardrobeActivity(
      ActivitySetup(
        motion: motion,
        random: Random(seed),
        say: (picto) => said.add(picto.text),
      ),
    );
    if (weather != null) scene.weather = scene.before = weather;
    return scene;
  }

  /// Avanza [limit] segundos o hasta que se detiene.
  double run(WardrobeActivity scene, [double limit = 60]) {
    var time = 0.0;
    while (scene.moving && time < limit) {
      scene.step(1 / 60);
      time += 1 / 60;
    }
    return time;
  }

  /// En la calle con [worn] puesto.
  WardrobeActivity out(Weather weather, Set<Garment> worn) {
    final scene = open(weather: weather)..worn.addAll(worn);
    scene.ask(Words.go);
    run(scene);
    return scene;
  }

  test('empieza en calma, en casa y con todo en el armario', () {
    final scene = open(weather: Weather.snow);
    expect(scene.moving, isFalse);
    expect(scene.words, _home);
    expect(scene.worn, isEmpty);
    expect(scene.feeling, isNull);
    expect(scene.hint, Words.put);
    expect(scene.description, 'En casa. Por la ventana, nieve. Osito sin ropa');
  });

  test('«Poner» ofrece antes lo que va con el tiempo', () {
    for (final (weather, names) in const [
      (Weather.sun, ['Camiseta', 'Pantalón', 'Gafas de sol']),
      (Weather.rain, ['Camiseta', 'Pantalón', 'Botas', 'Paraguas']),
      (
        Weather.snow,
        ['Camiseta', 'Pantalón', 'Abrigo', 'Botas', 'Bufanda', 'Gorro'],
      ),
    ]) {
      final scene = open(weather: weather);
      for (final name in names) {
        expect(scene.hint, Words.put);
        expect(scene.ask(Words.put)!.text, name);
        run(scene);
      }
      expect(scene.hint, Words.go);
      // Después, todo lo demás: también se puede probar.
      while (scene.worn.length < Garment.values.length) {
        expect(scene.ask(Words.put), isNotNull);
      }
      // Ya no queda nada: solo da un salto.
      expect(scene.ask(Words.put), isNull);
      run(scene, .35);
      expect(scene.jump, greaterThan(.9));
      run(scene);
      expect(scene.worn, Garment.values.toSet());
    }
  });

  test('la prenda va del armario al osito, y «Quitar» la devuelve', () {
    final scene = open(weather: Weather.snow);
    scene.ask(Words.put);
    var way = 0.0;
    while (scene.flying != null) {
      scene.step(1 / 60);
      expect(scene.way, greaterThanOrEqualTo(way));
      way = scene.way;
    }
    expect(way, 1);
    expect(scene.worn, {Garment.shirt});
    scene.ask(Words.put);
    scene.ask(Words.put);
    // Primero lo de más afuera.
    expect(scene.ask(Words.take)!.text, 'Abrigo');
    expect(scene.way, 1);
    run(scene, .5);
    expect(scene.way, inExclusiveRange(0, 1));
    run(scene);
    expect(scene.worn, {Garment.shirt, Garment.trousers});
    scene.ask(Words.take);
    scene.ask(Words.take);
    expect(scene.ask(Words.take), isNull);
    expect(scene.worn, isEmpty);
  });

  test('con nieve tiene frío hasta que se abriga', () {
    final scene = open(weather: Weather.snow);
    expect(scene.ask(Words.go)!.text, 'Nieve');
    // En casa, y mientras camina, no hace frío.
    run(scene, 2);
    expect(scene.feeling, isNull);
    expect(scene.words, _home);
    run(scene, 1.5);
    expect(scene.words, _street);
    expect(scene.feeling, Feeling.cold);
    expect(scene.shake, greaterThan(.5));
    run(scene);
    expect((scene.room, scene.bubble, scene.shake), (1, 1, 0));
    expect(scene.description, endsWith('Está con frío'));
    expect(scene.hint, Words.cold);

    // Decirlo tiene respuesta: le llega el abrigo.
    expect(scene.ask(Words.cold)!.text, 'Abrigo');
    run(scene, .5);
    expect(scene.feeling, Feeling.cold);
    run(scene);
    expect(scene.feeling, Feeling.fine);
    expect(scene.hint, Words.home);
    expect(scene.ask(Words.cold)!.text, 'Gorro');
  });

  test('con sol y abrigo tiene calor, y se le quita', () {
    final scene = out(Weather.sun, {
      Garment.shirt,
      Garment.coat,
      Garment.hat,
      Garment.scarf,
    });
    expect(scene.feeling, Feeling.hot);
    final names = <String>[];
    while (scene.hint == Words.hot) {
      names.add(scene.ask(Words.hot)!.text);
      run(scene);
    }
    expect(names, ['Bufanda', 'Gorro', 'Abrigo']);
    expect(scene.feeling, Feeling.fine);
    // No sigue quitándole ropa.
    expect(scene.ask(Words.hot), isNull);
    run(scene);
    expect(scene.worn, {Garment.shirt});
  });

  test('con lluvia basta el paraguas o el abrigo', () {
    expect(Weather.rain.feel({}), Feeling.cold);
    expect(Weather.rain.feel({Garment.shirt, Garment.boots}), Feeling.cold);
    expect(Weather.rain.feel({Garment.umbrella}), Feeling.fine);
    expect(Weather.rain.feel({Garment.coat}), Feeling.fine);
    expect(Weather.sun.feel({}), Feeling.fine);
    expect(Weather.snow.feel({Garment.scarf, Garment.hat}), Feeling.cold);
  });

  test('lo que ofrece «Poner» siempre deja a gusto', () {
    for (final weather in Weather.values) {
      expect(weather.feel(weather.wear.toSet()), Feeling.fine);
    }
  });

  test('si no estuvo a gusto, a la vuelta el tiempo es el mismo', () {
    final scene = out(Weather.snow, {});
    scene.ask(Words.home);
    run(scene);
    expect((scene.outside, scene.feeling), (false, null));
    expect(scene.weather, Weather.snow);
    expect(scene.hint, Words.put);
    // Abrigado sí; al volver es otro día y la ropa sigue puesta.
    scene.toggle(Garment.coat);
    scene.ask(Words.go);
    run(scene);
    expect(scene.feeling, Feeling.fine);
    scene.ask(Words.home);
    run(scene);
    expect(scene.weather, isNot(Weather.snow));
    expect(scene.change, 1);
    expect(scene.worn, {Garment.coat});
  });

  test('con sol, «Ayuda» señala quitar lo que da calor', () {
    final scene = open(weather: Weather.sun)..worn.addAll(Weather.snow.wear);
    for (final name in ['Bufanda', 'Gorro', 'Abrigo']) {
      expect(scene.hint, Words.take);
      expect(scene.ask(Words.take)!.text, name);
    }
    expect(scene.hint, Words.put);
  });

  test('pedir «Ir» otra vez no se salta el camino', () {
    final scene = open();
    scene.ask(Words.go);
    run(scene, 1.2);
    final room = scene.room;
    expect(room, inExclusiveRange(0, 1));
    expect(scene.ask(Words.go), isNull);
    expect(scene.room, room);
    expect(scene.hint, Words.go);
    // Parar lo deja donde está; la palabra o tocarlo siguen.
    for (final resume in <VoidCallback>[
      () => scene.ask(Words.go),
      scene.greet,
    ]) {
      scene.stop();
      final here = scene.room;
      scene.step(1);
      expect(scene.room, here);
      resume();
      expect(scene.moving, isTrue);
      run(scene, .2);
      expect(scene.room, greaterThan(here));
    }
    run(scene);
    expect(scene.outside, isTrue);
  });

  test('otra palabra de camino lo da por hecho', () {
    final scene = open(weather: Weather.snow);
    scene.ask(Words.go);
    run(scene, 1);
    expect(scene.ask(Words.put)!.text, 'Camiseta');
    expect((scene.room, scene.outside), (1, true));
    run(scene);
    expect(scene.feeling, Feeling.cold);
  });

  test('tocar el cielo cambia el tiempo y cómo se siente', () {
    final scene = out(Weather.sun, {Garment.shirt});
    expect(scene.feeling, Feeling.fine);
    scene.turn();
    expect(scene.weather, Weather.rain);
    expect(scene.before, Weather.sun);
    run(scene);
    expect(scene.feeling, Feeling.cold);
    scene.turn();
    run(scene);
    scene.turn();
    run(scene);
    expect(scene.weather, Weather.sun);
    expect(said, ['Lluvia', 'Nieve', 'Sol']);
  });

  test('tocar el cielo de camino no lo descoloca', () {
    final scene = out(Weather.sun, {Garment.coat});
    scene.ask(Words.home);
    run(scene, 1.5);
    final room = scene.room;
    expect(room, inExclusiveRange(0, 1));
    scene.stop();
    scene.turn();
    expect((scene.room, scene.weather), (room, Weather.sun));
    run(scene);
    // En casa no se queda con el calor de la calle.
    expect((scene.outside, scene.room), (false, 0));
    expect(scene.feeling, isNull);
    expect(said, ['Sol']);
  });

  test('tocar una prenda la pone o la quita; el osito dice cómo está', () {
    final scene = open(weather: Weather.snow);
    scene.toggle(Garment.hat);
    run(scene);
    expect(scene.worn, {Garment.hat});
    scene.toggle(Garment.hat);
    run(scene);
    expect(scene.worn, isEmpty);
    scene.greet();
    run(scene, .35);
    expect(scene.jump, greaterThan(.9));
    // La ventana es «Ir» y la casa, «Casa».
    scene.use(Words.go);
    run(scene);
    scene.greet();
    scene.use(Words.home);
    run(scene);
    expect(scene.outside, isFalse);
    expect(said, ['Gorro', 'Gorro', 'Osito', 'Nieve', 'Tengo frío', 'Casa']);
  });

  test('se toca la prenda de más afuera', () {
    const chest = Offset(.45, .45), foot = Offset(.35, .85);
    expect(garmentAt(chest, {}), isNull);
    expect(garmentAt(chest, {Garment.shirt}), Garment.shirt);
    expect(garmentAt(chest, {Garment.shirt, Garment.coat}), Garment.coat);
    expect(garmentAt(chest, Garment.values.toSet()), Garment.scarf);
    expect(garmentAt(foot, {Garment.trousers}), Garment.trousers);
    expect(garmentAt(foot, Garment.values.toSet()), Garment.boots);
    // La cara no es ropa.
    expect(garmentAt(const Offset(.5, .25), Garment.values.toSet()), isNull);
    // Todas se pueden tocar en algún punto de donde se dibujan.
    for (final garment in Garment.values) {
      final fit = fitOf(garment);
      expect([
        for (var x = 0.0; x < 1; x += .05)
          for (var y = 0.0; y < 1; y += .05)
            garmentAt(fit.topLeft + Offset(fit.width * x, fit.height * y), {
              garment,
            }),
      ], contains(garment));
    }
  });

  test('el osito responde en todo lo que lleva, y no alrededor', () {
    for (final open in [false, true]) {
      final all = reachOf(Garment.values.toSet(), open: open);
      bool reached(Offset place, List<Rect> areas) =>
          areas.any((area) => area.contains(place));
      // El pompón sobresale por encima de la cabeza.
      expect(reached(const Offset(.5, -.1), all), isTrue);
      expect(reached(const Offset(.5, -.1), reachOf({}, open: open)), isFalse);
      // La mano con el paraguas y el aire del otro lado.
      expect(reached(Offset(.9, open ? 0 : .8), all), isTrue);
      expect(reached(const Offset(.1, .5), all), isFalse);
      expect(reached(const Offset(.9, .4), all), isFalse);
    }
  });

  test('sin movimiento, cada palabra se ve cumplida al momento', () {
    final scene = open(weather: Weather.snow, motion: Motion.still);
    scene.ask(Words.put);
    expect(scene.worn, {Garment.shirt});
    expect(scene.flying, isNull);
    scene.ask(Words.go);
    expect((scene.room, scene.feeling), (1, Feeling.cold));
    expect((scene.bubble, scene.shake), (1, 0));
    scene.ask(Words.cold);
    expect(scene.feeling, Feeling.fine);
    scene.ask(Words.home);
    expect((scene.room, scene.bubble, scene.change), (0, 0, 1));
    expect(scene.weather, isNot(Weather.snow));
    expect(scene.moving, isFalse);
  });

  test('en lento todo dura más, pero acaba', () {
    double walk(Motion motion) => run(open(motion: motion)..ask(Words.go));
    expect(walk(Motion.soft), greaterThan(walk(Motion.normal) + 2));
    expect(walk(Motion.soft), lessThan(20));
  });

  test('jugando al azar nunca se descoloca', () {
    for (var seed = 0; seed < 40; seed++) {
      final random = Random(seed), scene = open(seed: seed);
      for (var turn = 0; turn < 60; turn++) {
        switch (random.nextInt(7)) {
          case 0 || 1:
            scene.ask(scene.words[random.nextInt(3)]);
          case 2:
            scene.ask(scene.hint);
          case 3:
            scene.toggle(Garment.values[random.nextInt(8)]);
          case 4:
            scene.stop();
          case 5:
            scene.outside ? scene.turn() : scene.use(Words.go);
          case _:
            scene.greet();
        }
        run(scene, random.nextDouble() * 5);
        expect(scene.words, contains(scene.hint));
        expect(scene.words, scene.outside ? _street : _home);
        expect(scene.description, isNotEmpty);
        if (!scene.outside && scene.room == 0) {
          expect(scene.feeling, isNull);
        }
      }
      scene.ask(scene.hint);
      expect(run(scene), lessThan(25));
      expect(scene.flying, isNull);
      expect(scene.room, scene.outside ? 1 : 0);
      expect(scene.bubble, scene.outside ? 1 : 0);
      expect((scene.jump, scene.shake, scene.change), (0, 0, 1));
      expect(
        scene.feeling,
        scene.outside ? scene.weather.feel(scene.worn) : null,
      );
    }
  });
}
