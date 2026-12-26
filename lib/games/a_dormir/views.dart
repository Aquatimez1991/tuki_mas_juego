import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../core/picto.dart';
import '../activity.dart';
import '../cells.dart';
import '../parts.dart';
import 'bedtime.dart';
import 'sleeper.dart';

const _tub = 2272, _shower = 2370, _towel = 2593, _brush = 2694, _lamp = 4936;
const _tiles = 0xFFDDEDF0, _lilac = 0xFFE9E1F0;
const _wood = 0xFFC98F54;

/// El baño y, a su derecha, el dormitorio: la vista pasa de uno a otro.
class BedtimeScene extends StatelessWidget {
  final BedtimeActivity scene;
  const BedtimeScene(this.scene, {super.key});

  @override
  Widget build(BuildContext context) => Preloaded(
    [
      for (final id in [_tub, _shower, _towel, _brush, _lamp]) symbol(id),
      for (final animal in BedtimeActivity.animals) symbol(animal.symbol),
    ],
    child: LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        Widget room(double away, Widget child) => Positioned(
          left: away * size.width,
          top: 0,
          width: size.width,
          height: size.height,
          child: child,
        );
        return ListenableBuilder(
          listenable: scene,
          builder: (context, _) => Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              if (scene.room < 1) room(-scene.room, _Bathroom(scene, size)),
              if (scene.room > 0) room(1 - scene.room, _Bedroom(scene, size)),
            ],
          ),
        );
      },
    ),
  );
}

bool _isWide(Size size) => size.width > size.height * 1.2;

/// Un animal de pie, con las patas en [feet]. [step] es lo que lleva andado,
/// de 0 a 1.
Widget _standing(
  BedtimeActivity scene,
  Sleeper sleeper, {
  required Offset feet,
  required double side,
  double step = 0,
  double scale = 1,
  double opacity = 1,
}) {
  final animal = sleeper.animal;
  final stride = step <= 0 || step >= 1 ? 0.0 : sin(step * 5 * pi);
  final lift = stride == 0 ? sleeper.jump * .12 : stride.abs() * .05;
  final breath = scene.breath * sin(scene.clock * 2.2);
  return Positioned(
    key: ObjectKey(sleeper),
    left: feet.dx - side / 2,
    top: feet.dy - side * (animal.feet + lift * scale),
    width: side,
    height: side,
    child: Opacity(
      opacity: opacity.clamp(0, 1),
      child: Transform(
        alignment: Alignment(0, animal.feet * 2 - 1),
        transform: Matrix4.diagonal3Values(
          sleeper.turned ? -scale : scale,
          scale * (1 + .014 * breath),
          1,
        )..rotateZ(stride * .03),
        child: Touchable(
          label: animal.label,
          onTap: () => scene.greet(sleeper),
          child: SleeperPicture(
            sleeper,
            clock: scene.clock,
            sparkle: scene.sparkle,
          ),
        ),
      ),
    ),
  );
}

/// Hueco de una puerta, con lo que se ve al otro lado.
class _Doorway extends StatelessWidget {
  final int color;
  final Widget child;
  const _Doorway({required this.color, required this.child});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final edge = max(5.0, box.maxWidth * .07);
      final round = BorderRadius.vertical(
        top: Radius.circular(box.maxWidth * .12),
      );
      return Container(
        decoration: BoxDecoration(color: Color(color), borderRadius: round),
        foregroundDecoration: BoxDecoration(
          borderRadius: round,
          border: Border(
            left: BorderSide(color: const Color(_wood), width: edge),
            top: BorderSide(color: const Color(_wood), width: edge),
            right: BorderSide(color: const Color(_wood), width: edge),
            bottom: BorderSide(color: const Color(_wood), width: edge),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: child,
      );
    },
  );
}

class _Bathroom extends StatelessWidget {
  /// Altura del agua en la imagen de la bañera: de ahí para abajo tapa.
  static const water = .44;
  final BedtimeActivity scene;
  final Size size;
  const _Bathroom(this.scene, this.size);

