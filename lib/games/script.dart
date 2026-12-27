import 'dart:collection';
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../core/picto.dart';
import '../core/settings.dart';
import 'activity.dart';

/// Paso de algo que se pidió: llegar, echar, regar, crecer.
class Beat {
  final double seconds;

  /// Coloca la escena en ese momento del paso, de 0 a 1.
  final void Function(double) show;
  final VoidCallback? end;

  /// Sin movimiento, la escena espera aquí: si no, no se vería.
  final bool rest;
  Beat(this.seconds, this.show, {this.end, this.rest = false});
}

/// Sube y baja una vez.
double hump(double t) => t <= 0 || t >= 1 ? 0 : sin(pi * t);

/// Va sacando de [all], sin repetir hasta que hayan salido los demás.
class Bag<T> {
  final List<T> all;
  final Random random;
  final List<T> _left = [];
  Bag(this.all, this.random);

  /// Saca uno que cumpla [free]: alguno tiene que cumplirlo.
  T draw(bool Function(T) free) {
    if (!_left.any(free)) _left.addAll([...all]..shuffle(random));
    final next = _left.firstWhere(free);
    _left.remove(next);
    return next;
  }
}

/// Escena que cumple cada petición paso a paso y luego se queda en calma.
abstract class ScriptedActivity extends Activity {
  final ActivitySetup setup;
  ScriptedActivity(this.setup) : super(setup.motion);

  /// Cuánto se nota la respiración: así empieza y acaba sin saltos.
  double breath = 0;
  double clock = 0;
  @protected
  final Queue<Beat> script = Queue();
  double _spent = 0, _energy = 0;
  bool _awake = false;
  @protected
  bool get still => motion == Motion.still;

  @override
  bool get moving => _awake;

  void _advance(double time) {
    _spent += time;
    while (script.isNotEmpty) {
      final beat = script.first;
      if (_spent < beat.seconds) return beat.show(_spent / beat.seconds);
      _spent -= beat.seconds;
      _complete();
    }
    _spent = 0;
  }

  bool _complete() {
    final beat = script.removeFirst()..show(1);
    beat.end?.call();
    return beat.rest;
  }

  /// Una palabra nueva tiene efecto ya: lo que estaba en marcha se da por
  /// hecho.
  @protected
  void finish() {
    while (script.isNotEmpty) {
      _complete();
    }
    _spent = 0;
  }

  /// Lo cumple y sigue respirando [calm] segundos.
  @protected
  void go([double calm = 5]) {
    if (still) {
      while (script.isNotEmpty) {
        if (_complete()) break;
      }
    } else {
      _energy = calm;
      _awake = true;
    }
    notifyListeners();
  }

  /// Todo quieto al momento. Lo que estaba en marcha espera donde está.
  @override
  void stop() {
    _energy = 0;
    _awake = false;
    notifyListeners();
  }

  /// Sigue lo que «Parar» dejó a medias o, si no había nada, hace [beat].
  @protected
  void touch(Picto name, Beat beat) {
    setup.say(name);
    if (still) return notifyListeners();
    if (script.isEmpty) script.add(beat);
    go();
  }

  @override
  void step(double seconds) {
    if (!_awake) return;
    final time = motion == Motion.soft ? seconds * .6 : seconds;
    clock += time;
    if (script.isNotEmpty) {
      _advance(time);
    } else {
      _energy -= seconds;
    }
    final wanted = _energy > 1 ? 1 : 0;
    breath += (wanted - breath) * min(1, time * 4);
    if (_energy <= 0) {
      breath = 0;
      _awake = false;
    }
    notifyListeners();
  }
}
