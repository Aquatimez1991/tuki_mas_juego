import 'package:flutter/material.dart';
import '../../core/garden.dart';
import '../../core/picto.dart';
import '../activity.dart';
import '../script.dart';
import 'views.dart';

/// Huerto con tres trozos de tierra. «Sembrar» pone una semilla, «Regar» moja
/// la tierra, «Esperar» deja pasar un día y lo regado crece, y «Cosechar» lo
/// lleva a la cesta. No hay prisa: nada se seca ni se estropea.
class GardenActivity extends ScriptedActivity {
  final Garden garden;

  /// Lo que se está sembrando y cuánto ha caído la semilla, de 0 a 1.
  Plot? sowing;
  double seed = 0;

  /// Regadera: sobre qué tierra está, cuánto ha bajado y si echa agua.
  double? can;
  double lowered = 0;
  bool pouring = false;

  /// Lo que se cosecha: cuánto se ha arrancado y cuánto ha volado a la cesta.
  Plot? picking;
  double pull = 0, flight = 0;

  /// Camino del sol, de 0 a 1. Al acabar vuelve a estar donde empezó.
  double day = 0;
  bool waiting = false;

  /// Pequeños saltos: de cada planta y de la cesta.
  final Map<Plot, double> nods = {};
  double bounce = 0;
  final List<Crop> _crops = [];

  /// Plantas de lo que está en marcha: tocarlas otra vez no lo adelanta.
  final Set<Plot> _busy = {};

  GardenActivity(super.setup) : garden = setup.garden;

  List<Plot> get plots => garden.plots;

  @override
  List<Word> get words => const [
    Words.sow,
    Words.irrigate,
    Words.wait,
    Words.harvest,
  ];

  /// Lo que ya está listo va primero; después, lo que la planta necesita.
  @override
  Word get hint => plots.any((p) => p.ready)
      ? Words.harvest
      : plots.any((p) => p.thirsty)
      ? Words.irrigate
      : plots.any((p) => p.growing)
      ? Words.wait
      : Words.sow;

  String name(Crop crop) => setup.picto(crop.word).text.toLowerCase();

  @override
  String get description {
    String state(Plot plot) => switch (plot.crop) {
      null => 'tierra libre',
      final crop when plot.ready => '${name(crop)} para cosechar',
      final crop when plot.wet => '${name(crop)} creciendo',
      final crop => '${name(crop)} pide agua',
    };
    return 'Huerto: ${plots.map(state).join(', ')}. '
        '${garden.basket.isEmpty ? 'Cesta vacía' : 'Cesta con ${garden.basket.length}'}';
  }

  /// Sin repetir hasta que hayan salido las demás, ni dos iguales a la vez.
  Crop _next() {
    bool absent(Crop crop) => !plots.any((p) => p.crop == crop);
    if (!_crops.any(absent)) {
      _crops.addAll([...Crop.values]..shuffle(setup.random));
    }
    final crop = _crops.firstWhere(absent);
    _crops.remove(crop);
    return crop;
  }

  // ---- Palabras

  @override
  Picto? ask(Word word) {
    // Pedir otra vez que espere no se salta la espera: la continúa.
    if (word == Words.wait && waiting) {
      go();
      return null;
    }
    finish();
    Crop? named;
    if (word == Words.sow) {
      final free = plots.where((p) => p.crop == null).firstOrNull;
      free == null ? _nod() : named = _sow(free);
    } else if (word == Words.irrigate) {
      final thirsty = plots.where((p) => p.thirsty);
      final planted = plots.where((p) => p.crop != null);
      // Regar siempre moja algo, aunque todavía no haga falta.
      _irrigate([
        ...thirsty.isNotEmpty
            ? thirsty
            : planted.isNotEmpty
            ? planted
            : plots,
      ]);
    } else if (word == Words.wait) {
      _wait();
    } else if (word == Words.harvest) {
      final ready = plots.where((p) => p.ready).firstOrNull;
      ready == null ? _nod() : named = _pick(ready);
    }
    go();
    return named == null ? null : setup.picto(named.word);
  }

  void _run(Iterable<Plot> busy, List<Beat> beats) {
    _busy.addAll(busy);
    script
      ..addAll(beats)
      ..add(Beat(0, (_) {}, end: _busy.clear));
  }