  bool get _wide => _isWide(size);
  double get _floor => size.height * (_wide ? .66 : .62);
  double get _feet => size.height * .95;
  double get _body => _wide
      ? min(size.width * .3, size.height * .46)
      : min(size.width * .46, size.height * .34);
  double get _matX => size.width * (_wide ? .585 : .66);

  Rect get _bath {
    final side = _wide
        ? min(size.width * .44, size.height * .64)
        : min(size.width * .56, size.height * .42);
    return Rect.fromLTWH(
      _wide ? size.width * .015 : 0,
      size.height * .955 - side * .79,
      side,
      side,
    );
  }

  Rect get _door => _wide
      ? Rect.fromLTRB(
          size.width * .81,
          size.height * .2,
          size.width * .965,
          _floor,
        )
      : Rect.fromLTRB(
          size.width * .7,
          size.height * .17,
          size.width * .96,
          _floor,
        );

  Offset get _hook => _wide
      ? Offset(size.width * .49, size.height * .32)
      : Offset(size.width * .54, size.height * .3);
  double get _cloth => size.height * (_wide ? .34 : .25);
  Offset get _shelf => _wide
      ? Offset(size.width * .69, size.height * .37)
      : Offset(size.width * .3, size.height * .38);
  double get _cup => max(48, size.height * (_wide ? .15 : .1));

