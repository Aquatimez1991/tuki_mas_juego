import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../core/garden.dart';
import '../../core/picto.dart';
import '../activity.dart';
import '../cells.dart';
import '../parts.dart';
import 'garden_activity.dart';

const _plant = 3143, _maize = 36287, _can = 2817, _sun = 7252, _drop = 8592;

class GardenScene extends StatelessWidget {
  final GardenActivity scene;
  const GardenScene(this.scene, {super.key});

  @override
  Widget build(BuildContext context) => Preloaded(
    [
      for (final id in [_plant, _maize, _can, _sun, _drop, Basket.picture])
        symbol(id),
      for (final crop in Crop.values) ...[
        symbol(crop.word.symbol),
        scene.setup.picto(crop.word).image,
      ],
    ],
    child: LayoutBuilder(
      builder: (context, box) => ListenableBuilder(
        listenable: scene,
        builder: (context, _) => _Field(scene, box.biggest),
      ),
    ),
  );
}

/// Medidas según el sitio: la cesta va al lado o, en vertical, debajo.
class _Field extends StatelessWidget {
  final GardenActivity scene;
  final Size size;
  const _Field(this.scene, this.size);

  bool get _wide => size.width > size.height * 1.2;
  double get _cell => size.width / (_wide ? 4 : 3);

  /// Donde se junta el cielo con el campo, donde salen las plantas y donde
  /// acaba la tierra.
  double get _horizon => size.height * (_wide ? .5 : .36);
  double get _soil => size.height * (_wide ? .7 : .52);
  double get _end => size.height * (_wide ? .97 : .7);
  double _x(num plot) => _cell * (plot + (_wide ? .52 : .5));

  /// Lado de la imagen de la planta, contando las raíces, y lo que se ve.
  double get _plantSide =>
      min(_cell * 1.7, size.height * (_wide ? .5 : .38) / _Plant.ground);
  double get _tall => _plantSide * _Plant.ground;
  double get _sign => min(_cell * .62, (_end - _soil) * .82);

  double get _basketSide =>
      min(size.width * (_wide ? .22 : .5), size.height * (_wide ? .46 : .29));
  Offset get _basket => Offset(
    size.width * (_wide ? .875 : .5),
    size.height * .985 - _basketSide * .47,
  );

