import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../app/theme.dart';
import '../../core/settings.dart';
import '../../core/tank.dart';
import '../activity.dart';
import '../cells.dart';
import 'aquarium.dart';
import 'art.dart';

const _wall = Color(0xFFF6DDA2);

/// Medidas de la pecera en pantalla. Crece hasta diez peces; con más, son
/// ellos los que se ven algo más pequeños.
class TankView {
  final Size stage;

  /// Largo de un pez corriente.
  final double unit;
  final Rect glass;
  TankView._(this.stage, this.unit, this.glass);
  factory TankView.of(AquariumActivity scene) {
    final stage = scene.stage, room = max(1.0, scene.room);
    final grown = ((room - 1) / 9).clamp(0.0, 1.0);
    final width = stage.width * (.62 + .34 * grown);
    final height = stage.height * (.64 + .28 * grown);
    return TankView._(
      stage,
      .27 * sqrt(stage.width * stage.height) * min(1, sqrt(10 / room)),
      Rect.fromLTWH(
        (stage.width - width) / 2,
        stage.height * .96 - height,
        width,
        height,
      ),
    );
  }

  late final water = Rect.fromLTRB(
    glass.left,
    glass.top + glass.height * .1,
    glass.right,
    glass.bottom,
  );
  late final sand = Rect.fromLTRB(
    glass.left,
    water.bottom - water.height * .14,
    glass.right,
    glass.bottom,
  );

  Offset at(Offset place) =>
      water.topLeft + Offset(place.dx * water.width, place.dy * water.height);
  Offset placeOf(Offset at) => Offset(
    (at.dx - water.left) / water.width,
    (at.dy - water.top) / water.height,
  );

  /// Del centro del pez a su boca.
  double reach(Swimmer swimmer) => unit * swimmer.size * .42 / water.width;
  Offset mouth(Swimmer swimmer) =>
      swimmer.place + Offset(reach(swimmer) * swimmer.side, 0);

  /// Margen amplio: no hace falta puntería.
  bool reaches(Swimmer swimmer, Offset point) =>
      swimmer.arrived == 1 &&
      (point - at(swimmer.place)).distance <= max(28, unit * swimmer.size * .5);

  Rect decorArea(Decor decor, Offset place) {
    final side = unit * DecorShape.all[decor]!.size;
    return Rect.fromLTWH(
      sand.left + place.dx * sand.width - side / 2,
      sand.top + (.25 + .7 * place.dy) * sand.height - side,
      side,
      side,
    );
  }

  /// De atrás hacia delante.
  static List<MapEntry<Decor, Offset>> ordered(Tank tank) =>
      tank.decor.entries.toList()
        ..sort((a, b) => a.value.dy.compareTo(b.value.dy));

  Decor? decorIn(Tank tank, Offset point) => ordered(tank).reversed
      .where((e) => decorArea(e.key, e.value).inflate(6).contains(point))
      .firstOrNull
      ?.key;
}

