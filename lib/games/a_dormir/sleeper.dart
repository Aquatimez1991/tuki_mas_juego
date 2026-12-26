import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import '../animals.dart';
import '../parts.dart';
import 'bedtime.dart';

/// Dónde están el ojo y la boca en la imagen, de 0 a 1, y de qué color es la
/// piel alrededor del ojo.
class Face {
  final Offset eye, mouth;
  final Color skin;
  const Face(this.eye, this.mouth, this.skin);

  static const of = {
    Animal.dog: Face(Offset(.866, .2365), Offset(.945, .29), Color(0xFFB57642)),
    Animal.cat: Face(Offset(.914, .4587), Offset(.94, .515), Color(0xFFC1C1C1)),
    Animal.rabbit: Face(
      Offset(.7887, .4105),
      Offset(.85, .5),
      Color(0xFFDFDFDF),
    ),
    Animal.cow: Face(Offset(.852, .325), Offset(.93, .425), Color(0xFFFFFFFF)),
    Animal.pig: Face(Offset(.8526, .4217), Offset(.93, .52), Color(0xFFF5CBD9)),
    Animal.lion: Face(Offset(.87, .277), Offset(.925, .37), Color(0xFFF1EB91)),
    Animal.elephant: Face(
      Offset(.8535, .3813),
      Offset(.86, .5),
      Color(0xFFDFDFDF),
    ),
    Animal.monkey: Face(
      Offset(.7913, .232),
      Offset(.84, .325),
      Color(0xFFF9E9BD),
    ),
  };
}

/// Un animal con lo que lleva encima: barro, agua, dientes limpios y sueño.
class SleeperPicture extends StatelessWidget {
  final Sleeper sleeper;

  /// Mueve las gotas que caen.
  final double clock;
  final double sparkle;
  const SleeperPicture(
    this.sleeper, {
    super.key,
    this.clock = 0,
    this.sparkle = 0,
  });

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: _SignsPainter(
      face: Face.of[sleeper.animal]!,
      wet: sleeper.wet,
      asleep: sleeper.asleep >= .5,
      shine: sleeper.brushed && sleeper.asleep == 0 ? .06 + .07 * sparkle : 0,
      clock: clock,
    ),
    child: _Muddy(
      mud: sleeper.mud,
      cheek: sleeper.animal.head + const Offset(-.03, .09),
      child: Image(
        image: symbol(sleeper.animal.symbol),
        filterQuality: FilterQuality.medium,
      ),
    ),
  );
}

/// Mancha de barro lo que dibuja su hijo, sin salirse de él: el fondo
/// transparente sigue transparente y las líneas negras, negras.
class _Muddy extends SingleChildRenderObjectWidget {
  final double mud;
  final Offset cheek;
  const _Muddy({required this.mud, required this.cheek, super.child});
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMuddy(mud, cheek);
  @override
  void updateRenderObject(BuildContext context, _RenderMuddy renderObject) =>
      renderObject.update(mud, cheek);
}

class _RenderMuddy extends RenderProxyBox {
  double _mud;
  Offset _cheek;
  _RenderMuddy(this._mud, this._cheek);

  void update(double mud, Offset cheek) {
    if (mud == _mud && cheek == _cheek) return;
    _mud = mud;
    _cheek = cheek;
    markNeedsPaint();
  }

  /// Centro y tamaño de cada mancha, en partes de la imagen.
  static const _spots = [
    (.44, .5, .2, .11),
    (.52, .55, .13, .1),
    (.28, .57, .11, .1),
    (.64, .46, .09, .08),
    (.56, .7, .08, .1),
    (.3, .72, .08, .07),
    (.18, .8, .1, .06),
    (.72, .78, .1, .06),
  ];

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_mud <= 0) return super.paint(context, offset);
    context.canvas.saveLayer(offset & size, Paint());
    super.paint(context, offset);
    final spots = Path();
    for (final (x, y, width, height) in [
      ..._spots,
      (_cheek.dx, _cheek.dy, .06, .05),
    ]) {
      spots.addOval(
        Rect.fromCenter(
          center: offset + Offset(x, y) * size.width,
          width: width * size.width,
          height: height * size.width,
        ),
      );
    }
    context.canvas
      ..drawPath(
        spots,
        Paint()
          ..blendMode = BlendMode.modulate
          ..color = Color.lerp(Colors.white, const Color(0xFFA5733F), _mud)!,
      )
      ..restore();
  }
}

