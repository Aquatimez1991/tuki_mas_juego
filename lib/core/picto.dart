import 'package:flutter/material.dart';

/// Palabra de los juegos, con su símbolo de ARASAAC incluido en la aplicación.
class Word {
  final String text;
  final int symbol;
  final Color color;

  /// Otras formas de decirlo que puede tener el tablero del niño.
  final List<String> also;
  const Word(
    this.text,
    this.symbol, [
    this.color = Colors.white,
    this.also = const [],
  ]);
}

abstract final class Words {
  // Mismas etiquetas, símbolos y colores que las plantillas de Tuki Tuki.
  static const _verb = Color(0xFFB0F2B6), _noun = Color(0xFFFFD1A9);
  static const _description = Color(0xFFA9DDF9);
  static const more = Word('Más', 3220);
  static const stop = Word('Parar', 7196, _verb);
  static const go = Word('Ir', 8142, _verb);
  static const help = Word('Ayuda', 32648);
  static const done = Word('Terminé', 28429, _verb);
  static const other = Word('Otro', 17054);
  static const draw = Word('Dibujar', 8088, _verb, ['Pintar']);
  static const eat = Word('Comer', 6456, _verb);
  static const put = Word('Poner', 6989, _verb);
  static const come = Word('Ven', 32669, _verb);
  static const kitchen = Word('Cocina', 10752, _noun, ['Cocinar']);
  static const give = Word('Dar', 28431, _verb);
  static const soup = Word('Sopa', 2573, _noun);
  static const bread = Word('Pan', 2494, _noun);
  static const juice = Word('Jugo', 11461, _noun, ['Zumo']);
  static const water = Word('Agua', 32464, _noun);
  static const carrot = Word('Zanahoria', 2619, _noun);
  static const flour = Word('Harina', 8600, _noun);
  static const apple = Word('Manzana', 2462, _noun);
  static const banana = Word('Plátano', 2530, _noun, ['Banana']);
  static const sow = Word('Sembrar', 7245, _verb, ['Plantar']);
  static const irrigate = Word('Regar', 2816, _verb);
  static const wait = Word('Esperar', 36914, _verb, ['Espera']);
  static const harvest = Word('Cosechar', 39444, _verb, [
    'Recoger',
    'Recolectar',
  ]);
  static const tomato = Word('Tomate', 2594, _noun, ['Jitomate']);
  static const strawberry = Word('Fresa', 2400, _noun, ['Frutilla']);
  static const corn = Word('Maíz', 7150, _noun, ['Choclo', 'Elote']);
  static const basket = Word('Cesta', 3012, _noun, ['Canasta']);
  static const bye = Word('Adiós', 6028, Colors.white, ['Chao', 'Chau']);
  static const home = Word('Casa', 6964, _noun);
  static const school = Word('Escuela', 32446, _noun, ['Colegio', 'Cole']);
  static const park = Word('Parque', 2859, _noun);
  static const shop = Word('Tienda', 35695, _noun);
  static const bus = Word('Autobús', 2262, _noun, ['Bus', 'Colectivo']);
  static const shower = Word('Ducharse', 27529, _verb, ['Ducha', 'Bañarse']);
  static const towel = Word('Toalla', 2593, _noun);
  static const teeth = Word('Dientes', 6971, _verb, [
    'Cepillarse los dientes',
    'Lavarse los dientes',
  ]);
  static const sleep = Word('Dormir', 6479, _verb);
  static const wake = Word('Despertarse', 8989, _verb, [
    'Despertar',
    'Levantarse',
  ]);
  static const take = Word('Quitar', 11751, _verb, ['Quitarse', 'Sacar']);
  static const cold = Word('Tengo frío', 35583, Colors.white, ['Frío']);
  static const hot = Word('Tengo calor', 35561, Colors.white, ['Calor']);
  static const shirt = Word('Camiseta', 2309, _noun, [
    'Polo',
    'Polera',
    'Playera',
    'Remera',
  ]);
  static const trousers = Word('Pantalón', 2565, _noun, ['Pantalones']);
  static const coat = Word('Abrigo', 8122, _noun, [
    'Chaqueta',
    'Casaca',
    'Campera',
    'Chamarra',
  ]);
  static const scarf = Word('Bufanda', 2290, _noun, ['Chalina']);
  static const hat = Word('Gorro', 2412, _noun, ['Chullo']);
  static const glasses = Word('Gafas de sol', 3330, _noun, [
    'Lentes de sol',
    'Gafas',
    'Lentes',
  ]);
  static const boots = Word('Botas', 2287, _noun);
  static const umbrella = Word('Paraguas', 2500, _noun);
  static const sun = Word('Sol', 7252, _noun);
  static const rain = Word('Lluvia', 7148, _noun, ['Llueve']);
  static const snow = Word('Nieve', 7172, _noun);
  static const search = Word('Buscar', 6947, _verb);
  static const want = Word('Quiero', 5441, _verb);
  static const thanks = Word('Gracias', 8129);
  static const milk = Word('Leche', 2445, _noun);
  static const yogurt = Word('Yogur', 2618, _noun, ['Yogurt']);
  static const cookie = Word('Galleta', 8312, _noun, ['Galletas']);
  static const ball = Word('Pelota', 3241, _noun, ['Balón', 'Bola']);
  static const soap = Word('Jabón', 8094, _noun);
  static const open = Word('Abrir', 24825, _verb);
  static const close = Word('Cerrar', 24976, _verb);
  static const see = Word('Ver', 6564, _verb, ['Mirar']);
  static const earth = Word('Tierra', 30014, _noun, ['Planeta Tierra']);
  static const moon = Word('Luna', 2933, _noun);
  static const mars = Word('Marte', 10296, _noun);
  static const saturn = Word('Saturno', 10300, _noun);
  static const rocket = Word('Cohete', 2344, _noun);
  static const one = Word('Uno', 2627, Colors.white, ['1']);
  static const two = Word('Dos', 2628, Colors.white, ['2']);
  static const three = Word('Tres', 2629, Colors.white, ['3']);
  static const music = Word('Música', 24791, _noun, ['Canción']);
  static const fast = Word('Rápido', 5306, _description);
  static const slow = Word('Despacio', 4676, _description, ['Lento']);
  static const drum = Word('Tambor', 2578, _noun, ['Bombo']);
  static const maracas = Word('Maracas', 2463, _noun, ['Maraca']);
  static const tambourine = Word('Pandereta', 2564, _noun, ['Pandero']);
  static const xylophone = Word('Xilófono', 2616, _noun, ['Xilofón']);
  static const flute = Word('Flauta', 2396, _noun);
  static const trumpet = Word('Trompeta', 2607, _noun);
  static const guitar = Word('Guitarra', 2417, _noun);
  static const piano = Word('Piano', 2521, _noun);
  static const violin = Word('Violín', 2615, _noun);
  static const happy = Word('Contento', 35547, _description, ['Feliz']);

  /// «Mis palabras» mientras no se traiga el tablero del niño.
  static const basics = [
    want,
    Word('No quiero', 6156, _verb),
    Word('Sí', 5584),
    Word('No', 5526),
    more,
    stop,
    other,
    Word('Me gusta', 37826, _verb),
    Word('No me gusta', 37825, _verb),
    Word('Descansar', 16643, _verb),
    water,
    Word('Baño', 2430, _noun),
  ];
}

/// Palabra lista para mostrarse y decirse.
class Picto {
  final String text;
  final ImageProvider? image;

  /// Voz grabada por la familia, o nulo para la voz del dispositivo.
  final String? recording;
  final Color color;

  /// Foto tomada por la familia, no un símbolo.
  final bool photo;

  /// Página que abre si es una carpeta.
  final int? opens;
  const Picto(
    this.text, {
    this.image,
    this.recording,
    this.color = Colors.white,
    this.photo = false,
    this.opens,
  });
  Picto.bundled(Word word)
    : this(
        word.text,
        image: AssetImage('assets/pictograms/${word.symbol}.png'),
        color: word.color,
      );
}