/// Pecera y, al decir «Poner», los adornos debajo.
class TankScene extends StatelessWidget {
  final AquariumActivity scene;
  final String Function(String) label;
  const TankScene(this.scene, this.label, {super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final size = box.biggest;
      const count = 8;
      final rows = size.width < 480 ? 2 : 1;
      final tray = rows * (size.height * .2).clamp(56.0, 132.0) + 12;
      return ColoredBox(
        color: _wall,
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  scene
                    ..stage = box.biggest
                    ..density = MediaQuery.devicePixelRatioOf(context);
                  return Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (e) =>
                        scene.touch(e.pointer, e.localPosition),
                    onPointerMove: (e) =>
                        scene.drag(e.pointer, e.localPosition),
                    onPointerUp: (e) => scene.release(e.pointer),
                    onPointerCancel: (e) => scene.release(e.pointer),
                    child: CustomPaint(
                      size: box.biggest,
                      painter: _TankPainter(scene),
                    ),
                  );
                },
              ),
            ),
            if (scene.choosing)
              SizedBox(
                height: tray,
                child: Stack(
                  children: [
                    for (final (i, place) in grid(
                      const Offset(8, 4) & Size(size.width - 16, tray - 12),
                      count,
                    ).indexed)
                      Positioned.fromRect(
                        rect: place,
                        child: _tile(Decor.values[i]),
                      ),
                  ],
                ),
              ),
          ],
        ),
      );
    },
  );

  Widget _tile(Decor decor) {
    final shape = DecorShape.all[decor]!;
    final inside = scene.tank.decor.containsKey(decor);
    return Touchable(
      label: '${inside ? 'Quitar' : 'Poner'} ${shape.name}',
      onTap: () => scene.toggle(decor),
      child: CellFrame(
        strong: inside || scene.pointed && decor == scene.absent,
        color: inside ? const Color(0xFFDDEBE0) : Colors.white,
        child: LayoutBuilder(
          builder: (context, box) => Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              children: [
                Expanded(
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: _DecorPainter(shape),
                  ),
                ),
                if (box.maxHeight >= 90) CellName(label(shape.name), size: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DecorPainter extends CustomPainter {
  final DecorShape shape;
  const _DecorPainter(this.shape);
  @override
  void paint(Canvas canvas, Size size) => shape.paint(
    canvas,
    Rect.fromCenter(
      center: size.center(Offset.zero),
      width: size.shortestSide,
      height: size.shortestSide,
    ),
  );
  @override
  bool shouldRepaint(_DecorPainter old) => old.shape != shape;
}

class _TankPainter extends CustomPainter {
  final AquariumActivity scene;
  _TankPainter(this.scene) : super(repaint: scene);
  static const _crumbs = [
    Color(0xFFE57F45),
    Color(0xFFB9763F),
    Color(0xFFE0503F),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final view = TankView.of(scene);
    final glass = view.glass;
    final radius = Radius.circular(size.shortestSide * .05);
    final pane = RRect.fromRectAndRadius(glass, radius);
    final edge = max(5.0, size.shortestSide * .014);
    canvas
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, Paint()..color = _wall)
      ..drawRect(
        Rect.fromLTRB(0, size.height * .9, size.width, size.height),
        Paint()..color = const Color(0xFFB9763F),
      )
      ..drawRect(
        Rect.fromLTRB(0, size.height * .9, size.width, size.height * .915),
        Paint()..color = const Color(0xFFD29A5E),
      )
      ..drawRRect(
        pane.shift(Offset(0, edge * 1.6)),
        Paint()..color = const Color(0x2920332F),
      )
      ..save()
      ..clipRRect(pane)
      ..drawRRect(pane, Paint()..color = const Color(0xFFEDF5F3));
    _water(canvas, view);
    _sand(canvas, view);
    for (final MapEntry(key: decor, value: place) in TankView.ordered(
      scene.tank,
    )) {
      final area = view.decorArea(decor, place);
      final left = ease(scene.falling[decor] ?? 0);
      DecorShape.all[decor]!.paint(
        canvas,
        area.translate(0, -left * (area.bottom - view.water.top)),
      );
    }
    for (final flake in scene.food) {
      canvas.drawCircle(
        view.at(flake.place),
        view.unit * .045 * (1 - (flake.rested / 3).clamp(0, 1)),
        Paint()..color = _crumbs[flake.color % _crumbs.length],
      );
    }
    for (final swimmer in scene.swimmers) {
      if (swimmer.arrived == 1) _fish(canvas, view, swimmer);
    }
    canvas
      ..restore()
      ..drawRRect(
        pane.deflate(edge / 2),
        Paint()
          ..color = const Color(0xFFFFFDF6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = edge,
      );
    for (final swimmer in scene.swimmers) {
      if (swimmer.arrived < 1) _fish(canvas, view, swimmer);
    }
  }

  void _water(Canvas canvas, TankView view) {
    const bands = [
      (0.0, Color(0xFFA9D8E6)),
      (.13, Color(0xFF82C0D8)),
      (.38, Color(0xFF5DA5C6)),
      (.66, Color(0xFF4189AE)),
    ];
    final water = view.water;
    for (final (i, (top, color)) in bands.indexed) {
      final y = water.top + top * water.height;
      final wave = water.height * (i == 0 ? .008 : .022);
      final path = Path()..moveTo(water.left, water.bottom);
      for (var x = 0; x <= 24; x++) {
        path.lineTo(
          water.left + water.width * x / 24,
          y + wave * sin(x * .52 + i * 1.7 + scene.clock * (.5 + .1 * i)),
        );
      }
      path
        ..lineTo(water.right, water.bottom)
        ..close();
      canvas.drawPath(path, Paint()..color = color);
    }
  }

  void _sand(Canvas canvas, TankView view) {
    final sand = view.sand;
    void band(double top, double bend, Color color) => canvas.drawPath(
      Path()
        ..moveTo(sand.left, sand.bottom)
        ..lineTo(sand.left, sand.top + sand.height * top)
        ..cubicTo(
          sand.left + sand.width * .3,
          sand.top + sand.height * (top - bend),
          sand.left + sand.width * .6,
          sand.top + sand.height * (top + bend),
          sand.right,
          sand.top + sand.height * (top - bend * .4),
        )
        ..lineTo(sand.right, sand.bottom)
        ..close(),
      Paint()..color = color,
    );
    band(.1, .3, const Color(0xFFF0D49A));
    band(.62, .22, const Color(0xFFDDBB78));
  }

  /// La ola recorre el cuerpo y crece hacia la cola, como al nadar.
  void _fish(Canvas canvas, TankView view, Swimmer s) {
    const left = -margin, top = -margin;
    final width = sheet.width + margin * 2, height = sheet.height + margin * 2;
    final still = scene.motion == Motion.still;
    final force = still
        ? 0.0
        : (.25 + .75 * (s.speed.distance / .12).clamp(0, 1)) * s.arrived;
    double sway(double x) {
      final u = 1 - ((x + margin) / width).clamp(0, 1);
      return sin(s.wave - u * 3.6) * (4 + 40 * u * u) * force;
    }

    // Sale de la hoja donde estaba: es el mismo pez.
    final come = ease(s.arrived);
    final center = Offset.lerp(
      view.stage.center(Offset.zero),
      view.at(s.place),
      come,
    )!;
    final scale = ui.lerpDouble(
      PaperPainter.fit(view.stage).$1,
      view.unit * s.size / sheet.width,
      come,
    )!;
    // Al girar se estrecha y se abre hacia el otro lado, como un pez de papel.
    final flip = s.look.abs() < .12 ? .12 * s.side : s.look;
    final tilt = still
        ? 0.0
        : atan2(s.speed.dy, s.speed.dx.abs() + .06).clamp(-.6, .6) * .7;
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..rotate((tilt + 2 * pi * ease(s.twirl)) * s.side)
      ..scale(scale * flip, scale)
      ..translate(-sheet.width / 2, -sheet.height / 2);
    const columns = 20;
    final places = <Offset>[], picture = <Offset>[];
    final (image, paint) = s.picture(scale * scene.density);
    for (var i = 0; i <= columns; i++) {
      final x = left + width * i / columns, y = sway(x);
      final u = image.width * i / columns;
      places
        ..add(Offset(x, top + y))
        ..add(Offset(x, top + height + y));
      picture
        ..add(Offset(u, 0))
        ..add(Offset(u, image.height.toDouble()));
    }
    canvas.drawVertices(
      ui.Vertices(
        VertexMode.triangleStrip,
        places,
        textureCoordinates: picture,
      ),
      BlendMode.srcOver,
      paint,
    );
    if (s.face case (:final eye, :final smile)) {
      paintEye(canvas, eye.translate(0, sway(eye.dx)), happy: s.happy > 0);
      if (smile != null) paintSmile(canvas, smile.translate(0, sway(smile.dx)));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TankPainter old) => old.scene != scene;
}

/// Hoja para pintar, con sus colores debajo.
class PaperView extends StatelessWidget {
  final AquariumActivity scene;
  const PaperView(this.scene, {super.key});

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: _wall,
    child: Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final size = box.biggest;
              Offset on(Offset at) {
                final (scale, origin) = PaperPainter.fit(size);
                return (at - origin) / scale;
              }

              return Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (e) =>
                    scene.press(e.pointer, on(e.localPosition)),
                onPointerMove: (e) =>
                    scene.draw(e.pointer, on(e.localPosition)),
                onPointerUp: (e) => scene.lift(e.pointer),
                onPointerCancel: (e) => scene.lift(e.pointer),
                child: CustomPaint(size: size, painter: PaperPainter(scene)),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              _tool('Pincel', Icons.brush, !scene.filling, false),
              _tool('Balde', Icons.format_color_fill, scene.filling, true),
              for (final (name, value) in AquariumActivity.colors)
                _button(
                  name,
                  scene.color == value,
                  () => scene.choose(value),
                  color: Color(value),
                ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _tool(String name, IconData icon, bool chosen, bool fill) => _button(
    name,
    chosen,
    () => scene.fill(fill),
    child: Icon(icon, size: 30, color: AppTheme.ink),
  );

  Widget _button(
    String name,
    bool chosen,
    VoidCallback onTap, {
    Color color = Colors.white,
    Widget? child,
  }) => SizedBox.square(
    dimension: 52,
    child: Touchable(
      label: chosen ? '$name, elegido' : name,
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(child == null ? 26 : 14),
          border: Border.all(
            color: chosen ? AppTheme.ink : Colors.white,
            width: chosen ? 5 : 3,
          ),
        ),
        child: child,
      ),
    ),
  );
}

class PaperPainter extends CustomPainter {
  final AquariumActivity scene;
  PaperPainter(this.scene) : super(repaint: scene);

  /// Escala de la hoja y dónde empieza, para que quepa entera.
  static (double, Offset) fit(Size size) {
    final scale = max(
      .05,
      min((size.width - 24) / 800, (size.height - 24) / 540),
    );
    return (
      scale,
      size.center(Offset.zero) - sheet.center(Offset.zero) * scale,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final (scale, origin) = fit(size);
    final paper = RRect.fromRectAndRadius(
      (Offset.zero & sheet).inflate(40),
      const Radius.circular(26),
    );
    canvas
      ..save()
      ..translate(origin.dx, origin.dy)
      ..scale(scale)
      ..drawRRect(
        paper.shift(const Offset(0, 10)),
        Paint()..color = const Color(0x2420332F),
      )
      ..drawRRect(paper, Paint()..color = const Color(0xFFFFFDF6));
    if (scene.pointed) {
      canvas.drawRRect(
        paper.deflate(8),
        Paint()
          ..color = AppTheme.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 16,
      );
    }
    canvas.clipRRect(paper);
    paintFish(canvas, scene.paper);
    if (faceOf(scene.paper) case (:final eye, :final smile)) {
      paintEye(canvas, eye);
      if (smile != null) paintSmile(canvas, smile);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PaperPainter old) => old.scene != scene;
}
