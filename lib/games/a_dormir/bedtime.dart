import 'package:flutter/material.dart';
import '../../core/picto.dart';
import '../activity.dart';
import '../animals.dart';
import '../script.dart';
import 'views.dart';

/// Quien se prepara para dormir. Todo va de 0 a 1.
class Sleeper {
  final Animal animal;

  /// Barro y agua que lleva encima, y si se ha lavado los dientes.
  double mud = 1, wet = 0;
  bool brushed = false;

  /// De la alfombrilla (0) a la bañera (1), y de la alfombrilla a la puerta.
  double tub = 0, leave = 0;

  /// De la puerta del dormitorio (0) a los pies de su cama (1), y de ahí a
  /// estar tapado.
  double walk = 0, tucked = 0;
  double asleep = 0, jump = 0;

  /// Va hacia la izquierda.
  bool turned = false;
  Sleeper(this.animal);
}

/// Baño y dormitorio con tres camas. «Ducharse», «Toalla», «Dientes» y
/// «Dormir», en el orden que quiera: nada es obligatorio. Con las tres camas
/// llenas se apaga la luz y el juego acaba en calma.
class BedtimeActivity extends ScriptedActivity {
  /// El pájaro y la tortuga no tienen dientes que lavarse.
  static final animals = [
    for (final animal in Animal.values)
      if (animal != Animal.bird && animal != Animal.turtle) animal,
  ];

  /// Quien duerme en cada cama.
  final List<Sleeper?> beds = List.filled(3, null);

  /// Quien está en el baño, y cuánto asoma por la puerta del dormitorio.
  Sleeper? guest;
  double peek = 1;

  /// Quien va camino de su cama.
  Sleeper? going;

  /// Del baño (0) al dormitorio (1), y del día (0) a la noche (1).
  double room = 0, night = 0;

  /// Todos duermen.
  bool over = false;

  /// Agua que cae y espuma que hay.
  bool pouring = false;
  double foam = 0;

  /// Lo que se han acercado a él la toalla y el cepillo, y el vaivén.
  double towel = 0, brush = 0, rub = 0;
  double sparkle = 0;
  late final Bag<Animal> _animals = Bag(animals, setup.random);

  /// Palabra que se está cumpliendo: pedirla otra vez no la adelanta.
  Word? _doing;

  BedtimeActivity(super.setup) {
    guest = _next();
  }

  Sleeper _next() => Sleeper(
    _animals.draw((a) => !beds.nonNulls.any((sleeper) => sleeper.animal == a)),
  );

  @override
  List<Word> get words => over
      ? const [Words.wake]
      : const [Words.shower, Words.towel, Words.teeth, Words.sleep];

  @override
  Word get hint => switch (guest) {
    _ when over => Words.wake,
    _ when going != null => Words.sleep,
    null => Words.sleep,
    Sleeper(mud: > 0) => Words.shower,
    Sleeper(wet: > 0) => Words.towel,
    Sleeper(brushed: false) => Words.teeth,
    _ => Words.sleep,
  };

  @override
  String get description {
    final names = [for (final sleeper in beds.nonNulls) sleeper.animal.label];
    return [
      if (over) 'Todos duermen',
      if (guest case final guest?)
        [
          '${guest.animal.label} en el baño',
          if (guest.mud > 0) 'sucio',
          if (guest.wet > 0) 'mojado',
          if (guest.brushed) 'con los dientes limpios',
        ].join(' '),
      if (going case final going?) '${going.animal.label} va a dormir',
      if (names.isNotEmpty) 'En la cama: ${names.join(' y ')}',
    ].join('. ');
  }

  // ---- Palabras

  @override
  Picto? ask(Word word) {
    if (script.isNotEmpty && word == _doing) {
      go();
      return null;
    }
    finish();
    final guest = this.guest;
    Picto? extra;
    if (word == Words.wake) {
      if (over) _morning();
    } else if (guest != null) {
      if (word == Words.sleep) {
        _toBed(guest);
        extra = Picto(guest.animal.label);
      } else {
        _enterBathroom();
        if (word == Words.shower) _wash(guest);
        if (word == Words.towel) _dry(guest);
        if (word == Words.teeth) _brush(guest);
      }
    }
    _doing = word;
    go();
    return extra;
  }

