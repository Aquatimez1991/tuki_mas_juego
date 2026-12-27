import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../core/picto.dart';
import '../cells.dart';
import '../el_armario/bear.dart';
import '../el_armario/wardrobe.dart' show Feeling;
import '../parts.dart';
import 'shop.dart';

const _wood = 0xFFDE9450, _inside = 0xFFF7E7D2, _edge = 0xFF8A5A2B;
const _lens = 9927;

/// El estante, el osito tras el mostrador y, delante, la lista, la moneda y la
/// cesta del niño.
class ShopScene extends StatelessWidget {
  final ShopActivity scene;
  const ShopScene(this.scene, {super.key});

  @override
  Widget build(BuildContext context) => Preloaded(
    [
      for (final product in Product.values)
        scene.setup.picto(product.word).image,
      for (final id in [_lens, Basket.picture, Bear.apronPicture]) symbol(id),
    ],
    child: LayoutBuilder(
      builder: (context, box) => ListenableBuilder(
        listenable: scene,
        builder: (context, _) => _build(_Plan(box.biggest)),
      ),
    ),
  );

  Widget _build(_Plan plan) => Stack(
    clipBehavior: Clip.hardEdge,
    children: [
      const Positioned.fill(child: Backdrop(_paintShop)),
      for (final product in Product.values) _slot(plan, product),
      ..._bear(plan),
      const Positioned.fill(child: Backdrop(_paintCounter)),
      _list(plan),
      _basket(plan),
      if (!scene.paid || scene.pay < 1) _coin(plan),
      if (scene.flying case final product?) _flight(plan, product),
      if (scene.found case final product? when scene.lens > 0)
        _glass(plan, product),
    ],
  );

  Picto _picto(Product product) => scene.setup.picto(product.word);

  // ---- Estante

