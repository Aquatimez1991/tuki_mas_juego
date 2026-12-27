import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../core/garden.dart';
import '../core/picto.dart';
import '../core/settings.dart';
import '../core/tank.dart';

/// Lo que necesita una actividad para empezar.
class ActivitySetup {
  final Motion motion;
  final Random random;

  /// Nombra algo que apareció al tocar la escena.
  final void Function(Picto) say;

  /// La palabra como la conoce el niño.
  final Picto Function(Word) picto;

  /// Pecera y huerto del niño, y cómo guardarlos.
  final Tank tank;
  final Garden garden;
  final VoidCallback saveTank, saveGarden;

  /// Toca un sonido WAV cuando termine la voz. Avisa al empezar (0), de los
  /// segundos que lleva y, con nulo, de que se ha callado.
  final void Function(Uint8List wav, void Function(double?) at) play;
  final VoidCallback hush;
  ActivitySetup({
    this.motion = Motion.normal,
    Random? random,
    this.say = _ignore,
    this.picto = Picto.bundled,
    Tank? tank,
    Garden? garden,
    this.saveTank = _nothing,
    this.saveGarden = _nothing,
    this.play = _silent,
    this.hush = _nothing,
  }) : random = random ?? Random(),
       tank = tank ?? Tank(),
       garden = garden ?? Garden();

  static void _ignore(Picto _) {}
  static void _nothing() {}
  static void _silent(Uint8List _, void Function(double?) at) => at(0);
}

/// Escena que cambia cuando se le pide con una palabra.
///
/// Cada petición tiene un efecto inmediato y limitado: al terminar, la escena
/// se queda en calma y hay un motivo para volver a pedir.
abstract class Activity extends ChangeNotifier {
  final Motion motion;
  Activity(this.motion);

  /// Palabras propias. «Parar» no se incluye: está siempre.
  List<Word> get words;

  /// Palabra que tiene sentido ahora; «Ayuda» la señala. Nulo si lo que toca
  /// es tocar la escena: entonces [help] señala dónde.
  Word? get hint;
  void help() {}

  /// Lo que se ve, para lectores de pantalla.
  String get description;
  bool get moving;

  /// Hace lo que pide [word]. Devuelve algo más que nombrar, si lo hay.
  Picto? ask(Word word);
  void stop();

  /// Avanza la animación. Solo se llama mientras [moving].
  void step(double seconds);
  Widget build(BuildContext context, String Function(String) label);
}

/// Un juego de la portada. Para añadir otro basta con sumarlo a `games`.
class ActivityInfo {
  final String name;
  final Activity Function(ActivitySetup) create;

  /// Deja la escena como en la portada.
  final void Function(Activity) pose;
  const ActivityInfo(this.name, this.create, this.pose);
}

/// Avance suave: arranca y frena sin golpes.
double ease(double t) => Curves.easeInOut.transform(t.clamp(0, 1));
