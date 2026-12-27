import 'package:flutter_test/flutter_test.dart';
import 'package:tuki_mas_juegos/games/cells.dart';
import 'fakes.dart';
import 'screens.dart';

/// Una partida entera de cada juego, tocando la pantalla.
void main() {
  late FakeVoice speech;

  Future<MemoryApp> open(WidgetTester tester) async {
    final app = await openApp(tester);
    speech = app.speech;
    return app;
  }

  testWidgets('pedir, cocinar y dar de comer en La mesa', (tester) async {
    await open(tester);
    await tester.tap(tile('La mesa'));
    await tester.pumpAndSettle();
    Finder scene(String text) => find.bySemanticsLabel(RegExp(text));
    final wish = ['Sopa', 'Pan', 'Jugo'].singleWhere(
      (w) => scene(
        '^En la mesa: .* pide ${w.toLowerCase()}\$',
      ).evaluate().isNotEmpty,
    );
    await tester.tap(word('Cocina'));
    await tester.pumpAndSettle();
    await tester.tap(word(wish));
    await tester.pumpAndSettle();
    while (scene('^Echar ').evaluate().isNotEmpty) {
      await tester.tap(scene('^Echar ').first);
      await tester.pumpAndSettle();
    }
    expect(scene('para dar\$'), findsOneWidget);
    await tester.tap(word('Dar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(word('Cocina'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(scene('^En la mesa: .* pide'), findsOneWidget);
    expect(scene('pide ${wish.toLowerCase()}'), findsNothing);
    expect(speech.spoken.take(3), ['La mesa', 'Cocina', wish]);
    expect(speech.spoken.skip(5), ['Dar', wish]);
  });

  testWidgets('volver a la mesa por la ventana cambia las palabras', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(tile('La mesa'));
    await tester.pumpAndSettle();
    await tester.tap(word('Cocina'));
    await tester.pumpAndSettle();
    expect(word('Sopa'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(RegExp('Volver a la mesa')));
    await tester.pumpAndSettle();
    expect(word('Ven'), findsOneWidget);
    expect(word('Sopa'), findsNothing);
  });

  testWidgets('subir, viajar, elegir parada y bajar en El autobús', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(tile('El autobús'));
    await tester.pumpAndSettle();
    Finder scene(String text) => find.bySemanticsLabel(RegExp(text));
    expect(scene('^Autobús parado en casa, .* espera\$'), findsOneWidget);
    await tester.tap(word('Ven'));
    await tester.pumpAndSettle();
    final animal = speech.spoken.last;
    expect(scene('^Autobús parado en casa, $animal quiere'), findsOneWidget);
    await tester.tap(word('Ir'));
    await tester.pumpAndSettle();
    final place = speech.spoken.last;
    expect(scene('^Quiere ir a'), findsNothing);
    expect(scene('^Está contento\$'), findsOneWidget);
    // Se va sin bajar y vuelve eligiendo la parada.
    await tester.tap(scene('^Ir a ').first);
    await tester.pumpAndSettle();
    await tester.tap(scene('^Ir a $place\$'));
    await tester.pumpAndSettle();
    await tester.tap(word('Adiós'));
    await tester.pumpAndSettle();
    expect(scene('$animal (quiere|ha llegado)'), findsNothing);
    expect(speech.spoken.take(5), ['El autobús', 'Ven', animal, 'Ir', place]);
    expect(speech.spoken.skip(6), [place, 'Adiós', animal]);
  });

  testWidgets('bañarse, acostar a los tres y despertarlos en A dormir', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(tile('A dormir'));
    await tester.pumpAndSettle();
    Finder scene(String text) => find.bySemanticsLabel(RegExp(text));
    expect(scene('^[A-Z].* en el baño sucio\$'), findsOneWidget);
    // Con su palabra o tocando la cosa.
    await tester.tap(word('Ducharse'));
    await tester.pumpAndSettle();
    expect(scene('en el baño mojado\$'), findsOneWidget);
    await tester.tap(scene('^Toalla\$').first);
    await tester.pumpAndSettle();
    expect(scene('mojado'), findsNothing);
    await tester.tap(word('Dientes'));
    await tester.pumpAndSettle();
    expect(scene('con los dientes limpios\$'), findsOneWidget);
    await tester.tap(word('Dormir'));
    await tester.pumpAndSettle();
    final animal = speech.spoken.last;
    expect(scene('^$animal duerme\$'), findsOneWidget);
    expect(speech.spoken, [
      'A dormir',
      'Ducharse',
      'Toalla',
      'Dientes',
      'Dormir',
      animal,
    ]);
    // Por la puerta se vuelve al baño.
    await tester.tap(scene('^Ir al baño con '));
    await tester.pumpAndSettle();
    expect(scene('duerme'), findsNothing);
    for (var i = 0; i < 2; i++) {
      await tester.tap(word('Dormir'));
      await tester.pumpAndSettle();
    }
    // Todos en la cama: solo queda despertarse, y «Parar» en su sitio.
    expect(scene('^Todos duermen'), findsOneWidget);
    expect(word('Ducharse'), findsNothing);
    final corner = tester.getBottomRight(word('Parar'));
    await tester.tap(word('Despertarse'));
    await tester.pumpAndSettle();
    expect(word('Despertarse'), findsNothing);
    expect(word('Ducharse'), findsOneWidget);
    expect(tester.getBottomRight(word('Parar')), corner);
    expect(scene('duerme'), findsNothing);
  });

  testWidgets('vestirse, salir, tener frío y volver en El armario', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(tile('El armario'));
    await tester.pumpAndSettle();
    Finder scene(String text) => find.bySemanticsLabel(RegExp(text));
    expect(scene('^En casa\\. .* Osito sin ropa\$'), findsOneWidget);
    // Con la palabra o tocando la prenda.
    await tester.tap(word('Poner'));
    await tester.pumpAndSettle();
    await tester.tap(scene('^Poner Gorro\$'));
    await tester.pumpAndSettle();
    expect(scene('Osito con camiseta y gorro\$'), findsOneWidget);
    expect(speech.spoken, ['El armario', 'Poner', 'Camiseta', 'Gorro']);
    // La prenda también se quita tocándola en el osito.
    final bear = tester.getRect(scene('^Osito\$'));
    await tester.tapAt(
      bear.topLeft + Offset(bear.width * .5, bear.height * .45),
    );
    await tester.pumpAndSettle();
    expect(scene('Osito con gorro\$'), findsOneWidget);
    // Por la ventana se sale.
    await tester.tap(scene('^Salir: '));
    await tester.pumpAndSettle();
    expect(word('Poner'), findsNothing);
    // Hasta que nieve: sin abrigo, tiene frío.
    while (scene('^En la calle, con nieve').evaluate().isEmpty) {
      await tester.tap(scene('^Cambiar el tiempo'));
      await tester.pumpAndSettle();
    }
    expect(scene('Está con frío\$'), findsOneWidget);
    await tester.tap(word('Tengo frío'));
    await tester.pumpAndSettle();
    expect(speech.spoken.skip(speech.spoken.length - 2), [
      'Tengo frío',
      'Abrigo',
    ]);
    expect(scene('con abrigo y gorro\\. Está contento\$'), findsOneWidget);
    // Por la casa se vuelve, y ya es otro día.
    await tester.tap(scene('^Casa\$').first);
    await tester.pumpAndSettle();
    expect(scene('^En casa\\. Por la ventana, (sol|lluvia)'), findsOneWidget);
    expect(word('Poner'), findsOneWidget);
  });

  testWidgets('buscar, pedir, pagar y dar las gracias en La tienda', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(tile('La tienda'));
    await tester.pumpAndSettle();
    Finder scene(String text) => find.bySemanticsLabel(RegExp(text));
    List<String> listed() => [
      for (final entry in find.byType(Touchable).evaluate())
        if ((entry.widget as Touchable).label case final label
            when label.startsWith('En la lista: '))
          label.replaceAll(RegExp('^En la lista: |, ya en la cesta\$'), ''),
    ];
    final [first, second, third] = listed();
    await tester.tap(word('Buscar'));
    await tester.pumpAndSettle();
    await tester.tap(word('Quiero'));
    await tester.pumpAndSettle();
    expect(speech.spoken, ['La tienda', 'Buscar', first, 'Quiero', first]);
    expect(scene('^En la lista: $first, ya en la cesta\$'), findsOneWidget);
    // Desde la lista se busca, y del estante se coge tocándolo.
    await tester.tap(scene('^En la lista: $second\$'));
    await tester.pumpAndSettle();
    await tester.tap(scene('^Pedir $second\$'));
    await tester.pumpAndSettle();
    await tester.tap(scene('^Pedir $third\$'));
    await tester.pumpAndSettle();
    expect(scene('^En la lista: .*, ya en la cesta\$'), findsNWidgets(3));
    // La moneda también se da tocándola.
    await tester.tap(scene('^Moneda\$'));
    await tester.pumpAndSettle();
    expect(scene('^Moneda\$'), findsNothing);
    expect(scene('Pagado'), findsOneWidget);
    await tester.tap(word('Gracias'));
    await tester.pumpAndSettle();
    expect(speech.spoken.skip(speech.spoken.length - 3), [
      'Dar',
      'Gracias',
      'De nada',
    ]);
    // Otra lista, otra moneda y la cesta vacía.
    expect(scene('Cesta vacía'), findsOneWidget);
    expect(scene('^Moneda\$'), findsOneWidget);
    expect(listed().toSet().intersection({first, second, third}), isEmpty);
  });

  testWidgets('abrir, cerrar, ver, contar y viajar en El cohete', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(tile('El cohete'));
    await tester.pumpAndSettle();
    Finder scene(String text) => find.bySemanticsLabel(RegExp(text));
    expect(scene('^Tierra\\. Cohete con la puerta cerrada'), findsOneWidget);
    // La puerta se abre y se cierra tocándola, y con sus palabras.
    await tester.tap(scene('^Abrir la puerta\$'));
    await tester.pumpAndSettle();
    expect(scene('puerta abierta\\. .* dentro\$'), findsOneWidget);
    await tester.tap(word('Cerrar'));
    await tester.pumpAndSettle();
    expect(scene('puerta cerrada\\. .* dentro\$'), findsOneWidget);
    await tester.tap(word('Ver'));
    await tester.pumpAndSettle();
    await tester.tap(word('Ver'));
    await tester.pumpAndSettle();
    await tester.tap(scene('^Se ve Marte\$'));
    await tester.pumpAndSettle();
    expect(speech.spoken, [
      ...['El cohete', 'Abrir', 'Cerrar', 'Ver', 'Luna', 'Ver', 'Marte'],
      'Marte',
    ]);
    speech.spoken.clear();
    await tester.tap(word('Ir'));
    await tester.pumpAndSettle();
    expect(speech.spoken, ['Ir', 'Marte', 'Tres', 'Dos', 'Uno']);
    expect(scene('^Marte\\. Cohete con la puerta cerrada'), findsOneWidget);
    await tester.tap(word('Abrir'));
    await tester.pumpAndSettle();
    expect(scene('puerta abierta\\. .* fuera\$'), findsOneWidget);
    // «Terminé» en plena cuenta: ningún número habla por encima.
    speech.spoken.clear();
    await tester.tap(word('Ir'));
    Future<void> frames(int count) async {
      for (var i = 0; i < count; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    while (!speech.spoken.contains('Tres')) {
      await frames(1);
    }
    // Falta muy poco para el «Dos», y la pantalla tarda en irse.
    await frames(50);
    await tester.tap(word('Terminé'));
    await frames(50);
    expect(speech.spoken, ['Ir', 'Saturno', 'Tres', 'Terminé']);
  });

  testWidgets('música, rápido, otro y silencio en La banda', (tester) async {
    final app = await open(tester);
    await tester.tap(tile('La banda'));
    await tester.pumpAndSettle();
    Finder scene(String text) => find.bySemanticsLabel(RegExp(text));
    Future<void> frames(double seconds) async {
      for (var i = 0; i < seconds * 50; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    expect(scene('^La banda, en silencio'), findsOneWidget);
    expect(app.player.log, isEmpty);
    await tester.tap(word('Música'));
    await frames(2);
    expect(app.player.log, ['calla', 'listo', 'suena']);
    expect(scene('^Suena Martinillo\\. '), findsOneWidget);
    await tester.tap(word('Rápido'));
    await frames(1);
    expect(app.player.log.skip(3), ['calla', 'listo', 'suena']);
    expect(scene('^Suena Martinillo, rápido'), findsOneWidget);
    await tester.tap(word('Parar'));
    await frames(.1);
    expect(app.player.log.last, 'calla');
    expect(tester.binding.hasScheduledFrame, isFalse);
    // Sus palabras se oyen sin música, y al volver espera a que la pidan.
    await tester.tap(word('Música'));
    await frames(1);
    expect(app.player.log.last, 'suena');
    await tester.tap(word('Mis palabras'));
    await tester.pumpAndSettle();
    expect(app.player.log.last, 'calla');
    await tester.tap(find.text('Volver al juego'));
    await tester.pumpAndSettle();
    expect(scene('^La banda, en silencio'), findsOneWidget);
    // Tocar a uno en silencio: suena él solo.
    speech.spoken.clear();
    await tester.tap(scene(' con ').at(1));
    await frames(1);
    expect(speech.spoken, hasLength(1));
    expect(app.player.log.last, 'suena');
    // «Terminé» también calla.
    await tester.tap(word('Terminé'));
    await tester.pumpAndSettle();
    expect(app.player.log.last, 'calla');
    // Sin música en los ajustes, se mueve igual.
    await app.update(app.settings.copyWith(music: false));
    app.player.log.clear();
    await tester.tap(tile('La banda'));
    await tester.pumpAndSettle();
    await tester.tap(word('Música'));
    await frames(1);
    expect(scene('^Suena '), findsOneWidget);
    expect(app.player.log, isNot(contains('suena')));
    await tester.tap(word('Terminé'));
    await tester.pumpAndSettle();
  });
}
