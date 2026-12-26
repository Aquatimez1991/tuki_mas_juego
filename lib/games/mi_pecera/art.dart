import 'dart:math';
import 'package:flutter/material.dart';
import '../../core/tank.dart';

const ink = Color(0xFF26343F);

/// Hoja donde se pinta un pez, con la cabeza a la derecha.
const sheet = Size(720, 460);

/// Grosor del pincel, del borde y margen para que el borde quepa.
const brush = 34.0, _edge = 14.0, margin = 26.0;

/// Trazado con órdenes M, L, C y Z de SVG, siempre absolutas.
Path trace(String data) {
  final path = Path();
  final parts = [
    for (final match in RegExp(r'[MLCZ]|-?[\d.]+').allMatches(data)) match[0]!,
  ];
  var i = 0;
  var order = 'M';
  double next() => double.parse(parts[i++]);
  while (i < parts.length) {
    if ('MLCZ'.contains(parts[i])) order = parts[i++];
    switch (order) {
      case 'M':
        path.moveTo(next(), next());
      case 'L':
        path.lineTo(next(), next());
      case 'C':
        path.cubicTo(next(), next(), next(), next(), next(), next());
      default:
        path.close();
    }
  }
  return path;
}

class FishShape {
  final String name;

  /// Largo comparado con un pez corriente.
  final double size;
  final Offset eye, smile;
  final Path body, lines;
  FishShape(
    this.name,
    this.size,
    this.eye,
    this.smile,
    List<String> parts,
    String lines, {
    Path? extra,
  }) : body = [
         for (final part in parts) trace(part),
         ?extra,
       ].reduce((a, b) => Path.combine(PathOperation.union, a, b)),
       lines = trace(lines);

