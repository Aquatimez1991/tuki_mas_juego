import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tuki_mas_juegos/app/picto_button.dart';
import 'package:tuki_mas_juegos/core/picto.dart';

void main() {
  Future<void> show(WidgetTester tester, String label, Size size) =>
      tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox.fromSize(
              size: size,
              child: PictoButton(
                picto: Picto.bundled(Words.teeth),
                label: label,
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

    // Si caben, se queda como siempre.
    await show(tester, 'Cepillarse los dientes', const Size(260, 168));
    expect(find.text('Cepillarse los dientes'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
