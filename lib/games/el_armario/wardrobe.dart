import 'package:flutter/material.dart';
import '../../core/picto.dart';
import '../activity.dart';
import '../script.dart';
import 'views.dart';

/// En el orden en que están en el armario.
enum Garment {
  shirt(Words.shirt),
  trousers(Words.trousers),
  coat(Words.coat, warm: true),
  scarf(Words.scarf, warm: true),
  hat(Words.hat, warm: true),
  glasses(Words.glasses),
  boots(Words.boots),
  umbrella(Words.umbrella);

  final Word word;

  /// Da calor si hace sol.
  final bool warm;
  const Garment(this.word, {this.warm = false});
}

enum Weather {
  sun(Words.sun, [Garment.shirt, Garment.trousers, Garment.glasses]),
  rain(Words.rain, [
    Garment.shirt,
    Garment.trousers,
    Garment.boots,
    Garment.umbrella,
  ]),
  snow(Words.snow, [
    Garment.shirt,
    Garment.trousers,
    Garment.coat,
    Garment.boots,
    Garment.scarf,
    Garment.hat,
  ]);

  final Word word;

  /// Lo que «Poner» ofrece primero, por orden.
  final List<Garment> wear;
  const Weather(this.word, this.wear);

  /// Cómo se está fuera con [worn] puesto.
  Feeling feel(Set<Garment> worn) => switch (this) {
    sun => worn.any((g) => g.warm) ? Feeling.hot : Feeling.fine,
    rain =>
      worn.contains(Garment.coat) || worn.contains(Garment.umbrella)
          ? Feeling.fine
          : Feeling.cold,
    snow => worn.contains(Garment.coat) ? Feeling.fine : Feeling.cold,
  };
}

enum Feeling {
  fine(Words.happy, 'contento'),
  cold(Words.cold, 'con frío'),
  hot(Words.hot, 'con calor');

  final Word word;
  final String text;
  const Feeling(this.word, this.text);
}

/// Un osito, su armario y la calle. En casa, «Poner», «Quitar» e «Ir». Fuera
/// se nota el tiempo que hace: «Tengo frío» lo abriga y «Tengo calor» le quita
/// algo. Ninguna ropa está mal; el osito cuenta cómo se siente.
class WardrobeActivity extends ScriptedActivity {
  /// Lo que «Quitar» se lleva primero: de fuera adentro.
  static const _off = [
    Garment.scarf,
    Garment.hat,
    Garment.coat,
    Garment.umbrella,
    Garment.glasses,
    Garment.boots,
    Garment.shirt,
    Garment.trousers,
  ];

  /// Lo que abriga, por orden.
  static const _warming = [
    Garment.coat,
    Garment.hat,
    Garment.scarf,
    Garment.boots,
    Garment.shirt,
    Garment.trousers,
  ];

  /// Lo que lleva puesto, o ya va hacia él.
  final Set<Garment> worn = {};

  /// Prenda que vuela, y cuánto le falta: del armario (0) al osito (1).
  Garment? flying;
  double way = 0;

  /// El tiempo que hace, y el de antes mientras cambia ([change] de 0 a 1).
  late Weather weather, before;
  double change = 1;

  /// De casa (0) a la calle (1).
  double room = 0;
  bool outside = false;

  /// Cómo se siente. Nulo en casa: allí no hace ni frío ni calor.
  Feeling? feeling;

  /// Lo grande que está su globo; saltos y temblor, de 0 a 1.
  double bubble = 0, jump = 0, shake = 0;

  /// Ya estuvo a gusto con este tiempo: al volver a casa será otro día.
  bool _enjoyed = false;
  late final Bag<Weather> _days = Bag(Weather.values, setup.random);

  /// Adónde va mientras camina: pedirlo otra vez no lo adelanta.
  Word? _walking;

  WardrobeActivity(super.setup) {
    weather = before = _days.draw((_) => true);
  }

  @override
  List<Word> get words => outside
      ? const [Words.cold, Words.hot, Words.home]
      : const [Words.put, Words.take, Words.go];

  @override
  Word get hint {
    if (_walking case final walking?) return walking;
    if (outside) {
      return switch (weather.feel(worn)) {
        Feeling.cold => Words.cold,
        Feeling.hot => Words.hot,
        Feeling.fine => Words.home,
      };
    }
    if (weather.feel(worn) == Feeling.hot) return Words.take;
    return worn.containsAll(weather.wear) ? Words.go : Words.put;
  }

