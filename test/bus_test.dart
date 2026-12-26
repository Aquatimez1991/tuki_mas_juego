import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:tuki_mas_juegos/core/picto.dart';
import 'package:tuki_mas_juegos/core/settings.dart';
import 'package:tuki_mas_juegos/games/activity.dart';
import 'package:tuki_mas_juegos/games/animals.dart';
import 'package:tuki_mas_juegos/games/el_autobus/bus.dart';

void main() {
  late List<String> said;
  setUp(() => said = []);

  BusActivity open({Motion motion = Motion.normal, int seed = 1}) =>
      BusActivity(
        ActivitySetup(
          motion: motion,
          random: Random(seed),
          say: (picto) => said.add(picto.text),
        ),
      );

  /// Avanza [limit] segundos o hasta que se detiene.
  double run(BusActivity scene, [double limit = 60]) {
    var time = 0.0;
    while (scene.moving && time < limit) {
      scene.step(1 / 60);
      time += 1 / 60;
    }
    return time;
  }

  /// Alguien que ya va dentro.
  Rider aboard(BusActivity scene, Animal animal, Place wish) {
    final rider = Rider(animal, wish, way: 1)
      ..seat = scene.riders.length
      ..inside = 1;
    scene.riders.add(rider);
    return rider;
  }

  test('empieza en calma, en casa y con alguien que espera', () {
    final scene = open();
    expect(scene.moving, isFalse);
    expect(scene.words, [Words.come, Words.go, Words.bye]);
    expect(scene.here, Place.home);
    expect(scene.riders, isEmpty);
    expect(scene.talking, scene.waiting[Place.home]);
    expect(scene.hint, Words.come);
  });

  test('sube, viaja adonde quiere, llega contento y se despide', () {
    final scene = open();
    final rider = scene.talking!, wish = rider.wish;
    expect(scene.ask(Words.come)!.text, rider.animal.label);
    // Mientras camina no hay globo que distraiga.
    scene.step(.5);
    expect(scene.talking, isNull);
    var open_ = 0.0, way = rider.way;
    while (scene.moving) {
      scene.step(1 / 60);
      expect(rider.way, greaterThanOrEqualTo(way));
      way = rider.way;
      open_ = max(open_, scene.door);
    }
    expect(open_, greaterThan(.9));
    expect(scene.door, 0);
    expect(rider.inside, 1);
    expect(scene.talking, rider);
    expect(scene.says(rider), wish.word);

    expect(scene.hint, Words.go);
    expect(scene.ask(Words.go)!.text, wish.word.text);
    expect(scene.heading, wish);
    var far = scene.distance, fastest = 0.0, time = 0.0;
    while (scene.heading != null) {
      scene.step(1 / 60);
      time += 1 / 60;
      fastest = max(fastest, scene.distance - far);
      expect(scene.distance, greaterThanOrEqualTo(far));
      far = scene.distance;
    }
    expect(time, closeTo(6, .1));
    expect(scene.distance, closeTo(BusActivity.leg, 1e-9));
    // La calle pasa despacio: tarda dos segundos en cruzar la pantalla.
    expect(fastest * 60, lessThan(.5));
    expect(scene.here, wish);
    expect(scene.says(rider), Words.happy);
    run(scene);

    expect(scene.hint, Words.bye);
    expect(scene.ask(Words.bye)!.text, rider.animal.label);
    expect(run(scene), lessThan(15));
    expect(scene.riders, isEmpty);
    expect(scene.leaving, isNull);
    expect(scene.door, 0);
    // Ya hay alguien más esperando.
    expect(scene.talking!.animal, isNot(rider.animal));
    expect(scene.hint, Words.come);
  });

  test('pedir «Ir» otra vez no se salta el viaje', () {
    final scene = open();
    final first = scene.ask(Words.go)!.text;
    run(scene, 2);
    final trip = scene.trip, road = scene.distance;
    expect(scene.ask(Words.go)!.text, first);
    expect(scene.trip, trip);
    scene.step(1 / 60);
    expect(scene.distance, greaterThan(road));
    expect(scene.distance, lessThan(road + .02));
  });

  test('«Parar» lo deja todo donde está; «Ir» o tocar siguen', () {
    for (final resume in <void Function(BusActivity)>[
      (s) => s.ask(Words.go),
      (s) => s.shake(),
      (s) => s.greet(s.riders.first),
      (s) => s.choose(s.heading!),
    ]) {
      final scene = open();
      scene.ask(Words.come);
      scene.ask(Words.go);
      run(scene, 2.5);
      scene.stop();
      final road = scene.distance, to = scene.heading;
      expect(scene.moving, isFalse);
      expect(scene.hint, Words.go);
      scene.step(1);
      expect(scene.distance, road);
      resume(scene);
      expect(scene.heading, to);
      expect(scene.moving, isTrue);
      scene.step(1 / 60);
      expect(scene.distance, inExclusiveRange(road, road + .02));
      run(scene);
      expect(scene.here, to);
    }
  });

  test('otra palabra durante el viaje lo da por hecho', () {
    final scene = open();
    final rider = scene.talking!;
    scene.ask(Words.come);
    scene.ask(Words.go);
    run(scene, 1);
    expect(scene.ask(Words.bye)!.text, rider.animal.label);
    expect(scene.here, rider.wish);
    expect(scene.leaving, rider);
  });

  test('caben tres; cuando está lleno responden y nada cambia', () {
    final scene = open();
    final names = [for (var i = 0; i < 3; i++) scene.ask(Words.come)!.text];
    run(scene);
    expect(names.toSet(), hasLength(3));
    expect({for (final r in scene.riders) r.seat}, {0, 1, 2});
    // Cada uno pide un sitio distinto, y nunca donde ya está.
    expect(
      {for (final r in scene.riders) r.wish},
      {Place.school, Place.park, Place.shop},
    );
    expect(scene.ask(Words.come), isNull);
    scene.step(.05);
    run(scene, .35);
    expect(scene.riders.every((r) => r.jump > .5), isTrue);
    run(scene);
    expect(scene.riders, hasLength(3));
    expect(scene.riders.every((r) => r.jump == 0), isTrue);
    // Nadie se queda esperando a un autobús lleno.
    scene.ask(Words.go);
    run(scene);
    expect(scene.waiting[scene.here], isNull);
    scene.ask(Words.bye);
    run(scene);
    expect(scene.ask(Words.come), isNotNull);
  });

  test('«Adiós» sin que nadie haya llegado no cambia nada', () {
    final scene = open();
    expect(scene.ask(Words.bye), isNull);
    run(scene);
    expect(scene.waiting[Place.home], isNotNull);
    scene.ask(Words.come);
    run(scene);
    final rider = scene.riders.single;
    expect(scene.ask(Words.bye), isNull);
    run(scene);
    expect(scene.riders, [rider]);
    expect(rider.inside, 1);
  });

  test('si no baja, sigue dentro y a la vuelta vuelve a estar contento', () {
    final scene = open();
    final dog = aboard(scene, Animal.dog, Place.park);
    final cow = aboard(scene, Animal.cow, Place.shop);
    scene.ask(Words.go);
    run(scene);
    expect(scene.talking, dog);
    expect(scene.says(dog), Words.happy);
    // Va al sitio del siguiente.
    expect(scene.ask(Words.go)!.text, 'Tienda');
    run(scene);
    expect(scene.talking, cow);
    expect(scene.says(dog), Words.park);
    scene.ask(Words.bye);
    run(scene);
    expect(scene.ask(Words.go)!.text, 'Parque');
    run(scene);
    expect(scene.says(dog), Words.happy);
    // Solo él, y ya está en su sitio: da una vuelta y se puede volver.
    expect(scene.ask(Words.go)!.text, 'Tienda');
    run(scene);
    expect(scene.ask(Words.go)!.text, 'Parque');
  });

  test('dos que van al mismo sitio bajan de uno en uno', () {
    final scene = open();
    final dog = aboard(scene, Animal.dog, Place.park);
    final cow = aboard(scene, Animal.cow, Place.park);
    scene.ask(Words.go);
    run(scene);
    expect(scene.ask(Words.bye)!.text, 'Perro');
    run(scene);
    expect(scene.riders, [cow]);
    expect(scene.hint, Words.bye);
    expect(scene.ask(Words.bye)!.text, 'Vaca');
    expect(dog.animal, Animal.dog);
  });

  test('vacío, da la vuelta por las cuatro paradas', () {
    final scene = open();
    final names = [for (var i = 0; i < 4; i++) scene.ask(Words.go)!.text];
    // Cada «Ir» durante el viaje solo lo continúa.
    expect(names.toSet(), {'Escuela'});
    final visited = <Place>[];
    for (var i = 0; i < 4; i++) {
      scene.ask(Words.go);
      run(scene);
      visited.add(scene.here);
    }
    expect(visited, [Place.school, Place.park, Place.shop, Place.home]);
  });

  test('quien se quedó esperando sigue ahí a la vuelta', () {
    final scene = open();
    final first = scene.waiting[Place.home];
    for (var i = 0; i < 4; i++) {
      scene.ask(Words.go);
      run(scene);
    }
    expect(scene.here, Place.home);
    expect(scene.waiting[Place.home], same(first));
  });

  test('se elige la parada tocándola, también de camino', () {
    final scene = open();
    scene.choose(Place.shop);
    expect(said, ['Tienda']);
    expect(scene.heading, Place.shop);
    run(scene, 1.5);
    // Todavía no se ve la siguiente: cambia sin saltos.
    final road = scene.distance;
    scene.choose(Place.park);
    expect(scene.heading, Place.park);
    expect(scene.distance, road);
    // La misma: solo la nombra.
    scene.choose(Place.park);
    expect(scene.distance, road);
    run(scene);
    expect(scene.here, Place.park);
    expect(scene.waiting[Place.park], isNotNull);
    // Ya casi en la parada: llega y sale hacia la nueva.
    scene.choose(Place.school);
    run(scene, 5);
    scene.choose(Place.home);
    expect(scene.here, Place.school);
    expect(scene.heading, Place.home);
    run(scene);
    // Donde ya está, el cartel responde y no se va.
    said.clear();
    scene.choose(Place.home);
    expect(said, ['Casa']);
    expect(scene.heading, isNull);
    run(scene, .4);
    expect(scene.bounce, greaterThan(.9));
  });

  test('tocar nombra a quien se toca, su globo y el autobús', () {
    final scene = open();
    final rider = scene.talking!;
    scene.greet(rider);
    run(scene, .4);
    expect(rider.jump, greaterThan(.9));
    run(scene);
    scene.point(rider);
    scene.shake();
    expect(said, [rider.animal.label, rider.wish.word.text, 'Autobús']);
  });

  test('sin movimiento, cada palabra se ve cumplida al momento', () {
    final scene = open(motion: Motion.still);
    final rider = scene.talking!;
    scene.ask(Words.come);
    expect(rider.inside, 1);
    scene.ask(Words.go);
    expect(scene.here, rider.wish);
    expect(scene.heading, isNull);
    scene.ask(Words.bye);
    // Se le ve fuera y contento hasta la siguiente palabra.
    expect(scene.talking, rider);
    expect(rider.inside, 0);
    expect(scene.says(rider), Words.happy);
    scene.ask(Words.come);
    expect(scene.leaving, isNull);
    expect(scene.riders.single.inside, 1);
    expect(scene.moving, isFalse);
  });

  test('en lento el viaje dura más, pero acaba', () {
    double trip(Motion motion) {
      final scene = open(motion: motion);
      scene.ask(Words.go);
      return run(scene);
    }

    expect(trip(Motion.soft), greaterThan(trip(Motion.normal) + 2));
    expect(trip(Motion.soft), lessThan(20));
  });

  test('jugando al azar nunca se descoloca', () {
    for (var seed = 0; seed < 40; seed++) {
      final random = Random(seed), scene = open(seed: seed);
      for (var turn = 0; turn < 60; turn++) {
        switch (random.nextInt(6)) {
          case 0 || 1:
            scene.ask(scene.words[random.nextInt(3)]);
          case 2:
            scene.ask(scene.hint);
          case 3:
            scene.choose(Place.values[random.nextInt(4)]);
          case 4:
            scene.stop();
          case _:
            scene.shake();
        }
        run(scene, random.nextDouble() * 8);
        final all = [...scene.riders, ...scene.waiting.values, ?scene.leaving];
        expect(scene.riders.length, lessThanOrEqualTo(BusActivity.seats));
        expect({for (final r in all) r.animal}, hasLength(all.length));
        expect({
          for (final r in scene.riders) r.seat,
        }, hasLength(scene.riders.length));
        expect(
          scene.waiting.entries.every((e) => e.value.wish != e.key),
          isTrue,
        );
        expect(scene.description, isNotEmpty);
      }
      expect(run(scene), lessThan(25));
      expect(scene.door, 0);
      expect(scene.riders.every((r) => r.inside == 1), isTrue);
    }
  });
}
