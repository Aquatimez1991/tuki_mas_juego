import 'dart:math';
import 'package:flutter/material.dart';
import '../app/picto_button.dart';
import '../app/theme.dart';
import '../core/picto.dart';

/// Piezas de las escenas hechas con pictogramas.
ImageProvider symbol(int id) => AssetImage('assets/pictograms/$id.png');

/// Carga las imágenes antes de hacer falta: nada llega sin dibujo.
class Preloaded extends StatefulWidget {
  final Iterable<ImageProvider?> images;
  final Widget child;
  const Preloaded(this.images, {super.key, required this.child});
  @override
  State<Preloaded> createState() => _PreloadedState();
}

class _PreloadedState extends State<Preloaded> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    for (final image in widget.images.nonNulls) {
      precacheImage(image, context, onError: (_, _) {});
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Cuadrado de lado [side] con centro en [center].
Widget at(Offset center, double side, Widget child, {Key? key}) => Positioned(
  key: key,
  left: center.dx - side / 2,
  top: center.dy - side / 2,
  width: side,
  height: side,
  child: child,
);

/// Símbolo o foto. Las fotos van en una tarjeta, como en su tablero.
class Food extends StatelessWidget {
  final Picto picto;
  const Food(this.picto, {super.key});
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

/// Cesta con lo que se ha cosechado o comprado. Lo último queda encima.
class Basket extends StatelessWidget {
  static const picture = 3012;

  /// Centro de cada cosa, de abajo arriba, y su lado. En la cesta, de 0 a 1.
  static const _slots = [
    Offset(.3, .47),
    Offset(.68, .47),
    Offset(.49, .49),
    Offset(.38, .35),
    Offset(.6, .35),
    Offset(.49, .24),
  ];
  static const item = .3;

  /// Dónde cae lo que hace el número [index].
  static Offset slot(int index) => _slots[index % _slots.length];

  final List<Widget> items;
  const Basket(this.items, {super.key});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final side = box.maxWidth;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: Image(image: symbol(picture))),
          for (var place = 0; place < _slots.length; place++)
            if (_last(place) case final index when index >= 0)
              at(slot(place) * side, item * side, items[index]),
          Positioned.fill(
            child: ClipPath(
              clipper: const _BasketFront(),
              child: Image(image: symbol(picture)),
            ),
          ),
        ],
      );
    },
  );

  /// Lo más nuevo que cayó en [place]; negativo si no hay nada.
  int _last(int place) {
    final rounds = (items.length - 1 - place) ~/ _slots.length;
    return place >= items.length ? -1 : place + rounds * _slots.length;
  }
}

/// Algo asomando de la cesta, tan grande como quepa.
class InBasket extends StatelessWidget {
  final Picto picto;
  const InBasket(this.picto, {super.key});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final side = box.biggest.shortestSide;
      return Center(
        child: SizedBox.square(
          dimension: side,
          child: ClipRect(
            child: Stack(
              children: [
                Positioned(
                  left: side * .08,
                  top: 0,
                  width: side * .84,
                  height: side * .84,
                  child: Food(picto),
                ),
                Positioned(
                  left: 0,
                  top: side * .14,
                  width: side,
                  height: side,
                  child: ClipPath(
                    clipper: const _BasketFront(),
                    child: Image(image: symbol(Basket.picture)),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// La cesta por delante: tapa la parte de abajo de lo que lleva dentro.
class _BasketFront extends CustomClipper<Path> {
  const _BasketFront();
  @override
  Path getClip(Size size) => Path()
    ..moveTo(0, size.height * .44)
    ..lineTo(size.width * .13, size.height * .44)
    ..arcTo(
      Rect.fromLTRB(
        size.width * .13,
        size.height * .3,
        size.width * .87,
        size.height * .58,
      ),
      pi,
      -pi,
      false,
    )
    ..lineTo(size.width, size.height * .44)
    ..lineTo(size.width, size.height)
    ..lineTo(0, size.height)
    ..close();
  @override
  bool shouldReclip(_BasketFront old) => false;
}

/// Globo de quien habla, con la punta hacia su cabeza.
class BubblePainter extends CustomPainter {
  final Offset tip;
  const BubblePainter(this.tip);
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
  bool shouldRepaint(BubblePainter old) => old.tip != tip;
}

/// Decorado quieto: se pinta una vez.
class Backdrop extends StatelessWidget {
  final void Function(Canvas, Size) paint;
  const Backdrop(this.paint, {super.key});
  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(size: Size.infinite, painter: _BackdropPainter(paint)),
    ),
  );
}

class _BackdropPainter extends CustomPainter {
  final void Function(Canvas, Size) draw;
  const _BackdropPainter(this.draw);
  @override
  void paint(Canvas canvas, Size size) => draw(canvas, size);
  @override
  bool shouldRepaint(_BackdropPainter old) => old.draw != draw;
}

Paint flat(int color) => Paint()..color = Color(color);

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
