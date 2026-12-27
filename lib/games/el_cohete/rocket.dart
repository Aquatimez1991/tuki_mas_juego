import 'dart:math';
import 'dart:ui';
import 'package:flutter/widgets.dart' show BuildContext, Widget;
import '../../core/picto.dart';
import '../activity.dart';
import '../animals.dart';
import '../script.dart';
import 'views.dart';

/// Adonde se puede ir, en el orden de la vuelta.
enum World {
  earth(Words.earth),
  moon(Words.moon),
  mars(Words.mars),
  saturn(Words.saturn);

  final Word word;
  const World(this.word);
}

class Traveller {
  final Animal animal;

  /// Por el suelo: -1 (llega), 0 (espera), 1 (en la puerta), 2 (de paseo, al
  /// otro lado) y 3 (se va).
  double way;

  /// De 0 (en el suelo) a 1 (asomado a la ventana). A la mitad, no se ve.
  double inside = 0;
  double jump = 0;
  Traveller(this.animal, {this.way = 0});
}

/// Cohete que visita planetas. «Abrir» y «Cerrar» son la puerta, «Ver» enseña
/// adónde se puede ir e «Ir» cuenta tres, dos, uno, y despega.
///
/// En la Tierra, con la puerta abierta se entra; en los planetas, se sale.
class RocketActivity extends ScriptedActivity {
  /// Lo que dura un número de la cuenta y lo que dura el vuelo.
  static const beat = 1.1, flight = 5.5;

  World here = World.earth;

  /// Adónde va desde que se pide «Ir», y cuánto lleva volando, de 0 a 1.
  World? heading;
  double trip = 0;

  /// Número que se está contando y cuánto lleva, de 0 a 1.
  int? count;
  double tick = 0;

  /// Lo que se ve por el visor, lo que se veía antes y el paso de uno a otro.
  World? seen, before;
  double view = 0, sweep = 1;

  bool open = false;
  double door = 0;
  late Traveller guest = _newcomer(0);

  /// Quien vuelve de viaje y se va a su casa.
  Traveller? leaving;

  /// Acaba de llegar y nadie ha abierto todavía.
  bool landed = false;

  /// Pequeños saltos: del cohete y del visor.
  double bob = 0, nudge = 0;
  late final Bag<Animal> _animals = Bag(Animal.values, setup.random);

  /// Pasos de la cuenta y del vuelo: antes de despegar se pueden anular.
  final List<Beat> _launch = [];

  /// Cuándo se dijo la última palabra. La cuenta no la pisa.
  double _heard = -1;

  RocketActivity(super.setup);

  bool get flying => trip > 0;

  Traveller _newcomer(double way) =>
      Traveller(_animals.draw((a) => a != leaving?.animal), way: way);

  /// Los demás sitios, empezando por el siguiente de la vuelta.
  List<World> get _others => [
    for (var i = 1; i < World.values.length; i++)
      World.values[(here.index + i) % World.values.length],
  ];

  @override
  List<Word> get words => const [Words.open, Words.close, Words.see, Words.go];

  @override
  Word get hint => heading != null
      ? Words.go
      : open
      ? Words.close
      : landed || guest.inside == 0
      ? Words.open
      : seen == null
      ? Words.see
      : Words.go;

  @override
  void help() => _heard = clock;

  Picto _name(World world) => setup.picto(world.word);

  @override
  String get description {
    final animal = guest.animal.label;
    if (heading case final to?) {
      final name = _name(to).text;
      return flying
          ? 'Cohete volando, destino: $name. $animal dentro'
          : 'Cohete a punto de salir, destino: $name';
    }
    return [
      '${_name(here).text}. Cohete con la puerta ${open ? 'abierta' : 'cerrada'}',
      '$animal ${guest.inside == 1 ? 'dentro' : 'fuera'}',
      if (seen case final seen?) 'Por el visor se ve: ${_name(seen).text}',
    ].join('. ');
  }

  // ---- Palabras

  @override
  Picto? ask(Word word) {
    if (heading case final to?) {
      // De viaje, solo «Abrir» cambia algo: las demás no se saltan la cuenta.
      if (word != Words.open) {
        _heard = clock;
        if (word == Words.go || moving) go();
        return word == Words.close || count != null ? null : _name(to);
      }
      if (!flying) _cancel();
    }
    finish();
    final Picto? extra;
    if (word == Words.open) {
      extra = _open();
    } else if (word == Words.close) {
      extra = _close();
    } else if (word == Words.see) {
      extra = _see();
    } else {
      extra = _travel();
    }
    go();
    return extra;
  }

  /// Todavía no ha despegado: se queda aquí.
  void _cancel() {
    script.removeWhere(_launch.contains);
    heading = count = null;
  }