class _SignsPainter extends CustomPainter {
  final Face face;
  final double wet, shine, clock;
  final bool asleep;
  const _SignsPainter({
    required this.face,
    required this.wet,
    required this.shine,
    required this.asleep,
    required this.clock,
  });

  static const _drops = [
    Offset(.3, .52),
    Offset(.42, .46),
    Offset(.55, .53),
    Offset(.67, .47),
    Offset(.38, .6),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.width;
    if (wet > 0) {
      for (final drop in _drops) {
        paintDrop(canvas, drop * side, side * .045 * wet);
      }
      // Las que caen al suelo.
      for (var i = 0; i < 3; i++) {
        final fall = (i / 3 + clock * .7) % 1;
        paintDrop(
          canvas,
          Offset(.34 + .16 * i, .62 + .26 * fall) * side,
          side * .036 * wet,
        );
      }
    }
    if (asleep) {
      final eye = face.eye * side;
      canvas
        ..drawCircle(eye, side * .0155, Paint()..color = face.skin)
        ..drawArc(
          Rect.fromCircle(
            center: eye - Offset(0, side * .006),
            radius: side * .0175,
          ),
          pi * .12,
          pi * .76,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = max(1.5, side * .0085),
        );
    }
    if (shine > 0) {
      paintSparkle(
        canvas,
        (face.mouth + const Offset(.035, .02)) * side,
        side * shine,
      );
    }
  }

  @override
  bool shouldRepaint(_SignsPainter old) =>
      old.wet != wet ||
      old.shine != shine ||
      old.asleep != asleep ||
      wet > 0 && old.clock != clock;
}

/// Gota con la punta hacia arriba.
void paintDrop(Canvas canvas, Offset center, double tall) {
  final shape = Path()
    ..moveTo(center.dx, center.dy - tall * .62)
    ..quadraticBezierTo(
      center.dx + tall * .62,
      center.dy + tall * .42,
      center.dx,
      center.dy + tall * .5,
    )
    ..quadraticBezierTo(
      center.dx - tall * .62,
      center.dy + tall * .42,
      center.dx,
      center.dy - tall * .62,
    )
    ..close();
  canvas
    ..drawPath(shape, flat(0xFF8FD0EA))
    ..drawPath(
      shape,
      flat(0xFF2F7FA3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(1, tall * .1),
    );
}

/// Brillo de cuatro puntas.
void paintSparkle(Canvas canvas, Offset center, double radius) {
  final shape = Path()..moveTo(center.dx, center.dy - radius);
  for (var i = 0; i < 4; i++) {
    final angle = pi / 2 * i;
    final tip = center + Offset(cos(angle), sin(angle)) * radius;
    shape.quadraticBezierTo(center.dx, center.dy, tip.dx, tip.dy);
  }
  shape
    ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - radius)
    ..close();
  canvas
    ..drawPath(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = max(3, radius * .3),
    )
    ..drawPath(shape, flat(0xFFFFE680));
}

/// Pompas redondas con brillo.
void paintBubble(Canvas canvas, Offset center, double radius) => canvas
  ..drawCircle(center, radius, flat(0xFFFFFFFF))
  ..drawCircle(
    center,
    radius,
    flat(0xFF7FB9CF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.2, radius * .14),
  )
  ..drawCircle(
    center + Offset(-radius * .3, -radius * .3),
    radius * .22,
    flat(0xFFCBE8F2),
  );
