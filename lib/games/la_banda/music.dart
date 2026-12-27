import 'dart:math';
import 'dart:typed_data';
import '../../core/picto.dart';

/// Lo que hace cada uno en la banda. Con uno de cada, siempre suena bien.
enum Part { rhythm, melody, chords }

enum Instrument {
  drum(Words.drum, Part.rhythm),
  maracas(Words.maracas, Part.rhythm),
  tambourine(Words.tambourine, Part.rhythm),
  xylophone(Words.xylophone, Part.melody),
  flute(Words.flute, Part.melody),
  trumpet(Words.trumpet, Part.melody),
  guitar(Words.guitar, Part.chords),
  piano(Words.piano, Part.chords),
  violin(Words.violin, Part.chords);

  final Word word;
  final Part part;
  const Instrument(this.word, this.part);

  /// Suena mientras se sopla o se frota.
  bool get held => this == flute || this == trumpet || this == violin;
}

/// Una nota: cuándo empieza y cuánto dura, en pulsos, y su tono MIDI (60 es el
/// do central).
class Note {
  final double start, length;
  final int pitch;
  final double strength;
  const Note(this.start, this.length, this.pitch, [this.strength = 1]);
}

/// Canciones tradicionales, sin derechos de autor. Todas duran lo mismo.
enum Song {
  brother('Martinillo', [
    ...[(60, 1), (62, 1), (64, 1), (60, 1), (60, 1), (62, 1), (64, 1)],
    ...[(60, 1), (64, 1), (65, 1), (67, 2), (64, 1), (65, 1), (67, 2)],
    ...[(67, .5), (69, .5), (67, .5), (65, .5), (64, 1), (60, 1)],
    ...[(67, .5), (69, .5), (67, .5), (65, .5), (64, 1), (60, 1)],
    ...[(60, 1), (55, 1), (60, 2), (60, 1), (55, 1), (60, 2)],
  ], 'CCCCCCCCCCCCCCCC'),
  joy('Himno a la alegría', [
    ...[(64, 1), (64, 1), (65, 1), (67, 1), (67, 1), (65, 1), (64, 1)],
    ...[(62, 1), (60, 1), (60, 1), (62, 1), (64, 1), (64, 1.5), (62, .5)],
    ...[(62, 2), (64, 1), (64, 1), (65, 1), (67, 1), (67, 1), (65, 1)],
    ...[(64, 1), (62, 1), (60, 1), (60, 1), (62, 1), (64, 1), (62, 1.5)],
    ...[(60, .5), (60, 2)],
  ], 'CCGGCCCGCCGGCCGC');

  static const beats = 32;
  final String title;
  final List<(int, double)> melody;

  /// Acorde de cada dos pulsos: do (C) o sol (G).
  final String harmony;
  const Song(this.title, this.melody, this.harmony);

  static final _written = <(Song, Instrument), List<Note>>{};

  /// Lo que toca [instrument], por orden.
  List<Note> notes(Instrument instrument) =>
      _written[(this, instrument)] ??= _write(instrument)
        ..sort((a, b) => a.start.compareTo(b.start));

  List<Note> _write(Instrument instrument) => switch (instrument) {
    Instrument.drum => [
      for (var i = 0; i < beats; i++)
        Note(i * 1, 1, i.isEven ? 0 : 1, i.isEven ? 1 : .6),
    ],
    Instrument.maracas => [
      for (var i = 0; i < beats * 2; i++) Note(i / 2, .5, 0, i.isEven ? 1 : .5),
    ],
    Instrument.tambourine => [
      for (var i = 0; i < beats; i++) Note(i * 1, 1, 0, i.isEven ? .45 : 1),
    ],
    Instrument.xylophone || Instrument.flute => _melody(12),
    Instrument.trumpet => _melody(0),
    Instrument.guitar => [
      for (final (i, chord) in harmony.split('').indexed)
        for (final (string, pitch) in _strings[chord]!.indexed) ...[
          Note(i * 2 + string * .04, 1, pitch),
          if (string > 0) Note(i * 2 + 1 + string * .03, 1, pitch, .6),
        ],
    ],
    Instrument.piano => [
      for (final (i, chord) in harmony.split('').indexed) ...[
        Note(i * 2, 1, _keys[chord]!.first),
        for (final pitch in _keys[chord]!.skip(1))
          Note(i * 2 + 1, 1, pitch, .55),
      ],
    ],
    Instrument.violin => [
      for (final (i, chord) in harmony.split('').indexed)
        Note(i * 2, 2, _bow[chord]![i % 2]),
    ],
  };