  Widget _slot(_Plan plan, Product product) {
    final picto = _picto(product), slot = plan.slots[product.index];
    final gone = scene.basket.contains(product) || scene.flying == product;
    final nudge = scene.found == product ? scene.nudge : 0.0;
    return Positioned.fromRect(
      rect: slot,
      child: Touchable(
        label: '${gone ? 'Devolver' : 'Pedir'} ${picto.text}',
        onTap: () => scene.toggle(product),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fromRect(
              rect: _picture(plan, product).shift(-slot.topLeft),
              child: Transform.rotate(
                angle: sin(nudge * pi * 2) * .1,
                child: Opacity(
                  // Su hueco dice adónde vuelve.
                  opacity: gone
                      ? .16
                      : scene.refill.contains(product)
                      ? ui.lerpDouble(.16, 1, 1 - scene.away)!
                      : 1,
                  child: _Goods(product, picto),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Apoyado en su balda.
  Rect _picture(_Plan plan, Product product) {
    final slot = plan.slots[product.index];
    final side = min(slot.width * .96, slot.height * .92);
    final tall = _Goods.fit(product, _picto(product)).height;
    return Rect.fromLTWH(
      slot.center.dx - side / 2,
      slot.bottom - plan.board * .3 - side * (1 + tall) / 2,
      side,
      side,
    );
  }

  /// La lupa va hasta lo que falta y lo enseña agrandado.
  Widget _glass(_Plan plan, Product product) {
    final to = _picture(plan, product);
    final from = switch (scene.before) {
      final before? => _picture(plan, before),
      null when scene.list.contains(product) => plan.entry(
        scene.list.indexOf(product),
      ),
      null => plan.list,
    };
    final t = scene.sweep, glass = to.width * 1.14;
    final center =
        Offset.lerp(from.center, to.center, t)! -
        Offset(0, sin(pi * t) * plan.size.height * .05);
    // El cristal ocupa su sitio en el símbolo de la lupa.
    final side = glass / .47;
    final flip = center.dx > plan.size.width * .8;
    return Positioned(
      left: center.dx - side * (flip ? 1 - _Glass.x : _Glass.x),
      top: center.dy - side * _Glass.y,
      width: side,
      height: side,
      child: IgnorePointer(
        child: Opacity(
          opacity: scene.lens.clamp(0, 1),
          child: _Glass(
            _Goods(product, _picto(product)),
            flip: flip,
            tilt: scene.nudge,
          ),
        ),
      ),
    );
  }

  // ---- El osito

  Iterable<Widget> _bear(_Plan plan) {
    final body = plan.bear, side = body.width;
    final breath = scene.breath * sin(scene.clock * 2.2);
    return [
      Positioned.fromRect(
        rect: body.translate(0, -scene.jump * side * .06),
        child: Transform(
          alignment: Alignment.bottomCenter,
          transform: Matrix4.diagonal3Values(1, 1 + .008 * breath, 1),
          child: IgnorePointer(
            child: Bear(
              side: side,
              worn: const {},
              apron: true,
              feeling: scene.smiling ? Feeling.fine : null,
            ),
          ),
        ),
      ),
      Positioned(
        left: body.left + side * .24,
        width: side * .52,
        top: body.top,
        height: plan.counter - body.top,
        child: Touchable(
          label: 'Osito',
          onTap: scene.greet,
          child: const SizedBox.expand(),
        ),
      ),
    ];
  }

  // ---- En el mostrador

  /// Lo que se han ido, al salir con la compra o al llegar de nuevo.
  double _gone(_Plan plan) =>
      scene.away * (plan.size.height - plan.counter) * 2;

  Widget _list(_Plan plan) {
    final paper = plan.list;
    return Positioned.fromRect(
      rect: paper.translate(0, _gone(plan)),
      child: Stack(
        children: [
          const Positioned.fill(child: CustomPaint(painter: _PaperPainter())),
          for (final (i, product) in scene.list.indexed)
            Positioned.fromRect(
              rect: plan.entry(i).shift(-paper.topLeft),
              child: _entry(product),
            ),
        ],
      ),
    );
  }

  Widget _entry(Product product) {
    final done = scene.basket.contains(product) && scene.flying != product;
    final picto = _picto(product);
    return Touchable(
      label: 'En la lista: ${picto.text}${done ? ', ya en la cesta' : ''}',
      onTap: () => scene.look(product),
      child: Stack(
        fit: StackFit.expand,
        children: [
          FractionallySizedBox(
            widthFactor: .86,
            heightFactor: .86,
            child: Opacity(
              opacity: done ? .35 : 1,
              child: _Goods(product, picto),
            ),
          ),
          if (done) const CustomPaint(painter: _TickPainter()),
        ],
      ),
    );
  }

  Widget _basket(_Plan plan) {
    final spot = plan.basket;
    return Positioned.fromRect(
      rect: spot.translate(0, _gone(plan) - scene.bounce * spot.height * .05),
      child: Touchable(
        label: scene.setup.picto(Words.basket).text,
        onTap: scene.shake,
        child: Basket([
          for (final product in scene.basket)
            if (product != scene.flying)
              _Goods(product, _picto(product), raised: true),
        ]),
      ),
    );
  }

  /// Del estante a su sitio en la cesta, o al revés.
  Widget _flight(_Plan plan, Product product) {
    final from = _picture(plan, product), spot = plan.basket;
    final index = scene.basket.contains(product)
        ? scene.basket.indexOf(product)
        : scene.basket.length;
    final to = spot.topLeft + Basket.slot(index) * spot.width;
    final t = scene.way;
    return at(
      Offset.lerp(from.center, to, t)! -
          Offset(0, sin(pi * t) * plan.size.height * .08),
      ui.lerpDouble(from.width, Basket.item * spot.width, t)!,
      IgnorePointer(child: _Goods(product, _picto(product))),
    );
  }

  Widget _coin(_Plan plan) {
    final spot = plan.coin, t = scene.pay;
    final to = Offset(
      plan.bear.center.dx,
      min(
        plan.counter - spot.height * .7,
        plan.bear.top + plan.bear.width * .5,
      ),
    );
    final center =
        Offset.lerp(spot.center, to, t)! -
        Offset(0, sin(pi * t) * plan.size.height * .1);
    // Se guarda en el bolsillo del delantal.
    final size = scene.purse * (t < .85 ? 1 : (1 - t) / .15);
    return at(
      center,
      max(48, spot.width),
      Touchable(
        label: 'Moneda',
        onTap: () => scene.use(Words.give),
        child: Center(
          child: SizedBox.square(
            dimension: spot.width * size.clamp(0, 1),
            child: const CustomPaint(painter: _CoinPainter()),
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

  /// Borde de atrás del mostrador.
  double get counter => _h * (wide ? .67 : .74);
  double get _front => _h - counter;

  double get awning => _h * .08;
  Rect get shelf =>
      Rect.fromLTRB(_w * .41, awning + _h * .03, _w * .98, counter - _h * .03);
  double get board => max(4, shelf.shortestSide * .035);
  Rect get inside => shelf.deflate(board);

  /// Con muy poca altura, dos baldas largas.
  int get columns => _w > _h * 2 ? 5 : 3;
  int get rows => (Product.values.length / columns).ceil();
  List<Rect> get slots {
    final cell = Size(inside.width / columns, inside.height / rows);
    return [
      for (var i = 0; i < Product.values.length; i++)
        inside.topLeft +
                Offset(
                  cell.width * (i % columns),
                  cell.height * (i ~/ columns),
                ) &
            cell,
    ];
  }

  /// El osito: del mostrador para arriba, sin tapar la última palabra dicha.
  Rect get bear {
    final top = _h < 220 ? awning * 1.1 : max(awning * 1.3, 62.0);
    final side = min((counter - top) / .62, _w * .7);
    return Rect.fromLTWH(_w * .2 - side / 2, counter - side * .62, side, side);
  }

  double get _entry => min(_front * .62, _w * .15);
  Rect get list => Rect.fromCenter(
    center: Offset(_w * .03 + _entry * 1.65, counter + _front * .53),
    width: _entry * 3.3,
    height: _entry * 1.2,
  );
  Rect entry(int index) => Rect.fromLTWH(
    list.left + _entry * (.15 + index),
    list.top + _entry * .1,
    _entry,
    _entry,
  );

  Rect get basket {
    final side = min(_front * 1.08, _w * .29);
    return Rect.fromLTWH(_w * .985 - side, _h * .99 - side * .97, side, side);
  }

  Rect get coin => Rect.fromCircle(
    center: Offset((list.right + basket.left) / 2, counter + _front * .53),
    radius: min(_front * .22, _w * .055),
  );
}

/// Un producto que llena su sitio, ocupe lo que ocupe en su símbolo. Las fotos
/// del niño van enteras.
class _Goods extends StatelessWidget {
  final Product product;
  final Picto picto;

  /// En la cesta, lo bajito se asoma por encima del borde.
  final bool raised;
  const _Goods(this.product, this.picto, {this.raised = false});

  static double _scale(Product product, Picto picto) =>
      picto.photo ? 1 : min(1.4, .96 / product.area.longestSide);

  /// Lo que se ve de él en un sitio de lado 1.
  static Size fit(Product product, Picto picto) => picto.photo
      ? const Size.square(1)
      : product.area.size * _scale(product, picto);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final side = box.maxWidth, scale = _scale(product, picto);
      final center = picto.photo ? const Offset(.5, .5) : product.area.center;
      final lift = raised ? (.96 - fit(product, picto).height) * .4 : 0.0;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: side * (.5 - center.dx * scale),
            top: side * (.5 - center.dy * scale - lift),
            width: side * scale,
            height: side * scale,
            child: Food(picto),
          ),
        ],
      );
    },
  );
}

/// La lupa, con lo que se busca en su cristal.
class _Glass extends StatelessWidget {
  /// Centro del cristal en el símbolo.
  static const x = .357, y = .285;
  final Widget goods;
  final bool flip;
  final double tilt;
  const _Glass(this.goods, {required this.flip, required this.tilt});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final side = box.maxWidth;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Transform.flip(
              flipX: flip,
              child: Image(image: symbol(_lens)),
            ),
          ),
          at(
            Offset(flip ? 1 - x : x, y) * side,
            side * (.33 + .03 * tilt),
            goods,
          ),
        ],
      );
    },
  );
}

Paint _line(double width, [int color = _edge]) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeJoin = StrokeJoin.round
  ..strokeCap = StrokeCap.round
  ..color = Color(color)
  ..strokeWidth = width;

/// Pared, toldo y estante.
void _paintShop(Canvas canvas, Size size) {
  final plan = _Plan(size), inside = plan.inside, board = plan.board;
  canvas.drawRect(Offset.zero & size, flat(0xFFE3F1EA));
  final outline = _line(max(2, board * .28));
  final body = RRect.fromRectAndRadius(plan.shelf, Radius.circular(board));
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
  // El toldo, a rayas y con ondas.
  final tall = plan.awning;
  final count = (size.width / (tall * 1.5)).round(), wide = size.width / count;
  for (var i = 0; i < count; i++) {
    final strip = Path()
      ..moveTo(wide * i, 0)
      ..lineTo(wide * i, tall * .6)
      ..arcToPoint(
        Offset(wide * (i + 1), tall * .6),
        radius: Radius.elliptical(wide / 2, tall * .4),
        clockwise: false,
      )
      ..lineTo(wide * (i + 1), 0)
      ..close();
    canvas
      ..drawPath(strip, flat(i.isEven ? 0xFFE98B7E : 0xFFFFF6EC))
      ..drawPath(strip, _line(max(1.5, tall * .035), 0xFFB9695E));
  }
}

/// El mostrador, con un platito para la moneda.
void _paintCounter(Canvas canvas, Size size) {
  final plan = _Plan(size), top = plan.counter, coin = plan.coin;
  final dish = Rect.fromCenter(
    center: coin.center,
    width: coin.width * 1.45,
    height: coin.width * 1.45,
  );
  final edge = max(4.0, size.height * .022);
  canvas
    ..drawRect(Rect.fromLTRB(0, top, size.width, size.height), flat(0xFFE8B27A))
    ..drawRect(Rect.fromLTWH(0, top, size.width, edge), flat(_wood))
    ..drawLine(
      Offset(0, top),
      Offset(size.width, top),
      _line(max(2, edge * .3)),
    )
    ..drawOval(dish, flat(0xFFD39A60))
    ..drawOval(dish.deflate(dish.width * .06), flat(0xFFF3D3AC));
}

class _PaperPainter extends CustomPainter {
  const _PaperPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final paper = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height * .1),
    );
    canvas
      ..drawRRect(paper, flat(0xFFFFFFFF))
      ..drawRRect(paper, _line(max(1.5, size.height * .02), 0xFF9FB0A8));
    for (final x in [1.15, 2.15]) {
      final at = size.width * x / 3.3;
      canvas.drawLine(
        Offset(at, size.height * .16),
        Offset(at, size.height * .84),
        _line(max(1, size.height * .012), 0xFFD5DEDA),
      );
    }
  }

  @override
  bool shouldRepaint(_PaperPainter old) => false;
}

