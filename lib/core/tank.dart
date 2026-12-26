import 'dart:ui';

/// Peces que se pueden pintar. [free] es la hoja en blanco.
enum FishKind { round, free, angel, shark, puffer, tuna, sword, betta }

/// Adornos de la pecera. Hay uno de cada.
enum Decor { plant, coral, rock, castle, ship, chest, shell, star }

/// Una pasada del pincel, en las medidas de la hoja.
class Stroke {
  final int color;
  final List<Offset> points;
  const Stroke(this.color, this.points);
  Map<String, dynamic> toJson() => {
    'color': color,
    'points': [
      for (final p in points) ...[p.dx.round(), p.dy.round()],
    ],
  };
  factory Stroke.fromJson(Map json) {
    final xy = (json['points'] as List).cast<num>();
    return Stroke(json['color'] as int, [
      for (var i = 0; i + 1 < xy.length; i += 2)
        Offset(xy[i].toDouble(), xy[i + 1].toDouble()),
    ]);
  }
}

/// Pez pintado por el niño. Se guardan los trazos, no una imagen.
class Fish {
  static const blank = 0xFFFFFFFF;
  final FishKind kind;
  final List<Stroke> strokes;
  int base;

  /// De 0 a 1. Crece al comer y nunca encoge: aquí no se pasa hambre.
  double growth;
  Fish(this.kind, {List<Stroke>? strokes, this.base = blank, this.growth = 0})
    : strokes = strokes ?? [];

  bool get painted => strokes.isNotEmpty || base != blank;
  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'base': base,
    'growth': growth,
    'strokes': [for (final stroke in strokes) stroke.toJson()],
  };
  factory Fish.fromJson(Map json) => Fish(
    FishKind.values.byName(json['kind'] as String),
    base: json['base'] as int,
    growth: (json['growth'] as num).toDouble().clamp(0, 1),
    strokes: [
      for (final stroke in json['strokes'] as List) Stroke.fromJson(stroke),
    ],
  );
}

/// Pecera del niño: sigue como la dejó cuando vuelve a jugar.
class Tank {
  /// Con más, no se distinguirían.
  static const capacity = 30;
  final List<Fish> fish;

  /// Sitio de cada adorno en la arena, de 0 a 1 a lo ancho y hacia delante.
  final Map<Decor, Offset> decor;

  /// Peces a medio pintar, uno por silueta. Esperan en la hoja.
  final Map<FishKind, Fish> drafts;
  Tank({
    List<Fish>? fish,
    Map<Decor, Offset>? decor,
    Map<FishKind, Fish>? drafts,
  }) : fish = fish ?? [],
       decor = decor ?? {},
       drafts = drafts ?? {};

  bool get isEmpty => fish.isEmpty && decor.isEmpty;
  bool get full => fish.length >= capacity;
  Map<String, dynamic> toJson() => {
    'version': 1,
    'fish': [for (final one in fish) one.toJson()],
    'drafts': [
      for (final one in drafts.values)
        if (one.painted) one.toJson(),
    ],
    'decor': {
      for (final MapEntry(:key, :value) in decor.entries)
        key.name: [value.dx, value.dy],
    },
  };
  factory Tank.fromJson(Map json) => Tank(
    fish: [for (final one in json['fish'] as List) Fish.fromJson(one)],
    drafts: {
      for (final one in (json['drafts'] as List).map((e) => Fish.fromJson(e)))
        one.kind: one,
    },
    decor: {
      for (final MapEntry(:key, :value) in (json['decor'] as Map).entries)
        Decor.values.byName(key as String): Offset(
          ((value as List)[0] as num).toDouble().clamp(0, 1),
          (value[1] as num).toDouble().clamp(0, 1),
        ),
    },
  );
}
