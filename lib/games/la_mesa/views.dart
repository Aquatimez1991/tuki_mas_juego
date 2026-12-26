import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../app/picto_button.dart';
import '../../app/theme.dart';
import '../../core/picto.dart';
import '../activity.dart';
import '../cells.dart';
import 'table.dart';

const _wall = Color(0xFFFBF0E0);
const _wood = Color(0xFFC98F54), _edge = Color(0xFFB0743D);
const _plate = 16857;

ImageProvider _symbol(int id) => AssetImage('assets/pictograms/$id.png');

/// Mesa o cocina, según dónde esté el niño.
class TableScene extends StatefulWidget {
  final TableActivity scene;
  final String Function(String) label;
  const TableScene(this.scene, this.label, {super.key});
  @override
  State<TableScene> createState() => _TableSceneState();
}

class _TableSceneState extends State<TableScene> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Cargados antes de hacer falta: nadie llega sin dibujo.
    final setup = widget.scene.setup;
    final images = [
      _symbol(_plate),
      setup.picto(Words.happy).image,
      for (final animal in Animal.values) _symbol(animal.symbol),
      for (final dish in Dish.values) ...[
        _symbol(dish.tool),
        setup.picto(dish.word).image,
        for (final need in dish.needs) setup.picto(need).image,
      ],
    ];
    for (final image in images.nonNulls) {
      precacheImage(image, context, onError: (_, _) {});
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => ListenableBuilder(
      listenable: widget.scene,
      builder: (context, _) => widget.scene.inKitchen
          ? _Kitchen(widget.scene, widget.label, box.biggest)
          : _Dining(widget.scene, box.biggest),
    ),
  );
}

/// Cuadrado de lado [side] con centro en [center].
Widget _at(Offset center, double side, Widget child, {Key? key}) => Positioned(
  key: key,
  left: center.dx - side / 2,
  top: center.dy - side / 2,
  width: side,
  height: side,
  child: child,
);

/// Símbolo o foto. Las fotos van en una tarjeta, como en su tablero.
class _Food extends StatelessWidget {
  final Picto picto;
  const _Food(this.picto);
  @override
  Widget build(BuildContext context) => picto.photo
      ? Center(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: PictoImage(picto),
          ),
        )
      : PictoImage(picto);
}

/// Comida en su plato. [left] es lo que queda por comer.
class _Plate extends StatelessWidget {
  final Picto food;
  final double left;
  const _Plate(this.food, {this.left = 1});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final side = box.maxWidth;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: Image(image: _symbol(_plate))),
          if (left > 0)
            Positioned(
              left: side * .18,
              top: side * -.09,
              width: side * .64,
              height: side * .64,
              child: Transform.scale(
                scale: left,
                alignment: const Alignment(0, .8),
                child: _Food(food),
              ),
            ),
        ],
      );
    },
  );
}

/// Globo de quien habla, con la punta hacia su cabeza.
class _BubblePainter extends CustomPainter {
  final Offset tip;
  const _BubblePainter(this.tip);
  @override
  void paint(Canvas canvas, Size size) {
    final body = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(size.width * .2),
        ),
      );
    final root = size.width * .3;
    final tail = Path()
      ..moveTo(root - size.width * .1, size.height * .9)
      ..lineTo(tip.dx, tip.dy)
      ..lineTo(root + size.width * .12, size.height * .9)
      ..close();
    final shape = Path.combine(PathOperation.union, body, tail);
    canvas
      ..drawPath(shape, Paint()..color = Colors.white)
      ..drawPath(
        shape,
        Paint()
          ..color = AppTheme.outline
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = max(2, size.width * .025),
      );
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.tip != tip;
}

/// Decorado quieto: se pinta una vez.
class _Set extends StatelessWidget {
  final void Function(Canvas, Size) paint;
  const _Set(this.paint);
  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(size: Size.infinite, painter: _SetPainter(paint)),
    ),
  );
}

class _SetPainter extends CustomPainter {
  final void Function(Canvas, Size) draw;
  const _SetPainter(this.draw);
  @override
  void paint(Canvas canvas, Size size) => draw(canvas, size);
  @override
  bool shouldRepaint(_SetPainter old) => old.draw != draw;
}

