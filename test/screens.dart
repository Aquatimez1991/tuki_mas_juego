import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tuki_mas_juegos/main.dart';
import 'fakes.dart';

const tablet = Size(960, 600), phone = Size(390, 780);

/// Abre la portada en una pantalla de tamaño [size].
Future<MemoryApp> openApp(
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
  final app = MemoryApp(FakeVoice());
  await tester.pumpWidget(TukiMasJuegos(app: app));
  await tester.pumpAndSettle();
  return app;
}

Finder word(String text) => find.byKey(ValueKey(text));
Finder tile(String name) =>
    find.bySemanticsLabel(RegExp('^Jugar a ${RegExp.escape(name)}'));
