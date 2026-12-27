import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../core/settings.dart';
import '../a_dormir/sleeper.dart' show Face;
import '../animals.dart';
import '../cells.dart';
import '../parts.dart';
import 'band.dart';
import 'music.dart';

/// Dónde va cada instrumento, en partes del animal que lo toca.
class _Hold {
  /// Lado de su imagen y su centro. En los de soplar, el centro sale de la
  /// boca y de [lip], la boquilla en la imagen, de 0 a 1.
  final double side;
  final Offset spot;
  final Offset? lip;
  final bool flip;

  /// Cuánto gira y cuánto bota al sonar.
  final double turn, hop;

  /// Cuánto se echa atrás el animal para que quepa lo que lleva delante.
  final double back;
  const _Hold(
    this.side, {
    this.spot = Offset.zero,
    this.lip,
    this.flip = false,
    this.turn = 0,
    this.hop = 0,
    this.back = .55,
  });

  static const of = {
    Instrument.drum: _Hold(.5, spot: Offset(.9, .68), hop: .05),
    Instrument.maracas: _Hold(.44, spot: Offset(.96, .62), turn: .3),
    Instrument.tambourine: _Hold(.42, spot: Offset(.96, .64), turn: .3),
    Instrument.xylophone: _Hold(.52, spot: Offset(.92, .68), hop: .03),
    Instrument.flute: _Hold(.42, lip: Offset(.09, .08), turn: -.08, back: .7),
    Instrument.trumpet: _Hold(
      .44,
      lip: Offset(.03, .8),
      flip: true,
      turn: -.08,
      back: .7,
    ),
    Instrument.guitar: _Hold(.56, spot: Offset(.98, .6), flip: true, turn: .08),
    Instrument.piano: _Hold(.54, spot: Offset(1.08, .61), hop: .03, back: .7),
    Instrument.violin: _Hold(.48, spot: Offset(1, .62), flip: true, turn: .14),
  };
}

const _colors = [Color(0xFFD9534A), Color(0xFF2F86C1), Color(0xFF4C9A52)];

class BandScene extends StatelessWidget {
  final BandActivity scene;
  const BandScene(this.scene, {super.key});

  @override
  Widget build(BuildContext context) => Preloaded(
    [
      for (final animal in Animal.values) symbol(animal.symbol),
      for (final instrument in Instrument.values)
        symbol(instrument.word.symbol),
    ],
    child: LayoutBuilder(
      builder: (context, box) => ListenableBuilder(
        listenable: scene,
        builder: (context, _) => _Stage(scene, box.biggest),
      ),
    ),
  );
}

class _Stage extends StatelessWidget {
  final BandActivity scene;
  final Size size;
  const _Stage(this.scene, this.size);

  /// Lo que tarda en desaparecer una nota del aire, en segundos.
  static const _life = 1.4;

  bool get _wide => size.width > size.height * 1.2;
  double get _body => _wide
      ? min(size.width * .3, size.height * .5)
      : min(size.width * .4, size.height * .38);

  /// Donde pisa quien está en [place]. El del medio se pone detrás.
  Offset _spot(double place) {
    final w = size.width, h = size.height;
    final spots = [
      Offset(-_body * .7, h * .95),
      Offset(w * (_wide ? .21 : .27), h * .95),
      Offset(w * .48, h * (_wide ? .66 : .57)),
      Offset(w * (_wide ? .785 : .7), h * .95),
      Offset(w + _body * .8, h * .95),
    ];
    final from = (place + 1).floor().clamp(0, spots.length - 2);
    return Offset.lerp(spots[from], spots[from + 1], place + 1 - from)!;
  }

  double get _calm => scene.motion == Motion.soft ? .5 : 1;

