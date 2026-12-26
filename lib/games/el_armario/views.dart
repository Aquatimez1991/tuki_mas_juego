import 'dart:math';
import 'package:flutter/material.dart';
import '../../core/picto.dart';
import '../activity.dart';
import '../cells.dart';
import '../parts.dart';
import 'bear.dart';
import 'wardrobe.dart';

const _wood = 0xFFDE9450, _inside = 0xFFF7E7D2, _edge = 0xFF8A5A2B;

/// La casa con el armario y, a su derecha, la calle. El osito va de una a otra.
class WardrobeScene extends StatelessWidget {
  final WardrobeActivity scene;
  const WardrobeScene(this.scene, {super.key});

  @override
  Widget build(BuildContext context) => Preloaded(
    [
      for (final garment in Garment.values) ...[
        symbol(garment.word.symbol),
        symbol(pictureOf(garment)),
      ],
      for (final weather in Weather.values) symbol(weather.word.symbol),
      for (final feeling in Feeling.values)
        scene.setup.picto(feeling.word).image,
    ],
    child: LayoutBuilder(
      builder: (context, box) => ListenableBuilder(
        listenable: scene,
        builder: (context, _) => _build(_Plan(box.biggest)),
      ),
    ),
  );

  Widget _build(_Plan plan) {
    final size = plan.size, room = scene.room;
    Widget place(double away, Widget child) => Positioned(
      left: away * size.width,
      top: 0,
      width: size.width,
      height: size.height,
      child: child,
    );
    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        if (room < 1) place(-room, _Home(scene, plan)),
        if (room > 0) place(1 - room, _Street(scene, plan)),
        _bear(plan),
        ..._reach(plan),
        if (scene.flying case final garment?) _flight(plan, garment),
        if (scene.feeling case final feeling? when scene.bubble > 0)
          _bubble(plan, feeling),
      ],
    );
  }

  Widget _bear(_Plan plan) {
    final body = plan.bear(scene.room),
        side = body.width,
        flying = scene.flying;
    // Camina balanceándose.
    final steps = scene.room * 8 * pi, walking = sin(scene.room * pi) > .02;
    final sway = walking ? sin(steps) * .045 : 0.0;
    final lift = walking ? sin(steps).abs() * .025 : scene.jump * .07;
    final breath = scene.breath * sin(scene.clock * 2.2);
    return Positioned.fromRect(
      rect: body.translate(
        sin(scene.clock * 30) * scene.shake * side * .007,
        -lift * side,
      ),
      child: Transform(
        alignment: const Alignment(0, .94),
        transform: Matrix4.rotationZ(sway)
          ..scaleByDouble(1, 1 + .008 * breath, 1, 1),
        child: IgnorePointer(
          child: Bear(
            side: side,
            worn: {...scene.worn}..remove(flying),
            feeling: scene.feeling,
            open: ease((scene.room - .55) / .4),
            clock: scene.clock,
          ),
        ),
      ),
    );
  }

  /// Donde se toca al osito. Su nombre va una sola vez, en el cuerpo.
  Iterable<Widget> _reach(_Plan plan) {
    final body = plan.bear(scene.room), side = body.width;
    final areas = reachOf(scene.worn, open: scene.room > .55);
    return areas.map((area) {
      final spot = GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapDown: (details) {
          // En casa la ropa se quita tocándola.
          final garment = scene.outside || scene.room > 0
              ? null
              : garmentAt(
                  area.topLeft + details.localPosition / side,
                  scene.worn,
                );
          garment == null ? scene.greet() : scene.toggle(garment);
        },
      );
      return Positioned.fromRect(
        rect: body.topLeft + area.topLeft * side & area.size * side,
        child: area == areas.first
            ? Semantics(
                button: true,
                label: 'Osito',
                onTap: scene.greet,
                child: spot,
              )
            : spot,
      );
    });
  }

  /// La prenda, entre su sitio en el armario o la casa y el osito.
  Widget _flight(_Plan plan, Garment garment) {
    final body = plan.bear(scene.room), fit = fitOf(garment);
    final from = scene.outside
        ? Rect.fromCenter(
            center: plan.houseDoor.center,
            width: plan.houseDoor.width * .5,
            height: plan.houseDoor.width * .5,
          )
        : plan.picture(garment.index);
    final to = Rect.fromLTWH(
      body.left + fit.left * body.width,
      body.top + fit.top * body.width,
      fit.width * body.width,
      fit.height * body.width,
    );
    final arc = sin(pi * scene.way) * plan.size.height * .06;
    return Positioned.fromRect(
      rect: Rect.lerp(from, to, scene.way)!.translate(0, -arc),
      child: IgnorePointer(
        child: Image(image: symbol(pictureOf(garment)), fit: BoxFit.fill),
      ),
    );
  }

  Widget _bubble(_Plan plan, Feeling feeling) {
    final spot = plan.bubble, picto = scene.setup.picto(feeling.word);
    final body = plan.bear(1);
    final tip =
        Offset(body.left + body.width * .65, body.top + body.width * .14) -
        spot.topLeft;
    return Positioned.fromRect(
      rect: spot,
      child: Transform.scale(
        scale: scene.bubble,
        alignment: Alignment.bottomLeft,
        child: Touchable(
          label: picto.text,
          onTap: scene.greet,
          child: CustomPaint(
            painter: BubblePainter(tip),
            child: Padding(
              padding: EdgeInsets.all(spot.width * .1),
              child: Food(picto),
            ),
          ),
        ),
      ),
    );
  }
}

