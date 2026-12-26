import 'package:flutter/material.dart';
import '../../core/picto.dart';
import '../activity.dart';
import '../script.dart';
import 'views.dart';

/// Quien viene a comer. Su símbolo mira a la derecha: hacia allí camina.
enum Animal {
  dog('Perro', 7202, Offset(.84, .18), .82),
  cat('Gato', 7114, Offset(.88, .34), .854),
  bird('Pájaro', 2490, Offset(.8, .14), .88),
  rabbit('Conejo', 2351, Offset(.76, .33), .792),
  cow('Vaca', 2609, Offset(.82, .23), .816),
  pig('Cerdo', 24972, Offset(.84, .31), .748),
  lion('León', 25187, Offset(.84, .155), .848),
  elephant('Elefante', 2372, Offset(.8, .19), .822),
  monkey('Mono', 2477, Offset(.78, .16), .84),
  turtle('Tortuga', 2596, Offset(.84, .27), .792);

  final String label;
  final int symbol;

  /// Lo alto de su cabeza, donde apunta su globo, y dónde acaban las patas. En
  /// su imagen, de 0 a 1.
  final Offset head;
  final double feet;
  const Animal(this.label, this.symbol, this.head, this.feet);
}

/// Lo que se cocina: con qué y dónde.
enum Dish {
  soup(Words.soup, [Words.water, Words.carrot], 9086, .884),
  bread(Words.bread, [Words.flour, Words.water], 10135, .922),
  juice(Words.juice, [Words.apple, Words.banana], 17175, .956);

  final Word word;
  final List<Word> needs;

  /// Olla, horno o licuadora, y dónde se apoya en su imagen.
  final int tool;
  final double base;
  const Dish(this.word, this.needs, this.tool, this.base);
}

class Guest {
  final Animal animal;
  final int seat;
  final Dish wish;

  /// De -1 (llega por la izquierda) a 0 (en la mesa) y a 1 (se va).
  double way;

  /// De 0 a 1: se agacha a comer y salta de contento.
  double bend = 0, jump = 0;
  bool fed = false;
  Guest(this.animal, this.seat, this.wish, {this.way = 0});
}

/// Plato servido a un animal.
class Serving {
  final Dish dish;
  final int seat;

  /// De 0 (sale de la cocina) a 1 (delante de él), y lo que queda por comer.
  double way = 0, left = 1;
  Serving(this.dish, this.seat);
}

/// Mesa con animales que piden comida. «Cocina» lleva a prepararla, «Dar» se
/// la sirve; come, se va contento y llega otro. «Ven» trae más.
class TableActivity extends ScriptedActivity {
  static const seats = 3;
  final List<Guest> guests = [];
  bool inKitchen = false;
  Serving? serving;

  /// Lo que se está cocinando, lo que falta por echar y si ya está hecho.
  Dish? cooking;
  List<Word> missing = [];
  bool ready = false;

  /// Ingrediente que va por el aire y cuánto ha recorrido, de 0 a 1.
  Word? flying;
  double flight = 0;
  bool boiling = false;

  /// De 0 (en el aparato) a 1 (en la tabla): la comida recién hecha.
  double out = 0;

  /// Pequeños saltos para llamar la atención: lo pedido y la comida hecha.
  double nudge = 0, bounce = 0;

  /// «Ayuda» señala qué tocar.
  bool pointed = false;

  final List<Animal> _animals = [];
  final List<Dish> _wishes = [];
  Dish? _last;

  TableActivity(super.setup) {
    guests.add(_guest(_order.first));
  }

  /// El primero se sienta en el centro.
  static const _order = [1, 2, 0];

  /// Quien pide ahora: de uno en uno, por orden de llegada.
  Guest? get asking => guests.where((g) => !g.fed && g.way == 0).firstOrNull;

  /// Quien tiene globo: el que acaba de comer o el que pide.
  Guest? get talking =>
      guests.where((g) => g.fed && g.way == 0).firstOrNull ?? asking;

  @override
  List<Word> get words => inKitchen
      ? [for (final dish in Dish.values) dish.word, Words.give]
      : const [Words.come, Words.kitchen];

  /// Para seguir: ir a la cocina, elegir lo que piden, echar lo que falta y
  /// dárselo. Echar se hace tocando la escena.
  @override
  Word? get hint {
    if (!inKitchen) return Words.kitchen;
    if (cooking == null) return asking?.wish.word;
    return missing.isEmpty ? Words.give : null;
  }

  @override
  String get description {
    String wants(Guest g) => g.fed
        ? '${g.animal.label} contento'
        : g == asking
        ? '${g.animal.label} pide ${g.wish.word.text.toLowerCase()}'
        : '${g.animal.label} espera';
    if (!inKitchen) return 'En la mesa: ${guests.map(wants).join(', ')}';
    final food = cooking?.word.text.toLowerCase();
    return [
      'En la cocina',
      if (asking case final guest?) wants(guest),
      if (ready)
        '$food para dar'
      else if (missing.isNotEmpty)
        'para $food falta '
            '${missing.map((w) => w.text.toLowerCase()).join(' y ')}',
    ].join(', ');
  }

  /// Sin repetir animal hasta que hayan venido los demás.
  Guest _guest(int seat, {double way = 0}) {
    bool absent(Animal animal) => !guests.any((g) => g.animal == animal);
    if (!_animals.any(absent)) {
      _animals.addAll([...Animal.values]..shuffle(setup.random));
    }
    final animal = _animals.firstWhere(absent);
    _animals.remove(animal);
    if (_wishes.isEmpty) {
      _wishes.addAll([...Dish.values]..shuffle(setup.random));
      // Dos veces seguidas lo mismo parecería que no se ha servido.
      if (_wishes.first == _last) _wishes.add(_wishes.removeAt(0));
    }
    return Guest(animal, seat, _last = _wishes.removeAt(0), way: way);
  }