/// Ya está en la cesta.
class _TickPainter extends CustomPainter {
  const _TickPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final tick = Path()
      ..moveTo(side * .26, side * .54)
      ..lineTo(side * .44, side * .72)
      ..lineTo(side * .76, side * .3);
    canvas
      ..drawPath(tick, _line(side * .16, 0xFFFFFFFF))
      ..drawPath(tick, _line(side * .1, 0xFF2E8B57));
  }

  @override
  bool shouldRepaint(_TickPainter old) => false;
}

/// Moneda sin país: dorada y con una estrella.
class _CoinPainter extends CustomPainter {
  const _CoinPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.width / 2, center = size.center(Offset.zero);
    if (radius < 1) return;
    final star = Path();
    for (var i = 0; i < 10; i++) {
      final angle = -pi / 2 + i * pi / 5;
      final point =
          center +
          Offset(cos(angle), sin(angle)) * radius * (i.isEven ? .5 : .22);
      i == 0
          ? star.moveTo(point.dx, point.dy)
          : star.lineTo(point.dx, point.dy);
    }
    star.close();
    canvas
      ..drawCircle(center, radius * .95, flat(0xFFFFD21F))
      ..drawCircle(center, radius * .95, _line(radius * .1, 0xFF1E1E1E))
      ..drawCircle(center, radius * .72, _line(radius * .05, 0xFFC79A00))
      ..drawPath(star, flat(0xFFC79A00));
  }

  @override
  bool shouldRepaint(_CoinPainter old) => false;
}