/// Dónde va cada cosa según la pantalla.
class _Plan {
  final Size size;
  const _Plan(this.size);

  double get _w => size.width;
  double get _h => size.height;
  bool get wide => _w > _h * 1.2;
  double get floor => _h * (wide ? .8 : .5);
  double get horizon => _h * .66;

  Rect get closet => wide
      ? Rect.fromLTRB(_w * .5, _h * .04, _w * .98, _h * .95)
      : Rect.fromLTRB(_w * .03, _h * .57, _w * .97, _h * .98);

  /// Casillas del armario. La primera fila es la barra de colgar.
  int get columns => wide ? 3 : 4;
  int get rows => (Garment.values.length / columns).ceil();
  Rect _slot(int column, int row) {
    final area = closetInside;
    final cell = Size(area.width / columns, area.height / rows);
    return area.topLeft + Offset(cell.width * column, cell.height * row) & cell;
  }

  List<Rect> get slots => [
    for (var i = 0; i < Garment.values.length; i++)
      _slot(i % columns, i ~/ columns),
  ];

  /// La prenda en su casilla: arriba, colgada; abajo, apoyada.
  Rect picture(int index) {
    final slot = slots[index], hung = index < columns;
    final hook = hung ? closetInside.height * .07 : 0.0;
    final side = min(slot.width * .94, slot.height * .92 - hook);
    return Rect.fromLTWH(
      slot.center.dx - side / 2,
      hung ? slot.top + hook : slot.bottom - side * .97 - board * .2,
      side,
      side,
    );
  }

  double get board => max(5, closet.shortestSide * .03);
  Rect get closetInside => closet.deflate(board);

  Rect get window => wide
      ? Rect.fromLTRB(_w * .31, _h * .1, _w * .465, _h * .42)
      : Rect.fromLTRB(_w * .07, _h * .17, _w * .38, _h * .42);

  /// El osito, de casa (0) a la calle (1). Le cabe el pompón por encima y, si
  /// no es la portada, la última palabra dicha.
  Rect bear(double room) {
    final home = wide
        ? _standing(
            _w * .17,
            _h * .97,
            min((_h * .97 - (_h < 220 ? 4 : 58)) / 1.2, _w * .5),
          )
        : _standing(_w * .7, _h * .54, _h * .43);
    final street = wide
        ? _standing(_w * .43, _h * .95, _h * .74)
        : _standing(_w * .44, _h * .94, min(_h * .56, _w * .75));
    return Rect.lerp(home, street, room)!;
  }

  static Rect _standing(double x, double y, double side) =>
      Rect.fromLTWH(x - side / 2, y - side * .97, side, side);

