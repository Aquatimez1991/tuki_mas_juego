import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../core/picto.dart';
import '../activity.dart';
import '../animals.dart';
import '../cells.dart';
import '../parts.dart';
import 'bus.dart';

class BusScene extends StatelessWidget {
  final BusActivity scene;
  final String Function(String) label;
  const BusScene(this.scene, this.label, {super.key});

  @override
  Widget build(BuildContext context) => Preloaded(
    [
      for (final animal in Animal.values) symbol(animal.symbol),
      for (final place in Place.values) scene.setup.picto(place.word).image,
      scene.setup.picto(Words.happy).image,
    ],
    child: LayoutBuilder(
      builder: (context, box) => ListenableBuilder(
        listenable: scene,
        builder: (context, _) => _Street(scene, label, box.biggest),
      ),
    ),
  );
}

/// El autobús no se mueve del centro: pasa la calle.
class _Street extends StatelessWidget {
  final BusActivity scene;
  final String Function(String) label;
  final Size size;
  const _Street(this.scene, this.label, this.size);

  bool get _wide => size.width > size.height * 1.2;

  /// Donde se apoyan las ruedas y donde pisan los animales, en la acera de
  /// este lado.
  double get _wheels => size.height * (_wide ? .79 : .76);
  double get _feet => size.height * .965;
  double get _body =>
      min(size.width * (_wide ? .2 : .34), size.height * (_wide ? .32 : .26));

  // ---- Medidas de arriba: las paradas para elegir

  double get _card => [
    max(48.0, min(72.0, size.shortestSide * .15)),
    size.width * .2,
    size.height * .2,
  ].reduce(min);

  /// En vertical van debajo de la palabra que se acaba de pedir.
  Rect get _stops {
    final gap = _card * .12, width = _card * 4 + gap * 3;
    final edge = min(12.0, size.height * .03);
    return Rect.fromLTWH(
      _wide ? size.width - width - edge : (size.width - width) / 2,
      _wide || size.height < 300 ? edge : 66,
      width,
      _card,
    );
  }

