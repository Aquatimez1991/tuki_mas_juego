import 'package:flutter/material.dart';
import '../../core/picto.dart';
import '../activity.dart';
import '../animals.dart';
import '../script.dart';
import 'views.dart';

/// Paradas, en el orden en que da la vuelta.
enum Place {
  home(Words.home),
  school(Words.school),
  park(Words.park),
  shop(Words.shop);

  final Word word;
  const Place(this.word);
}

class Rider {
  final Animal animal;
  final Place wish;

  /// Ventana en la que va.
  int seat = 0;

  /// Por la acera: -1 (llega), 0 (en la parada), 1 (en la puerta), 2 (se va).
  double way;

  /// De 0 (en la acera) a 1 (asomado a su ventana). A la mitad, no se ve.
  double inside = 0;
  double jump = 0;
  Rider(this.animal, this.wish, {this.way = 0});
}

/// Autobús que lleva a cada uno adonde quiere ir. «Ven» sube a quien espera,
/// «Ir» viaja y «Adiós» baja a quien ha llegado.
class BusActivity extends ScriptedActivity {
  static const seats = 3;

  /// Distancia entre paradas, en anchos de la escena.
  static const leg = 2.2;

  /// Dónde está o, si va de camino, la última parada.
  Place here = Place.home;

  /// Adónde va, y cuánto lleva de camino, de 0 a 1.
  Place? heading;
  double trip = 0;
  double _road = 0;

  /// Los de dentro, por orden de subida.
  final List<Rider> riders = [];
  final Map<Place, Rider> waiting = {};
  Rider? leaving;
  double door = 0;

  /// Pequeños saltos: del globo, del cartel de la parada y del autobús.
  double nudge = 0, bounce = 0, bob = 0;
  late final Bag<Animal> _animals = Bag(Animal.values, setup.random);

  BusActivity(super.setup) {
    _expect(here);
  }

  /// Todo lo que ha andado, en anchos de la escena.
  double get distance => _road + leg * trip;

  bool arrived(Rider rider) => heading == null && rider.wish == here;

  /// Quien tiene globo, de uno en uno: el que ha llegado, el que lleva a su
  /// sitio o, si no va nadie, el que espera. Nadie mientras sube o baja otro.
  Rider? get talking {
    if (leaving case final rider?) {
      return rider.way == 1 && rider.inside == 0 ? rider : null;
    }
    if (riders.isEmpty) return heading == null ? waiting[here] : null;
    if (riders.any((r) => r.inside < 1)) return null;
    return riders.where(arrived).firstOrNull ??
        riders.where((r) => r.wish == heading).firstOrNull ??
        riders.first;
  }

  @override
  List<Word> get words => const [Words.come, Words.go, Words.bye];

  @override
  Word get hint => riders.any(arrived)
      ? Words.bye
      : riders.isEmpty && heading == null
      ? Words.come
      : Words.go;

  String name(Place place) => setup.picto(place.word).text;

  @override
  String get description {
    String place(Place place) => name(place).toLowerCase();
    return [
      if (heading case final next?)
        'Autobús de camino a ${place(next)}'
      else
        'Autobús parado en ${place(here)}',
      for (final rider in riders)
        arrived(rider)
            ? '${rider.animal.label} ha llegado'
            : '${rider.animal.label} quiere ir a ${place(rider.wish)}',
      if (heading == null)
        if (waiting[here] case final rider?) '${rider.animal.label} espera',
    ].join(', ');
  }

  /// Alguien nuevo que no quiere quedarse en [place]. Cada uno pide un sitio
  /// distinto del de quienes ya van dentro.
  Rider _rider(Place place, {double way = 0}) {
    final around = [...riders, ...waiting.values, ?leaving];
    final animal = _animals.draw((a) => !around.any((r) => r.animal == a));
    final wishes = [
      for (final wish in Place.values)
        if (wish != place && !riders.any((r) => r.wish == wish)) wish,
    ];
    return Rider(animal, wishes[setup.random.nextInt(wishes.length)], way: way);
  }

  /// Nadie espera a un autobús lleno. Quien se quedó sigue ahí a la vuelta.
  void _expect(Place place) {
    if (riders.length < seats) waiting[place] ??= _rider(place);
  }

  // ---- Palabras