  Rect get bubble {
    final body = bear(1), side = max(60.0, body.width * (wide ? .3 : .34));
    return Rect.fromLTWH(
      min(body.left + body.width * .8, _w * .98 - side),
      body.top - body.width * (wide ? .22 : .3),
      side,
      side,
    );
  }

  /// Sol o nube.
  Rect get sky {
    final side = max(60.0, min(_h * .34, _w * .24));
    return Rect.fromLTWH(_w * .98 - side, _h * .03, side, side);
  }

  Rect get house {
    final wide_ = max(64.0, wide ? _w * .17 : _w * .22);
    return Rect.fromLTRB(
      _w * .02,
      horizon + _h * .1 - wide_ * 1.15,
      _w * .02 + wide_,
      horizon + _h * .1,
    );
  }

  Rect get houseDoor => Rect.fromLTRB(
    house.left + house.width * .36,
    house.bottom - house.height * .38,
    house.left + house.width * .64,
    house.bottom,
  );
}

// ---- En casa

class _Home extends StatelessWidget {
  final WardrobeActivity scene;
  final _Plan plan;
  const _Home(this.scene, this.plan);

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: RepaintBoundary(
          child: CustomPaint(painter: _RoomPainter(plan.size)),
        ),
      ),
      Positioned.fromRect(
        rect: plan.window,
        child: Touchable(
          label: 'Salir: ${scene.weather.word.text}',
          onTap: () => scene.use(Words.go),
          child: _Window(scene),
        ),
      ),
      for (final garment in Garment.values) _slot(garment),
    ],
  );

  Widget _slot(Garment garment) {
    final worn = scene.worn.contains(garment), flying = scene.flying == garment;
    final name = scene.setup.picto(garment.word).text;
    final slot = plan.slots[garment.index];
    final picture = plan.picture(garment.index);
    return Positioned.fromRect(
      rect: slot,
      child: Touchable(
        label: worn ? 'Quitar $name' : 'Poner $name',
        onTap: () => scene.toggle(garment),
        child: Stack(
          children: [
            Positioned.fromRect(
              rect: picture.shift(-slot.topLeft),
              // Su hueco dice adónde vuelve.
              child: Opacity(
                opacity: worn || flying ? .16 : 1,
                child: Image(image: symbol(pictureOf(garment))),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ventana con el tiempo que hace; al cambiar, uno se funde con el otro.
class _Window extends StatelessWidget {
  final WardrobeActivity scene;
  const _Window(this.scene);
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final edge = max(4.0, box.maxWidth * .06);
      Widget view(Weather weather) => ColoredBox(
        color: Color(_Tones.of(weather).sky),
        child: SizedBox.expand(
          child: Padding(
            padding: EdgeInsets.all(edge),
            child: Image(image: symbol(weather.word.symbol)),
          ),
        ),
      );
      return Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(edge * 1.5),
          border: Border.all(
            color: const Color(0xFFC98F54),
            width: max(1.5, edge * .3),
          ),
        ),
        padding: EdgeInsets.all(edge * .8),
        child: Stack(
          children: [
            view(scene.before),
            Opacity(opacity: scene.change, child: view(scene.weather)),
          ],
        ),
      );
    },
  );
}

class _RoomPainter extends CustomPainter {
  final Size area;
  const _RoomPainter(this.area);
  @override
  void paint(Canvas canvas, Size size) {
    final plan = _Plan(size), closet = plan.closet;
    final inside = plan.closetInside, board = plan.board;
    final mat = Rect.fromCenter(
      center: Offset(plan.bear(0).center.dx, plan.bear(0).bottom - 2),
      width: plan.bear(0).width * .72,
      height: plan.bear(0).width * .11,
    );
    canvas
      ..drawRect(Offset.zero & size, flat(0xFFFBF1DC))
      ..drawRect(
        Rect.fromLTRB(0, plan.floor, size.width, size.height),
        flat(0xFFE2CDB2),
      )
      ..drawRect(
        Rect.fromLTWH(0, plan.floor, size.width, max(4, size.height * .014)),
        flat(0xFFF3E3C6),
      )
      ..drawOval(mat, flat(0xFF9CC7BE))
      ..drawOval(mat.deflate(mat.height * .2), flat(0xFFB9DAD2));
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(_edge)
      ..strokeWidth = max(2, board * .28);
    final body = RRect.fromRectAndRadius(closet, Radius.circular(board));
    canvas
      ..drawRRect(body, flat(_wood))
      ..drawRect(inside, flat(_inside))
      ..drawRRect(body, outline)
      ..drawRect(inside, outline);
    for (var row = 1; row < plan.rows; row++) {
      final y = inside.top + inside.height / plan.rows * row;
      final shelf = Rect.fromLTRB(
        inside.left,
        y - board * .3,
        inside.right,
        y + board * .3,
      );
      canvas
        ..drawRect(shelf, flat(_wood))
        ..drawRect(shelf, outline);
    }
    // La barra de colgar, y un gancho para cada prenda.
    final bar = inside.top + inside.height * .025;
    canvas.drawLine(
      Offset(inside.left, bar),
      Offset(inside.right, bar),
      Paint()
        ..color = const Color(0xFF9AA5AB)
        ..strokeWidth = max(3, board * .45),
    );
    for (var i = 0; i < plan.columns; i++) {
      final picture = plan.picture(i);
      canvas.drawLine(
        Offset(picture.center.dx, bar),
        Offset(picture.center.dx, picture.top + picture.height * .12),
        Paint()
          ..color = const Color(0xFF6E7B82)
          ..strokeCap = StrokeCap.round
          ..strokeWidth = max(2, board * .25),
      );
    }
  }

  @override
  bool shouldRepaint(_RoomPainter old) => old.area != area;
}

// ---- En la calle

class _Tones {
  final int sky, far, near, ground;
  const _Tones(this.sky, this.far, this.near, this.ground);
  static _Tones of(Weather weather) => switch (weather) {
    Weather.sun => const _Tones(0xFFD3ECF7, 0xFFC4E0B8, 0xFFB2D6A6, 0xFFDDECC6),
    Weather.rain => const _Tones(
      0xFFCBD8E0,
      0xFFB3CBB4,
      0xFFA3BFA5,
      0xFFC6D9BA,
    ),
    Weather.snow => const _Tones(
      0xFFDCE8F2,
      0xFFEFF5FA,
      0xFFE3ECF5,
      0xFFFBFDFF,
    ),
  };
}

class _Street extends StatelessWidget {
  final WardrobeActivity scene;
  final _Plan plan;
  const _Street(this.scene, this.plan);

  @override
  Widget build(BuildContext context) {
    final home = scene.setup.picto(Words.home).text;
    return Stack(
      children: [
        _view(scene.before, 1),
        _view(scene.weather, scene.change),
        Positioned.fromRect(
          rect: plan.sky,
          child: Touchable(
            label: 'Cambiar el tiempo: ${scene.weather.word.text}',
            onTap: scene.turn,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (scene.change < 1)
                  Opacity(
                    opacity: 1 - scene.change,
                    child: Image(image: symbol(scene.before.word.symbol)),
                  ),
                Opacity(
                  opacity: scene.change,
                  child: Image(image: symbol(scene.weather.word.symbol)),
                ),
              ],
            ),
          ),
        ),
        Positioned.fromRect(
          rect: plan.house,
          child: Touchable(
            label: home,
            onTap: () => scene.use(Words.home),
            child: const CustomPaint(painter: _HousePainter()),
          ),
        ),
      ],
    );
  }

  Widget _view(Weather weather, double opacity) => Positioned.fill(
    child: IgnorePointer(
      child: Opacity(
        opacity: opacity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: CustomPaint(painter: _StreetPainter(plan.size, weather)),
            ),
            if (weather != Weather.sun)
              CustomPaint(
                painter: _FallPainter(
                  snow: weather == Weather.snow,
                  clock: scene.clock,
                  dry: scene.worn.contains(Garment.umbrella)
                      ? plan.bear(1)
                      : null,
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class _StreetPainter extends CustomPainter {
  final Size area;
  final Weather weather;
  const _StreetPainter(this.area, this.weather);
  @override
  void paint(Canvas canvas, Size size) {
    final tones = _Tones.of(weather), line = _Plan(size).horizon;
    final wide = size.width, tall = size.height;
    canvas
      ..drawRect(Offset.zero & size, flat(tones.sky))
      ..drawOval(
        Rect.fromCenter(
          center: Offset(wide * .22, line),
          width: wide * .8,
          height: tall * .3,
        ),
        flat(tones.far),
      )
      ..drawOval(
        Rect.fromCenter(
          center: Offset(wide * .8, line),
          width: wide * .9,
          height: tall * .22,
        ),
        flat(tones.near),
      )
      ..drawRect(Rect.fromLTRB(0, line, wide, tall), flat(tones.ground));
    if (weather == Weather.rain) {
      // Charcos.
      for (final (x, y, w) in const [(.44, .95, .34), (.8, .84, .2)]) {
        final puddle = Rect.fromCenter(
          center: Offset(wide * x, tall * y),
          width: wide * w,
          height: tall * .065,
        );
        canvas
          ..drawOval(puddle, flat(0xFF9CC4DA))
          ..drawOval(puddle.deflate(puddle.height * .2), flat(0xFFB5D6E7));
      }
    }
    if (weather == Weather.snow) {
      for (final (x, y, w) in const [(.7, .9, .4), (.2, .98, .5)]) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(wide * x, tall * y),
            width: wide * w,
            height: tall * .06,
          ),
          flat(0xFFE9F1F8),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_StreetPainter old) =>
      old.area != area || old.weather != weather;
}

/// Gotas o copos. Solo se mueven mientras el juego se mueve.
class _FallPainter extends CustomPainter {
  final bool snow;
  final double clock;

  /// Osito con paraguas: debajo no llueve.
  final Rect? dry;
  const _FallPainter({
    required this.snow,
    required this.clock,
    required this.dry,
  });
  @override
  void paint(Canvas canvas, Size size) {
    final count = snow ? 34 : 40, body = dry;
    for (var i = 0; i < count; i++) {
      // Repartidas sin que se note una rejilla.
      final x = (i * .754878) % 1, speed = snow ? .1 + .04 * (i % 3) : .75;
      final t = (i * .569840 + clock * speed) % 1;
      final spot = Offset(
        size.width * x + (snow ? sin(clock + i) * size.width * .01 : 0),
        size.height * (t * 1.04 - .02),
      );
      if (body != null &&
          (spot.dx - body.left - body.width * .58).abs() < body.width * .46 &&
          spot.dy > body.top) {
        continue;
      }
      if (snow) {
        final radius = size.height * (.007 + .003 * (i % 3));
        canvas
          ..drawCircle(spot, radius, flat(0xFFFFFFFF))
          ..drawCircle(
            spot,
            radius,
            flat(0xFFB9CBDA)
              ..style = PaintingStyle.stroke
              ..strokeWidth = max(1, radius * .25),
          );
      } else {
        canvas.drawLine(
          spot,
          spot + Offset(0, size.height * .035),
          flat(0xFF6BA9C9)
            ..strokeCap = StrokeCap.round
            ..strokeWidth = max(2, size.height * .006),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_FallPainter old) =>
      old.clock != clock || old.snow != snow || old.dry != dry;
}

class _HousePainter extends CustomPainter {
  const _HousePainter();
  @override
  void paint(Canvas canvas, Size size) {
    final wide = size.width, tall = size.height;
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = max(2, wide * .022);
    void shape(Path path, int color) => canvas
      ..drawPath(path, flat(color))
      ..drawPath(path, edge);
    Path box(double left, double top, double right, double bottom) => Path()
      ..addRect(
        Rect.fromLTRB(wide * left, tall * top, wide * right, tall * bottom),
      );
    shape(box(.1, .4, .9, .985), 0xFFF6E3A8);
    shape(
      Path()
        ..moveTo(wide * .02, tall * .42)
        ..lineTo(wide * .5, tall * .02)
        ..lineTo(wide * .98, tall * .42)
        ..close(),
      0xFFD9534F,
    );
    shape(box(.36, .62, .64, .985), 0xFFB06F3A);
    canvas.drawCircle(
      Offset(wide * .58, tall * .81),
      max(1.5, wide * .018),
      Paint(),
    );
  }

  @override
  bool shouldRepaint(_HousePainter old) => false;
}
