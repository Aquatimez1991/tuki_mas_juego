import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tuki_mas_juegos/app/picto_button.dart';
import 'package:tuki_mas_juegos/games/cells.dart';
import 'package:tuki_mas_juegos/games/games.dart';
import 'screens.dart';

/// Todo lo que hay en el armario, puesto.
const _dressed = [
  'Poner', 'Poner', 'Poner', 'Poner', //
  'Poner', 'Poner', 'Poner', 'Poner', //
];

/// Todo lo del estante, en la cesta.
const _shopped = [
  'Quiero', 'Quiero', 'Quiero', //
  'Quiero', 'Quiero', 'Quiero', //
  'Quiero', 'Quiero', 'Quiero', //
];

/// Todos los juegos caben en cada pantalla: nombre, tamaño y aumento del texto.
/// Va repartido en varios archivos para que se pruebe a la vez.
void testSizes(List<(String, Size, double)> screens) {
  for (final (name, size, text) in screens) {
    testWidgets('cabe en $name y cumple tamaños y etiquetas', (tester) async {
      final semantics = tester.ensureSemantics();
      await openApp(tester, size: size, text: text);
      Future<void> check() async {
        expect(tester.takeException(), isNull);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      }

      await check();
      // En la portada, todas las fichas son iguales y se ven sin desplazarse.
      final tiles = [for (final info in games) tester.getRect(tile(info.name))];
      expect({for (final tile in tiles) tile.size}, hasLength(1));
      expect(tiles.first.shortestSide, greaterThan(110));
      expect(tiles.every((r) => r.intersect(Offset.zero & size) == r), isTrue);
      // La hoja, la pecera y los adornos; la mesa, la cocina y la tabla; el
      // huerto vacío, recién sembrado y crecido; el autobús vacío, lleno y a
      // medias; el baño, después de lavarse, el dormitorio y la noche; el armario
      // lleno y vacío, y la calle con globo, sin y con paraguas; la
      // tienda al entrar, buscando, con la cesta llena y pagada; el cohete con
      // alguien fuera, dentro y con el visor, recién llegado y de paseo; la
      // banda en silencio, a medias y con otros músicos.
      for (final (game, steps) in const [
        ('Mi pecera', <String>[]),
        ('Mi pecera', ['Ir']),
        ('Mi pecera', ['Poner']),
        ('La mesa', ['Ven', 'Ven']),
        ('La mesa', ['Cocina', 'Pan']),
        ('La mesa', ['Cocina', 'Jugo', 'Jugo', 'Jugo']),
        ('El huerto', <String>[]),
        ('El huerto', ['Sembrar', 'Sembrar', 'Sembrar']),
        ('El huerto', ['Regar', 'Esperar', 'Regar', 'Esperar', 'Cosechar']),
        ('El autobús', <String>[]),
        ('El autobús', ['Ven', 'Ven', 'Ven', 'Ir']),
        ('El autobús', ['Ven', 'Ir', 'Adiós', 'Ven']),
        ('A dormir', <String>[]),
        ('A dormir', ['Ducharse', 'Toalla', 'Dientes']),
        ('A dormir', ['Dormir']),
        ('A dormir', ['Dormir', 'Toalla', 'Dormir', 'Toalla', 'Dormir']),
        ('El armario', <String>[]),
        ('El armario', [..._dressed]),
        ('El armario', ['Ir']),
        ('El armario', [..._dressed, 'Ir']),
        ('La tienda', <String>[]),
        ('La tienda', ['Quiero', 'Buscar']),
        ('La tienda', [..._shopped]),
        ('La tienda', [..._shopped, 'Dar']),
        ('El cohete', <String>[]),
        ('El cohete', ['Abrir', 'Ver']),
        ('El cohete', ['Ver', 'Ver', 'Ir']),
        ('El cohete', ['Ir', 'Abrir', 'Ver']),
        ('La banda', <String>[]),
        ('La banda', ['Música', 'Parar']),
        ('La banda', ['Otro', 'Otro', 'Rápido']),
      ]) {
        await tester.tap(tile(game));
        await tester.pumpAndSettle();
        // Se piden seguidas, sin esperar: solo la última llega a la calma.
        for (final step in steps) {
          await tester.tap(word(step));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));
        }
        await tester.pumpAndSettle();
        await check();
        expect({
          for (final support in ['Ayuda', 'Mis palabras', 'Terminé'])
            tester.getSize(word(support)).height,
        }, hasLength(1));
        // Una palabra sin su símbolo no le sirve a quien no lee.
        for (final button in find.byType(PictoButton).evaluate()) {
          final image = find.descendant(
            of: find.byWidget(button.widget),
            matching: find.byType(PictoImage),
          );
          expect(
            tester.getSize(image).shortestSide,
            greaterThanOrEqualTo(24),
            reason: (button.widget as PictoButton).label,
          );
        }
        // Nada tapa lo que se puede tocar: responde casi todo su sitio. Lo que
        // va en varios trozos, como la toalla, cuenta por el que más responde.
        final reach = <String, int>{};
        final spots = find.byType(Touchable);
        for (var i = 0; i < spots.evaluate().length; i++) {
          final spot = spots.at(i);
          var free = 0;
          for (final place in const [
            Alignment.center,
            Alignment(-.5, -.5),
            Alignment(.5, -.5),
            Alignment(-.5, .5),
            Alignment(.5, .5),
          ]) {
            free += spot.hitTestable(at: place).evaluate().length;
          }
          final label = tester.widget<Touchable>(spot).label;
          reach[label] = max(reach[label] ?? 0, free);
        }
        reach.forEach(
          (label, free) =>
              expect(free, greaterThanOrEqualTo(3), reason: '$game: $label'),
        );
        await tester.tap(word('Terminé'));
        await tester.pumpAndSettle();
      }
      await tester.tap(tile('Mi pecera'));
      await tester.pumpAndSettle();
      await tester.tap(word('Mis palabras'));
      await tester.pumpAndSettle();
      await check();
      semantics.dispose();
    });
  }
}
