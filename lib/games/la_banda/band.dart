import 'package:flutter/widgets.dart' show BuildContext, Widget;
import '../../core/picto.dart';
import '../activity.dart';
import '../animals.dart';
import '../script.dart';
import 'music.dart';
import 'views.dart';

/// Lo que dura cada pulso, en segundos.
enum Tempo {
  slow(.68),
  normal(.5),
  fast(.34);

  final double beat;
  const Tempo(this.beat);
}

class Musician {
  final Animal animal;
  final Instrument instrument;

  /// Sitio en la fila: de 0 (izquierda) a 2. Llega desde -1 y se va al 3.
  double place;

  /// Descansa: está en la banda, pero no toca.
  bool resting = false;
  double jump = 0;
  Musician(this.animal, this.instrument, this.place);
}

/// Tres animales tocan una canción. «Música» la empieza, «Rápido» y «Despacio»
/// la cambian y «Otro» trae a otro músico.
///
/// La música para mientras habla la voz y sigue donde estaba.
class BandActivity extends ScriptedActivity {
  /// Lo que toca uno solo cuando se le toca, en pulsos.
  static const alone = 4;

  final List<Musician> players = [];
  Musician? leaving;
  Song song = Song.brother;
  Tempo tempo = Tempo.normal;

  /// Se ha pedido música. Suena cuando la voz termina.
  bool playing = false, sounding = false;

  /// Por dónde va la canción, en pulsos, y dónde empezó a sonar esta vez.
  double at = 0;
  int _from = 0;

  /// Quien toca solo un momento.
  Musician? solo;

  /// Ya ha sonado una canción entera con estos músicos.
  bool heard = false;
  bool _ended = false;

  final _synth = Synth();
  late final Bag<Animal> _animals = Bag(Animal.values, setup.random);
  late final Bag<Instrument> _instruments = Bag(
    Instrument.values,
    setup.random,
  );

  BandActivity(super.setup) {
    for (final part in Part.values) {
      players.add(_newcomer(part, players.length.toDouble()));
    }
  }

  Musician _newcomer(Part part, double place) {
    final here = [...players, ?leaving];
    return Musician(
      _animals.draw((a) => !here.any((m) => m.animal == a)),
      _instruments.draw(
        (i) => i.part == part && !here.any((m) => m.instrument == i),
      ),
      place,
    );
  }

  int get _end => solo == null ? Song.beats : alone;

  /// «Parar» la dejó a medias.
  bool get paused => !playing && !sounding && solo == null && at > 0;

  bool active(Musician who) =>
      sounding && (solo == null ? !who.resting : who == solo);

  /// Segundos desde cada nota de [who] en los últimos [within], de la más
  /// antigua a la última. Sin movimiento, siempre se ve la misma.
  List<double> ages(Musician who, double within) {
    if (!active(who)) return const [];
    if (still) return const [.4];
    return [
      for (final note in song.notes(who.instrument))
        if ((at - note.start) * tempo.beat case final age
            when age >= 0 && age < within)
          age,
    ];
  }

  /// Lo mismo, solo con las que caen en el pulso: las que se ven en el aire.
  Set<double> floating(Musician who, double within) {
    if (!active(who)) return const {};
    if (still) return {.5};
    return {
      for (final note in song.notes(who.instrument))
        if (note.start % 1 == 0)
          if ((at - note.start) * tempo.beat case final age
              when age >= 0 && age < within)
            age,
    };
  }

  @override
  bool get moving => super.moving || (sounding && !still);

  @override
  List<Word> get words => const [
    Words.music,
    Words.fast,
    Words.slow,
    Words.other,
  ];

  @override
  Word get hint => playing
      ? tempo == Tempo.fast
            ? Words.slow
            : Words.fast
      : heard && !paused
      ? Words.other
      : Words.music;

  @override
  void help() {
    // La música deja oír la palabra y sigue.
    if (playing) _sound();
  }

  String _name(Musician who) => setup.picto(who.instrument.word).text;