  // ---- Palabras

  @override
  Picto? ask(Word word) {
    // Sin movimiento, quien ha comido sigue ahí hasta la siguiente palabra;
    // entonces se va y llega otro.
    final waiting = still && script.isNotEmpty;
    finish();
    pointed = false;
    Picto? extra;
    if (word == Words.kitchen) {
      inKitchen = true;
    } else if (word == Words.come) {
      inKitchen = false;
      if (!waiting) extra = _call();
    } else if (word == Words.give) {
      extra = _serve();
    } else {
      for (final dish in Dish.values) {
        if (dish.word == word) extra = _cook(dish);
      }
    }
    go();
    return extra;
  }

  Picto? _call() {
    final seat = _order
        .where((s) => !guests.any((g) => g.seat == s))
        .firstOrNull;
    if (seat == null) {
      // No cabe nadie más: responden los que están.
      script.add(
        Beat(.9, (t) {
          for (final guest in guests) {
            guest.jump = hump(t);
          }
        }),
      );
      return null;
    }
    final guest = _guest(seat, way: -1);
    guests.add(guest);
    script.add(_arrival(guest));
    return Picto(guest.animal.label);
  }

  Beat _arrival(Guest guest) =>
      Beat(1.5 + .35 * guest.seat, (t) => guest.way = t - 1);

  /// Elige qué cocinar. Repetir la palabra echa el siguiente ingrediente: se
  /// puede jugar entero sin tocar la escena.
  Picto? _cook(Dish dish) {
    inKitchen = true;
    if (cooking != dish) {
      cooking = dish;
      missing = [...dish.needs];
      ready = false;
    } else if (ready) {
      script.add(Beat(.8, (t) => bounce = hump(t)));
    } else {
      final next = missing.first;
      _add(next);
      return setup.picto(next);
    }
    return null;
  }

  void _add(Word ingredient) {
    missing.remove(ingredient);
    flying = ingredient;
    flight = 0;
    script.add(Beat(.8, (t) => flight = t, end: () => flying = null));
    if (missing.isNotEmpty) return;
    script
      ..add(Beat(2.4, (t) => boiling = t < 1))
      ..add(
        Beat(.8, (t) {
          ready = true;
          out = ease(t);
        }),
      );
  }

  /// Quien pide se come lo que le den. Si no era lo suyo no pasa nada: sigue a
  /// la vista lo que quiere.
  Picto? _serve() {
    final dish = cooking, guest = asking;
    if (dish == null || !ready || guest == null) {
      pointed = true;
      return null;
    }
    cooking = null;
    ready = inKitchen = false;
    final plate = serving = Serving(dish, guest.seat);
    script.add(Beat(1.3, (t) => plate.way = ease(t)));
    for (var bite = 0; bite < 3; bite++) {
      script.add(
        Beat(1, (t) {
          guest.bend = hump(t);
          plate.left = 1 - (bite + ease((t - .4) / .3)) / 3;
        }),
      );
    }
    if (guest.wish != dish) {
      script
        ..add(Beat(.8, (t) => nudge = hump(t), rest: true))
        ..add(Beat(.1, (_) => serving = null));
      return setup.picto(dish.word);
    }
    script
      ..add(
        Beat(1.5, (t) {
          guest.fed = true;
          guest.jump = hump(t * 3 % 1);
        }, rest: true),
      )
      ..add(
        Beat(
          1.9,
          (t) {
            serving = null;
            guest.way = t;
          },
          end: () {
            guests.remove(guest);
            final next = _guest(guest.seat, way: -1);
            guests.add(next);
            script.add(_arrival(next));
          },
        ),
      );
    return setup.picto(dish.word);
  }

  /// En la cocina, además, vuelve a la mesa; lo que estaba haciendo espera
  /// allí.
  @override
  void stop() {
    if (inKitchen) finish();
    inKitchen = pointed = false;
    super.stop();
  }

  @override
  void help() {
    pointed = hint == null;
    notifyListeners();
  }

  // ---- Tocar

  void greet(Guest guest) =>
      touch(Picto(guest.animal.label), Beat(.8, (t) => guest.jump = hump(t)));

  /// Nombra lo que dice el globo.
  void point(Guest guest) => touch(
    setup.picto(guest.fed ? Words.happy : guest.wish.word),
    Beat(.8, (t) => nudge = hump(t)),
  );

  void taste() =>
      touch(setup.picto(cooking!.word), Beat(.8, (t) => bounce = hump(t)));

  /// Tocar un aparato es pedir lo que hace.
  void use(Dish dish) => setup.say(ask(dish.word) ?? setup.picto(dish.word));

  void drop(Word ingredient) {
    if (!missing.contains(ingredient)) return;
    finish();
    pointed = false;
    setup.say(setup.picto(ingredient));
    _add(ingredient);
    go();
  }

  /// Vuelve a la mesa por la ventana de la cocina.
  void leave() {
    finish();
    inKitchen = pointed = false;
    go();
  }

  @override
  Widget build(BuildContext context, String Function(String) label) =>
      TableScene(this, label);

  /// Mesa puesta para la portada.
  static void pose(Activity activity) {
    final scene = activity as TableActivity;
    scene.guests
      ..clear()
      ..addAll([
        Guest(Animal.dog, 1, Dish.soup),
        Guest(Animal.cat, 0, Dish.bread),
        Guest(Animal.elephant, 2, Dish.juice),
      ]);
    scene.serving = Serving(Dish.bread, 0)..way = 1;
  }
}
