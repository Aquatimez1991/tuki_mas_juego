import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tuki_mas_juegos/app/picto_button.dart';
import 'package:tuki_mas_juegos/core/picto.dart';

void main() {
  Future<void> show(
    WidgetTester tester,
    String label,
    Size size, {
    bool low = false,
  }) => tester.pumpWidget(
    MaterialApp(
      home: Center(
        child: SizedBox.fromSize(
          size: size,
          child: PictoButton(
            picto: Picto.bundled(Words.teeth),
            label: label,
            low: low,
            onTap: () {},
          ),
        ),
      ),
    ),
  );

  testWidgets('un nombre largo se encoge sin partir sus palabras', (
    tester,
  ) async {
    await show(tester, 'Cepillarse los dientes', const Size(64, 168));
    final name = find.text('Cepillarse\nlos dientes');
    expect(name, findsOneWidget);
    final button = tester.getRect(find.byType(PictoButton));
    expect(button.contains(tester.getRect(name).topLeft), isTrue);
    expect(button.contains(tester.getRect(name).bottomRight), isTrue);
    expect(tester.getSize(find.byType(PictoImage)).height, greaterThan(80));

    // Si cabe en una línea, no se divide.
    await show(tester, 'Cepillarse los dientes', const Size(460, 168));
    expect(find.text('Cepillarse los dientes'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('con el texto muy grande, el símbolo sigue a la vista', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await show(tester, 'Tengo calor', const Size(176, 100));
    expect(
      tester.getSize(find.byType(PictoImage)).height,
      greaterThanOrEqualTo(32),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('con poca altura, el nombre no se corta', (tester) async {
    await show(tester, 'Tengo calor', const Size(176, 48), low: true);
    final name = find.byType(Text);
    final button = tester.getRect(find.byType(PictoButton));
    expect(button.contains(tester.getRect(name).topLeft), isTrue);
    expect(button.contains(tester.getRect(name).bottomRight), isTrue);
    expect(tester.getSize(find.byType(PictoImage)).height, 40);
    expect(tester.takeException(), isNull);
  });
}
