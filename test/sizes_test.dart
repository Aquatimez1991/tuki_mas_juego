import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tuki_mas_juegos/app/picto_button.dart';
import 'screens.dart';

void main() {
  for (final (name, size, text) in [
    ('tablet', tablet, 1.0),
    ('teléfono', phone, 1.0),
    ('teléfono horizontal', const Size(780, 360), 1.0),
    ('tablet vertical', const Size(533, 853), 1.0),
    ('tablet con texto ampliado', tablet, 1.6),
    ('teléfono con texto ampliado', phone, 1.6),
  ]) {
    testWidgets('cabe en $name y cumple tamaños y etiquetas', (tester) async {
      final semantics = tester.ensureSemantics();
      await openApp(tester, size: size, text: text);
      Future<void> check() async {
        expect(tester.takeException(), isNull);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      }

      await check();
      // La hoja, la pecera y los adornos; la mesa, la cocina y la tabla; el
      // huerto vacío, recién sembrado y crecido; el autobús vacío, lleno y a
      // medias.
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