  static const _strings = {
    'C': [48, 52, 55, 60],
    'G': [43, 50, 55, 59],
  };
  static const _keys = {
    'C': [48, 55, 60, 64],
    'G': [43, 55, 59, 62],
  };
  static const _bow = {
    'C': [64, 67],
    'G': [62, 65],
  };

  List<Note> _melody(int up) {
    var start = 0.0;
    return [
      for (final (pitch, length) in melody)
        Note((start += length) - length, length, pitch + up),
    ];
  }
}

/// Hace la música, nota a nota: así el ritmo es exacto y no hay archivos.
///
/// Todo empieza y acaba suave, y queda siempre por debajo de la voz.
class Synth {
  static const rate = 22050;

  /// Lo que tarda en apagarse la última nota, en segundos.
  static const tail = .9;

  /// Cada nota se hace una vez. Luego solo se suma donde toca.
  final Map<(Instrument, int, double), Float32List> _made = {};

  /// [who] tocando [song] del pulso [from] al [to]. Cada pulso dura [beat]
  /// segundos. Devuelve un archivo WAV.
  Uint8List render(
    Song song,
    Iterable<Instrument> who, {
    required double beat,
    int from = 0,
    int to = Song.beats,
  }) {
    final out = Float32List((((to - from) * beat + tail) * rate).ceil());
    for (final instrument in who) {
      for (final note in song.notes(instrument)) {
        if (note.start < from || note.start >= to) continue;
        final at = ((note.start - from) * beat * rate).round();
        // Lo que se pulsa o se golpea suena igual dure lo que dure.
        final seconds = instrument.held ? note.length * beat : 0.0;
        final sound = _made[(instrument, note.pitch, seconds)] ??= _make(
          instrument,
          note.pitch,
          seconds,
        );
        final end = min(sound.length, out.length - at), loud = note.strength;
        for (var i = 0; i < end; i++) {
          out[at + i] += loud * sound[i];
        }
      }
    }
    return _wav(out);
  }

  static Float32List _make(Instrument instrument, int pitch, double seconds) {
    final hz = 440 * pow(2, (pitch - 69) / 12).toDouble();
    return switch (instrument) {
      Instrument.drum => _drum(pitch == 0 ? 260 : 360),
      Instrument.maracas => _shake(.42, .1, ring: 0),
      Instrument.tambourine => _shake(.2, .24, ring: 1),
      Instrument.xylophone => _tone(const [1], hz, 1, .24, fade: 5, top: .25),
      Instrument.flute => _tone(
        const [1, .18, .06],
        hz,
        seconds,
        .12,
        attack: .05,
        release: .07,
        vibrato: .004,
      ),
      Instrument.trumpet => _tone(
        const [1, .75, .5, .3, .16, .08],
        hz,
        seconds,
        .085,
        attack: .035,
        release: .06,
        vibrato: .002,
      ),
      Instrument.guitar => _pluck(hz, .4),
      Instrument.piano => _tone(
        const [1, .5, .25, .12, .06],
        hz,
        1.3,
        .26,
        fade: 3,
      ),
      Instrument.violin => _tone(
        const [1, .55, .4, .25, .18, .1, .07],
        hz,
        seconds,
        .07,
        attack: .12,
        release: .12,
        vibrato: .005,
      ),
    };
  }

  /// Rellena un sonido de [seconds] que arranca en [attack] y se cierra en
  /// [release]. Con [fade], además se apaga solo.
  static Float32List _shape(
    double seconds,
    double gain,
    double Function(double t) wave, {
    double attack = .005,
    double release = .05,
    double fade = 0,
  }) {
    final out = Float32List((seconds * rate).round());
    final step = exp(-fade / rate);
    var level = gain;
    for (var i = 0; i < out.length; i++) {
      final t = i / rate;
      final edge = min(1.0, min(t / attack, (seconds - t) / release));
      out[i] = level * edge * wave(t);
      level *= step;
    }
    return out;
  }