  Picto? _open() {
    if (open) return _nod();
    open = true;
    _turnDoor(1);
    final who = guest;
    if (who.inside == 0) {
      _enter(who);
    } else if (here != World.earth) {
      _leave(who);
      // Allí se pesa menos: salta alto y despacio.
      script
        ..add(_walk(who, 2, 1.3))
        ..add(Beat(2.6, (t) => who.jump = hump(t * 2 % 1)));
    } else if (landed) {
      leaving = who;
      final next = guest = _newcomer(-1);
      _leave(who);
      script
        ..add(Beat(1.2, (t) => who.jump = hump(t * 2 % 1), rest: true))
        ..add(
          Beat(2.6, (t) {
            who.way = 1 + 2 * min(1, t * 1.3);
            next.way = -1 + 2 * t;
          }, end: () => leaving = null),
        );
      _enter(next);
    } else {
      script.add(Beat(.8, (t) => who.jump = hump(t)));
    }
    landed = false;
    return Picto(who.animal.label);
  }

  Picto? _close() {
    if (!open) return _nod();
    _board();
    return null;
  }

  /// Entra quien esté fuera y se cierra la puerta.
  void _board() {
    if (guest.inside == 0) {
      if (!open) _turnDoor(1);
      _enter(guest);
    }
    _turnDoor(0);
    open = false;
  }

  Picto _see() {
    final others = _others;
    final next = seen == null ? 0 : others.indexOf(seen!) + 1;
    final world = others[next % others.length];
    script.add(_show(world, .9));
    return _name(world);
  }

  /// El visor pasa de lo que se veía a [world].
  Beat _show(World world, double seconds) {
    final fresh = seen == null;
    before = seen;
    seen = world;
    sweep = 0;
    return Beat(seconds, (t) {
      if (fresh) view = ease(t * 2);
      sweep = fresh ? 1 : ease(t);
    });
  }

  Picto _travel() {
    final to = seen ?? _others.first;
    script.add(seen == null ? _show(to, .9) : Beat(.9, (t) => nudge = hump(t)));
    if (open || guest.inside == 0) _board();
    heading = to;
    _launch
      ..clear()
      ..addAll([
        // Da tiempo a oír adónde va antes de contar.
        Beat(.8, (_) {}, end: () => _number(3)),
        for (final next in [2, 1, null])
          Beat(beat, (t) => tick = t, end: () => _number(next)),
        Beat(flight, (t) {
          trip = t;
          view = min(1, (1 - t) * 6);
        }, end: _arrive),
      ]);
    script.addAll(_launch);
    return _name(to);
  }

  void _number(int? number) {
    count = number;
    tick = 0;
    if (number == null || still || clock - _heard < 1.2) return;
    setup.say(
      setup.picto(const [Words.one, Words.two, Words.three][number - 1]),
    );
  }

  void _arrive() {
    here = heading!;
    heading = seen = before = null;
    trip = view = 0;
    landed = true;
    script.add(Beat(.8, (t) => guest.jump = hump(t)));
  }

  /// Ya estaba así: responden y nada cambia.
  Picto? _nod() {
    script.add(Beat(.8, (t) => bob = guest.jump = hump(t)));
    return null;
  }

  // ---- Pasos. Cada uno sale de donde haya quedado el anterior.

  void _turnDoor(double to) {
    double? from;
    script.add(Beat(.6, (t) => door = lerpDouble(from ??= door, to, ease(t))!));
  }

  Beat _walk(Traveller who, double to, double seconds) {
    double? from;
    return Beat(seconds, (t) => who.way = lerpDouble(from ??= who.way, to, t)!);
  }

  void _enter(Traveller who) => script
    ..add(_walk(who, 1, 1.1))
    ..add(Beat(1.1, (t) => who.inside = t));

  void _leave(Traveller who) =>
      script.add(Beat(1.1, (t) => who.inside = 1 - t));

  // ---- Tocar

  void _touch(Picto name, void Function(double) show) {
    _heard = clock;
    touch(name, Beat(.8, show));
  }

  /// La puerta se abre y se cierra tocándola. Mientras pasa algo, solo sigue:
  /// tocar dos veces no la abre y la cierra.
  void knock() {
    if (script.isNotEmpty && !still) {
      return heading != null
          ? shake()
          : _touch(setup.picto(open ? Words.open : Words.close), (_) {});
    }
    final word = open ? Words.close : Words.open;
    setup.say(setup.picto(word));
    ask(word);
  }

  void greet(Traveller who) =>
      _touch(Picto(who.animal.label), (t) => who.jump = hump(t));

  void shake() => _touch(setup.picto(Words.rocket), (t) => bob = hump(t));

  /// Nombra lo que se ve por el visor.
  void point() => _touch(_name(seen!), (t) => nudge = hump(t));

  @override
  Widget build(BuildContext context, String Function(String) label) =>
      RocketScene(this);

  /// De paseo por la Luna, para la portada.
  static void pose(Activity activity) {
    final scene = activity as RocketActivity;
    scene
      ..here = World.moon
      ..open = true
      ..door = 1
      ..guest = Traveller(Animal.dog, way: 2);
  }
}