Paint _flat(int color) => Paint()..color = Color(color);

/// Tablero de madera desde [top], de 0 a 1, hasta abajo.
void _paintWood(Canvas canvas, Size size, double top) => canvas
  ..drawRect(
    Rect.fromLTRB(0, size.height * top, size.width, size.height),
    Paint()..color = _edge,
  )
  ..drawRect(
    Rect.fromLTRB(0, size.height * (top + .022), size.width, size.height),
    Paint()..color = _wood,
  );

/// Pared del comedor: una ventana y una lámpara de colores suaves, para que
/// destaquen los animales.
void _paintRoom(Canvas canvas, Size size) {
  canvas.drawRect(Offset.zero & size, Paint()..color = _wall);
  final unit = min(size.width * .3, size.height * .38);
  final frame = Rect.fromLTWH(
    size.width * .07,
    size.height * .17,
    unit * 1.05,
    unit * .95,
  );
  final glass = frame.deflate(unit * .06);
  final round = Radius.circular(unit * .07);
  canvas
    ..drawRRect(RRect.fromRectAndRadius(frame, round), _flat(0xFFFFFDF8))
    ..save()
    ..clipRect(glass)
    ..drawRect(glass, _flat(0xFFD6EAF0))
    ..drawCircle(
      glass.topRight + Offset(-unit * .2, unit * .2),
      unit * .09,
      _flat(0xFFFBEBBF),
    )
    ..drawOval(
      Rect.fromCenter(
        center: glass.bottomLeft + Offset(unit * .25, unit * .1),
        width: unit * 1.1,
        height: unit * .8,
      ),
      _flat(0xFFC9E2C6),
    )
    ..drawOval(
      Rect.fromCenter(
        center: glass.bottomRight + Offset(-unit * .1, unit * .14),
        width: unit * 1.2,
        height: unit * .72,
      ),
      _flat(0xFFB7D8B6),
    )
    ..restore()
    ..drawRect(
      Rect.fromCenter(
        center: frame.center,
        width: unit * .05,
        height: frame.height,
      ),
      _flat(0xFFFFFDF8),
    );
  final lamp = Offset(size.width * .86, size.height * .13);
  final shade = unit * .3;
  canvas
    ..drawRect(
      Rect.fromLTRB(lamp.dx - 2, 0, lamp.dx + 2, lamp.dy),
      _flat(0xFFB9AE9E),
    )
    ..drawArc(
      Rect.fromCircle(center: lamp + Offset(0, shade * .9), radius: shade),
      pi,
      pi,
      true,
      _flat(0xFFF2B8AC),
    )
    ..drawArc(
      Rect.fromCircle(
        center: lamp + Offset(0, shade * .9),
        radius: shade * .32,
      ),
      0,
      pi,
      true,
      _flat(0xFFFFFDF8),
    );
}

void _paintDiningTable(Canvas canvas, Size size) =>
    _paintWood(canvas, size, _Dining._top);

/// Azulejos y encimera.
void _paintKitchen(Canvas canvas, Size size) {
  canvas.drawRect(Offset.zero & size, _flat(0xFFDDEBE9));
  final line = _flat(0xFFCBDEDC)..strokeWidth = max(2, size.height * .006);
  final tile = size.height * .125;
  for (var row = 0; row < 3; row++) {
    final y = size.height * _Kitchen._counter - tile * (row + 1);
    canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    for (
      var x = row.isEven ? tile * .5 : tile * 1.5;
      x < size.width;
      x += tile * 2
    ) {
      canvas.drawLine(Offset(x, y), Offset(x, y + tile), line);
    }
  }
  _paintWood(canvas, size, _Kitchen._counter);
}

class _Dining extends StatelessWidget {
  static const _top = .68;
  final TableActivity scene;
  final Size size;
  const _Dining(this.scene, this.size);

  double get _edgeY => size.height * _top;
  double get _body => min(size.width * .36, size.height * .6);
  double _seat(int seat) => size.width * (.17 + .32 * seat);