  /// Sonido con armónicos. Con [top], una nota aguda y breve al golpear.
  static Float32List _tone(
    List<double> harmonics,
    double hz,
    double seconds,
    double gain, {
    double attack = .005,
    double release = .05,
    double fade = 0,
    double vibrato = 0,
    double top = 0,
  }) {
    var turn = 0.0;
    return _shape(
      seconds,
      gain,
      (t) {
        turn += 2 * pi * hz / rate;
        // Tiembla un poco, como quien sopla o frota.
        final place = vibrato == 0
            ? turn
            : turn + vibrato * hz / 5 * min(1, t * 3) * sin(t * 2 * pi * 5);
        var sum = 0.0;
        for (var n = 0; n < harmonics.length; n++) {
          sum += harmonics[n] * sin(place * (n + 1));
        }
        return top == 0 ? sum : sum + top * exp(-t * 11) * sin(place * 4);
      },
      attack: attack,
      release: release,
      fade: fade,
    );
  }

  /// Tambor blando: el tono baja un poco y se apaga enseguida.
  static Float32List _drum(double hz) {
    var turn = 0.0;
    return _shape(.4, .4, (t) {
      turn += 2 * pi * hz * (.7 + .3 * exp(-t * 28)) / rate;
      return sin(turn) + .4 * sin(turn * 1.6);
    }, fade: 12);
  }

  /// Semillas (maracas) o, con [ring], sonajas (pandereta).
  static Float32List _shake(double gain, double seconds, {required int ring}) {
    final noise = Random(3);
    var last = 0.0, before = 0.0;
    return _shape(
      seconds,
      gain,
      (t) {
        final now = noise.nextDouble() * 2 - 1;
        // Quita los graves: queda un siseo.
        final hiss = (now - 2 * last + before) / 2;
        before = last;
        last = now;
        if (ring == 0) return hiss * .8;
        return hiss * .8 +
            .5 * sin(t * 2 * pi * 5210) +
            .35 * sin(t * 2 * pi * 7350);
      },
      attack: .012,
      fade: 4.5 / seconds,
    );
  }

  /// Cuerda pulsada, con el método de Karplus y Strong.
  static Float32List _pluck(double hz, double gain) {
    final wait = rate / hz - .5, whole = wait.floor(), part = wait - whole;
    final random = Random(whole);
    final string = Float32List(whole + 3 + (1.4 * rate).round());
    var soft = 0.0, i = 0;
    for (; i < whole + 3; i++) {
      soft += (random.nextDouble() * 2 - 1 - soft) * .45;
      string[i] = soft;
    }
    return _shape(
      1.4,
      gain,
      (_) {
        final now =
            .996 *
            (string[i - whole] * (1 - part) +
                string[i - whole - 1] +
                string[i - whole - 2] * part) /
            2;
        return string[i++] = now;
      },
      attack: .004,
      fade: 1.5,
    );
  }

  static Uint8List _wav(Float32List sound) {
    final bytes = ByteData(44 + sound.length * 2);
    void text(int at, String value) {
      for (var i = 0; i < value.length; i++) {
        bytes.setUint8(at + i, value.codeUnitAt(i));
      }
    }

    text(0, 'RIFF');
    bytes.setUint32(4, 36 + sound.length * 2, Endian.little);
    text(8, 'WAVEfmt ');
    bytes
      ..setUint32(16, 16, Endian.little)
      ..setUint16(20, 1, Endian.little)
      ..setUint16(22, 1, Endian.little)
      ..setUint32(24, rate, Endian.little)
      ..setUint32(28, rate * 2, Endian.little)
      ..setUint16(32, 2, Endian.little)
      ..setUint16(34, 16, Endian.little);
    text(36, 'data');
    bytes.setUint32(40, sound.length * 2, Endian.little);
    for (var i = 0; i < sound.length; i++) {
      final edge = min(1.0, min(i / 5000, (sound.length - 1 - i) / 4000));
      // Si coinciden muchas notas, se aplasta en vez de saturar.
      final x = sound[i] * edge, level = .62 * x / (1 + x.abs() * .7);
      bytes.setInt16(44 + i * 2, (level * 32767).round(), Endian.little);
    }
    return bytes.buffer.asUint8List();
  }
}