  static final all = {
    FishKind.round: FishShape(
      'Pez',
      1,
      const Offset(515, 195),
      const Offset(562, 246),
      [
        'M330 110 C360 30 450 14 508 52 C496 92 480 118 460 130 Z',
        'M376 350 C356 418 398 448 446 440 C456 400 456 366 440 340 Z',
        'M226 230 C160 124 78 84 38 104 C72 176 72 284 38 356 C78 376 160 336 226 230 Z',
        'M190 230 C190 146 290 82 400 82 C530 82 612 152 612 230 C612 308 530 378 400 378 C290 378 190 314 190 230 Z',
      ],
      'M448 118 C486 180 486 282 448 344 M70 146 C104 170 130 194 150 218 M70 314 C104 290 130 266 150 242 M388 66 L402 96 M444 50 L446 92 M404 404 L400 384',
    ),
    FishKind.angel: FishShape(
      'Pez ángel',
      1,
      const Offset(488, 200),
      const Offset(532, 246),
      [
        'M476 130 C410 50 310 6 226 12 C272 74 288 136 300 190 Z',
        'M476 330 C410 410 310 454 226 448 C272 386 288 324 300 270 Z',
        'M262 230 C206 172 132 142 86 154 C120 206 120 254 86 306 C132 318 206 288 262 230 Z',
        'M224 230 C250 146 330 104 416 104 C516 104 578 164 584 230 C578 296 516 356 416 356 C330 356 250 314 224 230 Z',
      ],
      'M426 124 C458 186 458 274 426 336 M282 44 C312 82 330 112 340 138 M282 416 C312 378 330 348 340 322 M116 186 C146 198 168 210 186 224 M116 274 C146 262 168 250 186 236',
    ),
    FishKind.shark: FishShape(
      'Tiburón',
      1.4,
      const Offset(586, 204),
      const Offset(634, 262),
      [
        'M350 160 C368 92 402 44 446 26 C444 80 462 124 496 156 Z',
        'M430 292 C414 350 374 396 322 414 C326 366 334 326 346 288 Z',
        'M160 240 C124 172 76 112 22 80 C46 144 54 196 52 238 C54 284 46 324 32 364 C86 344 132 300 160 240 Z',
        'M96 238 C196 164 330 128 462 132 C574 136 662 180 698 232 C660 292 560 326 440 326 C318 326 206 300 96 238 Z',
      ],
      'M506 194 C518 218 518 248 506 272 M480 190 C492 216 492 250 480 276 M454 188 C466 216 466 252 454 280 M426 74 L436 116',
    ),
    FishKind.puffer: FishShape(
      'Pez globo',
      .95,
      const Offset(470, 178),
      const Offset(530, 238),
      [
        'M240 232 C190 178 140 158 96 160 C118 204 118 260 96 304 C140 306 190 286 240 232 Z',
        'M218 232 C218 136 296 68 386 68 C476 68 554 136 554 232 C554 328 476 396 386 396 C296 396 218 328 218 232 Z',
      ],
      'M296 206 C262 222 262 246 296 262 M330 214 L330 254 M130 192 L176 218 M130 272 L176 246 M280 330 C340 366 430 366 490 330',
      extra: _spikes(const Offset(386, 232), 166, 202, 22),
    ),
    FishKind.tuna: FishShape(
      'Atún',
      1.15,
      const Offset(566, 208),
      const Offset(616, 246),
      [
        'M290 172 C326 88 470 72 536 112 C532 146 520 166 500 182 Z',
        'M392 300 C372 366 414 396 466 386 C478 350 478 322 466 296 Z',
        'M196 234 C146 164 84 122 36 124 C78 196 78 274 36 344 C84 346 146 304 196 234 Z',
        'M150 234 C220 166 330 138 440 138 C570 138 664 182 672 236 C664 290 570 330 440 330 C330 330 220 302 150 234 Z',
      ],
      'M508 156 C534 206 534 264 508 314 M66 158 C98 180 122 202 140 224 M66 310 C98 288 122 266 140 244 M356 114 L372 142 M430 98 L436 136',
    ),
    FishKind.sword: FishShape(
      'Pez espada',
      1.25,
      const Offset(486, 206),
      const Offset(528, 254),
      [
        'M500 198 C580 212 650 224 716 236 C650 246 580 254 500 262 Z',
        'M240 184 C236 88 306 24 396 34 C436 70 462 120 470 178 Z',
        'M328 306 C316 356 346 394 394 396 C394 362 402 334 416 306 Z',
        'M186 236 C156 158 96 92 18 62 C56 116 78 176 80 236 C78 296 56 354 18 408 C96 380 156 314 186 236 Z',
        'M120 236 C200 170 300 144 400 146 C490 150 552 188 572 236 C552 286 490 322 400 324 C300 326 200 302 120 236 Z',
      ],
      'M432 166 C458 208 458 266 432 306 M300 142 L292 84 M350 138 L352 62 M398 140 L408 76 M62 116 C88 148 106 180 118 212 M62 356 C88 324 106 292 118 260',
    ),
    FishKind.betta: FishShape(
      'Pez betta',
      1.1,
      const Offset(558, 206),
      const Offset(604, 250),
      [
        'M330 176 C292 96 326 34 390 16 C402 46 440 38 470 58 C496 98 506 140 504 176 Z',
        'M330 292 C286 354 296 418 340 446 C368 422 402 432 432 410 C474 380 498 338 504 292 Z',
        'M310 236 C240 124 126 48 38 58 C66 104 42 146 22 186 C50 216 50 252 22 284 C42 324 66 366 38 412 C126 424 240 348 310 236 Z',
        'M256 236 C310 168 400 140 490 146 C582 152 642 190 652 236 C642 284 582 322 490 326 C400 332 310 304 256 236 Z',
      ],
      'M500 164 C528 208 528 264 500 308 M96 108 C152 148 196 184 234 220 M72 236 L214 236 M96 364 C152 324 196 288 234 252 M376 60 L386 134 M438 70 L438 132 M350 412 L384 340 M428 388 L442 338',
    ),
    FishKind.free: FishShape(
      'Hoja en blanco',
      1,
      Offset.zero,
      Offset.zero,
      const ['M0 0'],
      '',
    ),
  };

  static Path _spikes(Offset center, double inner, double outer, int count) =>
      Path()..addPolygon([
        for (var i = 0; i < count * 2; i++)
          center +
              Offset.fromDirection(pi * i / count, i.isEven ? outer : inner),
      ], true);
}

