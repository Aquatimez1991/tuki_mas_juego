import 'package:flutter/material.dart';
import '../../core/picto.dart';
import '../activity.dart';
import '../script.dart';
import 'views.dart';

/// Lo que se vende, en el orden del estante: siempre en el mismo sitio.
enum Product {
  milk(Words.milk, Rect.fromLTRB(.06, .07, .9, .97)),
  yogurt(Words.yogurt, Rect.fromLTRB(.22, .12, .78, .88)),
  juice(Words.juice, Rect.fromLTRB(.03, .09, .95, .96)),
  bread(Words.bread, Rect.fromLTRB(.04, .26, .96, .74)),
  cookie(Words.cookie, Rect.fromLTRB(.14, .33, .86, .67)),
  ball(Words.ball, Rect.fromLTRB(.19, .19, .81, .81)),
  apple(Words.apple, Rect.fromLTRB(.19, .08, .81, .92)),
  banana(Words.banana, Rect.fromLTRB(.05, .07, .95, .93)),
  soap(Words.soap, Rect.fromLTRB(.26, .03, .74, .97));

  final Word word;

  /// Lo que ocupa dentro de su símbolo.
  final Rect area;
  const Product(this.word, this.area);
}

/// Un osito atiende su tienda y el niño lleva una lista con dibujos. «Buscar»
/// encuentra lo que falta, «Quiero» lo echa a la cesta, «Dar» paga y con
/// «Gracias» la compra se va a casa y llega otra lista. Se puede comprar
/// cualquier cosa y en cualquier orden.
class ShopActivity extends ScriptedActivity {
  /// Cuántas cosas trae cada lista.
  static const wanted = 3;
  final List<Product> list = [];

  /// Lo comprado, o ya de camino, por orden.
  final List<Product> basket = [];

  /// Lo que va por el aire: del estante (0) a la cesta (1).
  Product? flying;
  double way = 0;

  /// Lo que señala la lupa, y de dónde viene; nulo si sale de la lista.
  Product? found, before;

  /// Camino de la lupa y lo que se ve de ella, de 0 a 1.
  double sweep = 1, lens = 0;

  /// La moneda: si ya se dio, su camino hasta el osito y lo que se ve de ella.
  bool paid = false;
  double pay = 0, purse = 1;

  /// Cuánto se han ido la cesta y la lista, de 0 a 1.
  double away = 0;

  /// Lo que se repone en el estante para la compra siguiente.
  final Set<Product> refill = {};

  /// El osito está contento.
  bool smiling = false;

  /// Saltos del osito, de la cesta y de lo encontrado.
  double jump = 0, bounce = 0, nudge = 0;

  /// La compra se está yendo: dar las gracias otra vez no la adelanta.
  bool _leaving = false;
  late final Bag<Product> _wishes = Bag(Product.values, setup.random);

  ShopActivity(super.setup) {
    _write();
  }

  void _write() {
    list.clear();
    while (list.length < wanted) {
      list.add(_wishes.draw((product) => !list.contains(product)));
    }
  }

  @override
  List<Word> get words => const [
    Words.search,
    Words.want,
    Words.give,
    Words.thanks,
  ];

  /// Lo que falta: primero lo de la lista, luego todo lo demás.
  List<Product> get _left {
    final missing = list.where((p) => !basket.contains(p)).toList();
    return missing.isNotEmpty
        ? missing
        : Product.values.where((p) => !basket.contains(p)).toList();
  }

  /// Lo encontrado, si sigue en el estante.
  Product? get _waiting => basket.contains(found) ? null : found;

  @override
  Word get hint {
    if (paid) return Words.thanks;
    if (basket.toSet().containsAll(list)) return Words.give;
    return _waiting == null ? Words.search : Words.want;
  }

  @override
  String get description {
    String names(Iterable<Product> products) => products
        .map((p) => p.word.text.toLowerCase())
        .join(', ')
        .replaceFirst(RegExp(r', (?=[^,]*$)'), ' y ');
    return [
      'En la lista, ${names(list)}',
      basket.isEmpty ? 'Cesta vacía' : 'En la cesta, ${names(basket)}',
      if (_waiting case final product?) 'La lupa señala ${names([product])}',
      if (paid) 'Pagado',
      if (smiling) 'Osito contento',
    ].join('. ');
  }