  /// Esquina de la imagen de [animal], centrada en [x]: la mesa le tapa las
  /// patas.
  Offset _corner(Animal animal, double x) =>
      Offset(x - _body / 2, _edgeY + _body * (.13 - animal.feet));

  @override
  Widget build(BuildContext context) {
    final serving = scene.serving, talking = scene.talking;
    return Stack(
      fit: StackFit.expand,
      children: [
        const _Set(_paintRoom),
        // Quien camina pasa por detrás de los que están sentados.
        for (final guest in scene.guests)
          if (guest.way != 0) _guest(guest),
        for (final guest in scene.guests)
          if (guest.way == 0) _guest(guest),
        const _Set(_paintDiningTable),
        if (serving != null) _serving(serving),
        if (talking != null) _bubble(talking),
      ],
    );
  }

  Widget _guest(Guest guest) {
    final body = _body, animal = guest.animal, seat = _seat(guest.seat);
    final walking = guest.way != 0;
    final x = guest.way < 0
        ? ui.lerpDouble(seat, -body * .6, -guest.way)!
        : ui.lerpDouble(seat, size.width + body * .6, guest.way)!;
    // Anda a saltitos: uno por cada tercio de su largo.
    final stride = walking ? (x - seat) / (body * .33) * pi : 0.0;
    final lift = walking ? sin(stride).abs() * .06 : guest.jump * .13;
    final lean = walking ? sin(stride) * .035 : guest.bend * .2;
    final breath = scene.breath * sin(scene.clock * 2.2 + guest.seat * 1.4);
    final corner = _corner(animal, x);
    return Positioned(
      key: ObjectKey(guest),
      left: corner.dx,
      top: corner.dy,
      width: body,
      height: body,
      child: Transform(
        alignment: Alignment(0, animal.feet * 2 - 1),
        transform: Matrix4.translationValues(0, -lift * body, 0)
          ..rotateZ(lean)
          ..multiply(Matrix4.skewX(-.018 * breath))
          ..multiply(
            Matrix4.diagonal3Values(1 - .006 * breath, 1 + .016 * breath, 1),
          ),
        child: Touchable(
          label: animal.label,
          onTap: () => scene.greet(guest),
          child: Image(
            image: _symbol(animal.symbol),
            filterQuality: FilterQuality.medium,
          ),
        ),
      ),
    );
  }

  Widget _serving(Serving serving) {
    final side = min(_body * .68, size.height * (1 - _top) * 1.25);
    final x = min(_seat(serving.seat) + _body * .2, size.width - side * .52);
    return _at(
      Offset(
        ui.lerpDouble(size.width + side, x, serving.way)!,
        size.height * (_top + (1 - _top) * .56),
      ),
      side,
      IgnorePointer(
        child: _Plate(scene.setup.picto(serving.dish.word), left: serving.left),
      ),
    );
  }

  Widget _bubble(Guest guest) {
    final animal = guest.animal;
    final head = _corner(animal, _seat(guest.seat)) + animal.head * _body;
    // Cabe entero encima de quien habla, sin taparle la cabeza.
    final side = [_body * .62, size.height * .3, head.dy * .88].reduce(min);
    final center = Offset(
      (head.dx + side * .42).clamp(side * .55, size.width - side * .55),
      max(side * .53, head.dy - side * .68),
    );
    final what = scene.setup.picto(guest.fed ? Words.happy : guest.wish.word);
    final breath = scene.breath * sin(scene.clock * 1.7);
    return _at(
      center,
      side,
      Transform.scale(
        scale: 1 + .1 * scene.nudge + .012 * breath,
        child: Touchable(
          label: guest.fed ? 'Está contento' : 'Quiere ${what.text}',
          onTap: () => scene.point(guest),
          child: CustomPaint(
            painter: _BubblePainter(head - center + Offset(side / 2, side / 2)),
            child: Padding(
              padding: EdgeInsets.all(side * .1),
              child: _Food(what),
            ),
          ),
        ),
      ),
    );
  }
}

class _Kitchen extends StatelessWidget {
  static const _counter = .655;
  final TableActivity scene;
  final String Function(String) label;
  final Size size;
  const _Kitchen(this.scene, this.label, this.size);