  void _enterBathroom() {
    if (room > 0) script.add(Beat(.9, (t) => room = 1 - ease(t)));
  }

  void _wash(Sleeper guest) {
    final before = guest.mud;
    script
      ..add(
        Beat(1.1, (t) {
          guest
            ..tub = t
            ..turned = t < 1;
        }),
      )
      ..add(
        Beat(3.4, (t) {
          pouring = t < 1;
          foam = ease(t < .7 ? t * 3 : (1 - t) * 3.3);
          guest
            ..mud = before * (1 - ease(t * 1.25))
            ..wet = 1;
        }),
      )
      ..add(Beat(1.1, (t) => guest.tub = 1 - t));
  }

  void _dry(Sleeper guest) {
    final before = guest.wet;
    script
      ..add(Beat(.7, (t) => towel = ease(t)))
      ..add(
        Beat(2.2, (t) {
          rub = t;
          guest.wet = before * (1 - t);
        }),
      )
      ..add(Beat(.7, (t) => towel = 1 - ease(t)));
  }

  void _brush(Sleeper guest) => script
    ..add(Beat(.7, (t) => brush = ease(t)))
    ..add(Beat(2.6, (t) => rub = t, end: () => guest.brushed = true))
    ..add(Beat(.7, (t) => brush = 1 - ease(t)))
    ..add(
      Beat(.9, (t) {
        sparkle = hump(t);
        guest.jump = hump(t);
      }),
    );

  void _toBed(Sleeper guest) {
    going = guest;
    this.guest = null;
    peek = 0;
    final bed = beds.indexOf(null);
    if (room < 1) {
      script
        ..add(Beat(1.4, (t) => guest.leave = t))
        ..add(Beat(.8, (t) => room = ease(t)));
    }
    script
      ..add(Beat(1.3 + .4 * bed, (t) => guest.walk = t))
      ..add(
        Beat(
          1.2,
          (t) => guest.tucked = t,
          end: () {
            beds[bed] = guest;
            going = null;
          },
        ),
      )
      ..add(Beat(.7, (t) => guest.asleep = t));
    if (bed < beds.length - 1) {
      // Otro espera su turno: se le ve por la puerta.
      script.add(
        Beat(.8, (t) {
          this.guest ??= _next();
          peek = ease(t);
        }),
      );
    } else {
      script.add(Beat(2.6, (t) => night = ease(t), end: () => over = true));
    }
  }

  /// Sale el sol, abren los ojos y se van a jugar. Luego llega alguien nuevo.
  void _morning() {
    over = false;
    final all = [...beds.nonNulls];
    void each(void Function(Sleeper) change) => all.forEach(change);
    script
      ..add(Beat(2.4, (t) => night = 1 - ease(t)))
      ..add(
        Beat(1.1, (t) {
          each(
            (s) => s
              ..asleep = 0
              ..jump = hump(t),
          );
        }),
      )
      ..add(
        Beat(
          .8,
          (t) => each((s) => s.tucked = 1 - t / 2),
          end: () => beds.fillRange(0, beds.length, null),
        ),
      )
      ..add(
        Beat(.8, (t) {
          guest ??= _next();
          peek = ease(t);
        }),
      );
  }

  // ---- Tocar

  /// Tocar la bañera, la toalla, el cepillo o la puerta es pedir su palabra.
  void use(Word word) {
    ask(word);
    setup.say(setup.picto(word));
  }

  void greet(Sleeper sleeper) => touch(
    Picto(sleeper.animal.label),
    Beat(.8, (t) => sleeper.jump = hump(t)),
  );

  /// Por la puerta del dormitorio se vuelve al baño con quien espera.
  void back() {
    finish();
    if (guest case final guest?) setup.say(Picto(guest.animal.label));
    _doing = null;
    if (guest != null) _enterBathroom();
    go();
  }

  @override
  Widget build(BuildContext context, String Function(String) label) =>
      BedtimeScene(this);

  /// Dos en la cama y otro en la puerta, para la portada.
  static void pose(Activity activity) {
    final scene = activity as BedtimeActivity;
    for (final (bed, animal) in const [Animal.lion, Animal.cow].indexed) {
      scene.beds[bed] = Sleeper(animal)
        ..mud = 0
        ..tucked = 1
        ..asleep = 1;
    }
    scene
      ..guest = Sleeper(Animal.dog)
      ..room = 1;
  }
}