Paint _line(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

void _stroke(Canvas canvas, Stroke stroke, Color color, double width) {
  if (stroke.points.length == 1) {
    canvas.drawCircle(stroke.points.first, width / 2, Paint()..color = color);
  } else {
    canvas.drawPath(
      Path()..addPolygon(stroke.points, false),
      _line(color, width),
    );
  }
}

/// El pez en las medidas de la hoja, sin la cara.
void paintFish(Canvas canvas, Fish fish) {
  final base = Paint()..color = Color(fish.base);
  if (fish.kind == FishKind.free) {
    // Lo que encierra cada trazo también es pez: así no queda transparente.
    final inside = [
      for (final stroke in fish.strokes)
        Path()..addPolygon(stroke.points, true),
    ];
    for (final (i, stroke) in fish.strokes.indexed) {
      canvas.drawPath(inside[i], _line(ink, _edge));
      _stroke(canvas, stroke, ink, brush + _edge);
    }
    for (final path in inside) {
      canvas.drawPath(path, base);
    }
    for (final stroke in fish.strokes) {
      _stroke(canvas, stroke, Color(stroke.color), brush);
    }
    return;
  }
  final shape = FishShape.all[fish.kind]!;
  canvas
    ..drawPath(shape.body, _line(ink, _edge))
    ..save()
    ..clipPath(shape.body)
    ..drawPath(shape.body, base);
  for (final stroke in fish.strokes) {
    _stroke(canvas, stroke, Color(stroke.color), brush);
  }
  canvas
    ..drawPath(shape.lines, _line(ink.withValues(alpha: .32), 7))
    ..restore();
}

/// Ojo y sonrisa. En la hoja en blanco, la cabeza es el lado derecho de lo
/// pintado y solo lleva ojo.
({Offset eye, Offset? smile})? faceOf(Fish fish) {
  if (fish.kind != FishKind.free) {
    final shape = FishShape.all[fish.kind]!;
    return (eye: shape.eye, smile: shape.smile);
  }
  final points = [for (final stroke in fish.strokes) ...stroke.points];
  if (points.isEmpty) return null;
  final xs = points.map((p) => p.dx);
  final left = xs.reduce(min), right = xs.reduce(max);
  final head = left + (right - left) * .8;
  final near = points.where((p) => p.dx >= head - brush).map((p) => p.dy);
  final top = near.reduce(min), bottom = near.reduce(max);
  return (eye: Offset(head, top + (bottom - top) * .38), smile: null);
}

void paintEye(Canvas canvas, Offset at, {bool happy = false}) {
  if (happy) {
    canvas.drawArc(
      Rect.fromCenter(center: at + const Offset(0, 8), width: 40, height: 40),
      pi * 1.1,
      pi * .8,
      false,
      _line(ink, 9),
    );
    return;
  }
  canvas
    ..drawOval(
      Rect.fromCenter(center: at, width: 34, height: 42),
      Paint()..color = ink,
    )
    ..drawCircle(at + const Offset(5, 8), 6, Paint()..color = Colors.white);
}

void paintSmile(Canvas canvas, Offset at) => canvas.drawArc(
  Rect.fromCircle(center: at - const Offset(14, 12), radius: 22),
  .35,
  1.4,
  false,
  _line(ink, 7),
);

class DecorShape {
  final String name;

  /// Lado comparado con el largo de un pez.
  final double size;

  /// Sitio al ponerlo: los altos detrás y cada uno en su hueco.
  final Offset home;
  final List<({Path path, Color color, double line})> _parts;
  DecorShape(this.name, this.size, this.home, List<(String, int, double)> parts)
    : _parts = [
        for (final (data, color, line) in parts)
          (path: trace(data), color: Color(color), line: line),
      ];

  /// Medidas del dibujo, que apoya en su borde inferior.
  static const box = 200.0;

  void paint(Canvas canvas, Rect area) {
    canvas
      ..save()
      ..translate(area.left, area.top)
      ..scale(area.width / box, area.height / box);
    for (final part in _parts) {
      canvas.drawPath(
        part.path,
        part.line == 0
            ? (Paint()..color = part.color)
            : _line(part.color, part.line),
      );
    }
    canvas.restore();
  }

  static final all = {
    Decor.plant: DecorShape('Alga', 1.15, const Offset(.1, .1), const [
      ('M62 190 C34 146 92 112 60 52', 0xFF5FB07A, 20),
      ('M142 190 C118 158 166 132 142 84', 0xFF5FB07A, 20),
      ('M102 190 C72 140 134 88 104 16', 0xFF3F8F6B, 22),
    ]),
    Decor.coral: DecorShape('Coral', .8, const Offset(.91, .35), const [
      (
        'M100 188 C102 150 98 110 100 36 M100 152 C68 144 50 122 52 78 M100 122 C132 114 150 92 148 54',
        0xFFE57363,
        24,
      ),
      (
        'M52 112 C34 104 26 92 26 74 M148 86 C168 80 176 66 174 48',
        0xFFE57363,
        18,
      ),
      ('M100 170 C100 130 98 90 100 44', 0xFFF09A8C, 7),
    ]),
    Decor.rock: DecorShape('Roca', .95, const Offset(.3, .2), const [
      (
        'M10 200 C4 116 48 56 104 56 C162 56 198 118 192 200 L138 200 C140 158 126 134 102 134 C78 134 64 160 66 200 Z',
        0xFF8FA6AE,
        0,
      ),
      ('M10 200 C4 116 48 56 104 56 C72 78 46 116 42 200 Z', 0xFFA9BDC4, 0),
    ]),
    Decor.castle: DecorShape('Castillo', 1.2, const Offset(.72, 0), const [
      ('M30 90 L80 90 L80 118 L170 118 L170 200 L30 200 Z', 0xFFC3ADDD, 0),
      ('M120 90 L170 90 L170 200 L120 200 Z', 0xFFA98FCB, 0),
      ('M18 94 L55 26 L92 94 Z M108 94 L145 26 L182 94 Z', 0xFFE57363, 0),
      ('M80 200 L80 168 C80 142 120 142 120 168 L120 200 Z', 0xFF4B3B66, 0),
      (
        'M47 112 L63 112 L63 138 L47 138 Z M137 112 L153 112 L153 138 L137 138 Z',
        0xFFFBE6A6,
        0,
      ),
    ]),
    Decor.ship: DecorShape('Barco', 1.1, const Offset(.5, .1), const [
      ('M100 16 L100 136', 0xFF8E5A30, 12),
      ('M112 24 C162 44 178 82 174 114 L112 114 Z', 0xFFFFFDF6, 0),
      ('M88 38 C58 56 40 86 38 114 L88 114 Z', 0xFFF7CC45, 0),
      (
        'M6 128 L194 128 C188 170 164 200 132 200 L66 200 C34 200 12 170 6 128 Z',
        0xFFB9763F,
        0,
      ),
      ('M8 136 L192 136', 0xFF8E5A30, 14),
      ('M62 170 L63 170 M100 170 L101 170 M138 170 L139 170', 0xFFFBE6A6, 18),
    ]),
    Decor.chest: DecorShape('Cofre', .62, const Offset(.2, .75), const [
      ('M22 84 C22 36 52 18 100 18 C148 18 178 36 178 84 Z', 0xFFD29A5E, 0),
      (
        'M34 118 C38 78 66 92 82 80 C102 66 122 86 138 82 C158 82 166 96 168 118 Z',
        0xFFF7CC45,
        0,
      ),
      ('M22 112 L178 112 L178 200 L22 200 Z', 0xFFB9763F, 0),
      ('M22 118 L178 118 M48 112 L48 200 M152 112 L152 200', 0xFF8E5A30, 12),
      ('M86 112 L114 112 L114 150 L86 150 Z', 0xFFF7CC45, 0),
    ]),
    Decor.shell: DecorShape('Concha', .45, const Offset(.42, .8), const [
      ('M72 178 L128 178 L122 200 L78 200 Z', 0xFFD98AA0, 0),
      (
        'M100 194 C54 182 10 144 12 102 C18 60 62 40 100 40 C138 40 182 60 188 102 C190 144 146 182 100 194 Z',
        0xFFF6C3CF,
        0,
      ),
      (
        'M100 180 L100 62 M90 178 L54 78 M110 178 L146 78 M80 172 L28 114 M120 172 L172 114',
        0xFFD98AA0,
        9,
      ),
    ]),
    Decor.star: DecorShape('Estrella', .45, const Offset(.6, .9), const [
      (_star, 0xFFF0943A, 0),
      (_star, 0xFFF0943A, 18),
      (
        'M100 84 L100 85 M100 122 L100 123 M72 118 L72 119 M128 118 L128 119 M84 152 L84 153 M116 152 L116 153',
        0xFFFBD9A6,
        13,
      ),
    ]),
  };
  static const _star =
      'M100 28 L124 88 L186 92 L138 132 L154 192 L100 158 L46 192 L62 132 L14 92 L76 88 Z';
}
