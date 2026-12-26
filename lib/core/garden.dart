import 'picto.dart';

/// Lo que se puede sembrar.
enum Crop {
  carrot(Words.carrot),
  tomato(Words.tomato),
  apple(Words.apple),
  corn(Words.corn),
  strawberry(Words.strawberry),
  banana(Words.banana);

  final Word word;
  const Crop(this.word);
}

/// Un trozo de tierra, con su planta si la hay.
class Plot {
  /// Crece al esperar después de regar: de semilla (0) a planta (1) y a tener
  /// algo que cosechar ([ripe]). Nunca se seca ni encoge.
  static const ripe = 2;
  Crop? crop;
  double grown = 0;

  /// De seca (0) a recién regada (1).
  double water = 0;
  Plot({this.crop, this.grown = 0, this.water = 0});

  bool get ready => crop != null && grown >= ripe;
  bool get growing => crop != null && grown < ripe;
  bool get wet => water > 0;
  bool get thirsty => growing && !wet;
  Map<String, dynamic> toJson() => {
    'crop': crop?.name,
    'grown': grown.floor(),
    'wet': wet,
  };
  factory Plot.fromJson(Map json) => Plot(
    crop: switch (json['crop']) {
      final String name => Crop.values.byName(name),
      _ => null,
    },
    grown: (json['grown'] as num).toDouble().clamp(0, ripe.toDouble()),
    water: json['wet'] as bool ? 1 : 0,
  );
}

/// Huerto del niño: sigue como lo dejó cuando vuelve a jugar.
class Garden {
  static const size = 3;
  final List<Plot> plots;

  /// Todo lo que ha cosechado; lo último, al final.
  final List<Crop> basket;
  Garden({List<Plot>? plots, List<Crop>? basket})
    : plots = [
        for (var i = 0; i < size; i++)
          plots != null && i < plots.length ? plots[i] : Plot(),
      ],
      basket = basket ?? [];

  bool get isEmpty => basket.isEmpty && plots.every((p) => p.crop == null);

  /// Si ha cosechado [food] alguna vez.
  bool has(Word food) => basket.any((crop) => crop.word == food);
  Map<String, dynamic> toJson() => {
    'version': 1,
    'plots': [for (final plot in plots) plot.toJson()],
    'basket': [for (final crop in basket) crop.name],
  };
  factory Garden.fromJson(Map json) => Garden(
    plots: [for (final plot in json['plots'] as List) Plot.fromJson(plot)],
    basket: [
      for (final name in json['basket'] as List)
        Crop.values.byName(name as String),
    ],
  );
}
