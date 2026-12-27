import 'dart:math';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tuki_mas_juegos/core/picto.dart';
import 'package:tuki_mas_juegos/core/settings.dart';
import 'package:tuki_mas_juegos/games/activity.dart';
import 'package:tuki_mas_juegos/games/la_tienda/shop.dart';

const _words = [Words.search, Words.want, Words.give, Words.thanks];

void main() {
  late List<String> said;
  setUp(() => said = []);

  ShopActivity open({
    List<Product>? list,
    Motion motion = Motion.normal,
    int seed = 1,
  }) {
    final scene = ShopActivity(
      ActivitySetup(
        motion: motion,
        random: Random(seed),
        say: (picto) => said.add(picto.text),
      ),
    );
    if (list != null) scene.list.setAll(0, list);
    return scene;
  }

  /// Avanza [limit] segundos o hasta que se detiene.
  double run(ShopActivity scene, [double limit = 60]) {
    var time = 0.0;
    while (scene.moving && time < limit) {
      scene.step(1 / 60);
      time += 1 / 60;
    }
    return time;
  }

  const list = [Product.milk, Product.ball, Product.apple];

  test('empieza en calma, con una lista de tres y la cesta vacía', () {
    final scene = open(list: list);
    expect(scene.moving, isFalse);
    expect(scene.words, _words);
    expect(scene.basket, isEmpty);
    expect(scene.hint, Words.search);
    expect(
      scene.description,
      'En la lista, leche, pelota y manzana. Cesta vacía',
    );
  });

  test('«Ayuda» lleva por toda la compra', () {
    final scene = open(list: list);
    final asked = <String>[], named = <String>[];
    for (var i = 0; i < 8; i++) {
      final word = scene.hint;
      asked.add(word.text);
      named.add(scene.ask(word)?.text ?? '-');
      run(scene);
    }
    expect(asked, [
      ...['Buscar', 'Quiero', 'Buscar', 'Quiero', 'Buscar', 'Quiero'],
      'Dar',
      'Gracias',
    ]);
    expect(named, [
      ...['Leche', 'Leche', 'Pelota', 'Pelota', 'Manzana', 'Manzana'],
      '-',
      'De nada',
    ]);
    // Llega otra lista, sin nada de la anterior, y todo vuelve a su sitio.
    expect(scene.list, hasLength(3));
    expect(scene.list.toSet().intersection(list.toSet()).length, lessThan(3));
    expect(scene.basket, isEmpty);
    expect((scene.paid, scene.away, scene.purse), (false, 0, 1));
    expect(scene.refill, isEmpty);
    expect(scene.hint, Words.search);
  });

  test('en tres compras seguidas sale todo lo del estante', () {
    final scene = open(seed: 5), seen = {...scene.list};
    for (var i = 0; i < 2; i++) {
      for (final word in [Words.want, Words.give, Words.thanks]) {
        scene.ask(word);
        run(scene);
      }
      seen.addAll(scene.list);
    }
    expect(seen, Product.values.toSet());
  });

  test('la lupa sale de la lista, llega y se queda señalando', () {
    final scene = open(list: list);
    scene.ask(Words.search);
    run(scene, .5);
    expect(scene.found, Product.milk);
    expect(scene.before, isNull);
    expect(scene.sweep, inExclusiveRange(0, 1));
    run(scene);
    expect((scene.sweep, scene.lens, scene.nudge), (1, 1, 0));
    expect(scene.description, contains('La lupa señala leche'));
    // Otra vez: va de una a otra de las que faltan, y vuelve a empezar.
    expect(scene.ask(Words.search)!.text, 'Pelota');
    expect(scene.before, Product.milk);
    expect(scene.ask(Words.search)!.text, 'Manzana');
    expect(scene.ask(Words.search)!.text, 'Leche');
    // «Quiero» se lleva lo que señala, y la lupa se va.
    expect(scene.ask(Words.want)!.text, 'Leche');
    run(scene);
    expect((scene.found, scene.lens), (null, 0));
  });

  test('«Quiero» sin buscar sigue la lista y luego lo demás', () {
    final scene = open(list: list);
    final names = <String>[];
    for (var i = 0; i < 9; i++) {
      names.add(scene.ask(Words.want)!.text);
    }
    expect(names.take(3), ['Leche', 'Pelota', 'Manzana']);
    expect(names.toSet(), hasLength(9));
    // Ya no queda nada: solo saluda.
    for (final word in [Words.want, Words.search]) {
      expect(scene.ask(word), isNull);
      run(scene, .35);
      expect(scene.jump, greaterThan(.9));
    }
    run(scene);
    expect(scene.basket.toSet(), Product.values.toSet());
    expect(scene.hint, Words.give);
  });

  test('se puede comprar lo que no está en la lista', () {
    final scene = open(list: list);
    scene.toggle(Product.soap);
    run(scene);
    expect(scene.basket, [Product.soap]);
    expect(scene.hint, Words.search);
    scene.ask(Words.give);
    run(scene);
    expect(scene.paid, isTrue);
    expect(scene.smiling, isTrue);
    expect(scene.hint, Words.thanks);
    scene.ask(Words.thanks);
    run(scene);
    expect(scene.basket, isEmpty);
  });

  test('tocar algo lo pide y tocar su hueco lo devuelve', () {
    final scene = open(list: list);
    scene.toggle(Product.milk);
    run(scene, .5);
    expect(scene.flying, Product.milk);
    expect(scene.way, inExclusiveRange(0, 1));
    run(scene);
    expect((scene.flying, scene.way), (null, 1));
    scene.toggle(Product.milk);
    run(scene);
    expect(scene.way, 0);
    expect(scene.basket, isEmpty);
    expect(said, ['Leche', 'Leche']);
  });

  test('la moneda va al osito, y si se pide más hay otra', () {
    final scene = open(list: list);
    // Sin nada que pagar, se queda en su sitio.
    expect(scene.ask(Words.give), isNull);
    run(scene);
    expect((scene.paid, scene.pay, scene.purse), (false, 0, 1));
    scene.ask(Words.want);
    scene.use(Words.give);
    expect(said, ['Dar']);
    run(scene, .5);
    expect(scene.pay, inExclusiveRange(0, 1));
    expect(scene.smiling, isFalse);
    run(scene);
    expect((scene.pay, scene.smiling), (1, true));
    // Dar otra vez no cobra dos veces.
    scene.ask(Words.give);
    run(scene);
    expect((scene.paid, scene.pay), (true, 1));
    scene.ask(Words.want);
    run(scene);
    expect((scene.paid, scene.pay, scene.purse), (false, 0, 1));
    expect(scene.basket, hasLength(2));
  });

  test('«Gracias» siempre tiene respuesta', () {
    final scene = open(list: list);
    scene.ask(Words.want);
    run(scene);
    expect(scene.ask(Words.thanks)!.text, 'De nada');
    run(scene);
    // Sin pagar, la compra sigue donde estaba.
    expect(scene.smiling, isTrue);
    expect(scene.basket, [Product.milk]);
    expect(scene.list, list);
  });

  test('dar las gracias otra vez no adelanta la salida', () {
    final scene = open(list: list);
    scene.ask(Words.want);
    scene.ask(Words.give);
    scene.ask(Words.thanks);
    run(scene, 1.4);
    final away = scene.away;
    expect(away, inExclusiveRange(0, 1));
    expect(scene.ask(Words.thanks), isNull);
    expect(scene.away, away);
    // «Parar» lo deja a medias; al seguir, termina.
    scene.stop();
    scene.step(1);
    expect(scene.away, away);
    scene.greet();
    run(scene);
    expect((scene.away, scene.paid), (0, false));
    expect(scene.basket, isEmpty);
  });

  test('tocar la lista busca; lo que ya está, lo enseña en la cesta', () {
    final scene = open(list: list);
    scene.look(Product.apple);
    run(scene);
    expect(scene.found, Product.apple);
    scene.ask(Words.want);
    run(scene);
    scene.look(Product.apple);
    run(scene, .35);
    expect(scene.bounce, greaterThan(.9));
    expect(scene.found, isNull);
    expect(said, ['Manzana', 'Manzana']);
  });

  test('tocar mientras se va la compra ya vale para la siguiente', () {
    final scene = open(list: list);
    scene.toggle(Product.milk);
    scene.ask(Words.give);
    scene.ask(Words.thanks);
    run(scene, 1.4);
    scene.toggle(Product.milk);
    expect(scene.basket, [Product.milk]);
    run(scene);
    expect((scene.paid, scene.away), (false, 0));
    expect(scene.basket, [Product.milk]);
  });

  test('sin movimiento, cada palabra se ve cumplida al momento', () {
    final scene = open(list: list, motion: Motion.still);
    scene.ask(Words.search);
    expect((scene.found, scene.lens, scene.sweep), (Product.milk, 1, 1));
    scene.ask(Words.want);
    expect((scene.found, scene.flying, scene.lens), (null, null, 0));
    expect(scene.basket, [Product.milk]);
    scene.ask(Words.give);
    expect((scene.paid, scene.pay, scene.smiling), (true, 1, true));
    scene.ask(Words.thanks);
    expect((scene.away, scene.purse, scene.paid), (0, 1, false));
    expect(scene.basket, isEmpty);
    expect(scene.moving, isFalse);
  });

  test('en lento todo dura más, pero acaba', () {
    double shop(Motion motion) {
      final scene = open(list: list, motion: motion);
      scene.ask(Words.want);
      scene.ask(Words.give);
      return run(scene..ask(Words.thanks));
    }

    expect(shop(Motion.soft), greaterThan(shop(Motion.normal) + 1));
    expect(shop(Motion.soft), lessThan(20));
  });

  test('lo que ocupa cada cosa cabe en su símbolo', () {
    const whole = Rect.fromLTRB(0, 0, 1, 1);
    for (final product in Product.values) {
      expect(product.area.intersect(whole), product.area);
      expect(product.area.longestSide, greaterThan(.6));
    }
  });

  test('comprando al azar nunca se descoloca', () {
    for (var seed = 0; seed < 40; seed++) {
      final random = Random(seed), scene = open(seed: seed);
      for (var turn = 0; turn < 60; turn++) {
        switch (random.nextInt(8)) {
          case 0 || 1:
            scene.ask(_words[random.nextInt(4)]);
          case 2 || 3:
            scene.ask(scene.hint);
          case 4:
            scene.toggle(Product.values[random.nextInt(9)]);
          case 5:
            scene.stop();
          case 6:
            scene.look(scene.list[random.nextInt(3)]);
          case _:
            random.nextBool() ? scene.greet() : scene.shake();
        }
        run(scene, random.nextDouble() * 4);
        expect(scene.words, contains(scene.hint));
        expect(scene.list.toSet(), hasLength(3));
        expect(scene.basket.toSet(), hasLength(scene.basket.length));
        expect(scene.description, isNotEmpty);
        // Nunca paga una cesta vacía.
        if (scene.paid) expect(scene.basket, isNotEmpty);
      }
      scene.ask(scene.hint);
      expect(run(scene), lessThan(25));
      expect((scene.flying, scene.away, scene.purse), (null, 0, 1));
      expect((scene.jump, scene.bounce, scene.nudge), (0, 0, 0));
      expect(scene.pay, scene.paid ? 1 : 0);
      expect(scene.lens, scene.found == null ? 0 : 1);
      expect(scene.basket, isNot(contains(scene.found)));
    }
  });
}
