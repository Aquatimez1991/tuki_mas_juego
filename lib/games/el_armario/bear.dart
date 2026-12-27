import 'dart:math';
import 'package:flutter/material.dart';
import '../parts.dart';
import 'wardrobe.dart';

/// El paraguas, recogido en casa y abierto en la calle.
const closedUmbrella = 37456, openUmbrella = 2500;

int pictureOf(Garment garment) =>
    garment == Garment.umbrella ? closedUmbrella : garment.word.symbol;

/// Dónde queda cada prenda sobre el osito, en partes de su alto. El osito va
/// de 0 a 1; el pompón y el paraguas sobresalen.
Rect fitOf(Garment garment) => switch (garment) {
  Garment.shirt => const Rect.fromLTWH(.296, .257, .42, .4),
  Garment.trousers => const Rect.fromLTWH(.197, .54, .6, .39),
  Garment.coat => const Rect.fromLTWH(.157, .29, .68, .5),
  Garment.scarf => const Rect.fromLTWH(.215, .2, .57, .48),
  Garment.hat => const Rect.fromLTWH(.29, -.235, .42, .42),
  Garment.glasses => const Rect.fromLTWH(.35, .06, .3, .24),
  Garment.boots => const Rect.fromLTWH(.25, .68, .5, .3),
  Garment.umbrella => const Rect.fromLTWH(.61, .57, .4, .4),
};

/// Qué prenda puesta hay en [place]; la de más afuera primero.
Garment? garmentAt(Offset place, Set<Garment> worn) {
  const areas = [
    (Garment.hat, Rect.fromLTRB(.33, -.2, .67, .13)),
    (Garment.glasses, Rect.fromLTRB(.36, .13, .64, .22)),
    (Garment.scarf, Rect.fromLTRB(.38, .3, .62, .66)),
    (Garment.umbrella, Rect.fromLTRB(.66, .6, 1, 1)),
    (Garment.coat, Rect.fromLTRB(.28, .32, .72, .77)),
    (Garment.boots, Rect.fromLTRB(.22, .76, .78, 1)),
    (Garment.shirt, Rect.fromLTRB(.33, .32, .67, .61)),
    (Garment.trousers, Rect.fromLTRB(.33, .56, .67, .92)),
  ];
  for (final (garment, area) in areas) {
    if (worn.contains(garment) && area.contains(place)) return garment;
  }
  return null;
}

/// Dónde responde el osito: él y lo que le sobresale. Alrededor se toca lo que
/// tiene detrás.
List<Rect> reachOf(Set<Garment> worn, {required bool open}) => [
  const Rect.fromLTRB(.24, 0, .76, 1),
  if (worn.contains(Garment.hat)) const Rect.fromLTRB(.33, -.2, .67, 0),
  if (worn.contains(Garment.umbrella))
    open
        ? const Rect.fromLTRB(.12, -.24, 1.1, .16)
        : const Rect.fromLTRB(.76, .6, 1, 1),
];

/// Osito de peluche de frente. La ropa son los mismos símbolos del armario.
class Bear extends StatelessWidget {
  static const apronPicture = 2366;
  final double side;
  final Set<Garment> worn;
  final Feeling? feeling;

  /// Lo abierto que está el paraguas, de 0 a 1.
  final double open;
  final double clock;

  /// Con delantal, atiende en «La tienda».
  final bool apron;
  const Bear({
    super.key,
    required this.side,
    required this.worn,
    this.feeling,
    this.open = 0,
    this.clock = 0,
    this.apron = false,
  });