  @override
  String get description => [
    if (playing)
      'Suena ${song.title}${switch (tempo) {
        Tempo.slow => ', despacio',
        Tempo.normal => '',
        Tempo.fast => ', rápido',
      }}'
    else
      'La banda, en silencio',
    for (final who in players)
      '${who.animal.label} con ${_name(who).toLowerCase()}'
          '${who.resting ? ', descansa' : ''}',
  ].join('. ');

  // ---- Palabras

  @override
  Picto? ask(Word word) {
    finish();
    Picto? extra;
    if (word == Words.other) {
      extra = _swap();
    } else {
      if (solo != null || (!playing && !paused)) _newSong();
      if (word == Words.fast) tempo = Tempo.fast;
      if (word == Words.slow) tempo = Tempo.slow;
      playing = true;
      _sound();
    }
    go();
    return extra;
  }

  /// Cada vez, la otra canción, al paso de siempre.
  void _newSong() {
    solo = null;
    at = 0;
    if (_ended) song = Song.values[(song.index + 1) % Song.values.length];
    _ended = false;
    tempo = Tempo.normal;
  }

  /// El de la derecha se va, los demás le hacen sitio y llega otro que hace lo
  /// mismo en la banda: siempre hay ritmo, melodía y acompañamiento.
  Picto _swap() {
    _endSolo();
    _pause();
    final gone = players.removeLast();
    leaving = gone;
    final next = _newcomer(gone.instrument.part, -1);
    players.insert(0, next);
    heard = false;
    script.add(
      Beat(
        2.2,
        (t) {
          gone.place = 2 + t;
          for (final (i, who) in players.indexed) {
            who.place = i - 1 + t;
          }
        },
        end: () {
          leaving = null;
          if (playing) _sound();
        },
      ),
    );
    return setup.picto(next.instrument.word);
  }

  // ---- Sonido

  /// Suena, desde el principio del pulso en el que iba, cuando calle la voz.
  void _sound() {
    sounding = false;
    _from = at.floor();
    at = _from.toDouble();
    setup.play(
      _synth.render(
        song,
        [
          for (final who in players)
            if (solo == null ? !who.resting : who == solo) who.instrument,
        ],
        beat: tempo.beat,
        from: _from,
        to: _end,
      ),
      _hear,
    );
  }

  /// Calla un momento, sin dejar de tocar la canción.
  void _pause() {
    if (!playing) return;
    setup.hush();
    sounding = false;
    playing = true;
  }

  void _hear(double? seconds) {
    if (seconds == null) {
      _hold();
    } else if (seconds == 0) {
      sounding = playing || solo != null;
    } else if (sounding) {
      // El dibujo sigue al sonido aunque la pantalla vaya a tirones.
      final heard = _from + seconds / tempo.beat;
      if ((heard - at).abs() > .3 || still) at = heard;
      if (at >= _end) _finished();
    }
    notifyListeners();
  }

  void _finished() {
    sounding = playing = false;
    at = 0;
    if (solo != null) {
      solo = null;
      return;
    }
    heard = _ended = true;
    // Saludan.
    script.add(
      Beat(1, (t) {
        for (final who in players) {
          who.jump = hump(t);
        }
      }),
    );
    // La canción ya ha sido larga: enseguida, en calma.
    go(1);
  }

  /// En silencio, pero sin perder por dónde iba.
  void _hold() {
    _endSolo();
    sounding = playing = false;
  }

  void _endSolo() {
    if (solo == null) return;
    solo = null;
    sounding = false;
    at = 0;
    setup.hush();
  }

  @override
  void stop() {
    _hold();
    setup.hush();
    super.stop();
  }

  @override
  void step(double seconds) {
    if (sounding && !still) {
      at += seconds / tempo.beat;
      if (at >= _end) _finished();
      notifyListeners();
    }
    super.step(seconds);
  }

  // ---- Tocar

  /// En silencio, toca un momento él solo. Con música, descansa o vuelve a
  /// tocar; siempre queda alguno.
  void tap(Musician who) {
    if (leaving == who) return;
    finish();
    setup.say(setup.picto(who.instrument.word));
    if (paused) {
      playing = true;
    } else if (playing) {
      final last = players.where((m) => !m.resting).length == 1;
      if (who.resting || !last) who.resting = !who.resting;
    } else {
      who.resting = false;
      solo = who;
      at = 0;
      tempo = Tempo.normal;
    }
    script.add(Beat(.5, (t) => who.jump = hump(t)));
    _sound();
    go();
  }

  @override
  Widget build(BuildContext context, String Function(String) label) =>
      BandScene(this);

  /// Tocando los tres, para la portada.
  static void pose(Activity activity) {
    final scene = activity as BandActivity;
    scene.players
      ..clear()
      ..addAll([
        Musician(Animal.elephant, Instrument.drum, 0),
        Musician(Animal.dog, Instrument.trumpet, 1),
        Musician(Animal.lion, Instrument.guitar, 2),
      ]);
    scene
      ..at = 6.2
      ..sounding = true;
  }
}