  @override
  String get description {
    final clothes = [
      for (final garment in Garment.values)
        if (worn.contains(garment)) garment.word.text.toLowerCase(),
    ];
    final sky = weather.word.text.toLowerCase();
    return [
      outside ? 'En la calle, con $sky' : 'En casa. Por la ventana, $sky',
      clothes.isEmpty
          ? 'Osito sin ropa'
          : 'Osito con ${clothes.join(', ').replaceFirst(RegExp(r', (?=[^,]*$)'), ' y ')}',
      if (feeling case final feeling?) 'Está ${feeling.text}',
    ].join('. ');
  }

  // ---- Palabras

  @override
  Picto? ask(Word word) {
    if (_walking != null && word == _walking) {
      go();
      return null;
    }
    finish();
    Picto? extra;
    if (word == Words.go && !outside) {
      _walk(out: true);
      extra = setup.picto(weather.word);
    } else if (word == Words.home && outside) {
      _walk(out: false);
    } else {
      final garment = switch (word) {
        Words.put => _first([...weather.wear, ...Garment.values], on: false),
        Words.cold => _first(_warming, on: false),
        Words.take => _first(_off, on: true),
        Words.hot => _first(_off.where((g) => g.warm), on: true),
        _ => null,
      };
      if (garment == null) {
        script.add(Beat(.7, (t) => jump = hump(t)));
      } else {
        _move(garment);
        extra = setup.picto(garment.word);
      }
    }
    go();
    return extra;
  }

  Garment? _first(Iterable<Garment> garments, {required bool on}) =>
      garments.where((g) => worn.contains(g) == on).firstOrNull;

  /// Se la pone o se la quita.
  void _move(Garment garment) {
    final on = worn.add(garment);
    if (!on) worn.remove(garment);
    flying = garment;
    script.add(
      Beat(
        1,
        (t) => way = on ? ease(t) : 1 - ease(t),
        end: () => flying = null,
      ),
    );
    outside ? _react() : script.add(Beat(.5, (t) => jump = .5 * hump(t)));
  }

  void _walk({required bool out}) {
    _walking = out ? Words.go : Words.home;
    if (!out) script.add(Beat(.3, (t) => bubble = 1 - t));
    script.add(
      Beat(
        2.4,
        (t) => room = out ? ease(t) : 1 - ease(t),
        end: () {
          _walking = null;
          outside = out;
          if (!out) feeling = null;
        },
      ),
    );
    if (out) {
      _react();
    } else if (_enjoyed) {
      _enjoyed = false;
      _turn(_days.draw((day) => day != weather));
    }
  }

  void _turn(Weather next) {
    before = weather;
    weather = next;
    change = 0;
    script.add(Beat(1.2, (t) => change = ease(t)));
  }

  /// Nota el tiempo: tiembla, suda o salta de contento.
  void _react() {
    final next = weather.feel(worn);
    if (next == Feeling.fine) _enjoyed = true;
    script.add(
      Beat(1.8, (t) {
        feeling = next;
        if (bubble < 1) bubble = ease(t * 4);
        jump = next == Feeling.fine ? hump(t * 2 % 1) : 0;
        shake = next == Feeling.cold ? hump(t) : 0;
      }),
    );
  }

  // ---- Tocar

  /// Tocar la ventana o la casa es pedir su palabra.
  void use(Word word) {
    final extra = ask(word);
    setup.say(extra ?? setup.picto(word));
  }

  /// Tocar una prenda, en el armario o puesta, la cambia de sitio.
  void toggle(Garment garment) {
    finish();
    setup.say(setup.picto(garment.word));
    _move(garment);
    go();
  }

  /// Tocar el cielo cambia el tiempo. De camino solo lo nombra: al llegar a
  /// casa ya no se nota.
  void turn() {
    if (_walking != null) {
      setup.say(setup.picto(weather.word));
      return go();
    }
    finish();
    _turn(Weather.values[(weather.index + 1) % Weather.values.length]);
    setup.say(setup.picto(weather.word));
    _enjoyed = false;
    _react();
    go();
  }

  /// En la calle, el osito dice cómo está.
  void greet() => touch(switch (feeling) {
    final feeling? when outside => setup.picto(feeling.word),
    _ => const Picto('Osito'),
  }, Beat(.7, (t) => jump = hump(t)));

  @override
  Widget build(BuildContext context, String Function(String) label) =>
      WardrobeScene(this);

  /// A medio vestir y nevando, para la portada.
  static void pose(Activity activity) => (activity as WardrobeActivity)
    ..weather = Weather.snow
    ..before = Weather.snow
    ..worn.addAll([Garment.shirt, Garment.trousers, Garment.hat]);
}