  double get _tool => min(size.width * .31, size.height * .41);

  /// Centro del aparato: su base se apoya un poco por delante del borde.
  Offset _place(Dish dish) => Offset(
    size.width * (.18 + .32 * dish.index),
    size.height * (_counter + .03) + _tool * (.5 - dish.base),
  );

  Rect get _board => Rect.fromCenter(
    center: Offset(size.width / 2, size.height * .855),
    width: min(size.width * .92, size.height * .8),
    height: max(64, size.height * .25),
  );

  /// Sitio de cada ingrediente en la tabla.
  Rect _slot(int index) {
    final board = _board;
    final width = min(board.width / 2 - 14, board.height * 1.25);
    return Rect.fromCenter(
      center: board.center + Offset((index - .5) * (width + 12), 0),
      width: width,
      height: board.height - 14,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cooking = scene.cooking;
    return Stack(
      fit: StackFit.expand,
      children: [
        const _Set(_paintKitchen),
        if (scene.asking case final guest?) _window(guest),
        for (final dish in Dish.values) _appliance(dish),
        Positioned.fromRect(
          rect: _board,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xFFE6BC8A),
              borderRadius: BorderRadius.circular(size.shortestSide * .05),
            ),
          ),
        ),
        if (cooking != null) ...[
          for (final need in scene.missing) _ingredient(cooking, need),
          if (scene.flying case final flying?) _thrown(cooking, flying),
          if (scene.ready) _ready(cooking),
        ],
      ],
    );
  }

  /// Ventana a la mesa: quien espera y lo que quiere siguen a la vista.
  Widget _window(Guest guest) {
    final height = min(size.height * .27, size.width * .29);
    final width = height * 2.05;
    final body = height * 1.05, animal = guest.animal;
    final wish = scene.setup.picto(guest.wish.word);
    return Positioned(
      // En vertical se aparta de la palabra que se acaba de pedir.
      left: max((size.width - width) / 2, min(176, size.width - width - 8)),
      top: size.height * .02,
      width: width,
      height: height,
      child: Touchable(
        label: '${animal.label} quiere ${wish.text}. Volver a la mesa',
        onTap: scene.leave,
        child: Container(
          decoration: BoxDecoration(
            color: _wall,
            borderRadius: BorderRadius.circular(16),
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _edge, width: 5),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned(
                left: width * .02,
                top: height * 1.02 - body * animal.feet,
                width: body,
                height: body,
                child: Image(image: _symbol(animal.symbol)),
              ),
              Positioned(
                right: width * .06,
                top: height * .14,
                width: height * .72,
                height: height * .72,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(height * .16),
                    border: Border.all(color: AppTheme.outline, width: 2),
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(height * .07),
                    child: _Food(wish),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _appliance(Dish dish) {
    final chosen = scene.cooking == dish;
    final boiling = chosen && scene.boiling;
    final marked =
        scene.pointed && scene.cooking == null && dish == scene.asking?.wish;
    // Lo que no se usa se aparta: hay menos donde mirar.
    final fade = scene.cooking == null || chosen ? 1.0 : .35;
    final shake = boiling ? sin(scene.clock * 11) * .022 : 0.0;
    return _at(
      _place(dish),
      _tool,
      Touchable(
        label: 'Hacer ${scene.setup.picto(dish.word).text}',
        onTap: () => scene.use(dish),
        child: DecoratedBox(
          decoration: marked
              ? BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.accent, width: 6),
                )
              : const BoxDecoration(),
          child: CustomPaint(
            foregroundPainter: boiling ? _WorkPainter(dish, scene.clock) : null,
            child: Transform.rotate(
              angle: shake,
              alignment: Alignment(0, dish.base * 2 - 1),
              child: Image(
                image: _symbol(dish.tool),
                opacity: AlwaysStoppedAnimation(fade),
              ),
            ),
          ),
        ),
      ),
      key: ValueKey(dish),
    );
  }

  Widget _ingredient(Dish dish, Word need) {
    final picto = scene.setup.picto(need);
    return Positioned.fromRect(
      key: ValueKey(need.text),
      rect: _slot(dish.needs.indexOf(need)),
      child: Touchable(
        label: 'Echar ${picto.text}',
        onTap: () => scene.drop(need),
        child: CellFrame(
          strong: scene.pointed,
          child: LayoutBuilder(
            builder: (context, box) => Padding(
              padding: const EdgeInsets.all(6),
              child: Column(
                children: [
                  Expanded(child: _Food(picto)),
                  if (box.maxHeight >= 84)
                    CellName(label(picto.text), size: 16),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Va por el aire de la tabla al aparato y cae dentro.
  Widget _thrown(Dish dish, Word need) {
    final from = _slot(dish.needs.indexOf(need));
    final t = ease(scene.flight);
    final to = _place(dish) - Offset(0, _tool * .22);
    final side = from.shortestSide * ui.lerpDouble(.8, .35, t)!;
    return _at(
      Offset.lerp(from.center, to, t)! -
          Offset(0, sin(pi * t) * size.height * .16),
      side,
      IgnorePointer(
        child: Opacity(
          opacity: ((1 - t) * 8).clamp(0, 1),
          child: _Food(scene.setup.picto(need)),
        ),
      ),
    );
  }

  Widget _ready(Dish dish) {
    final board = _board;
    final side = board.height * 1.12;
    final t = scene.out;
    final breath = scene.breath * sin(scene.clock * 2.2);
    return _at(
      Offset.lerp(_place(dish), board.center + Offset(0, side * .08), t)! -
          Offset(
            0,
            sin(pi * t) * size.height * .06 + scene.bounce * side * .12,
          ),
      side,
      Transform.scale(
        scale: ui.lerpDouble(.4, 1, t)! + .012 * breath,
        child: Touchable(
          label: scene.setup.picto(dish.word).text,
          onTap: scene.taste,
          child: _Plate(scene.setup.picto(dish.word)),
        ),
      ),
    );
  }
}

/// Aparato en marcha: vapor en la olla, brasa en el horno, jugo en la jarra.
/// Las medidas son las de sus símbolos.
class _WorkPainter extends CustomPainter {
  final Dish dish;
  final double clock;
  const _WorkPainter(this.dish, this.clock);
  @override
  void paint(Canvas canvas, Size size) {
    Offset at(double x, double y) => Offset(size.width * x, size.height * y);
    switch (dish) {
      case Dish.soup:
        _steam(canvas, size);
      case Dish.bread:
        canvas.drawRect(
          Rect.fromPoints(at(.248, .36), at(.748, .767)),
          Paint()
            ..color = const Color(
              0xFFFFA62B,
            ).withValues(alpha: .78 + .08 * sin(clock * 3)),
        );
      case Dish.juice:
        // La jarra se estrecha hacia abajo.
        double left(double y) => .38 + .046 * (y - .128) / .376;
        double right(double y) => .7 - .049 * (y - .128) / .376;
        double surface(double u) => .25 + .02 * sin(u * 6 + clock * 9);
        final juice = Path();
        for (var step = 0; step <= 12; step++) {
          final u = step / 12, y = surface(u);
          final place = at(left(y) + (right(y) - left(y)) * u, y);
          step == 0
              ? juice.moveTo(place.dx, place.dy)
              : juice.lineTo(place.dx, place.dy);
        }
        final low = at(right(.5), .5), end = at(left(.5), .5);
        juice
          ..lineTo(low.dx, low.dy)
          ..lineTo(end.dx, end.dy)
          ..close();
        canvas.drawPath(juice, Paint()..color = const Color(0xCCF7941D));
    }
  }

  /// Tres hilos, como los del símbolo de la sopa.
  void _steam(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xB320332F)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = size.width * .014;
    for (var i = 0; i < 3; i++) {
      final path = Path();
      for (var step = 0; step <= 12; step++) {
        final u = step / 12;
        final at = Offset(
          size.width * (.36 + .14 * i + .018 * sin(u * 9 - clock * 5 + i)),
          size.height * (.06 - .2 * u),
        );
        step == 0 ? path.moveTo(at.dx, at.dy) : path.lineTo(at.dx, at.dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_WorkPainter old) => old.clock != clock;
}