  // ---- Palabras

  @override
  Picto? ask(Word word) {
    if (_leaving && word == Words.thanks) {
      go();
      return null;
    }
    finish();
    Picto? extra;
    if (word == Words.search && _left.isNotEmpty) {
      // Pedirlo otra vez pasa a lo siguiente que falta.
      final left = _left;
      final next = left[(left.indexWhere((p) => p == found) + 1) % left.length];
      _seek(next);
      extra = setup.picto(next.word);
    } else if (word == Words.want && _left.isNotEmpty) {
      final next = _waiting ?? _left.first;
      _move(next);
      extra = setup.picto(next.word);
    } else if (word == Words.give && basket.isNotEmpty && !paid) {
      _pay();
    } else if (word == Words.thanks) {
      smiling = true;
      _hop();
      if (paid) _leave();
      extra = const Picto('De nada');
    } else {
      _hop();
    }
    go();
    return extra;
  }

  void _hop() => script.add(Beat(.7, (t) => jump = hump(t)));

  void _seek(Product product) {
    before = _waiting == product ? null : _waiting;
    found = product;
    smiling = false;
    final fresh = before == null;
    script.add(
      Beat(1.2, (t) {
        lens = fresh ? ease(t * 4) : 1;
        sweep = ease(t);
      }),
    );
    script.add(Beat(.9, (t) => nudge = hump(t)));
  }

  /// Va a la cesta o vuelve al estante. Si ya había pagado, hay otra moneda.
  void _move(Product product) {
    final into = !basket.contains(product);
    into ? basket.add(product) : basket.remove(product);
    flying = product;
    smiling = false;
    final seen = found == product, again = paid;
    paid = false;
    script.add(
      Beat(
        1,
        (t) {
          way = into ? ease(t) : 1 - ease(t);
          jump = .4 * hump(t * 2);
          if (seen) lens = 1 - ease(t * 4);
          if (again) {
            pay = 0;
            purse = ease(t * 2);
          }
        },
        end: () {
          flying = null;
          if (seen) found = null;
        },
      ),
    );
    script.add(Beat(.5, (t) => bounce = into ? hump(t) : 0));
  }

  void _pay() {
    paid = true;
    script.add(Beat(1.1, (t) => pay = ease(t), end: () => smiling = true));
    _hop();
  }

  /// La compra se va a casa; llegan otra lista y otra cesta.
  void _leave() {
    _leaving = true;
    script.add(
      Beat(
        1.3,
        (t) => away = ease(t),
        end: () {
          _leaving = paid = false;
          refill.addAll(basket);
          basket.clear();
          found = null;
          pay = purse = lens = 0;
          _write();
        },
      ),
    );
    script.add(
      Beat(1.1, (t) {
        away = 1 - ease(t);
        purse = ease(t);
      }, end: refill.clear),
    );
  }

  // ---- Tocar

  /// Tocar la moneda es pedir su palabra.
  void use(Word word) => setup.say(ask(word) ?? setup.picto(word));

  /// Tocar algo del estante lo echa a la cesta; en su hueco, lo devuelve.
  void toggle(Product product) {
    finish();
    setup.say(setup.picto(product.word));
    _move(product);
    go();
  }

  /// Tocar algo de la lista lo busca en el estante o, si ya está, en la cesta.
  void look(Product product) {
    finish();
    setup.say(setup.picto(product.word));
    basket.contains(product)
        ? script.add(Beat(.7, (t) => bounce = hump(t)))
        : _seek(product);
    go();
  }

  void greet() => touch(const Picto('Osito'), Beat(.7, (t) => jump = hump(t)));

  void shake() =>
      touch(setup.picto(Words.basket), Beat(.7, (t) => bounce = hump(t)));

  @override
  Widget build(BuildContext context, String Function(String) label) =>
      ShopScene(this);

  /// A media compra, para la portada.
  static void pose(Activity activity) => (activity as ShopActivity)
    ..list.setAll(0, [Product.apple, Product.bread, Product.milk])
    ..basket.addAll([Product.apple, Product.bread]);
}