  @override
  Widget build(BuildContext context) {
    Widget whole(Garment garment) => _placed(
      fitOf(garment),
      Image(image: symbol(garment.word.symbol), fit: BoxFit.fill),
    );
    bool on(Garment garment) => worn.contains(garment);
    return SizedBox.square(
      dimension: side,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (on(Garment.umbrella)) ..._umbrella(),
          Positioned.fill(
            child: CustomPaint(
              painter: _BodyPainter(barefoot: !on(Garment.boots)),
            ),
          ),
          if (on(Garment.trousers)) whole(Garment.trousers),
          if (on(Garment.boots)) ..._boots(),
          if (on(Garment.shirt)) whole(Garment.shirt),
          if (on(Garment.coat)) whole(Garment.coat),
          if (apron)
            _placed(
              const Rect.fromLTWH(.25, .27, .5, .5),
              Image(image: symbol(Bear.apronPicture)),
            ),
          if (on(Garment.scarf)) whole(Garment.scarf),
          Positioned.fill(
            child: CustomPaint(painter: _HeadPainter(feeling, clock)),
          ),
          if (on(Garment.glasses)) ..._glasses(),
          if (on(Garment.hat)) whole(Garment.hat),
        ],
      ),
    );
  }

  Widget _placed(Rect rect, Widget child) => Positioned(
    left: rect.left * side,
    top: rect.top * side,
    width: rect.width * side,
    height: rect.height * side,
    child: child,
  );

  /// Trozo [part] de un símbolo, estirado hasta llenar [rect].
  Widget _piece(int id, Rect part, Rect rect, {bool flip = false}) {
    final wide = rect.width * side / part.width;
    final tall = rect.height * side / part.height;
    return _placed(
      rect,
      Transform.flip(
        flipX: flip,
        child: ClipRect(
          child: Stack(
            children: [
              Positioned(
                left: -part.left * wide,
                top: -part.top * tall,
                width: wide,
                height: tall,
                child: Image(image: symbol(id), fit: BoxFit.fill),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Una bota en cada pie, con la punta hacia fuera.
  List<Widget> _boots() {
    const part = Rect.fromLTRB(.44, .05, .92, .79);
    const right = Rect.fromLTWH(.522, .73, .245, .235);
    return [
      _piece(
        Garment.boots.word.symbol,
        part,
        Rect.fromLTWH(1 - right.right, right.top, right.width, right.height),
        flip: true,
      ),
      _piece(Garment.boots.word.symbol, part, right),
    ];
  }

  /// El símbolo está de medio lado: de frente son dos veces su mitad.
  List<Widget> _glasses() {
    const part = Rect.fromLTRB(.03, .46, .655, .76);
    const left = Rect.fromLTWH(.355, .125, .145, .085);
    return [
      _piece(Garment.glasses.word.symbol, part, left),
      _piece(
        Garment.glasses.word.symbol,
        part,
        Rect.fromLTWH(.5, left.top, left.width, left.height),
        flip: true,
      ),
    ];
  }

  List<Widget> _umbrella() => [
    if (open < 1)
      _placed(
        fitOf(Garment.umbrella),
        Opacity(
          opacity: 1 - open,
          child: Image(image: symbol(closedUmbrella)),
        ),
      ),
    if (open > 0)
      _placed(
        const Rect.fromLTWH(.12, -.29, 1.15, 1.15),
        Transform(
          // Se abre desde la mano, algo inclinado hacia la cabeza.
          alignment: const Alignment(0, .62),
          transform: Matrix4.rotationZ(-.17)
            ..scaleByDouble(.3 + .7 * open, .7 + .3 * open, 1, 1),
          child: Opacity(
            opacity: open,
            child: Image(image: symbol(openUmbrella)),
          ),
        ),
      ),
  ];
}

const _fur = 0xFFE3C08B, _pad = 0xFF8A4B12, _snout = 0xFFF3DDB8;

abstract class _BearPainter extends CustomPainter {
  const _BearPainter();
  void draw(Canvas canvas, double side, void Function(Path, int) shape);

  @override
  void paint(Canvas canvas, Size size) {
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..strokeWidth = max(2, size.width * .0115);
    draw(canvas, size.width, (path, color) {
      canvas
        ..drawPath(path, flat(color))
        ..drawPath(path, edge);
    });
  }
}

Path _oval(double side, double x, double y, double wide, double tall) => Path()
  ..addOval(
    Rect.fromCenter(
      center: Offset(x, y) * side,
      width: wide * side,
      height: tall * side,
    ),
  );

class _BodyPainter extends _BearPainter {
  final bool barefoot;
  const _BodyPainter({required this.barefoot});

  @override
  void draw(Canvas canvas, double side, void Function(Path, int) shape) {
    Path path(List<double> p) {
      final path = Path()..moveTo(p[0] * side, p[1] * side);
      for (var i = 2; i < p.length; i += 6) {
        path.cubicTo(
          p[i] * side,
          p[i + 1] * side,
          p[i + 2] * side,
          p[i + 3] * side,
          p[i + 4] * side,
          p[i + 5] * side,
        );
      }
      return path..close();
    }

    List<double> mirror(List<double> p) => [
      for (final (i, v) in p.indexed) i.isEven ? 1 - v : v,
    ];
    // Hombro, por fuera hasta la mano y vuelta por dentro.
    const arm = [
      .415, .335, //
      .345, .36, .285, .5, .272, .63, //
      .262, .7, .34, .71, .348, .65, //
      .36, .56, .39, .49, .43, .45, //
    ];
    const leg = [
      .405, .6, //
      .375, .7, .355, .8, .35, .9, //
      .35, .93, .444, .93, .445, .9, //
      .45, .8, .462, .72, .49, .66, //
    ];
    for (final part in [leg, mirror(leg)]) {
      shape(path(part), _fur);
    }
    if (barefoot) {
      shape(_oval(side, .39, .935, .15, .07), _fur);
      shape(_oval(side, .61, .935, .15, .07), _fur);
    }
    shape(path(arm), _fur);
    shape(path(mirror(arm)), _fur);
    shape(
      path(const [
        .5, .3, //
        .6, .3, .63, .42, .632, .52, //
        .635, .64, .57, .69, .5, .69, //
        .43, .69, .365, .64, .368, .52, //
        .37, .42, .4, .3, .5, .3, //
      ]),
      _fur,
    );
    canvas.drawPath(_oval(side, .5, .53, .17, .2), flat(_snout));
  }

  @override
  bool shouldRepaint(_BodyPainter old) => old.barefoot != barefoot;
}

class _HeadPainter extends _BearPainter {
  final Feeling? feeling;
  final double clock;
  const _HeadPainter(this.feeling, this.clock);

  @override
  void draw(Canvas canvas, double side, void Function(Path, int) shape) {
    for (final x in [.372, .628]) {
      shape(_oval(side, x, .075, .1, .1), _fur);
      canvas.drawPath(_oval(side, x, .078, .05, .05), flat(_pad));
    }
    shape(_oval(side, .5, .185, .31, .285), _fur);
    canvas.drawPath(_oval(side, .5, .245, .135, .1), flat(_snout));

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = max(1.8, side * .009);
    void stroke(List<Offset> p) => canvas.drawPath(
      Path()
        ..moveTo(p[0].dx * side, p[0].dy * side)
        ..quadraticBezierTo(
          p[1].dx * side,
          p[1].dy * side,
          p[2].dx * side,
          p[2].dy * side,
        ),
      line,
    );
    final cold = feeling == Feeling.cold, hot = feeling == Feeling.hot;
    for (final sign in [-1.0, 1.0]) {
      final x = .5 + sign * .062;
      if (feeling == Feeling.fine) {
        // Ojos risueños.
        stroke([
          Offset(x - .018, .182),
          Offset(x, .155),
          Offset(x + .018, .182),
        ]);
      } else {
        canvas.drawCircle(Offset(x, .175) * side, side * .0125, Paint());
      }
      if (cold || hot) {
        stroke([
          Offset(.5 + sign * .04, .138),
          Offset(x + sign * .005, .138),
          Offset(.5 + sign * .09, .152),
        ]);
      }
    }
    canvas.drawPath(_oval(side, .5, .215, .042, .03), Paint());
    if (cold) {
      // Le castañetean los dientes.
      final path = Path()..moveTo(.462 * side, .262 * side);
      for (var i = 1; i <= 6; i++) {
        path.lineTo((.462 + .0127 * i) * side, (i.isOdd ? .252 : .264) * side);
      }
      canvas.drawPath(path, line);
    } else if (hot) {
      canvas
        ..drawPath(_oval(side, .5, .258, .045, .03), Paint())
        ..drawPath(_oval(side, .503, .268, .03, .024), flat(0xFFF08C8C));
      for (var i = 0; i < 3; i++) {
        final t = (i / 3 + clock * .35) % 1;
        paintDrop(
          canvas,
          Offset([.385, .615, .4][i] + (i - 1) * .006, .1 + .12 * t) * side,
          side * .04 * (t < .15 ? t / .15 : min(1, (1 - t) * 5)),
        );
      }
    } else {
      stroke([
        const Offset(.462, .25),
        const Offset(.5, .293),
        const Offset(.538, .25),
      ]);
    }
  }

  @override
  bool shouldRepaint(_HeadPainter old) =>
      old.feeling != feeling || feeling == Feeling.hot && old.clock != clock;
}