  /// No hay nada que hacer con esa palabra: el huerto responde igual.
  void _nod() => _run(const [], [
    Beat(.8, (t) {
      for (final plot in plots) {
        nods[plot] = hump(t);
      }
      bounce = hump(t);
    }),
  ]);

  Crop _sow(Plot plot) {
    final crop = _next();
    plot
      ..crop = crop
      ..grown = 0;
    sowing = plot;
    seed = 0;
    setup.saveGarden();
    _run([plot], [Beat(1.2, (t) => seed = t, end: () => sowing = null)]);
    return crop;
  }

  void _irrigate(List<Plot> dry) {
    final stops = [for (final plot in dry) plots.indexOf(plot).toDouble()];
    Beat pour(Plot plot, double before) => Beat(1.2, (t) {
      pouring = t < 1;
      plot.water = before + (1 - before) * t;
    }, end: setup.saveGarden);
    _run(dry, [
      Beat(.6, (t) {
        can = stops.first;
        lowered = ease(t);
      }),
      for (final (i, plot) in dry.indexed) ...[
        if (i > 0)
          Beat(
            .5,
            (t) => can = stops[i - 1] + (stops[i] - stops[i - 1]) * ease(t),
          ),
        pour(plot, plot.water),
      ],
      Beat(.6, (t) => lowered = 1 - ease(t), end: () => can = null),
    ]);
  }

  /// Pasa un día entero: el sol se pone, sale otra vez y lo regado crece.
  void _wait() {
    waiting = true;
    final before = {
      for (final plot in plots)
        if (plot.wet && plot.growing) plot: plot.grown,
    };
    final wet = {for (final plot in plots) plot: plot.water};
    _run(plots, [
      Beat(
        6,
        (t) {
          day = t < 1 ? t : 0;
          final light = ease((t - .35) / .6);
          for (final MapEntry(key: plot, value: grown) in before.entries) {
            plot.grown = grown + light;
          }
          for (final MapEntry(key: plot, value: water) in wet.entries) {
            plot.water = t < 1 ? water * (1 - .9 * light) : 0;
          }
        },
        end: () {
          waiting = false;
          setup.saveGarden();
        },
      ),
    ]);
  }

  Crop _pick(Plot plot) {
    final crop = plot.crop!;
    picking = plot;
    _run(
      [plot],
      [
        Beat(.6, (t) => pull = ease(t)),
        Beat(
          1.1,
          (t) => flight = t,
          end: () {
            garden.basket.add(crop);
            plot
              ..crop = null
              ..grown = 0;
            picking = null;
            pull = flight = 0;
            setup.saveGarden();
          },
        ),
        Beat(.5, (t) => bounce = hump(t)),
      ],
    );
    return crop;
  }

  // ---- Tocar

  /// Tocar la tierra o una planta hace lo que le toca en ese momento.
  void tend(Plot plot) {
    if (plot.crop != null && _busy.contains(plot)) return _greet(plot);
    finish();
    if (plot.crop == null) {
      setup.say(setup.picto(_sow(plot).word));
    } else if (plot.ready) {
      setup.say(setup.picto(_pick(plot).word));
    } else if (plot.thirsty) {
      setup.say(setup.picto(Words.irrigate));
      _irrigate([plot]);
    } else {
      return _greet(plot);
    }
    go();
  }

  void _greet(Plot plot) => touch(
    setup.picto(plot.crop!.word),
    Beat(.8, (t) => nods[plot] = hump(t)),
  );

  /// Tocar el sol es pedir que pase el día.
  void shine() {
    ask(Words.wait);
    setup.say(setup.picto(Words.wait));
  }

  void shake() =>
      touch(setup.picto(Words.basket), Beat(.8, (t) => bounce = hump(t)));

  /// Si se va a mitad de algo, queda hecho.
  @override
  void dispose() {
    finish();
    super.dispose();
  }

  @override
  Widget build(BuildContext context, String Function(String) label) =>
      GardenScene(this);

  /// Huerto crecido para la portada.
  static void pose(Activity activity) {
    final garden = (activity as GardenActivity).garden;
    garden.plots.setAll(0, [
      Plot(crop: Crop.tomato, grown: 2),
      Plot(crop: Crop.carrot, grown: 1, water: 1),
      Plot(crop: Crop.apple, grown: 2),
    ]);
    garden.basket.addAll([Crop.banana, Crop.corn, Crop.carrot]);
  }
}