  @override
  Widget build(BuildContext context) {
    final picking = scene.picking;
    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.hardEdge,
      children: [
        CustomPaint(painter: _SkyPainter(_height)),
        _daylight(),
        Backdrop(_wide ? _paintWideField : _paintTallField),
        for (final (i, plot) in scene.plots.indexed) _plot(i, plot),
        _harvest(),
        if (scene.sowing case final plot?) _seeds(scene.plots.indexOf(plot)),
        if (scene.can case final place?) ..._watering(place),
        if (picking != null && scene.flight > 0)
          _flying(scene.plots.indexOf(picking), picking.crop!),
      ],
    );
  }

  // ---- Cielo

  /// Ángulo del sol: se pone por la derecha y vuelve a salir por la izquierda.
  static const _rest = 57.0;
  double get _angle {
    final t = scene.day;
    return pi /
        180 *
        (t < .36
            ? ui.lerpDouble(_rest, -14, t / .36)!
            : ui.lerpDouble(194, _rest, (t - .36) / .64)!);
  }

  /// De 1 (alto) a menos de 0 (detrás del campo).
  double get _height => sin(_angle);

  Widget _daylight() {
    final side = max(52.0, min(size.width * .15, size.height * .24));
    final rise = _horizon - side * .62;
    return at(
      Offset(size.width * (.5 + .56 * cos(_angle)), _horizon - rise * _height),
      side,
      Touchable(
        label: 'Sol. Esperar un día',
        onTap: scene.shine,
        child: Image(image: symbol(_sun)),
      ),
    );
  }

  // ---- Tierra y plantas

  Widget _plot(int index, Plot plot) {
    final crop = plot.crop, setup = scene.setup;
    final name = crop == null ? '' : setup.picto(crop.word).text;
    final nod = scene.nods[plot] ?? 0;
    final picking = scene.picking == plot;
    final sown = scene.sowing == plot ? ease((scene.seed - .5) * 2) : 1.0;
    final sway =
        scene.breath * .025 * sin(scene.clock * 1.8 + index * 1.3) +
        nod * .06 * sin(scene.clock * 14);
    final top = _soil - _tall * 1.04;
    return Positioned(
      left: _x(index) - _cell / 2,
      top: top,
      width: _cell,
      height: _end - top,
      child: Touchable(
        label: crop == null
            ? 'Tierra libre. Sembrar'
            : plot.ready
            ? 'Cosechar $name'
            : plot.thirsty
            ? 'Regar $name'
            : '$name creciendo',
        onTap: () => scene.tend(plot),
        child: CustomPaint(
          painter: _BedPainter(
            soil: _soil - top,
            water: plot.water,
            planted: crop != null,
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (crop != null) ...[
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: _soil - top,
                  child: _Plant(
                    crop: crop,
                    side: _plantSide,
                    grown: plot.grown,
                    pull: picking ? scene.pull : 0,
                    // Al volar a la cesta, la mata vuelve a la tierra.
                    left: picking ? 1 - ease(scene.flight * 1.4) : 1,
                    picked: picking && scene.flight > 0,
                    sway: sway,
                    bounce: nod,
                  ),
                ),
                at(
                  Offset(_cell / 2, (_soil + _end) / 2 - top + _sign * .05),
                  _sign,
                  Transform.scale(
                    scale: sown * (1 - (picking ? scene.flight : 0)),
                    child: CellFrame(
                      child: Padding(
                        padding: EdgeInsets.all(_sign * .09),
                        child: Food(setup.picto(crop.word)),
                      ),
                    ),
                  ),
                ),
                if (plot.thirsty && scene.sowing != plot && scene.can == null)
                  _thirst(_soil - top, plot.grown),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Globo con una gota: la planta pide agua.
  Widget _thirst(double soil, double grown) {
    final side = min(_cell * .44, size.height * .17);
    final tip = Offset(
      _cell * .5,
      soil - _tall * _Plant.scale(grown) - side * .08,
    );
    final center = tip + Offset(side * .28, -side * .68);
    return at(
      center,
      side,
      Transform.scale(
        scale: 1 + .015 * scene.breath * sin(scene.clock * 1.7),
        child: CustomPaint(
          painter: BubblePainter(tip - center + Offset(side / 2, side / 2)),
          child: Padding(
            padding: EdgeInsets.all(side * .16),
            child: Image(image: symbol(_drop)),
          ),
        ),
      ),
    );
  }

  Widget _seeds(int index) => Positioned.fill(
    child: IgnorePointer(
      child: CustomPaint(
        painter: _SeedPainter(
          Offset(_x(index), _soil),
          _cell * .06,
          size.height * .3,
          scene.seed,
        ),
      ),
    ),
  );

  // ---- Regar

  List<Widget> _watering(double place) {
    final side = min(_cell * .8, size.height * .3);
    final x = max(_x(place) - side * .52, side * .32);
    final y = _soil - _tall * _Plant.scale(1) - side * .5;
    final center = Offset(x, ui.lerpDouble(-side, y, scene.lowered)!);
    const tilt = .42;
    final spout = center + Offset(side * .5, side * .06);
    return [
      if (scene.pouring)
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _WaterPainter(spout, _soil, side, scene.clock),
            ),
          ),
        ),
      at(
        center,
        side,
        IgnorePointer(
          child: Transform.rotate(
            angle: tilt * scene.lowered,
            child: Image(image: symbol(_can)),
          ),
        ),
      ),
    ];
  }

  // ---- Cosechar

  Widget _harvest() {
    final setup = scene.setup;
    return at(
      _basket - Offset(0, scene.bounce * _basketSide * .06),
      _basketSide,
      Touchable(
        label: setup.picto(Words.basket).text,
        onTap: scene.shake,
        child: Basket([
          for (final crop in scene.garden.basket) Food(setup.picto(crop.word)),
        ]),
      ),
    );
  }

  /// Va por el aire de la planta a su sitio en la cesta.
  Widget _flying(int index, Crop crop) {
    final t = ease(scene.flight);
    final from = Offset(_x(index), _soil - _tall * .5);
    final to =
        _basket +
        (Basket.slot(scene.garden.basket.length) - const Offset(.5, .5)) *
            _basketSide;
    return at(
      Offset.lerp(from, to, t)! - Offset(0, sin(pi * t) * size.height * .14),
      ui.lerpDouble(_sign * 1.1, Basket.item * _basketSide, t)!,
      IgnorePointer(child: Food(scene.setup.picto(crop.word))),
    );
  }
}

/// Planta que asoma de la tierra. Es siempre el símbolo incluido; lo que da
/// se nombra en su cartel con el del niño.
class _Plant extends StatelessWidget {
  /// Altura de la línea del suelo en el símbolo de la planta: debajo están las
  /// raíces.
  static const ground = .65;

  /// Sitio de los frutos entre las hojas, y su lado.
  static const _fruits = [Offset(.64, .53), Offset(.33, .3), Offset(.36, .53)];
  static const _fruit = .2;

  /// Cuánto mide según lo que ha crecido.
  static double scale(double grown) =>
      grown <= 1 ? grown * .46 : grown * .54 - .08;

  final Crop crop;
  final double side, grown, pull, left, sway, bounce;
  final bool picked;
  const _Plant({
    required this.crop,
    required this.side,
    required this.grown,
    required this.pull,
    required this.left,
    required this.picked,
    required this.sway,
    required this.bounce,
  });

  @override
  Widget build(BuildContext context) {
    final whole = crop == Crop.carrot || crop == Crop.corn;
    // Lo que se cosecha sale al final, cuando la planta ya es grande.
    final ripe = ease((grown - 1.5) * 2);
    final leaves = scale(grown) * (whole ? 1 - ripe : 1);
    return ClipRect(
      clipper: const _AboveGround(),
      child: Transform(
        alignment: Alignment.bottomCenter,
        transform: Matrix4.skewX(-sway)
          ..multiply(
            Matrix4.diagonal3Values(
              left,
              left * (1 + .05 * bounce + .05 * (whole ? 0 : pull)),
              1,
            ),
          ),
        child: LayoutBuilder(
          builder: (context, box) {
            final base = Offset(box.maxWidth / 2, box.maxHeight);
            return Stack(
              clipBehavior: Clip.none,
              children: [
                if (leaves > 0)
                  _rooted(base, leaves, const Offset(.49, ground), [
                    // Sin la línea del suelo ni las raíces.
                    ClipRect(
                      clipper: const _Leaves(),
                      child: Image(image: symbol(_plant)),
                    ),
                    if (!whole && !picked && ripe > 0)
                      for (final place in _fruits)
                        at(
                          place * side,
                          side * _fruit,
                          Transform.scale(
                            scale: ripe,
                            child: Image(image: symbol(crop.word.symbol)),
                          ),
                        ),
                  ]),
                if (crop == Crop.corn && ripe > 0)
                  _rooted(base, ripe * ground * .94, const Offset(.49, 1), [
                    Image(image: symbol(_maize)),
                  ]),
                if (crop == Crop.carrot && ripe > 0 && !picked)
                  _carrot(base - Offset(0, pull * side * .34), ripe),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Imagen a tamaño [scale] con su punto [foot] en la tierra.
  Widget _rooted(Offset base, double scale, Offset foot, List<Widget> layers) =>
      Positioned(
        left: base.dx - foot.dx * side,
        top: base.dy - foot.dy * side,
        width: side,
        height: side,
        child: Transform.scale(
          scale: scale,
          alignment: Alignment(foot.dx * 2 - 1, foot.dy * 2 - 1),
          child: Stack(clipBehavior: Clip.none, children: layers),
        ),
      );

  /// La zanahoria crece dentro de la tierra: solo asoman la hoja y el hombro.
  Widget _carrot(Offset base, double scale) {
    const shoulder = Offset(.42, .42);
    return Positioned(
      left: base.dx - shoulder.dx * side,
      top: base.dy - shoulder.dy * side,
      width: side,
      height: side,
      child: Transform.rotate(
        angle: .94,
        alignment: Alignment(shoulder.dx * 2 - 1, shoulder.dy * 2 - 1),
        child: Transform.scale(
          scale: scale,
          alignment: Alignment(shoulder.dx * 2 - 1, shoulder.dy * 2 - 1),
          child: Image(image: symbol(Crop.carrot.word.symbol)),
        ),
      ),
    );
  }
}

class _Leaves extends CustomClipper<Rect> {
  const _Leaves();
  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, 0, size.width, size.height * _Plant.ground);
  @override
  bool shouldReclip(_Leaves old) => false;
}

/// Las plantas pueden salirse por los lados, nunca por debajo de la tierra.
class _AboveGround extends CustomClipper<Rect> {
  const _AboveGround();
  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-size.width, -size.height, size.width * 2, size.height);
  @override
  bool shouldReclip(_AboveGround old) => false;
}

/// Tierra con su montoncito. Mojada es más oscura.
class _BedPainter extends CustomPainter {
  final double soil, water;
  final bool planted;
  const _BedPainter({
    required this.soil,
    required this.water,
    required this.planted,
  });
  @override
  void paint(Canvas canvas, Size size) {
    final color = Color.lerp(
      const Color(0xFFC08A5A),
      const Color(0xFF855433),
      water,
    )!;
    final dark = Color.lerp(color, const Color(0xFF3B2314), .28)!;
    final bed = RRect.fromRectAndRadius(
      Rect.fromLTRB(size.width * .05, soil, size.width * .95, size.height),
      Radius.circular(size.width * .08),
    );
    canvas
      ..drawOval(
        Rect.fromCenter(
          center: Offset(size.width / 2, soil + size.width * .02),
          width: size.width * .46,
          height: size.width * .13,
        ),
        Paint()..color = color,
      )
      ..drawRRect(bed, Paint()..color = color);
    if (!planted) {
      // Hueco que espera una semilla.
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(size.width / 2, soil + size.width * .05),
          width: size.width * .3,
          height: size.width * .1,
        ),
        Paint()..color = dark,
      );
    }
  }

  @override
  bool shouldRepaint(_BedPainter old) =>
      old.water != water || old.planted != planted || old.soil != soil;
}

class _SeedPainter extends CustomPainter {
  final Offset hole;
  final double seed, fall, t;
  const _SeedPainter(this.hole, this.seed, this.fall, this.t);
  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 3; i++) {
      final way = ((t - i * .12) / .6).clamp(0.0, 1.0);
      if (way >= 1) continue;
      final at = hole + Offset((i - 1) * seed * 1.5, -fall * (1 - way * way));
      final shape = Rect.fromCenter(
        center: at,
        width: seed,
        height: seed * 1.45,
      );
      canvas
        ..drawOval(shape, Paint()..color = const Color(0xFF8A5A2B))
        ..drawOval(
          shape,
          Paint()
            ..color = Colors.black
            ..style = PaintingStyle.stroke
            ..strokeWidth = max(1.5, seed * .14),
        );
    }
  }

  @override
  bool shouldRepaint(_SeedPainter old) => old.t != t;
}

class _WaterPainter extends CustomPainter {
  final Offset spout;
  final double soil, side, clock;
  const _WaterPainter(this.spout, this.soil, this.side, this.clock);
  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = const Color(0xFF6BB8D9);
    for (var i = 0; i < 9; i++) {
      final t = (clock * 1.5 + i / 9 * 2) % 1;
      final spread = (i % 3 - 1) * side * .1;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(
            spout.dx + side * .04 + spread * (.5 + t),
            ui.lerpDouble(spout.dy, soil, t * t)!,
          ),
          width: side * .045,
          height: side * .09,
        ),
        fill,
      );
    }
  }

  @override
  bool shouldRepaint(_WaterPainter old) => old.clock != clock;
}

