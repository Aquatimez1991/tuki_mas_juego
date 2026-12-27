import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../app/picto_button.dart';
import '../../core/picto.dart';
import '../activity.dart';
import '../animals.dart';
import '../cells.dart';
import '../parts.dart';
import 'rocket.dart';

/// Cabeza de cada animal en su imagen, de 0 a 1: centro y radio del casco.
const _heads = {
  Animal.dog: (Offset(.85, .27), .17),
  Animal.cat: (Offset(.87, .45), .16),
  Animal.bird: (Offset(.8, .24), .15),
  Animal.rabbit: (Offset(.79, .43), .18),
  Animal.cow: (Offset(.86, .34), .17),
  Animal.pig: (Offset(.85, .43), .18),
  Animal.lion: (Offset(.84, .28), .2),
  Animal.elephant: (Offset(.82, .33), .22),
  Animal.monkey: (Offset(.79, .27), .17),
  Animal.turtle: (Offset(.85, .37), .15),
};

/// Cielo de cada sitio y cuánto se ven allí las estrellas, de 0 a 1.
const _skies = {
  World.earth: (Color(0xFFDCEDF2), 0.0),
  World.moon: (Color(0xFF6E7BB0), .9),
  World.mars: (Color(0xFFF5DCC6), 0.0),
  World.saturn: (Color(0xFFB9BCE3), .6),
};
const _space = Color(0xFF5B679F);

class RocketScene extends StatelessWidget {
  final RocketActivity scene;
  const RocketScene(this.scene, {super.key});

  @override
  Widget build(BuildContext context) => Preloaded(
    [
      for (final animal in Animal.values) symbol(animal.symbol),
      for (final word in [
        for (final world in World.values) world.word,
        ...[Words.one, Words.two, Words.three],
      ])
        scene.setup.picto(word).image,
    ],
    child: LayoutBuilder(
      builder: (context, box) => ListenableBuilder(
        listenable: scene,
        builder: (context, _) => _Space(scene, box.biggest),
      ),
    ),
  );
}

/// El cohete casi no se mueve: lo que baja y sube es el suelo.
class _Space extends StatelessWidget {
  final RocketActivity scene;
  final Size size;
  const _Space(this.scene, this.size);

  bool get _wide => size.width > size.height * 1.2;

  /// Donde se apoya el cohete y donde pisan los animales, algo más cerca.
  double get _base => size.height * .9;
  double get _feet => size.height * .955;
  double get _tall => min(size.height * .8, size.width * (_wide ? .7 : .86));
  double get _body => min(size.width * .28, size.height * (_wide ? .32 : .25));

  /// Altura del vuelo, de 0 a 1: despega y aterriza sin golpes.
  double get _high => (1 - cos(scene.trip * pi * 2)) / 2;

  /// Humo que queda en el suelo al despegar y al aterrizar, de 0 a 1.
  double get _smoke {
    final near = min(scene.trip, 1 - scene.trip);
    return min(near / .05, (.2 - near) / .1).clamp(0, 1);
  }

  /// Cuánto se ha ido el suelo, en altos de la escena.
  double get _drop => _high;