  Rect get _bus {
    final room = _wheels - _stops.bottom - size.height * .06;
    final length = min(size.width * (_wide ? .6 : .92), room / _Bus.height);
    return Rect.fromLTWH(
      (size.width - length) / 2,
      _wheels - length * _Bus.height,
      length,
      length * _Bus.height,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bus = _bus, heading = scene.heading;
    final talking = scene.talking;
    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.hardEdge,
      children: [
        IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(painter: _RoadPainter(scene.distance, _wheels)),
          ),
        ),
        _vehicle(bus),
        ..._stop(scene.here, -scene.trip * BusActivity.leg),
        if (heading != null)
          ..._stop(heading, (1 - scene.trip) * BusActivity.leg),
        for (final rider in [...scene.riders, ?scene.leaving])
          if (rider.inside < .5) _walker(rider, 0),
        if (talking != null) _bubble(talking, bus),
        for (final place in Place.values) _choice(place),
      ],
    );
  }

  // ---- Autobús

  Widget _vehicle(Rect bus) {
    final long = bus.width;
    final rolling = scene.heading != null && scene.moving;
    final bob =
        scene.bob * long * .03 +
        (rolling ? sin(scene.clock * 8) * long * .003 : 0);
    return Positioned.fromRect(
      rect: bus.translate(0, -bob),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Touchable(
              label: scene.setup.picto(Words.bus).text,
              onTap: scene.shake,
              child: CustomPaint(
                painter: _Bus(
                  turn: scene.distance * size.width / (long * _Bus.wheel),
                  open: scene.door,
                ),
              ),
            ),
          ),
          for (final rider in [...scene.riders, ?scene.leaving])
            if (rider.inside >= .5) _passenger(rider, long),
        ],
      ),
    );
  }

  /// Asoma la cabeza por su ventana.
  Widget _passenger(Rider rider, double long) {
    final window = _Bus.window(rider.seat), animal = rider.animal;
    final side = window.width * long, picture = side * 2;
    final sunk = 1 - ease(rider.inside * 2 - 1);
    final sway = scene.breath * sin(scene.clock * 2 + rider.seat * 1.7);
    return Positioned(
      key: ObjectKey(rider),
      left: window.left * long,
      top: window.top * long,
      width: side,
      height: side,
      child: Touchable(
        label: animal.label,
        onTap: () => scene.greet(rider),
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(_Bus.corner * long),
            border: Border.all(width: _Bus.line * long),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(_Bus.corner * long),
            child: Stack(
              children: [
                Positioned(
                  left: side * .62 - animal.head.dx * picture,
                  top:
                      side * (.2 + sunk * .9 - rider.jump * .14 + sway * .012) -
                      animal.head.dy * picture,
                  width: picture,
                  height: picture,
                  child: Image(
                    image: symbol(animal.symbol),
                    filterQuality: FilterQuality.medium,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---- Paradas

  /// Cartel de la parada y quien espera en ella. [away] es lo que le falta
  /// para llegar, en anchos de la escena.
  List<Widget> _stop(Place place, double away) {
    if (away.abs() >= 1.1) return const [];
    final shift = away * size.width;
    final side = _body * (_wide ? .92 : .8);
    final top = _feet - side * 1.32 - scene.bounce * side * .08;
    final picto = scene.setup.picto(place.word);
    return [
      Positioned(
        left: size.width - side * 1.08 + shift,
        top: top,
        width: side,
        height: _feet - top,
        child: Touchable(
          label: picto.text,
          onTap: () => scene.look(place),
          child: Column(
            children: [
              Expanded(
                child: CellFrame(
                  child: Padding(
                    padding: EdgeInsets.all(side * .05),
                    child: Column(
                      children: [
                        Expanded(child: Center(child: Food(picto))),
                        SizedBox(
                          height: side * .17,
                          child: CellName(label(picto.text), size: side * .14),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Container(
                width: side * .08,
                height: side * .12,
                color: const Color(0xFF7C8A8B),
              ),
            ],
          ),
        ),
      ),
      if (scene.waiting[place] case final rider?) _walker(rider, shift),
    ];
  }

  /// Dónde está en la acera quien anda por ella.
  double _spot(double way) {
    final bus = _bus;
    final wait = _body * .52, door = bus.left + _Bus.door.center.dx * bus.width;
    return way < 0
        ? ui.lerpDouble(-_body * .6, wait, way + 1)!
        : way < 1
        ? ui.lerpDouble(wait, door, way)!
        : ui.lerpDouble(door, size.width + _body * .6, way - 1)!;
  }

  /// Camina a saltitos, un número entero entre sitio y sitio. Al subir se
  /// aleja hacia dentro del autobús.
  Widget _walker(Rider rider, double shift) {
    final body = _body, animal = rider.animal;
    final step = rider.way % 1;
    final stride = sin(step * 7 * pi);
    final lift = step == 0 ? rider.jump * .13 : stride.abs() * .06;
    final climb = ease(rider.inside * 2);
    final floor = _bus.top + _Bus.door.bottom * _bus.width;
    final breath = scene.breath * sin(scene.clock * 2.2);
    return Positioned(
      key: ObjectKey(rider),
      left: _spot(rider.way) + shift - body / 2,
      top: ui.lerpDouble(_feet, floor, climb)! - body * (animal.feet + lift),
      width: body,
      height: body,
      child: Opacity(
        opacity: (2.4 * (1 - climb)).clamp(0, 1),
        child: Transform(
          alignment: Alignment(0, animal.feet * 2 - 1),
          transform: Matrix4.diagonal3Values(
            1 - .5 * climb,
            1 - .5 * climb + .014 * breath,
            1,
          )..rotateZ(stride * .035),
          child: Touchable(
            label: animal.label,
            onTap: () => scene.greet(rider),
            child: Image(
              image: symbol(animal.symbol),
              filterQuality: FilterQuality.medium,
            ),
          ),
        ),
      ),
    );
  }

  // ---- Lo que quieren y adónde ir

  Widget _bubble(Rider rider, Rect bus) {
    final animal = rider.animal, stops = _stops;
    final aboard = rider.inside == 1;
    final Offset head;
    final double side, middle, top;
    if (aboard) {
      final window = _Bus.window(rider.seat);
      head =
          bus.topLeft +
          (window.topLeft + Offset(.62, .17) * window.width) * bus.width;
      // En horizontal cabe al lado de las paradas; en vertical, debajo.
      top = _wide ? 8 : stops.bottom + 4;
      side = min(window.width * bus.width * 1.15, (head.dy - top) * .9);
      final end = _wide ? stops.left - 6 : size.width;
      middle = min(head.dx - side * .1, end - side / 2);
    } else {
      final x = _spot(rider.way);
      head =
          Offset(x - _body / 2, _feet - animal.feet * _body) +
          animal.head * _body;
      side = _body * .62;
      middle = x;
      top = 0;
    }
    final center = Offset(
      max(middle, side * .54),
      max(top + side / 2, head.dy - side * .74),
    );
    final what = scene.setup.picto(scene.says(rider));
    final breath = scene.breath * sin(scene.clock * 1.7);
    return at(
      center,
      side,
      Transform.scale(
        scale: 1 + .1 * scene.nudge + .012 * breath,
        child: Touchable(
          label: scene.arrived(rider)
              ? 'Está contento'
              : 'Quiere ir a ${what.text}',
          onTap: () => scene.point(rider),
          child: CustomPaint(
            painter: BubblePainter(head - center + Offset(side / 2, side / 2)),
            child: Padding(
              padding: EdgeInsets.all(side * .1),
              child: Food(what),
            ),
          ),
        ),
      ),
    );
  }

  Widget _choice(Place place) {
    final stops = _stops, picto = scene.setup.picto(place.word);
    final now = (scene.heading ?? scene.here) == place;
    return Positioned(
      key: ValueKey(place),
      left: stops.left + place.index * _card * 1.12,
      top: stops.top,
      width: _card,
      height: _card,
      child: Touchable(
        label: now ? '${picto.text}, aquí' : 'Ir a ${picto.text}',
        onTap: () => scene.choose(place),
        child: CellFrame(
          marked: now,
          child: Padding(
            padding: EdgeInsets.all(_card * .09),
            child: Food(picto),
          ),
        ),
      ),
    );
  }
}

/// Con los colores y las líneas del símbolo «Autobús», pero con ventanas
/// grandes para ver quién va. Todas las medidas son partes de su largo.
class _Bus extends CustomPainter {
  static const height = .54, wheel = .068, corner = .022, line = .011;
  static const door = Rect.fromLTRB(.69, .065, .815, .445);
  static Rect window(int seat) =>
      Rect.fromLTWH(.035 + .215 * seat, .065, .2, .2);

  /// Giro de las ruedas y cuánto está abierta la puerta, de 0 a 1.
  final double turn, open;
  const _Bus({required this.turn, required this.open});

  @override
  void paint(Canvas canvas, Size size) {
    // Cada medida se agranda antes de dibujar. Con canvas.scale, Android traza
    // las curvas como si fueran diminutas y salen con esquinas.
    final long = size.width;
    Offset spot(double x, double y) => Offset(x, y) * long;
    Rect area(Rect part) => part.topLeft * long & part.size * long;
    Path shape(Path part) =>
        part.transform(Matrix4.diagonal3Values(long, long, 1).storage);
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = line * long
      ..strokeJoin = StrokeJoin.round;
    final glass = flat(0xFFE3F3F8);
    final body = shape(
      Path()
        ..moveTo(.05, .015)
        ..lineTo(.86, .015)
        ..quadraticBezierTo(.94, .015, .955, .09)
        ..lineTo(.988, .3)
        ..quadraticBezierTo(.992, .32, .992, .35)
        ..lineTo(.992, .45)
        ..quadraticBezierTo(.992, .475, .965, .475)
        ..lineTo(.035, .475)
        ..quadraticBezierTo(.01, .475, .01, .45)
        ..lineTo(.01, .055)
        ..quadraticBezierTo(.01, .015, .05, .015)
        ..close(),
    );
    canvas
      ..drawPath(body, flat(0xFFB4D236))
      ..save()
      ..clipPath(body)
      ..drawRect(area(const Rect.fromLTRB(0, .395, 1, .5)), flat(0xFFFFDB2E))
      ..drawLine(spot(0, .395), spot(1, .395), edge)
      ..restore()
      ..drawPath(body, edge);

    for (var seat = 0; seat < BusActivity.seats; seat++) {
      final frame = RRect.fromRectAndRadius(
        area(window(seat)),
        Radius.circular(corner * long),
      );
      canvas
        ..drawRRect(frame, glass)
        ..drawRRect(frame.deflate(line * long / 2), edge);
    }
    final front = shape(
      Path()
        ..moveTo(.838, .065)
        ..lineTo(.9, .065)
        ..quadraticBezierTo(.92, .065, .925, .09)
        ..lineTo(.952, .265)
        ..lineTo(.838, .265)
        ..close(),
    );
    canvas
      ..drawPath(front, glass)
      ..drawPath(front, edge)
      ..drawCircle(spot(.952, .345), .017 * long, flat(0xFFFFF6C9))
      ..drawCircle(spot(.952, .345), .017 * long, edge);

    // Las dos hojas se recogen a los lados.
    canvas.drawRect(area(door), flat(0xFF6E7F86));
    final leaf = door.width / 2 * (1 - .8 * open);
    for (final hinge in [door.left, door.right - leaf]) {
      final panel = area(Rect.fromLTWH(hinge, door.top, leaf, door.height));
      canvas
        ..drawRect(panel, glass)
        ..drawRect(panel, edge);
    }
    canvas.drawRect(area(door), edge);

    for (final x in const [.17, .585]) {
      canvas
        ..save()
        ..translate(x * long, (height - wheel) * long)
        ..rotate(turn)
        ..drawCircle(Offset.zero, wheel * long, flat(0xFF000000))
        ..drawCircle(Offset.zero, wheel * .62 * long, flat(0xFFC4CBCC));
      for (var i = 0; i < 5; i++) {
        canvas
          ..drawCircle(spot(0, -wheel * .36), .006 * long, flat(0xFF000000))
          ..rotate(pi * 2 / 5);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Bus old) => old.turn != turn || old.open != open;
}

/// Lomas, árboles y calle. Lo lejano pasa más despacio.
class _RoadPainter extends CustomPainter {
  final double distance, wheels;
  const _RoadPainter(this.distance, this.wheels);

  /// Coloca algo cada [every] anchos; pasa a [speed] veces lo que la calle.
  void _repeat(
    Size size,
    double every,
    double speed,
    void Function(double x, int number) draw,
  ) {
    final from = distance * speed;
    for (
      var i = (from / every).floor() - 1;
      i * every < from + 1 + every;
      i++
    ) {
      draw((i * every - from) * size.width, i);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final far = wheels - size.height * .14, near = wheels + size.height * .06;
    final unit = size.height * .1;
    canvas.drawRect(Offset.zero & size, flat(0xFFDCEDF2));
    _repeat(size, .8, .12, (x, i) {
      canvas.drawOval(
        Rect.fromLTRB(
          x - size.width * .2,
          far - unit * (i.isEven ? 2.6 : 2),
          x + size.width * .85,
          far + unit * 2,
        ),
        flat(i.isEven ? 0xFFCBE5C9 : 0xFFBFDDBC),
      );
    });
    canvas.drawRect(
      Rect.fromLTRB(0, far - unit * .5, size.width, size.height),
      flat(0xFFDCECC9),
    );
    final tree = min(size.width * .17, size.height * .2);
    _repeat(size, .55, .5, (x, i) {
      final tall = tree * (i % 3 == 0 ? 1.25 : 1);
      final foot = Offset(x + size.width * .1 * (i % 3), far - unit * .22);
      canvas
        ..drawRect(
          Rect.fromCenter(
            center: foot - Offset(0, tall * .25),
            width: tall * .12,
            height: tall * .5,
          ),
          flat(0xFFB99872),
        )
        ..drawOval(
          Rect.fromCenter(
            center: foot - Offset(0, tall * .8),
            width: tall * .78,
            height: tall * .9,
          ),
          flat(i.isEven ? 0xFFA9CFA3 : 0xFF9CC79B),
        );
    });
    canvas
      ..drawRect(Rect.fromLTRB(0, far, size.width, near), flat(0xFFB9C0C1))
      ..drawRect(
        Rect.fromLTRB(0, far, size.width, far + unit * .1),
        flat(0xFFE4E2D8),
      );
    _repeat(size, .3, 1, (x, _) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            x,
            (far + near) / 2 - unit * .06,
            size.width * .13,
            unit * .12,
          ),
          Radius.circular(unit * .06),
        ),
        flat(0xFFF1F2EE),
      );
    });
    canvas
      ..drawRect(
        Rect.fromLTRB(0, near, size.width, size.height),
        flat(0xFFEDE6D6),
      )
      ..drawRect(
        Rect.fromLTRB(0, near, size.width, near + unit * .16),
        flat(0xFFD3CBB8),
      );
    final joint = flat(0xFFDDD5C3)..strokeWidth = max(2, unit * .05);
    _repeat(size, .25, 1, (x, _) {
      canvas.drawLine(
        Offset(x, near + unit * .16),
        Offset(x - unit * .5, size.height),
        joint,
      );
    });
  }

  @override
  bool shouldRepaint(_RoadPainter old) =>
      old.distance != distance || old.wheels != wheels;
}