/// Cielo claro que se vuelve rosado cuando el sol baja. Nunca es de noche del
/// todo: oscurecer de golpe asusta.
class _SkyPainter extends CustomPainter {
  final double height;
  const _SkyPainter(this.height);
  @override
  void paint(Canvas canvas, Size size) {
    const day = Color(0xFFD6EAF0), dusk = Color(0xFFFBDDC4);
    const evening = Color(0xFFCFC9E6);
    final color = height > .45
        ? day
        : height > .1
        ? Color.lerp(dusk, day, (height - .1) / .35)!
        : Color.lerp(evening, dusk, ((height + .2) / .3).clamp(0, 1))!;
    canvas.drawRect(Offset.zero & size, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.height != height;
}

void _paintWideField(Canvas canvas, Size size) => _paintField(canvas, size, .5);
void _paintTallField(Canvas canvas, Size size) =>
    _paintField(canvas, size, .36);

/// Dos lomas suaves y el campo.
void _paintField(Canvas canvas, Size size, double horizon) {
  final y = size.height * horizon, unit = size.height * .1;
  canvas
    ..drawOval(
      Rect.fromLTRB(
        -size.width * .25,
        y - unit * .9,
        size.width * .6,
        y + unit * 3,
      ),
      flat(0xFFC3DFBE),
    )
    ..drawOval(
      Rect.fromLTRB(
        size.width * .38,
        y - unit * .6,
        size.width * 1.3,
        y + unit * 3,
      ),
      flat(0xFFB2D6AE),
    )
    ..drawRect(
      Rect.fromLTRB(0, y + unit * .35, size.width, size.height),
      flat(0xFFDCECC9),
    );
}