  @override
  Widget build(BuildContext context) {
    final all = [...scene.players, ?scene.leaving]
      ..sort((a, b) => _spot(a.place).dy.compareTo(_spot(b.place).dy));
    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        Positioned.fill(child: Backdrop(_wide ? _paintWide : _paintTall)),
        for (final who in all) _musician(who),
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _Air([
                for (final who in scene.players)
                  for (final age in scene.floating(who, _life)) _note(who, age),
              ], _body * .15),
            ),
          ),
        ),
        if (scene.playing || scene.paused) _progress(),
      ],
    );
  }

  Widget _musician(Musician who) {
    final body = _body, animal = who.animal, feet = _spot(who.place);
    final active = scene.active(who);
    // Cada nota da un golpe que se apaga.
    final age = scene.ages(who, 1).lastOrNull;
    final beat = active && age != null ? exp(-age * 5) * _calm : 0.0;
    final step = who.place % 1;
    final stride = sin(step * 6 * pi);
    final lift = who.jump * .13 + stride.abs() * .05;
    final breath = scene.breath * sin(scene.clock * 2.2);
    final hold = _Hold.of[who.instrument]!;
    return Positioned(
      key: ObjectKey(who),
      left: feet.dx - body * hold.back,
      top: feet.dy - body * (animal.feet + lift),
      width: body * 1.2,
      height: body,
      child: Touchable(
        label: '${animal.label} con ${who.instrument.word.text.toLowerCase()}',
        onTap: () => scene.tap(who),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 0,
              top: 0,
              width: body,
              height: body,
              child: Transform(
                alignment: Alignment(0, animal.feet * 2 - 1),
                transform: Matrix4.diagonal3Values(
                  1,
                  1 - .035 * beat + .012 * breath,
                  1,
                )..rotateZ(stride * .03 + .02 * beat),
                child: Image(
                  image: symbol(animal.symbol),
                  filterQuality: FilterQuality.medium,
                ),
              ),
            ),
            _instrument(who, hold, body, beat),
          ],
        ),
      ),
    );
  }

  Widget _instrument(Musician who, _Hold hold, double body, double beat) {
    final side = hold.side * body;
    final Offset center;
    if (hold.lip case final lip?) {
      final mouth = _mouth(who.animal) * body;
      center = mouth + (const Offset(.5, .5) - lip) * side;
    } else {
      center = hold.spot * body;
    }
    // Lo que se agita va una vez a cada lado.
    final way = hold.turn > .2 && (scene.at * 2).floor().isOdd ? -1 : 1;
    final Widget picture = Image(
      image: symbol(who.instrument.word.symbol),
      filterQuality: FilterQuality.medium,
    );
    return at(
      center - Offset(0, hold.hop * beat * body),
      side,
      Transform.rotate(
        angle: hold.turn * beat * way,
        child: Opacity(
          // Quien descansa lo deja a un lado.
          opacity: who.resting ? .28 : 1,
          child: hold.flip
              ? Transform.flip(flipX: true, child: picture)
              : picture,
        ),
      ),
    );
  }

  static Offset _mouth(Animal animal) => switch (animal) {
    Animal.bird => const Offset(.9, .235),
    Animal.turtle => const Offset(.94, .43),
    _ => Face.of[animal]!.mouth,
  };

  /// Sube desde el instrumento, moviéndose un poco, y se desvanece.
  (Offset, Color) _note(Musician who, double age) {
    final body = _body, t = age / _life;
    final from = _spot(who.place) + Offset(body * .4, -body * .66);
    return (
      from +
          Offset(
            sin(t * 5 + who.place) * body * .07,
            -t * body * .5 * (_calm + 1) / 2,
          ),
      _colors[who.instrument.part.index].withValues(
        alpha: min(1, min(t * 8, (1 - t) * 2)),
      ),
    );
  }

  /// Lo que falta para que acabe: un punto por compás.
  Widget _progress() {
    final dot = max(9.0, size.shortestSide * .026);
    const bars = Song.beats ~/ 4;
    return Positioned(
      top: size.height < 300 ? 12 : 20,
      right: _wide ? size.width * .09 : 16,
      child: IgnorePointer(
        child: Row(
          spacing: dot * .6,
          children: [
            for (var bar = 0; bar < bars; bar++)
              Container(
                width: dot,
                height: dot,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color.lerp(
                    Colors.white,
                    const Color(0xFF7A5BA6),
                    ui.clampDouble(scene.at / 4 - bar, 0, 1),
                  ),
                  border: Border.all(color: const Color(0xFF7A5BA6), width: 2),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Las notas que hay en el aire.
class _Air extends CustomPainter {
  final List<(Offset, Color)> notes;
  final double tall;
  const _Air(this.notes, this.tall);

  @override
  void paint(Canvas canvas, Size size) {
    for (final (place, color) in notes) {
      final head = place + Offset(-tall * .16, tall * .32);
      final top = place + Offset(tall * .03, -tall * .5);
      final line = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = tall * .1;
      canvas
        ..drawPath(
          Path()
            ..moveTo(top.dx, head.dy)
            ..lineTo(top.dx, top.dy)
            ..quadraticBezierTo(
              top.dx + tall * .08,
              top.dy + tall * .22,
              top.dx + tall * .3,
              top.dy + tall * .34,
            ),
          line,
        )
        ..drawOval(
          Rect.fromCenter(center: head, width: tall * .46, height: tall * .34),
          Paint()..color = color,
        );
    }
  }

  @override
  bool shouldRepaint(_Air old) => old.notes.isNotEmpty || notes.isNotEmpty;
}

void _paintWide(Canvas canvas, Size size) => _paintStage(canvas, size, .55);
void _paintTall(Canvas canvas, Size size) => _paintStage(canvas, size, .46);

/// Pared clara, telón a los lados y suelo de madera desde [floor].
void _paintStage(Canvas canvas, Size size, double floor) {
  final w = size.width, h = size.height, line = h * floor;
  canvas
    ..drawRect(Offset.zero & size, flat(0xFFE8E3F3))
    ..drawRect(Rect.fromLTRB(0, line, w, h), flat(0xFFE9C99F))
    ..drawRect(Rect.fromLTRB(0, line, w, line + h * .012), flat(0xFFC79A66));
  final board = flat(0xFFDDB887)..strokeWidth = max(1.5, h * .004);
  for (var i = 1; i < 10; i++) {
    // Las tablas se abren hacia quien mira.
    canvas.drawLine(
      Offset(w * i / 10, line + h * .012),
      Offset(w / 2 + (w * i / 10 - w / 2) * 1.5, h),
      board,
    );
  }
  final wide = min(w * .075, h * .11);
  for (final left in const [true, false]) {
    for (var fold = 0; fold < 3; fold++) {
      final x = left ? wide * fold / 3 : w - wide * (fold + 1) / 3;
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(x, 0, wide / 3, line + h * .02),
          bottomLeft: Radius.circular(wide / 6),
          bottomRight: Radius.circular(wide / 6),
        ),
        flat(fold.isEven ? 0xFFCB6B74 : 0xFFB95963),
      );
    }
  }
}