  @override
  Picto? ask(Word word) {
    // Pedir otra vez que vaya no se salta el viaje: lo continúa.
    if (word == Words.go && heading != null) {
      go();
      return setup.picto(heading!.word);
    }
    finish();
    Picto? extra;
    if (word == Words.come) {
      extra = _board();
    } else if (word == Words.bye) {
      extra = _drop();
    } else if (word == Words.go) {
      final next =
          riders.map((r) => r.wish).where((w) => w != here).firstOrNull ??
          Place.values[(here.index + 1) % Place.values.length];
      _travel(next);
      extra = setup.picto(next.word);
    }
    go();
    return extra;
  }

  Picto? _board() {
    final seat = const [
      1,
      0,
      2,
    ].where((s) => !riders.any((r) => r.seat == s)).firstOrNull;
    if (seat == null) return _nod();
    final rider = waiting.remove(here) ?? _rider(here, way: -1);
    riders.add(rider..seat = seat);
    final from = rider.way;
    script
      ..add(
        Beat(from < 0 ? 3 : 1.8, (t) {
          rider.way = from + (1 - from) * t;
          door = ease((t - .8) * 5);
        }),
      )
      ..add(
        Beat(1.1, (t) {
          rider.inside = t;
          door = 1 - ease((t - .5) * 2);
        }),
      );
    return Picto(rider.animal.label);
  }

  Picto? _drop() {
    final rider = riders.where(arrived).firstOrNull;
    if (rider == null) return _nod();
    riders.remove(rider);
    leaving = rider;
    script
      ..add(
        Beat(1.1, (t) {
          rider.inside = 1 - t;
          door = ease(t * 3);
        }),
      )
      ..add(
        Beat(1.3, (t) {
          rider.jump = hump(t * 2 % 1);
          door = 1 - ease(t * 2);
        }, rest: true),
      )
      ..add(Beat(1.8, (t) => rider.way = 1 + t, end: () => leaving = null));
    return Picto(rider.animal.label);
  }

  /// No cabe nadie más, o nadie ha llegado: responden todos y nada cambia.
  Picto? _nod() {
    script.add(
      Beat(.8, (t) {
        for (final rider in [...riders, ?waiting[here]]) {
          rider.jump = hump(t);
        }
        bob = hump(t);
      }),
    );
    return null;
  }

  void _travel(Place place) {
    heading = place;
    _expect(place);
    script.add(Beat(6, (t) => trip = _cruise(t), end: _arrive));
  }

  /// Arranca y frena despacio, y en medio va siempre igual.
  static double _cruise(double t) {
    const ramp = .22, top = 1 / (1 - ramp);
    if (t < ramp) return top * t * t / (2 * ramp);
    if (t < 1 - ramp) return top * (t - ramp / 2);
    return 1 - top * (1 - t) * (1 - t) / (2 * ramp);
  }

  void _arrive() {
    here = heading!;
    heading = null;
    _road += leg;
    trip = 0;
    final glad = [...riders.where(arrived)];
    if (glad.isEmpty) return;
    script.add(
      Beat(.8, (t) {
        for (final rider in glad) {
          rider.jump = hump(t);
        }
      }),
    );
  }

  // ---- Tocar

  /// Elegir una parada. De camino también vale: si la siguiente todavía no se
  /// ve, cambia de destino sin saltos.
  void choose(Place place) {
    if (heading == null ? place == here : place == heading) return look(place);
    setup.say(setup.picto(place.word));
    if (heading != null && (1 - trip) * leg > 1.1) {
      heading = place;
      _expect(place);
    } else {
      finish();
      _travel(place);
    }
    go();
  }

  void look(Place place) =>
      touch(setup.picto(place.word), Beat(.8, (t) => bounce = hump(t)));

  void greet(Rider rider) =>
      touch(Picto(rider.animal.label), Beat(.8, (t) => rider.jump = hump(t)));

  /// Nombra lo que dice el globo.
  void point(Rider rider) =>
      touch(setup.picto(says(rider)), Beat(.8, (t) => nudge = hump(t)));

  Word says(Rider rider) => arrived(rider) ? Words.happy : rider.wish.word;

  void shake() => touch(setup.picto(Words.bus), Beat(.8, (t) => bob = hump(t)));

  @override
  Widget build(BuildContext context, String Function(String) label) =>
      BusScene(this, label);

  /// Con pasajeros, camino del parque, para la portada.
  static void pose(Activity activity) {
    final scene = activity as BusActivity;
    scene.waiting.clear();
    scene.here = Place.school;
    for (final (seat, animal, wish) in const [
      (1, Animal.dog, Place.park),
      (0, Animal.elephant, Place.home),
      (2, Animal.lion, Place.shop),
    ]) {
      scene.riders.add(
        Rider(animal, wish, way: 1)
          ..seat = seat
          ..inside = 1,
      );
    }
  }
}
