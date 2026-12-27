import 'dart:math';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:tuki_mas_juegos/core/picto.dart';
import 'package:tuki_mas_juegos/core/settings.dart';
import 'package:tuki_mas_juegos/games/activity.dart';
import 'package:tuki_mas_juegos/games/la_banda/band.dart';
import 'package:tuki_mas_juegos/games/la_banda/music.dart';

/// Muestras del WAV, de -1 a 1.
List<double> samples(Uint8List wav) {
  final data = ByteData.sublistView(wav);
  return [
    for (var i = 44; i < wav.length; i += 2)
      data.getInt16(i, Endian.little) / 32768,
  ];
}

double seconds(Uint8List wav) => (wav.length - 44) / 2 / Synth.rate;

/// Cuánto hay del tono [hz] entre los segundos [from] y [to].
double amount(List<double> sound, double hz, double from, double to) {
  var a = 0.0, b = 0.0;
  final start = (from * Synth.rate).round(), end = (to * Synth.rate).round();
  for (var i = start; i < end; i++) {
    a += sound[i] * cos(2 * pi * hz * i / Synth.rate);
    b += sound[i] * sin(2 * pi * hz * i / Synth.rate);
  }
  return sqrt(a * a + b * b) / (end - start);
}

void main() {
  late List<String> said;
  late List<Uint8List> played;
  late int hushes;
  void Function(double?)? listener;
  setUp(() {
    said = [];
    played = [];
    hushes = 0;
    listener = null;
  });

  /// Con [wait], la música espera a que la prueba avise.
  BandActivity open({
    Motion motion = Motion.normal,
    int seed = 1,
    bool wait = false,
  }) => BandActivity(
    ActivitySetup(
      motion: motion,
      random: Random(seed),
      say: (picto) => said.add(picto.text),
      play: (wav, at) {
        played.add(wav);
        listener = at;
        if (!wait) at(0);
      },
      hush: () {
        hushes++;
        final last = listener;
        listener = null;
        last?.call(null);
      },
    ),
  );

  /// Avanza [limit] segundos o hasta que se detiene.
  double run(BandActivity scene, [double limit = 60]) {
    var time = 0.0;
    while (scene.moving && time < limit) {
      scene.step(1 / 60);
      time += 1 / 60;
    }
    return time;
  }

  Set<Part> parts(BandActivity scene) => {
    for (final who in scene.players) who.instrument.part,
  };

  group('la música', () {
    test('las dos canciones duran lo mismo y encajan con los acordes', () {
      for (final song in Song.values) {
        expect(
          song.melody.fold(0.0, (sum, note) => sum + note.$2),
          Song.beats,
          reason: song.title,
        );
        expect(song.harmony, hasLength(Song.beats ~/ 2));
        for (final instrument in Instrument.values) {
          final notes = song.notes(instrument);
          expect(notes, isNotEmpty);
          expect(notes.every((n) => n.start >= 0), isTrue);
          expect(notes.every((n) => n.start < Song.beats), isTrue);
        }
      }
    });

    test('suenan las notas de «Martinillo»', () {
      final sound = samples(
        Synth().render(Song.brother, [Instrument.flute], beat: .5),
      );
      // Do, re, mi, do, en la octava de la flauta.
      const scale = {'do': 523.25, 're': 587.33, 'mi': 659.26, 'fa': 698.46};
      final tune = [
        for (var i = 0; i < 4; i++)
          scale.entries
              .map(
                (e) =>
                    (amount(sound, e.value, i * .5 + .1, i * .5 + .4), e.key),
              )
              .reduce((a, b) => a.$1 > b.$1 ? a : b)
              .$2,
      ];
      expect(tune, ['do', 're', 'mi', 'do']);
    });

    test('nunca satura, y empieza y acaba en silencio', () {
      for (final beat in [.34, .7]) {
        final sound = samples(
          Synth().render(Song.joy, Instrument.values, beat: beat),
        );
        expect(sound.map((x) => x.abs()).reduce(max), lessThan(.6));
        expect(sound.take(40).every((x) => x.abs() < .02), isTrue);
        expect(sound.reversed.take(40).every((x) => x.abs() < .02), isTrue);
      }
    });

    test('dura lo que toca, también si empieza a medias', () {
      final synth = Synth();
      final whole = synth.render(Song.joy, [Instrument.drum], beat: .5);
      expect(seconds(whole), closeTo(16 + Synth.tail, .01));
      final rest = synth.render(
        Song.joy,
        [Instrument.drum],
        beat: .5,
        from: 20,
      );
      expect(seconds(rest), closeTo(6 + Synth.tail, .01));
      final nobody = synth.render(Song.joy, const [], beat: .5);
      expect(samples(nobody).every((x) => x == 0), isTrue);
    });

    test('hacerla es rápido', () {
      final synth = Synth(), watch = Stopwatch()..start();
      synth.render(Song.joy, Instrument.values, beat: .68);
      expect(watch.elapsedMilliseconds, lessThan(2000));
    });
  });

  test('empieza en silencio, con ritmo, melodía y acompañamiento', () {
    final scene = open();
    expect(scene.moving, isFalse);
    expect(played, isEmpty);
    expect(scene.words, [Words.music, Words.fast, Words.slow, Words.other]);
    expect(parts(scene), Part.values.toSet());
    expect({for (final who in scene.players) who.animal}, hasLength(3));
    expect(scene.hint, Words.music);
    expect(scene.description, startsWith('La banda, en silencio. '));
  });

  test('«Música» toca una canción entera, saludan y calla sola', () {
    final scene = open();
    expect(scene.ask(Words.music), isNull);
    expect(scene.description, startsWith('Suena Martinillo. '));
    var time = 0.0, at = 0.0;
    while (scene.playing) {
      scene.step(1 / 60);
      time += 1 / 60;
      if (scene.playing) expect(scene.at, greaterThanOrEqualTo(at));
      at = scene.at;
    }
    expect(time, closeTo(16, .1));
    expect(run(scene, 1), greaterThan(.9));
    run(scene);
    expect(scene.moving, isFalse);
    expect(played, hasLength(1));
    expect(scene.hint, Words.other);
    // La siguiente vez, la otra canción.
    scene.ask(Words.music);
    expect(scene.description, startsWith('Suena Himno a la alegría. '));
  });

  test('no se mueve hasta que suena', () {
    final scene = open(wait: true);
    scene.ask(Words.music);
    run(scene, 2);
    expect((scene.playing, scene.sounding, scene.at), (true, false, 0));
    expect(scene.ages(scene.players.first, 1), isEmpty);
    listener!(0);
    expect(scene.moving, isTrue);
    scene.step(.05);
    expect(scene.at, closeTo(.1, 1e-9));
  });

  test('el dibujo sigue al sonido si la pantalla va a tirones', () {
    final scene = open()..ask(Words.music);
    run(scene, 1);
    listener!(1.05);
    // Una diferencia pequeña no da saltos.
    expect(scene.at, closeTo(2, .1));
    listener!(3);
    expect(scene.at, 6);
    // Al acabar el sonido, acaba la canción.
    listener!(16.2);
    expect((scene.playing, scene.at), (false, 0));
  });

  test('«Rápido» y «Despacio» cambian el paso sin perder por dónde iba', () {
    final scene = open()..ask(Words.music);
    run(scene, 3.2);
    expect(scene.at.floor(), 6);
    expect(scene.hint, Words.fast);
    scene.ask(Words.fast);
    expect((scene.at, scene.tempo), (6, Tempo.fast));
    expect(seconds(played.last), closeTo(26 * .34 + Synth.tail, .01));
    expect(scene.hint, Words.slow);
    run(scene, 1);
    scene.ask(Words.slow);
    expect(scene.tempo, Tempo.slow);
    expect(scene.at, inInclusiveRange(8, 9));
    // En silencio también valen: empiezan la canción a ese paso.
    final other = open()..ask(Words.slow);
    expect((other.playing, other.tempo, other.at), (true, Tempo.slow, 0));
    expect(run(other), lessThan(25));
    // Tampoco con todo más lento.
    expect(run(open(motion: Motion.soft)..ask(Words.slow)), lessThan(25));
    // Y «Música» vuelve al paso de siempre.
    other.ask(Words.music);
    expect(other.tempo, Tempo.normal);
  });

  test('repetir «Música» sigue por donde iba', () {
    final scene = open()..ask(Words.music);
    run(scene, 4.3);
    scene.ask(Words.music);
    expect((scene.at, scene.song), (8, Song.brother));
  });

  test('«Parar» calla al momento; «Música» o tocar siguen', () {
    for (final resume in <void Function(BandActivity)>[
      (s) => s.ask(Words.music),
      (s) => s.tap(s.players[1]),
    ]) {
      hushes = 0;
      final scene = open()..ask(Words.music);
      run(scene, 5.2);
      scene.stop();
      expect(hushes, 1);
      expect(scene.moving, isFalse);
      expect((scene.sounding, scene.paused), (false, true));
      expect(scene.hint, Words.music);
      final at = scene.at;
      scene.step(1);
      expect(scene.at, at);
      resume(scene);
      expect((scene.playing, scene.at), (true, 10));
      expect(scene.players.every((who) => !who.resting), isTrue);
    }
  });

  test('si se calla desde fuera, espera donde estaba', () {
    final scene = open()..ask(Words.music);
    run(scene, 5.2);
    listener!(null);
    expect((scene.playing, scene.paused), (false, true));
    expect(scene.at, greaterThan(10));
  });

  test('«Otro» trae a un músico que hace lo mismo que quien se va', () {
    final scene = open();
    final seen = <Instrument>{for (final m in scene.players) m.instrument};
    for (var i = 0; i < 12; i++) {
      final gone = scene.players.last;
      final name = scene.ask(Words.other)!.text;
      expect(scene.leaving, gone);
      expect(scene.players.first.instrument.word.text, name);
      expect(scene.players.first.instrument, isNot(gone.instrument));
      run(scene);
      expect(scene.leaving, isNull);
      expect([for (final m in scene.players) m.place], [0, 1, 2]);
      expect(parts(scene), Part.values.toSet());
      expect({for (final m in scene.players) m.animal}, hasLength(3));
      seen.add(scene.players.first.instrument);
    }
    expect(seen, Instrument.values.toSet());
    expect(played, isEmpty);
    expect(scene.hint, Words.music);
  });

  test('«Otro» con música: calla mientras llega y luego sigue', () {
    final scene = open()..ask(Words.music);
    run(scene, 5.2);
    scene.ask(Words.other);
    expect(hushes, 1);
    run(scene, 1);
    expect((scene.playing, scene.sounding), (true, false));
    expect(played, hasLength(1));
    run(scene, 1.5);
    expect((scene.sounding, played.length), (true, 2));
    expect(scene.at, inInclusiveRange(10, 11));
    // «Parar» mientras llega: no vuelve a sonar.
    scene.ask(Words.other);
    run(scene, .5);
    scene.stop();
    scene.tap(scene.players.first);
    expect(scene.leaving, isNull);
    expect(scene.playing, isTrue);
  });

  test('en silencio, quien se toca suena un momento él solo', () {
    final scene = open();
    final who = scene.players[1];
    scene.tap(who);
    expect(said, [who.instrument.word.text]);
    expect(scene.solo, who);
    expect(
      [for (final m in scene.players) scene.active(m)],
      [false, true, false],
    );
    expect(seconds(played.single), closeTo(2 + Synth.tail, .01));
    expect(run(scene, 10), lessThan(9));
    expect((scene.solo, scene.playing, scene.at), (null, false, 0));
    expect(scene.hint, Words.music);
    // Pedir música lo deja y empieza la canción.
    scene.tap(who);
    scene.ask(Words.music);
    expect((scene.solo, scene.at, scene.song), (null, 0, Song.brother));
  });

  test('con música, quien se toca descansa o vuelve; siempre queda uno', () {
    final scene = open()..ask(Words.music);
    run(scene, 1);
    final [a, b, c] = scene.players;
    scene.tap(a);
    scene.tap(b);
    expect((a.resting, b.resting, c.resting), (true, true, false));
    expect(scene.description, contains('descansa'));
    scene.tap(c);
    expect(c.resting, isFalse);
    expect(samples(played.last).any((x) => x.abs() > .01), isTrue);
    scene.tap(a);
    expect(a.resting, isFalse);
    expect(said, hasLength(4));
  });

  test('«Ayuda» deja oír la palabra y la música sigue', () {
    final scene = open(wait: true)..ask(Words.music);
    listener!(0);
    run(scene, 2);
    scene.help();
    expect((scene.sounding, scene.playing), (false, true));
    listener!(0);
    expect(scene.sounding, isTrue);
    final quiet = open()..help();
    expect(quiet.playing, isFalse);
  });

  test('sin movimiento suena igual, y nada se mueve', () {
    final scene = open(motion: Motion.still)..ask(Words.music);
    expect((scene.sounding, scene.moving), (true, false));
    final who = scene.players.first;
    final before = scene.floating(who, 1);
    listener!(5);
    expect(scene.floating(who, 1), before);
    listener!(16.5);
    expect((scene.playing, scene.sounding), (false, false));
    expect(scene.players.every((m) => m.jump == 0), isTrue);
    scene.ask(Words.other);
    expect((scene.leaving, scene.players.first.place), (null, 0));
    scene.ask(Words.fast);
    scene.stop();
    expect(scene.sounding, isFalse);
  });

  test('en lento la música va al mismo paso', () {
    final scene = open(motion: Motion.soft)..ask(Words.music);
    run(scene, 2);
    expect(scene.at, closeTo(4, .1));
  });

  test('jugando al azar nunca se descoloca', () {
    for (var seed = 0; seed < 25; seed++) {
      final random = Random(seed), scene = open(seed: seed);
      for (var turn = 0; turn < 40; turn++) {
        switch (random.nextInt(8)) {
          case 0 || 1 || 2:
            scene.ask(scene.words[random.nextInt(4)]);
          case 3:
            scene.ask(scene.hint);
          case 4:
            scene.stop();
          case 5:
            scene.help();
          case _:
            scene.tap(scene.players[random.nextInt(3)]);
        }
        run(scene, random.nextDouble() * 9);
        expect(parts(scene), Part.values.toSet());
        expect(scene.players.any((m) => !m.resting), isTrue);
        expect(scene.at, inInclusiveRange(0, Song.beats));
        expect(scene.solo != null && scene.playing, isFalse);
        expect(scene.description, isNotEmpty);
      }
      expect(run(scene), lessThan(25));
      expect((scene.sounding, scene.leaving), (false, null));
    }
  });
}