  @override
  Widget build(BuildContext context) {
    final guest = scene.guest ?? (scene.room < 1 ? scene.going : null);
    final bath = _bath;
    final soaking = guest != null && guest.tub > .45;
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(
            painter: _BathroomPainter(
              floor: _floor,
              shelf: Rect.fromCenter(
                center: _shelf + Offset(0, _cup * .56),
                width: _cup * 1.7,
                height: max(6, _cup * .13),
              ),
              mat: Rect.fromCenter(
                center: Offset(_matX, _feet),
                width: _body * 1.12,
                height: size.height * .07,
              ),
            ),
          ),
        ),
        _bedroomDoor(),
        _hanging(Words.towel, _hook, _cloth, const _Slice(0, .3)),
        if (scene.towel == 0)
          _hanging(Words.towel, _hook, _cloth, const _Slice(.285, 1)),
        _faucet(bath),
        Positioned.fromRect(
          rect: bath,
          child: Touchable(
            label: scene.setup.picto(Words.shower).text,
            onTap: () => scene.use(Words.shower),
            child: Image(image: symbol(_tub)),
          ),
        ),
        if (soaking) _guest(guest),
        if (guest != null && guest.tub > 0 || scene.foam > 0) _waterFront(bath),
        if (guest != null && !soaking) _guest(guest),
        _cupBack(),
        if (scene.brush == 0) _toothbrush(guest),
        _cupFront(),
        if (scene.brush > 0) _toothbrush(guest),
        if (scene.towel > 0 && guest != null) _drying(guest),
      ],
    );
  }

  Widget _guest(Sleeper guest) {
    final bath = _bath, body = _body;
    if (guest.leave > 0) {
      // Entra por la puerta: se aleja y deja de verse.
      final t = guest.leave, away = ease((t - .45) / .55);
      return _standing(
        scene,
        guest,
        feet: Offset(
          ui.lerpDouble(_matX, _door.center.dx, ease(t))!,
          ui.lerpDouble(_feet, _floor, ease(t))!,
        ),
        side: body,
        step: t,
        scale: 1 - .45 * ease(t),
        opacity: 1.6 * (1 - away),
      );
    }
    final t = guest.tub;
    // La cara, siempre por encima de la espuma.
    final legs = guest.animal.feet - Face.of[guest.animal]!.eye.dy;
    final inside = Offset(
      bath.left + bath.width * .5,
      bath.top + min(bath.width * .6, bath.width * .25 + legs * body * .9),
    );
    return _standing(
      scene,
      guest,
      feet:
          Offset.lerp(Offset(_matX, _feet), inside, ease(t))! -
          Offset(0, sin(pi * t) * body * .42),
      side: body,
      scale: 1 - .1 * ease(t),
    );
  }

  Offset _onGuest(Sleeper guest, Offset place) =>
      Offset(_matX - _body / 2, _feet - guest.animal.feet * _body) +
      place * _body;

  // ---- Puerta al dormitorio

  Widget _bedroomDoor() => Positioned.fromRect(
    rect: _door,
    child: Touchable(
      label: scene.setup.picto(Words.sleep).text,
      onTap: () => scene.use(Words.sleep),
      child: const _Doorway(
        color: _lilac,
        child: CustomPaint(painter: _GlimpsePainter()),
      ),
    ),
  );

  // ---- Ducha

  double get _head => _bath.width * .44;
  Offset get _headAt {
    final top = _bath.top + _bath.width * .6 - _body * .8;
    return Offset(0, max(size.height < 300 ? 8 : 64, top - _head * .85));
  }

  Widget _faucet(Rect bath) => Positioned(
    left: _headAt.dx,
    top: _headAt.dy,
    width: _head,
    height: _head,
    child: IgnorePointer(
      child: ClipPath(
        clipper: const _ShowerHead(),
        child: Image(image: symbol(_shower)),
      ),
    ),
  );

  /// Agua y borde de la bañera por delante de quien se baña, con la espuma.
  Widget _waterFront(Rect bath) => Positioned.fill(
    child: IgnorePointer(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fromRect(
            rect: bath,
            child: ClipRect(
              clipper: const _Slice(water, 1),
              child: Image(image: symbol(_tub)),
            ),
          ),
          Positioned.fill(
            child: CustomPaint(
              painter: _BathPainter(
                bath: bath,
                from: _headAt + const Offset(.42, .36) * _head,
                foam: scene.foam,
                pouring: scene.pouring,
                clock: scene.clock,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  // ---- Toalla

  Widget _hanging(Word word, Offset center, double side, _Slice part) {
    final image = ClipRect(
      clipper: part,
      child: Image(image: symbol(_towel)),
    );
    // Solo se toca la tela, no el aire de los lados.
    return Positioned(
      left: center.dx - side * .3,
      top: center.dy - side / 2,
      width: side * .6,
      height: side,
      child: Touchable(
        label: scene.setup.picto(word).text,
        onTap: () => scene.use(word),
        child: OverflowBox(maxWidth: side, maxHeight: side, child: image),
      ),
    );
  }

  Widget _drying(Sleeper guest) {
    final t = scene.towel, side = _body * .8;
    final swing = t < 1 ? 0.0 : sin(scene.rub * pi * 6);
    final over = _onGuest(guest, Offset(.47, guest.animal.feet - .34));
    return at(
      Offset.lerp(_hook, over, t)! + Offset(swing * _body * .17, 0),
      ui.lerpDouble(_cloth, side, t)!,
      IgnorePointer(
        child: Transform.rotate(
          angle: swing * .14,
          child: ClipRect(
            clipper: const _Slice(.285, 1),
            child: Image(image: symbol(_towel)),
          ),
        ),
      ),
    );
  }

  // ---- Cepillo

  Widget _cupBack() => Positioned.fromRect(
    rect: Rect.fromCenter(
      center: _shelf - Offset(0, _cup * .35),
      width: _cup * 1.3,
      height: _cup * 1.8,
    ),
    child: Touchable(
      label: scene.setup.picto(Words.teeth).text,
      onTap: () => scene.use(Words.teeth),
      child: const SizedBox.expand(),
    ),
  );

  Widget _cupFront() => at(
    _shelf,
    _cup,
    const IgnorePointer(child: CustomPaint(painter: _CupPainter())),
  );

  /// De pie en su vaso o, reflejado, con las cerdas en la boca.
  Widget _toothbrush(Sleeper? guest) {
    const bristles = Offset(.14, .52);
    final t = scene.brush;
    // Sin sitio a la derecha, el mango cuelga hacia abajo.
    final held = _wide ? 0.0 : 1.1;
    final rest = _cup * 1.7, side = ui.lerpDouble(rest, _body * .52, t)!;
    var center = _shelf - Offset(-_cup * .02, _cup * .42);
    if (guest != null && t > 0) {
      final scrub = t < 1 ? 0.0 : sin(scene.rub * pi * 14) * _body * .025;
      final mouth = _onGuest(guest, Face.of[guest.animal]!.mouth);
      final arm = bristles - const Offset(.5, .5);
      final there =
          mouth +
          Offset(scrub, 0) -
          Offset(
                arm.dx * cos(held) - arm.dy * sin(held),
                arm.dx * sin(held) + arm.dy * cos(held),
              ) *
              side;
      center = Offset.lerp(center, there, t)!;
    }
    return at(
      center,
      side,
      IgnorePointer(
        child: Transform.rotate(
          angle: ui.lerpDouble(1.84, held, t)!,
          child: Stack(
            clipBehavior: Clip.none,
            fit: StackFit.expand,
            children: [
              Transform.flip(flipX: true, child: Image(image: symbol(_brush))),
              if (t == 1)
                CustomPaint(painter: _FoamPainter(bristles, scene.rub)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Franja de una imagen, de arriba abajo.
class _Slice extends CustomClipper<Rect> {
  final double from, to;
  const _Slice(this.from, this.to);
  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, size.height * from, size.width, size.height * to);
  @override
  bool shouldReclip(_Slice old) => old.from != from || old.to != to;
}

/// La alcachofa sin el agua que trae dibujada el símbolo.
class _ShowerHead extends CustomClipper<Path> {
  const _ShowerHead();
  @override
  Path getClip(Size size) {
    final side = size.width;
    return Path()
      ..lineTo(side * .56, 0)
      ..lineTo(side * .535, side * .25)
      ..quadraticBezierTo(side * .52, side * .42, side * .33, side * .47)
      ..lineTo(0, side * .47)
      ..close();
  }

  @override
  bool shouldReclip(_ShowerHead old) => false;
}

class _BathroomPainter extends CustomPainter {
  final double floor;
  final Rect shelf, mat;
  const _BathroomPainter({
    required this.floor,
    required this.shelf,
    required this.mat,
  });
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, flat(_tiles));
    final joint = flat(0xFFCBE0E4)..strokeWidth = max(2, size.height * .006);
    final tile = size.height * .11;
    for (var y = floor - tile; y > -tile; y -= tile) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), joint);
    }
    for (var x = tile * .5; x < size.width; x += tile) {
      canvas.drawLine(Offset(x, 0), Offset(x, floor), joint);
    }
    canvas
      ..drawRect(
        Rect.fromLTRB(0, floor, size.width, size.height),
        flat(0xFFF1E9DB),
      )
      ..drawRect(
        Rect.fromLTWH(0, floor, size.width, max(5, size.height * .016)),
        flat(0xFFB8D3D8),
      )
      ..drawOval(mat, flat(0xFFF2C1B6))
      ..drawOval(mat.deflate(mat.height * .18), flat(0xFFF7D5CD))
      ..drawRRect(
        RRect.fromRectAndRadius(shelf, Radius.circular(shelf.height * .3)),
        flat(_wood),
      );
  }

  @override
  bool shouldRepaint(_BathroomPainter old) =>
      old.floor != floor || old.shelf != shelf || old.mat != mat;
}

/// Lo que se ve del dormitorio: la luna y una cama.
class _GlimpsePainter extends CustomPainter {
  const _GlimpsePainter();
  @override
  void paint(Canvas canvas, Size size) {
    final wide = size.width;
    canvas.drawRect(
      Rect.fromLTRB(0, size.height * .86, wide, size.height),
      flat(0xFFDCCBB8),
    );
    final glass = Rect.fromCenter(
      center: Offset(wide * .5, size.height * .24),
      width: wide * .52,
      height: wide * .46,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(glass, Radius.circular(wide * .06)),
      flat(0xFF55639B),
    );
    _paintMoon(canvas, glass.center, wide * .15);
    final bed = Rect.fromLTRB(
      wide * .18,
      size.height * .46,
      wide * .82,
      size.height * .95,
    );
    canvas
      ..save()
      ..translate(bed.left, bed.top);
    const _BedPainter(0, front: false).paint(canvas, bed.size);
    const _BedPainter(0, front: true).paint(canvas, bed.size);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlimpsePainter old) => false;
}

class _BathPainter extends CustomPainter {
  final Rect bath;
  final Offset from;
  final double foam, clock;
  final bool pouring;
  const _BathPainter({
    required this.bath,
    required this.from,
    required this.foam,
    required this.pouring,
    required this.clock,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final side = bath.width;
    final surface = bath.top + side * _Bathroom.water;
    if (pouring) {
      final drop = flat(0xFF6BB8D9);
      for (var i = 0; i < 21; i++) {
        final lane = i % 7 / 6, t = (clock * 1.3 + i * .37) % 1;
        final start = from + Offset(side * .06 * lane, side * .06 * (1 - lane));
        final end = Offset(bath.left + side * (.24 + .56 * lane), surface);
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(
              ui.lerpDouble(start.dx, end.dx, t)!,
              ui.lerpDouble(start.dy, end.dy, t * (.45 + .55 * t))!,
            ),
            width: side * .018,
            height: side * .045,
          ),
          drop,
        );
      }
    }
    if (foam <= 0) return;
    for (var i = 0; i < 13; i++) {
      final wobble = sin(clock * 2.2 + i * 1.9) * side * .006;
      paintBubble(
        canvas,
        Offset(
          bath.left + side * (.15 + .064 * i),
          surface - side * (i.isEven ? .004 : .03) * foam + wobble,
        ),
        side * (.034 + .013 * (i * 7 % 4)) * foam,
      );
    }
  }

  @override
  bool shouldRepaint(_BathPainter old) => true;
}

class _FoamPainter extends CustomPainter {
  final Offset bristles;
  final double t;
  const _FoamPainter(this.bristles, this.t);
  @override
  void paint(Canvas canvas, Size size) {
    final grown = ease(t * 4) * (t > .9 ? (1 - t) * 10 : 1);
    if (grown <= 0) return;
    for (final (x, y, radius) in const [
      (-.09, .02, .05),
      (.0, .07, .06),
      (.09, .01, .045),
      (-.02, -.05, .04),
      (.07, .1, .035),
    ]) {
      paintBubble(
        canvas,
        (bristles + Offset(x, y)) * size.width,
        radius * size.width * grown,
      );
    }
  }

  @override
  bool shouldRepaint(_FoamPainter old) => old.t != t;
}

/// Vaso transparente: se ve el mango dentro.
class _CupPainter extends CustomPainter {
  const _CupPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final side = size.width;
    final cup = Path()
      ..moveTo(side * .2, side * .08)
      ..lineTo(side * .8, side * .08)
      ..lineTo(side * .7, side * .98)
      ..lineTo(side * .3, side * .98)
      ..close();
    canvas
      ..drawPath(cup, flat(0xB3BFE3F0))
      ..drawPath(
        cup,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = max(2, side * .045),
      );
  }

  @override
  bool shouldRepaint(_CupPainter old) => false;
}

// ---- Dormitorio

class _Bedroom extends StatelessWidget {
  final BedtimeActivity scene;
  final Size size;
  const _Bedroom(this.scene, this.size);

  bool get _wide => _isWide(size);
  double get _floor => size.height * (_wide ? .64 : .48);
  double get _bedWide => size.width * (_wide ? .215 : .29);
  Rect _bed(int index) => Rect.fromCenter(
    center: Offset(
      size.width * (_wide ? .32 + .25 * index : .18 + .32 * index),
      size.height * (_wide ? .69 : .745),
    ),
    width: _bedWide,
    height: size.height * (_wide ? .54 : .43),
  );
  double get _body => _bedWide * (_wide ? 1.15 : 1.25);

  Rect get _door => _wide
      ? Rect.fromLTRB(
          size.width * .025,
          size.height * .17,
          size.width * .175,
          _floor,
        )
      : Rect.fromLTRB(
          size.width * .04,
          size.height * .16,
          size.width * .31,
          _floor,
        );
  Rect get _window => _wide
      ? Rect.fromLTWH(
          size.width * .34,
          size.height * .07,
          size.height * .36,
          size.height * .29,
        )
      : Rect.fromLTWH(
          size.width * .39,
          size.height * .16,
          size.width * .28,
          size.height * .19,
        );
  double get _lampSide => size.height * (_wide ? .26 : .18);
  Offset get _lampAt => _wide
      ? Offset(size.width * .8, size.height * .215)
      : Offset(size.width * .84, size.height * .265);

  @override
  Widget build(BuildContext context) {
    final going = scene.going, night = scene.night;
    final sleepers = [...scene.beds];
    if (going != null && going.tucked >= .5) {
      sleepers[sleepers.indexOf(null)] = going;
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(
            painter: _BedroomPainter(
              floor: _floor,
              shelf: Rect.fromCenter(
                center: _lampAt + Offset(0, _lampSide * .475),
                width: _lampSide * .9,
                height: max(6, _lampSide * .07),
              ),
              lamp: _lampAt,
              glow: _lampSide * .85,
              light: 1 - night,
            ),
          ),
        ),
        _bathroomDoor(),
        IgnorePointer(
          child: Stack(
            children: [at(_lampAt, _lampSide, Image(image: symbol(_lamp)))],
          ),
        ),
        for (final (index, sleeper) in sleepers.indexed)
          ..._place(index, sleeper),
        if (going != null && going.tucked < .5) _walker(going),
        if (night > 0)
          IgnorePointer(
            child: ColoredBox(
              color: const Color(0xFF1D2752).withValues(alpha: .34 * night),
            ),
          ),
        Positioned.fromRect(
          rect: _window,
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(painter: _WindowPainter(night)),
            ),
          ),
        ),
        for (final (index, sleeper) in sleepers.indexed)
          if (sleeper != null && sleeper.asleep >= 1)
            Positioned.fromRect(
              rect: _bed(index),
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _SnorePainter(scene.clock + index * .7, night),
                ),
              ),
            ),
      ],
    );
  }

  /// Quien espera su turno se asoma desde el baño.
  Widget _bathroomDoor() {
    final door = _door, guest = scene.guest;
    final view = _Doorway(
      color: _tiles,
      child: guest == null
          ? const SizedBox.expand()
          : LayoutBuilder(
              builder: (context, box) {
                final side = box.maxWidth * 1.7, head = guest.animal.head;
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left:
                          box.maxWidth * (.62 - 1.3 * (1 - scene.peek)) -
                          head.dx * side,
                      top:
                          box.maxHeight * .95 -
                          side * (guest.animal.feet + guest.jump * .1),
                      width: side,
                      height: side,
                      child: SleeperPicture(guest, clock: scene.clock),
                    ),
                  ],
                );
              },
            ),
    );
    return Positioned.fromRect(
      rect: door,
      child: guest == null
          ? IgnorePointer(child: view)
          : Touchable(
              label: 'Ir al baño con ${guest.animal.label}',
              onTap: scene.back,
              child: view,
            ),
    );
  }

  Widget _walker(Sleeper going) {
    final bed = _bed(scene.beds.indexOf(null));
    final t = going.walk, near = ease(t / .4);
    final foot = Offset(bed.center.dx, size.height * .985);
    final climb = ease(going.tucked * 2);
    return _standing(
      scene,
      going,
      feet:
          Offset.lerp(
            Offset(_door.center.dx, _floor),
            foot,
            // Primero se acerca y después va hacia su cama.
            0,
          )! +
          Offset(
            (foot.dx - _door.center.dx) * ease(t),
            (foot.dy - _floor) * near - climb * bed.height * .4,
          ),
      side: _body,
      step: t,
      scale: (.55 + .45 * near) * (1 - .25 * climb),
      opacity: min(t * 6, 2 * (1 - climb)),
    );
  }

  /// Cama y, si hay alguien, su cabeza en la almohada.
  List<Widget> _place(int index, Sleeper? sleeper) {
    final bed = _bed(index), wide = bed.width;
    Widget layer(Widget child) => Positioned.fromRect(rect: bed, child: child);
    final breath =
        (sleeper == null ? 0 : 1) *
        scene.breath *
        sin(scene.clock * 1.5 + index);
    return [
      layer(
        IgnorePointer(
          child: CustomPaint(painter: _BedPainter(index, front: false)),
        ),
      ),
      if (sleeper != null) layer(_head(sleeper, wide)),
      layer(
        IgnorePointer(
          child: CustomPaint(
            painter: _BedPainter(
              index,
              front: true,
              lump: sleeper == null
                  ? 0
                  : (ease(sleeper.tucked * 2 - 1) + .12 * breath),
            ),
          ),
        ),
      ),
    ];
  }

  Widget _head(Sleeper sleeper, double wide) {
    final picture = wide * 1.55, head = sleeper.animal.head;
    // La cabeza en la almohada y, sobre todo, la cara fuera de la manta.
    final top = min(
      wide * .16 - head.dy * picture,
      wide * .3 - Face.of[sleeper.animal]!.eye.dy * picture,
    );
    final sunk = 1 - ease(sleeper.tucked * 2 - 1);
    return Touchable(
      label: sleeper.asleep >= .5
          ? '${sleeper.animal.label} duerme'
          : sleeper.animal.label,
      onTap: () => scene.greet(sleeper),
      child: ClipRect(
        clipper: _Pillow(wide),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: wide * .6 - head.dx * picture,
              top: top + wide * (sunk * .55 - sleeper.jump * .06),
              width: picture,
              height: picture,
              child: SleeperPicture(sleeper),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lo que asoma de la cama: hasta la manta y sin salirse por los lados.
class _Pillow extends CustomClipper<Rect> {
  final double wide;
  const _Pillow(this.wide);
  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(wide * .05, -wide * .3, wide * .95, wide * .62);
  @override
  bool shouldReclip(_Pillow old) => old.wide != wide;
}

/// Cama de frente: cabecero, almohada y manta, cada una de un color.
class _BedPainter extends CustomPainter {
  static const _blankets = [0xFF7DB98B, 0xFF7FAFD6, 0xFFE59A9A];
  static const _folds = [0xFFB9DDBF, 0xFFBAD6EC, 0xFFF4C8C6];
  final int index;
  final bool front;

  /// Bulto de quien está dentro.
  final double lump;
  const _BedPainter(this.index, {required this.front, this.lump = 0});

  @override
  void paint(Canvas canvas, Size size) {
    final wide = size.width, end = size.height;
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = max(2, wide * .022);
    void shape(Path path, int color) => canvas
      ..drawPath(path, flat(color))
      ..drawPath(path, edge);
    Path box(double left, double top, double right, double bottom, double r) =>
        Path()..addRRect(
          RRect.fromLTRBR(left, top, right, bottom, Radius.circular(r)),
        );
    if (!front) {
      shape(box(wide * .01, 0, wide * .99, wide * .72, wide * .13), 0xFFDE9450);
      shape(
        box(wide * .05, wide * .12, wide * .95, end - 2, wide * .07),
        0xFFFFFFFF,
      );
      shape(
        box(wide * .12, wide * .16, wide * .88, wide * .52, wide * .1),
        0xFFE3F1F7,
      );
      return;
    }
    final top = wide * .56, rise = wide * .16 * lump;
    Path cover(double from, double to) => Path()
      ..moveTo(wide * .02, from)
      ..quadraticBezierTo(wide * .5, from - rise, wide * .98, from)
      ..lineTo(wide * .98, to)
      ..lineTo(wide * .02, to)
      ..close();
    shape(cover(top, end - 1), _blankets[index % 3]);
    shape(cover(top, top + wide * .13), _folds[index % 3]);
  }

  @override
  bool shouldRepaint(_BedPainter old) =>
      old.lump != lump || old.index != index || old.front != front;
}

/// Tres «z» que suben despacio.
class _SnorePainter extends CustomPainter {
  final double clock, night;
  const _SnorePainter(this.clock, this.night);
  @override
  void paint(Canvas canvas, Size size) {
    final wide = size.width;
    for (var i = 0; i < 3; i++) {
      final t = (i / 3 + .12 + clock * .22) % 1;
      final side = wide * (.05 + .06 * t);
      final from = Offset(wide * (.84 + .1 * t), wide * (.12 - .34 * t));
      canvas.drawPath(
        Path()
          ..moveTo(from.dx, from.dy)
          ..relativeLineTo(side, 0)
          ..relativeLineTo(-side, side)
          ..relativeLineTo(side, 0),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..strokeWidth = max(2, wide * .018)
          ..color = Color.lerp(
            const Color(0xFF55639B),
            Colors.white,
            night,
          )!.withValues(alpha: min(1, (1 - t) * 3)),
      );
    }
  }

  @override
  bool shouldRepaint(_SnorePainter old) =>
      old.clock != clock || old.night != night;
}

class _BedroomPainter extends CustomPainter {
  final double floor, glow, light;
  final Rect shelf;
  final Offset lamp;
  const _BedroomPainter({
    required this.floor,
    required this.shelf,
    required this.lamp,
    required this.glow,
    required this.light,
  });
  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..drawRect(Offset.zero & size, flat(_lilac))
      ..drawRect(
        Rect.fromLTRB(0, floor, size.width, size.height),
        flat(0xFFDCCBB8),
      )
      ..drawRect(
        Rect.fromLTWH(0, floor, size.width, max(5, size.height * .016)),
        flat(0xFFCDBFDA),
      )
      ..drawCircle(
        lamp,
        glow,
        Paint()
          ..shader = ui.Gradient.radial(lamp, glow, [
            const Color(0xFFFFE9A3).withValues(alpha: .95 * light),
            const Color(0xFFFFE9A3).withValues(alpha: 0),
          ]),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(shelf, Radius.circular(shelf.height * .3)),
        flat(_wood),
      );
  }

  @override
  bool shouldRepaint(_BedroomPainter old) =>
      old.light != light || old.floor != floor || old.glow != glow;
}

void _paintMoon(Canvas canvas, Offset center, double radius) {
  Path disc(Offset at) =>
      Path()..addOval(Rect.fromCircle(center: at, radius: radius));
  canvas.drawPath(
    Path.combine(
      PathOperation.difference,
      disc(center),
      disc(center + Offset(radius * .55, -radius * .25)),
    ),
    flat(0xFFFFF0B8),
  );
}

/// Atardece y, con todos en la cama, salen la luna y las estrellas.
class _WindowPainter extends CustomPainter {
  final double night;
  const _WindowPainter(this.night);
  @override
  void paint(Canvas canvas, Size size) {
    final wide = size.width, bar = wide * .05;
    final frame = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(wide * .06),
    );
    final glass = (Offset.zero & size).deflate(bar);
    canvas
      ..drawRRect(
        frame,
        Paint()
          ..color = Color.lerp(
            const Color(0xFFFFFDF8),
            const Color(0xFFB9B9D2),
            night,
          )!,
      )
      ..save()
      ..clipRect(glass)
      ..drawRect(
        glass,
        Paint()
          ..color = Color.lerp(
            const Color(0xFFF9D3BE),
            const Color(0xFF2C3870),
            night,
          )!,
      );
    // El sol se esconde mientras sube la luna.
    canvas.drawCircle(
      Offset(wide * .3, size.height * (.66 + .6 * night)),
      wide * .13,
      flat(0xFFFFB877),
    );
    if (night > 0) {
      _paintMoon(
        canvas,
        Offset(wide * .68, size.height * (1.3 - .92 * night)),
        wide * .15,
      );
      final star = Paint()
        ..color = const Color(0xFFFFF6D5).withValues(alpha: night);
      for (final (x, y, radius) in const [
        (.2, .25, .018),
        (.36, .5, .014),
        (.16, .68, .014),
        (.46, .2, .014),
        (.84, .72, .018),
      ]) {
        canvas.drawCircle(
          Offset(wide * x, size.height * y),
          wide * radius,
          star,
        );
      }
    }
    canvas
      ..restore()
      ..drawRect(
        Rect.fromCenter(
          center: size.center(Offset.zero),
          width: bar * .7,
          height: size.height,
        ),
        Paint()
          ..color = Color.lerp(
            const Color(0xFFFFFDF8),
            const Color(0xFFB9B9D2),
            night,
          )!,
      );
  }

  @override
  bool shouldRepaint(_WindowPainter old) => old.night != night;
}
