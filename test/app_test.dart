import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tuki_mas_juegos/app/adult_screen.dart';
import 'package:tuki_mas_juegos/app/home_screen.dart';
import 'package:tuki_mas_juegos/app/picto_button.dart';
import 'package:tuki_mas_juegos/app/play_screen.dart';
import 'package:tuki_mas_juegos/app/words_screen.dart';
import 'package:tuki_mas_juegos/core/app_state.dart';
import 'package:tuki_mas_juegos/core/settings.dart';
import 'package:tuki_mas_juegos/core/tank.dart';
import 'package:tuki_mas_juegos/core/voice.dart';
import 'package:tuki_mas_juegos/main.dart';
import 'fakes.dart';

const tablet = Size(960, 600), phone = Size(390, 780);

void main() {
  late FakeVoice speech;
  late MemoryApp app;

  Future<void> open(
    WidgetTester tester, {
    Size size = tablet,
    double text = 1,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    app = MemoryApp(speech = FakeVoice());
    await tester.pumpWidget(TukiMasJuegos(app: app));
    await tester.pumpAndSettle();
  }

  Finder word(String text) => find.byKey(ValueKey(text));
  Finder tile(String name) =>
      find.bySemanticsLabel(RegExp('^Jugar a ${RegExp.escape(name)}'));

  testWidgets('pedir, ayuda, parar y terminar', (tester) async {
    await open(tester);
    app.tank.fish.addAll([Fish(FishKind.round), Fish(FishKind.angel)]);
    await tester.tap(tile('Mi pecera'));
    await tester.pumpAndSettle();
    bool suggested(String text) =>
        tester.widget<PictoButton>(word(text)).suggested;
    await tester.tap(word('Ayuda'));
    await tester.pump();
    expect(suggested('Comer'), isTrue);
    await tester.tap(word('Comer'));
    await tester.pump();
    expect(suggested('Comer'), isFalse);
    const swimming = 'Pecera con 2 peces y 0 adornos, nadando';
    expect(find.bySemanticsLabel(swimming), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(word('Parar'));
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel('Pecera con 2 peces y 0 adornos'),
      findsOneWidget,
    );
    await tester.tap(word('Terminé'));
    await tester.pumpAndSettle();
    expect(find.byType(PlayScreen), findsNothing);
    expect(speech.spoken, ['Mi pecera', 'Ayuda', 'Comer', 'Parar', 'Terminé']);
  });

  testWidgets('el juego espera mientras usa sus palabras', (tester) async {
    await open(tester);
    app.tank.fish.add(Fish(FishKind.round));
    await tester.tap(tile('Mi pecera'));
    await tester.pumpAndSettle();
    await tester.tap(word('Comer'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(word('Mis palabras'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(WordsScreen), findsOneWidget);
    await tester.tap(find.text('BAÑO'));
    // Mucho más de lo que tardan en comer.
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(speech.spoken.last, 'Baño');
    await tester.tap(find.text('Volver al juego'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(
      find.bySemanticsLabel('Pecera con 1 pez y 0 adornos, nadando'),
      findsOneWidget,
    );
    await tester.pumpAndSettle();
    expect(app.tank.fish.single.growth, greaterThan(0));
  });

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

  testWidgets('«Parar» no cambia de sitio entre la hoja y la pecera', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(tile('Mi pecera'));
    await tester.pumpAndSettle();
    final corner = tester.getBottomRight(word('Parar'));
    for (final next in ['Ir', 'Poner', 'Dibujar', 'Otro', 'Parar']) {
      await tester.tap(word(next));
      await tester.pumpAndSettle();
      expect(tester.getBottomRight(word('Parar')), corner, reason: next);
    }
    await tester.tap(word('Terminé'));
    await tester.pumpAndSettle();
    await tester.tap(tile('La mesa'));
    await tester.pumpAndSettle();
    for (final next in ['Ven', 'Cocina', 'Sopa', 'Parar']) {
      await tester.tap(word(next));
      await tester.pumpAndSettle();
      expect(tester.getBottomRight(word('Parar')), corner, reason: next);
    }
    await tester.tap(word('Terminé'));
    await tester.pumpAndSettle();
    await tester.tap(tile('El huerto'));
    await tester.pumpAndSettle();
    expect(tester.getBottomRight(word('Parar')), corner);
  });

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
      await open(tester, size: size, text: text);
      Future<void> check() async {
        expect(tester.takeException(), isNull);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      }

      await check();
      // La hoja, la pecera y los adornos; la mesa, la cocina y la tabla; el
      // huerto vacío, recién sembrado y crecido.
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
      ]) {
        await tester.tap(tile(game));
        await tester.pumpAndSettle();
        for (final step in steps) {
          await tester.tap(word(step));
          await tester.pumpAndSettle();
        }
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
        await tester.tap(word('Mis palabras'));
        await tester.pumpAndSettle();
        await check();
        await tester.tap(find.text('Volver al juego'));
        await tester.pumpAndSettle();
        await tester.tap(word('Terminé'));
        await tester.pumpAndSettle();
      }
      semantics.dispose();
    });
  }

  testWidgets('sin animaciones en Android, los juegos no se mueven', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    await open(tester);
    await tester.tap(tile('Mi pecera'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<PlayScreen>(find.byType(PlayScreen)).motion,
      Motion.still,
    );
  });

  testWidgets('la zona adulta pide mantener pulsado', (tester) async {
    await open(tester);
    await tester.tap(find.text('Adulto'));
    await tester.pumpAndSettle();
    expect(find.byType(AdultScreen), findsNothing);
    expect(find.textContaining('mantén pulsado'), findsOneWidget);
    final press = await tester.startGesture(
      tester.getCenter(find.text('Adulto')),
    );
    await tester.pump(AdultButton.hold);
    await press.up();
    await tester.pumpAndSettle();
    expect(find.byType(AdultScreen), findsOneWidget);
    expect(find.text('Vaciar el huerto'), findsNothing);
    await tester.tap(find.text('Lento'));
    await tester.pumpAndSettle();
    expect(app.settings.motion, Motion.soft);
  });

  testWidgets('traer una copia real, elegir niño y usar sus palabras', (
    tester,
  ) async {
    tester.view
      ..physicalSize = tablet
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final folder = Directory.systemTemp.createTempSync('tuki_app_');
    addTearDown(() => folder.deleteSync(recursive: true));
    final real = AppState(directory: folder, voice: Voice(FakeVoice()));
    Uint8List? next;
    await tester.pumpWidget(
      MaterialApp(
        home: AdultScreen(app: real, pick: () async => next),
      ),
    );
    Future<void> settle(Finder expected) async {
      for (var i = 0; i < 200 && expected.evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
      await tester.pumpAndSettle();
      expect(expected, findsOneWidget);
    }

    next = Uint8List.fromList([1, 2, 3]);
    await tester.tap(find.text('Traer una copia'));
    await settle(find.textContaining('no es una copia de Tuki Tuki'));

    next = File('test/fixtures/copia_tuki.zip').readAsBytesSync();
    await tester.tap(find.text('Traer una copia'));
    await settle(find.text('¿Quién va a jugar?'));
    await tester.tap(find.text('Leo'));
    await settle(find.textContaining('ya usan el tablero de Leo'));
    expect(
      find.textContaining('3 palabras, 1 foto propia y 1 voz grabada'),
      findsOneWidget,
    );

    // En «Mis palabras», mismo sitio, mismo hueco y mismas carpetas.
    await tester.pumpWidget(MaterialApp(home: WordsScreen(app: real)));
    await tester.pumpAndSettle();
    final gap =
        tester.getTopLeft(find.widgetWithText(PictoButton, 'Más')).dx -
        tester.getTopLeft(find.widgetWithText(PictoButton, 'Comida')).dx;
    final width = tester.getSize(find.widgetWithText(PictoButton, 'Más')).width;
    expect(gap, closeTo(2 * (width + 12), 1));
    await tester.tap(find.text('Comida'));
    await tester.pumpAndSettle();
    expect(find.text('Mi vaso'), findsOneWidget);
    await tester.tap(find.text('Página anterior'));
    await tester.pumpAndSettle();
    expect(find.text('Más'), findsOneWidget);
  });
}
