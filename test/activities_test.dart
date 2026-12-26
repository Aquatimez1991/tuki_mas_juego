import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:tuki_mas_juegos/core/picto.dart';
import 'package:tuki_mas_juegos/core/settings.dart';
import 'package:tuki_mas_juegos/games/activity.dart';
import 'package:tuki_mas_juegos/games/games.dart';

ActivitySetup setup([Motion motion = Motion.normal]) =>
    ActivitySetup(motion: motion, random: Random(1));

/// Avanza hasta que se detiene. Devuelve los segundos que tardó.
double run(Activity scene, {double limit = 60}) {
  var time = 0.0;
  while (scene.moving && time < limit) {
    scene.step(1 / 60);
    time += 1 / 60;
  }
  return time;
}

void main() {
  for (final motion in Motion.values) {
    for (final info in games) {
      test('${info.name} (${motion.name}): todo cambia algo y acaba', () {
        final scene = info.create(setup(motion));
        for (final word in scene.words) {
          var changes = 0;
          void count() => changes++;
          scene.addListener(count);
          scene.ask(word);
          expect(changes, greaterThan(0), reason: word.text);
          if (motion == Motion.still) expect(scene.moving, isFalse);
          // El primer fotograma siempre dura 0 segundos.
          final started = scene.moving;
          scene.step(0);
          expect(scene.moving, started, reason: word.text);
          // Un efecto sin fin quitaría el motivo para volver a pedir.
          expect(run(scene), lessThan(25), reason: word.text);
          scene.removeListener(count);
        }
        scene.ask(scene.words.first);
        scene.stop();
        expect(run(scene), lessThan(1), reason: 'Parar');
        // Tras Parar siempre hay cómo seguir: una palabra o algo que tocar.
        if (scene.hint case final hint?) {
          expect([...scene.words, Words.stop], contains(hint));
        } else {
          var pointed = false;
          scene
            ..addListener(() => pointed = true)
            ..help();
          expect(pointed, isTrue);
        }
      });
    }
  }
}