  @override
  Widget build(BuildContext context) {
    final lift = ease(_high * 5) * (_base - _tall) * .8;
    final bob = scene.bob * _tall * .03;
    final tilt = scene.flying ? sin(scene.clock * 1.6) * .02 * _high : 0.0;
    final world = scene.trip < .5 ? scene.here : scene.heading!;
    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.hardEdge,
      children: [
        IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _Sky(
                world: world,
                high: _high,
                landing: scene.trip > .5,
              ),
            ),
          ),
        ),
        if (_drop < .7)
          Positioned(
            left: 0,
            top: _drop * size.height,
            width: size.width,
            height: size.height,
            child: Backdrop(_grounds[world]!),
          ),
        if (_smoke > 0)
          Positioned(
            left: size.width / 2 - _tall / 2,
            top: _base + _drop * size.height - _tall * .14,
            width: _tall,
            height: _tall * .2,
            child: IgnorePointer(
              child: CustomPaint(painter: _Cloud(_smoke, scene.clock)),
            ),
          ),
        Positioned(
          left: size.width / 2 - _tall * _Rocket.half,
          top: _base - _tall - lift - bob,
          width: _tall * _Rocket.half * 2,
          height: _tall,
          child: Transform.rotate(angle: tilt, child: _ship()),
        ),
        for (final who in [scene.guest, ?scene.leaving])
          if (who.inside < .5) _walker(who),
        if (scene.view > 0) _viewer(),
        if (scene.count case final number?) _number(number),
      ],
    );
  }

  // ---- Cohete

  Widget _ship() {
    final window = _Rocket.window, side = window.width * _tall;
    // Más grandes que el dibujo si la pantalla es pequeña: hay que acertar.
    Rect reach(Rect part) => Rect.fromCenter(
      center: part.center * _tall,
      width: max(48, part.width * _tall),
      height: max(48, part.height * _tall),
    );
    final aboard = [
      scene.guest,
      ?scene.leaving,
    ].where((who) => who.inside >= .5).firstOrNull;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: Touchable(
            label: scene.setup.picto(Words.rocket).text,
            onTap: scene.shake,
            child: CustomPaint(
              painter: _Rocket(
                door: scene.door,
                fire: scene.flying
                    ? min(1, scene.trip * 12) * min(1, (1 - scene.trip) * 12)
                    : 0,
                clock: scene.flying ? scene.clock : 0,
              ),
            ),
          ),
        ),
        Positioned.fromRect(
          rect: reach(_Rocket.doorway),
          child: Touchable(
            label: scene.open ? 'Cerrar la puerta' : 'Abrir la puerta',
            onTap: scene.knock,
            child: const SizedBox.expand(),
          ),
        ),
        if (aboard != null)
          Positioned.fromRect(
            key: ObjectKey(aboard),
            rect: reach(window),
            child: Touchable(
              label: aboard.animal.label,
              onTap: () => scene.greet(aboard),
              child: Center(
                child: SizedBox.square(
                  dimension: side,
                  child: _face(aboard, side),
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// Asoma la cabeza por la ventana redonda.
  Widget _face(Traveller who, double side) {
    final (head, radius) = _heads[who.animal]!;
    final picture = side * .43 / radius;
    final sunk = 1 - ease(who.inside * 2 - 1);
    final sway = scene.breath * sin(scene.clock * 2);
    return ClipOval(
      child: Stack(
        children: [
          Positioned(
            left: side / 2 - head.dx * picture,
            top:
                side * (.54 + sunk - who.jump * .12 + sway * .012) -
                head.dy * picture,
            width: picture,
            height: picture,
            child: Image(
              image: symbol(who.animal.symbol),
              filterQuality: FilterQuality.medium,
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(width: _Rocket.line * _tall),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---- Por el suelo

  double _spot(double way) {
    final middle = size.width / 2;
    final wait = min(
      middle - _tall * .13 - _body * .5,
      max(_body * .54, middle - _tall * _Rocket.half - _body * .42),
    );
    final edge = _body * .6;
    return switch (way) {
      < 0 => ui.lerpDouble(-edge, wait, way + 1)!,
      < 1 => ui.lerpDouble(wait, middle, way)!,
      < 2 => ui.lerpDouble(middle, size.width - wait, way - 1)!,
      _ => ui.lerpDouble(size.width - wait, size.width + edge, way - 2)!,
    };
  }

  Widget _walker(Traveller who) {
    final body = _body, animal = who.animal, away = scene.here != World.earth;
    final (head, radius) = _heads[animal]!;
    final step = who.way % 1;
    final stride = sin(step * 6 * pi);
    // Donde se pesa menos, los pasos y los saltos son más altos.
    final lift = step == 0
        ? who.jump * (away ? .4 : .13)
        : stride.abs() * (away ? .14 : .06);
    final climb = ease(who.inside * 2);
    final floor = _base - _tall * (1 - _Rocket.doorway.bottom);
    final breath = scene.breath * sin(scene.clock * 2.2);
    // Vuelve al cohete mirando hacia él.
    final back = who.way > 1 && !scene.open;
    return Positioned(
      key: ObjectKey(who),
      left: _spot(who.way) - body / 2,
      top: ui.lerpDouble(_feet, floor, climb)! - body * (animal.feet + lift),
      width: body,
      height: body,
      child: Opacity(
        opacity: (2.4 * (1 - climb)).clamp(0, 1),
        child: Transform(
          alignment: Alignment(0, animal.feet * 2 - 1),
          transform: Matrix4.diagonal3Values(
            (1 - .5 * climb) * (back ? -1 : 1),
            1 - .5 * climb + .014 * breath,
            1,
          )..rotateZ(stride * .035),
          child: Touchable(
            label: animal.label,
            onTap: () => scene.greet(who),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: Image(
                    image: symbol(animal.symbol),
                    filterQuality: FilterQuality.medium,
                  ),
                ),
                if (away)
                  at(
                    head * body,
                    radius * 2.2 * body,
                    DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0x4DD3EEF7),
                        border: Border.all(
                          color: const Color(0xFF8A999E),
                          width: max(1.5, body * .022),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---- Visor y cuenta

  double get _round => min(size.width * .3, size.height * .34);

  Widget _viewer() {
    final side = _round, seen = scene.seen!;
    Widget show(World world) {
      final picto = scene.setup.picto(world.word);
      return picto.image == null
          ? PictoImage(picto)
          : Image(
              image: picto.image!,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.medium,
              errorBuilder: (_, _, _) => PictoImage(picto),
            );
    }

    return at(
      Offset(size.width - side * .5 - 8, side * .5 + 8),
      side,
      Transform.scale(
        scale: scene.view * (1 + .06 * scene.nudge),
        child: Touchable(
          label: 'Se ve ${scene.setup.picto(seen.word).text}',
          onTap: scene.point,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: const Color(0xFFC4CBCC),
                width: side * .06,
              ),
            ),
            child: ClipOval(
              child: ColoredBox(
                color: Colors.white,
                child: Stack(
                  children: [
                    if (scene.before case final before? when scene.sweep < 1)
                      Positioned(
                        left: -scene.sweep * side,
                        width: side,
                        height: side,
                        child: show(before),
                      ),
                    Positioned(
                      left: (1 - scene.sweep) * side,
                      width: side,
                      height: side,
                      child: show(seen),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// El número que se cuenta, al otro lado del visor y debajo de la palabra.
  Widget _number(int number) {
    final side = _round * .94;
    final top = min(66.0, size.height * .22);
    final picto = scene.setup.picto(
      const [Words.one, Words.two, Words.three][number - 1],
    );
    return at(
      Offset(side * .5 + 10, top + side * .5),
      side,
      IgnorePointer(
        child: Transform.scale(
          scale: ui.lerpDouble(.8, 1, ease(scene.tick * 5))!,
          child: CellFrame(
            child: Padding(
              padding: EdgeInsets.all(side * .06),
              child: Food(picto),
            ),
          ),
        ),
      ),
    );
  }
}

/// Con los colores y las líneas del símbolo «Cohete», pero derecho, con una
/// ventana grande y una puerta. Las medidas son partes de su alto.
class _Rocket extends CustomPainter {
  static const half = .38, line = .011;
  static const window = Rect.fromLTRB(half - .128, .222, half + .128, .478);
  static const doorway = Rect.fromLTRB(half - .095, .54, half + .095, .8);

  /// Cuánto está abierta la puerta y cuánto fuego sale, de 0 a 1.
  final double door, fire, clock;
  const _Rocket({required this.door, required this.fire, required this.clock});

  @override
  void paint(Canvas canvas, Size size) {
    // Cada medida se agranda antes de dibujar: con canvas.scale, Android saca
    // las curvas con esquinas.
    final tall = size.height;
    Offset spot(double x, double y) => Offset(half + x, y) * tall;
    Path shape(Path part) => part.transform(
      (Matrix4.diagonal3Values(
        tall,
        tall,
        1,
      )..multiply(Matrix4.translationValues(half, 0, 0))).storage,
    );
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = line * tall
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    void draw(Path path, int color) => canvas
      ..drawPath(path, flat(color))
      ..drawPath(path, edge);

    if (fire > 0) {
      final long = fire * (.17 + .012 * sin(clock * 9));
      Path flame(double wide, double deep) => shape(
        Path()
          ..moveTo(-wide, .88)
          ..quadraticBezierTo(-wide * 1.1, .88 + deep * .55, 0, .88 + deep)
          ..quadraticBezierTo(wide * 1.1, .88 + deep * .55, wide, .88)
          ..close(),
      );
      canvas
        ..drawPath(flame(.11, long), flat(0xFFF6A03C))
        ..drawPath(flame(.06, long * .66), flat(0xFFFFE08A));
    }
    // Se apoya en las aletas.
    for (final side in const [-1.0, 1.0]) {
      draw(
        shape(
          Path()
            ..moveTo(.19 * side, .55)
            ..cubicTo(.29 * side, .6, .365 * side, .72, .355 * side, .995)
            ..quadraticBezierTo(.29 * side, .87, .15 * side, .85)
            ..close(),
        ),
        0xFFC91410,
      );
    }
    for (final x in const [-.09, 0.0, .09]) {
      draw(
        shape(
          Path()
            ..moveTo(x - .025, .855)
            ..lineTo(x + .025, .855)
            ..lineTo(x + .038, .9)
            ..lineTo(x - .038, .9)
            ..close(),
        ),
        0xFFB9BEC0,
      );
    }
    final body = shape(
      Path()
        ..moveTo(0, .008)
        ..cubicTo(.1, .07, .215, .25, .215, .46)
        ..cubicTo(.215, .62, .19, .74, .165, .86)
        ..lineTo(-.165, .86)
        ..cubicTo(-.19, .74, -.215, .62, -.215, .46)
        ..cubicTo(-.215, .25, -.1, .07, 0, .008)
        ..close(),
    );
    canvas
      ..drawPath(body, flat(0xFFE8251C))
      ..save()
      ..clipPath(body)
      ..drawRect(Rect.fromPoints(spot(-.2, 0), spot(.2, .13)), flat(0xFFC9CDCE))
      ..drawLine(spot(-.2, .13), spot(.2, .13), edge)
      ..drawRect(
        Rect.fromPoints(spot(-.2, .81), spot(.2, .87)),
        flat(0xFFFFFFFF),
      );
    const square = .025;
    for (var i = -8; i < 8; i++) {
      final top = .81 + (i.isEven ? 0 : square);
      canvas.drawRect(
        Rect.fromPoints(
          spot(i * square, top),
          spot((i + 1) * square, top + square),
        ),
        flat(0xFF000000),
      );
    }
    canvas
      ..drawLine(spot(-.2, .81), spot(.2, .81), edge)
      ..restore()
      ..drawPath(body, edge);

    final glass = window.width / 2 * tall, eye = window.center * tall;
    canvas
      ..drawCircle(eye, glass + .016 * tall, flat(0xFFC9CDCE))
      ..drawCircle(eye, glass + .016 * tall, edge)
      ..drawCircle(eye, glass, flat(0xFFE3F3F8))
      ..drawCircle(eye, glass - line * tall / 2, edge);

    _paintDoor(canvas, tall, edge);
  }

  /// La hoja gira hacia fuera, como en el símbolo «Abrir». La escalera baja
  /// con ella.
  void _paintDoor(Canvas canvas, double tall, Paint edge) {
    Offset spot(double x, double y) => Offset(x, y) * tall;
    final frame = Rect.fromPoints(
      doorway.topLeft * tall,
      doorway.bottomRight * tall,
    );
    canvas.drawRect(frame, flat(0xFF6E7F86));
    if (door > 0) {
      final rail = Paint()
        ..color = const Color(0xFF7C8A8B)
        ..strokeWidth = .016 * tall
        ..strokeCap = StrokeCap.round;
      final end = ui.lerpDouble(doorway.bottom, 1.03, door)!;
      for (final x in const [half - .055, half + .055]) {
        canvas.drawLine(spot(x, doorway.bottom), spot(x, end), rail);
      }
      for (var y = doorway.bottom + .045; y < end; y += .06) {
        canvas.drawLine(spot(half - .055, y), spot(half + .055, y), rail);
      }
    }
    canvas.drawRect(frame, edge);
    // De cara a nosotros, el borde libre queda más cerca y se ve más alto.
    final angle = door * pi * .8;
    final x = doorway.left + doorway.width * cos(angle);
    final near = .035 * sin(angle);
    final leaf = Path()
      ..moveTo(frame.left, frame.top)
      ..lineTo(x * tall, (doorway.top - near) * tall)
      ..lineTo(x * tall, (doorway.bottom + near) * tall)
      ..lineTo(frame.left, frame.bottom)
      ..close();
    canvas
      ..drawPath(leaf, flat(0xFF5F8AC7))
      ..drawPath(leaf, edge);
    final knob = ui.lerpDouble(doorway.left, x, .82)!;
    canvas.drawCircle(
      spot(knob, doorway.center.dy),
      .012 * tall,
      flat(0xFF000000),
    );
  }

  @override
  bool shouldRepaint(_Rocket old) =>
      old.door != door || old.fire != fire || old.clock != clock;
}

class _Cloud extends CustomPainter {
  final double amount, clock;
  const _Cloud(this.amount, this.clock);
  @override
  void paint(Canvas canvas, Size size) {
    final wide = size.width;
    var shape = Path();
    for (final (x, y, r) in const [
      (-.32, .13, .055),
      (-.2, .1, .08),
      (-.06, .085, .09),
      (.08, .095, .085),
      (.21, .1, .08),
      (.33, .13, .055),
    ]) {
      final puff = Path()
        ..addOval(
          Rect.fromCircle(
            center: Offset(.5 + x * (.6 + .4 * amount), y) * wide,
            radius:
                r * wide * (.5 + .5 * amount + .04 * sin(clock * 3 + x * 9)),
          ),
        );
      shape = Path.combine(PathOperation.union, shape, puff);
    }
    canvas
      ..drawPath(shape, Paint()..color = Color.fromRGBO(222, 224, 223, amount))
      ..drawPath(
        shape,
        Paint()
          ..color = Color.fromRGBO(0, 0, 0, amount)
          ..style = PaintingStyle.stroke
          ..strokeWidth = _Rocket.line * wide,
      );
  }

  @override
  bool shouldRepaint(_Cloud old) => old.amount != amount || old.clock != clock;
}

/// Cambia de color poco a poco: nunca oscurece de golpe.
class _Sky extends CustomPainter {
  final World world;
  final double high;
  final bool landing;
  const _Sky({required this.world, required this.high, required this.landing});

  static final _stars = () {
    final random = Random(5);
    return [
      for (var i = 0; i < 46; i++)
        (random.nextDouble(), random.nextDouble(), .5 + random.nextDouble()),
    ];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final (color, stars) = _skies[world]!;
    final far = ease(high * 1.5);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = Color.lerp(color, _space, far)!,
    );
    final seen = ui.lerpDouble(stars, 1, far)!;
    if (seen == 0) return;
    final light = Paint()..color = Color.fromRGBO(255, 250, 225, seen);
    final unit = max(1.0, size.shortestSide * .0045);
    for (final (x, y, r) in _stars) {
      canvas.drawCircle(
        Offset(x * size.width, (y + high * .9) % 1 * size.height),
        unit * r,
        light,
      );
    }
  }

  @override
  bool shouldRepaint(_Sky old) => old.world != world || old.high != high;
}

// ---- Suelos

const _grounds = {
  World.earth: _paintEarth,
  World.moon: _paintMoon,
  World.mars: _paintMars,
  World.saturn: _paintSaturn,
};

/// Suelo redondo: en los planetas se nota más.
void _paintGround(Canvas canvas, Size size, int color, double curve) {
  final top = size.height * .8, w = size.width;
  canvas.drawPath(
    Path()
      ..moveTo(0, top + curve * size.height)
      ..quadraticBezierTo(
        w / 2,
        top - curve * size.height,
        w,
        top + curve * size.height,
      )
      ..lineTo(w, size.height)
      ..lineTo(0, size.height)
      ..close(),
    flat(color),
  );
}

void _paintEarth(Canvas canvas, Size size) {
  final far = size.height * .8, unit = size.height * .1;
  for (final (x, y, color) in const [
    (-.1, 2.3, 0xFFCBE5C9),
    (.55, 1.8, 0xFFBFDDBC),
  ]) {
    canvas.drawOval(
      Rect.fromLTRB(
        size.width * x,
        far - unit * y,
        size.width * (x + .75),
        far + unit * 2,
      ),
      flat(color),
    );
  }
  _paintGround(canvas, size, 0xFFDCECC9, .01);
  // Sitio de despegue.
  final pad = Rect.fromCenter(
    center: Offset(size.width / 2, size.height * .9),
    width: min(size.width * .96, size.height * .86),
    height: size.height * .1,
  );
  canvas
    ..drawOval(pad, flat(0xFFC4CBCC))
    ..drawOval(pad.deflate(pad.height * .13), flat(0xFFD9DEDE));
}

/// Hoyos de un suelo sin hierba. [x] e [y], de 0 a 1.
void _paintCraters(
  Canvas canvas,
  Size size,
  int dark,
  List<(double x, double y, double wide)> all,
) {
  final unit = min(size.width, size.height * 1.4);
  for (final (x, y, wide) in all) {
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(x * size.width, y * size.height),
        width: wide * unit,
        height: wide * unit * .3,
      ),
      flat(dark),
    );
  }
}

void _paintMoon(Canvas canvas, Size size) {
  _paintGround(canvas, size, 0xFFF1E9C6, .045);
  _paintCraters(canvas, size, 0xFFDDD3A9, const [
    (.12, .93, .16),
    (.3, .855, .1),
    (.72, .85, .12),
    (.9, .95, .18),
    (.5, .975, .13),
  ]);
}

void _paintMars(Canvas canvas, Size size) {
  final far = size.height * .8, unit = size.height * .1;
  // Montañas de cima plana.
  for (final (x, wide, tall) in const [(.02, .3, 1.7), (.66, .36, 1.3)]) {
    canvas.drawPath(
      Path()
        ..moveTo(size.width * x, far + unit)
        ..lineTo(size.width * (x + wide * .24), far - unit * tall)
        ..lineTo(size.width * (x + wide * .7), far - unit * tall)
        ..lineTo(size.width * (x + wide), far + unit)
        ..close(),
      flat(0xFFE3B08A),
    );
  }
  _paintGround(canvas, size, 0xFFCB8250, .03);
  _paintCraters(canvas, size, 0xFFB46F40, const [
    (.1, .87, .1),
    (.28, .95, .16),
    (.68, .97, .14),
    (.88, .88, .15),
  ]);
}

void _paintSaturn(Canvas canvas, Size size) {
  // Sus anillos cruzan el cielo.
  final band = size.height * .035;
  for (final (i, color) in const [
    (0, 0xFFE9A6DD),
    (1, 0xFFD6E6F6),
    (2, 0xFFE9A6DD),
  ]) {
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width * .5, size.height * .98),
        width: size.width * 1.5 - band * 4 * i,
        height: size.height * 1.3 - band * 3.4 * i,
      ),
      flat(color)
        ..style = PaintingStyle.stroke
        ..strokeWidth = band,
    );
  }
  _paintGround(canvas, size, 0xFFA9D6EA, .05);
  for (final (y, color) in const [(.93, 0xFFC4E5F2), (1.0, 0xFF95C8E0)]) {
    canvas.drawPath(
      Path()
        ..moveTo(0, size.height * (y + .02))
        ..quadraticBezierTo(
          size.width / 2,
          size.height * (y - .07),
          size.width,
          size.height * (y + .02),
        ),
      flat(color)
        ..style = PaintingStyle.stroke
        ..strokeWidth = band * .8,
    );
  }
}
