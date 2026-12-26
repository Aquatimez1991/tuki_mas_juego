import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../core/picto.dart';
import '../../core/settings.dart';
import '../../core/tank.dart';
import '../activity.dart';
import 'art.dart';
import 'views.dart';

/// Pez dentro del agua. Sitios y velocidades son proporción de la pecera.
class Swimmer {
  final Fish fish;
  Offset place;
  Offset speed = Offset.zero;
  Offset? _goal;
  Flake? _flake;

  /// Hacia dónde mira: 1, derecha; -1, izquierda. [look] va detrás al girar.
  double side = 1, look = 1;

  /// Avance de la ola que le recorre el cuerpo.
  double wave;

  /// De 0 (en la hoja) a 1 (ya en el agua).
  double arrived = 1;

  /// Lo que le queda de voltereta, de 1 a 0, y de estar contento, en segundos.
  double twirl = 0, happy = 0;
  bool _held = false;
  int _eaten = 0;
  Swimmer(this.fish, this.place, this.wave);

  late final face = faceOf(fish);
  ui.Image? _image;
  double _scale = 0;
  late Paint _paint;

  /// Su dibujo a la escala [wanted]. Se pinta una vez y después solo se
  /// deforma al nadar; se repite si cambia mucho de tamaño, para verlo nítido.
  (ui.Image, Paint) picture(double wanted) {
    if (_image case final image?
        when wanted < _scale * 1.2 && wanted > _scale * .55) {
      return (image, _paint);
    }
    dispose();
    _scale = wanted.clamp(.05, 1.5);
    final recorder = ui.PictureRecorder();
    paintFish(
      Canvas(recorder)
        ..scale(_scale)
        ..translate(margin, margin),
      fish,
    );
    final picture = recorder.endRecording();
    final image = _image = picture.toImageSync(
      ((sheet.width + margin * 2) * _scale).ceil(),
      ((sheet.height + margin * 2) * _scale).ceil(),
    );
    picture.dispose();
    _paint = Paint()
      ..shader = ui.ImageShader(
        image,
        TileMode.clamp,
        TileMode.clamp,
        Matrix4.identity().storage,
        filterQuality: FilterQuality.medium,
      );
    return (image, _paint);
  }

  double get size => FishShape.all[fish.kind]!.size * (.8 + .4 * fish.growth);
  void dispose() {
    _image?.dispose();
    _image = null;
  }
}

class Flake {
  Offset place;

  /// Segundos que lleva en la arena.
  double rested = 0;
  final int color;
  Flake(this.place, this.color);
}

/// Dedo apoyado: lleva un pez o un adorno, o llama a los peces.
class _Finger {
  final Swimmer? fish;
  final Decor? decor;
  Offset at;
  double travelled = 0;
  _Finger(this.at, {this.fish, this.decor});
}

/// Pecera que se cuida: «Dibujar» trae la hoja, «Ir» lleva el pez al agua,
/// «Comer» les echa comida y «Poner» adorna. Crece con cada pez.
class AquariumActivity extends Activity {
  static const _floor = .86;
  final ActivitySetup setup;
  final Tank tank;
  final List<Swimmer> swimmers = [];
  final List<Flake> food = [];

  /// Lo que le falta por caer a cada adorno recién puesto, de 1 a 0.
  final Map<Decor, double> falling = {};

  /// Avisa de cambios que no son movimiento: hoja, colores y adornos.
  final ValueNotifier<int> layout = ValueNotifier(0);

  late Fish paper;
  late FishKind _kind = tank.drafts.keys.lastOrNull ?? FishKind.round;
  bool onPaper = false;

  /// Color y herramienta de la hoja.
  int color = colors[4].$2;
  bool filling = false;

  /// Se ven los adornos que se pueden poner.
  bool choosing = false;

  /// «Ayuda» señala la hoja o un adorno.
  bool pointed = false;
  final Map<int, Stroke> _strokes = {};
  final Map<int, _Finger> _fingers = {};

  /// Peces que caben con holgura. Va detrás de los que hay, para ver crecer.
  double room;
  double clock = 0;
  double _energy = 0;
  int _again = 0;
  bool _awake = false, _fed = false, _unsaved = false;
  Size stage = const Size(1068, 688);

  /// Píxeles por punto de la pantalla.
  double density = 1;

  static const colors = [
    ('Rojo', 0xFFE0503F),
    ('Naranja', 0xFFF0943A),
    ('Amarillo', 0xFFF7CC45),
    ('Verde', 0xFF5FB07A),
    ('Azul', 0xFF4E94C4),
    ('Morado', 0xFF9A78BF),
    ('Blanco', Fish.blank),
  ];

  AquariumActivity(this.setup)
    : tank = setup.tank,
      room = setup.tank.fish.length.toDouble(),
      super(setup.motion) {
    for (final fish in tank.fish) {
      swimmers.add(_swimmer(fish));
    }
    if (swimmers.isEmpty) _open();
  }

  bool get _still => motion == Motion.still;

  @override
  List<Word> get words => onPaper
      ? const [Words.go, Words.other]
      : const [Words.draw, Words.eat, Words.put];
  @override
  Word? get hint {
    if (onPaper) return paper.painted ? Words.go : null;
    if (choosing && absent != null) return null;
    return swimmers.isEmpty || _fed ? Words.draw : Words.eat;
  }

  @override
  bool get moving => _awake;
  @override
  String get description {
    if (onPaper) return 'Para pintar: ${FishShape.all[paper.kind]!.name}';
    String count(int n, String one, String many) => '$n ${n == 1 ? one : many}';
    return 'Pecera con ${count(swimmers.length, 'pez', 'peces')} y '
        '${count(tank.decor.length, 'adorno', 'adornos')}'
        '${_awake ? ', nadando' : ''}';
  }

  /// Primer adorno que todavía no está en la pecera.
  Decor? get absent =>
      Decor.values.where((d) => !tank.decor.containsKey(d)).firstOrNull;

  Swimmer _swimmer(Fish fish) {
    final random = setup.random;
    final swimmer = Swimmer(fish, Offset.zero, random.nextDouble() * 6);
    swimmer.side = swimmer.look = random.nextBool() ? 1 : -1;
    return swimmer..place = _somewhere(swimmer);
  }

  Offset _somewhere(Swimmer swimmer) => _inside(
    swimmer,
    Offset(setup.random.nextDouble(), .08 + .74 * setup.random.nextDouble()),
  );

  /// Sin salirse del agua, según lo que ocupa.
  Offset _inside(Swimmer swimmer, Offset place) {
    final view = TankView.of(this);
    final long = view.unit * swimmer.size;
    final x = min(.5, long * .5 / view.water.width);
    final y = min(.42, long * .3 / view.water.height);
    return Offset(place.dx.clamp(x, 1 - x), place.dy.clamp(y, _floor - y / 2));
  }

  void _show() {
    layout.value++;
    notifyListeners();
  }

  /// Los peces nadan un rato y descansan: hay motivo para volver a pedir.
  void _wake(double seconds) {
    _energy = max(_energy, seconds);
    _awake = !_still;
  }

  void _keep() {
    if (_unsaved) setup.saveTank();
    _unsaved = false;
  }

  @override
  Picto? ask(Word word) {
    pointed = false;
    if (_still) _calmFaces();
    if (word != Words.put) choosing = false;
    Picto? extra;
    if (word == Words.draw) {
      _open();
    } else if (word == Words.other) {
      _open(other: onPaper);
      extra = Picto(FishShape.all[paper.kind]!.name);
    } else if (word == Words.go) {
      if (onPaper) _release();
      _wake(14);
    } else if (word == Words.eat) {
      _feed();
    } else if (word == Words.put) {
      onPaper = false;
      // La primera vez enseña los adornos; repetirla pone el siguiente.
      if (choosing && absent != null) {
        extra = Picto(DecorShape.all[absent]!.name);
        _place(absent!);
      }
      choosing = true;
    }
    _show();
    return extra;
  }

  /// Trae la hoja. Con la pecera llena vuelve un pez que ya estaba, para
  /// pintarlo otra vez: nunca se quita uno sin que el niño lo vea.
  void _open({bool other = false}) {
    if (tank.full) {
      if (other || !onPaper) paper = tank.fish[_again++ % tank.fish.length];
    } else {
      if (other) _kind = FishKind.values[(_kind.index + 1) % _kinds];
      paper = tank.drafts.putIfAbsent(_kind, () => Fish(_kind));
    }
    onPaper = true;
    _awake = _fed = false;
    _strokes.clear();
    _drop();
    _keep();
  }

  static final _kinds = FishKind.values.length;

  void _release() {
    // En la hoja en blanco hace falta algún trazo; en las demás, ninguno.
    if (paper.kind == FishKind.free && paper.strokes.isEmpty) {
      pointed = true;
      return;
    }
    final again = swimmers.indexWhere((s) => s.fish == paper);
    final swimmer = _swimmer(paper)
      ..side = 1
      ..look = 1
      ..arrived = _still ? 1 : 0;
    if (again < 0) {
      tank.fish.add(paper);
      swimmers.add(swimmer);
    } else {
      swimmers[again].dispose();
      swimmers[again] = swimmer;
    }
    tank.drafts.remove(paper.kind);
    onPaper = false;
    if (_still) room = swimmers.length.toDouble();
    _unsaved = true;
    _keep();
  }

  void _feed() {
    if (onPaper && swimmers.isEmpty) return;
    onPaper = false;
    _fed = true;
    food.clear();
    for (final swimmer in swimmers) {
      swimmer._eaten = 0;
    }
    if (_still) {
      // Sin movimiento, a cada uno le aparece la comida delante.
      final view = TankView.of(this);
      for (final swimmer in swimmers) {
        _grow(swimmer);
        food.add(Flake(view.mouth(swimmer) + Offset(.03 * swimmer.side, 0), 0));
      }
      _keep();
      return;
    }
    final count = min(40, max(6, swimmers.length * 2));
    for (var i = 0; i < count; i++) {
      food.add(
        Flake(
          Offset(
            (i + .2 + .6 * setup.random.nextDouble()) / count,
            // No llega toda a la vez.
            -.02 - .3 * setup.random.nextDouble(),
          ),
          i,
        ),
      );
    }
    _wake(18);
  }

  void _grow(Swimmer swimmer) {
    swimmer
      ..happy = 1.6
      .._eaten += 1
      ..fish.growth = min(1, swimmer.fish.growth + .04);
    _unsaved = true;
  }

  void _calmFaces() {
    food.clear();
    for (final swimmer in swimmers) {
      swimmer.happy = 0;
    }
  }

  void _place(Decor decor) {
    tank.decor[decor] = DecorShape.all[decor]!.home;
    if (!_still) falling[decor] = 1;
    _unsaved = true;
    _keep();
    _wake(6);
  }

  /// Pone el adorno o, si ya está, lo quita.
  void toggle(Decor decor) {
    pointed = false;
    setup.say(Picto(DecorShape.all[decor]!.name));
    if (tank.decor.remove(decor) == null) {
      _place(decor);
    } else {
      falling.remove(decor);
      _unsaved = true;
      _keep();
    }
    _show();
  }

  @override
  void help() {
    pointed = hint == null;
    _show();
  }

  /// Todo quieto al momento. En la hoja, deja de dibujar y vuelve a la pecera;
  /// lo pintado espera en la hoja.
  @override
  void stop() {
    if (swimmers.isNotEmpty) onPaper = false;
    pointed = choosing = false;
    _energy = 0;
    _awake = false;
    _strokes.clear();
    _drop();
    if (_still) _calmFaces();
    for (final swimmer in swimmers) {
      swimmer.speed = Offset.zero;
    }
    _keep();
    _show();
  }

  void _drop() {
    for (final finger in _fingers.values) {
      finger.fish?._held = false;
    }
    _fingers.clear();
  }

  // ---- Hoja

  void choose(int value) {
    color = value;
    _show();
  }

  void fill(bool value) {
    filling = value;
    _show();
  }

  /// Cada dedo pinta su trazo: apoyar la mano no estropea el dibujo.
  void press(int finger, Offset at) {
    pointed = false;
    final bare = paper.kind == FishKind.free && paper.strokes.isEmpty;
    if (filling && !bare) {
      paper.base = color;
    } else {
      paper.strokes.add(_strokes[finger] = Stroke(color, [at]));
    }
    _unsaved = true;
    _show();
  }

  void draw(int finger, Offset at) {
    final points = _strokes[finger]?.points;
    if (points == null || (points.last - at).distance < 6) return;
    points.add(at);
    notifyListeners();
  }

  void lift(int finger) => _strokes.remove(finger);

  // ---- Pecera

  /// Toca un pez, un adorno o el agua, por este orden.
  void touch(int id, Offset at) {
    final view = TankView.of(this);
    final fish = swimmers.reversed
        .where((s) => view.reaches(s, at))
        .firstOrNull;
    if (fish != null) {
      fish._held = true;
      _fingers[id] = _Finger(at, fish: fish);
    } else {
      _fingers[id] = _Finger(at, decor: view.decorIn(tank, at));
    }
    if (_still && fish == null && _fingers[id]!.decor == null) {
      // Sin movimiento, se vuelven a mirar el dedo.
      for (final swimmer in swimmers) {
        swimmer.side = swimmer.look = view.placeOf(at).dx < swimmer.place.dx
            ? -1
            : 1;
      }
    }
    _wake(9);
    notifyListeners();
  }

  void drag(int id, Offset at) {
    final finger = _fingers[id];
    if (finger == null) return;
    final view = TankView.of(this);
    final step = at - finger.at;
    finger
      ..at = at
      ..travelled += step.distance;
    if (finger.fish case final fish?) {
      fish.place = _inside(
        fish,
        fish.place +
            Offset(step.dx / view.water.width, step.dy / view.water.height),
      );
      if (step.dx.abs() > .5) fish.side = step.dx.sign;
      if (_still) fish.look = fish.side;
    } else if (finger.decor case final decor?) {
      final place = tank.decor[decor]!;
      tank.decor[decor] = Offset(
        (place.dx + step.dx / view.water.width).clamp(.05, .95),
        (place.dy + step.dy / view.sand.height).clamp(0, 1),
      );
      _unsaved = true;
    }
    _wake(9);
    notifyListeners();
  }

  void release(int id) {
    final finger = _fingers.remove(id);
    if (finger?.fish case final fish?) {
      fish
        .._held = false
        .._goal = null;
      if (finger!.travelled < 12) {
        fish.happy = 1.4;
        if (_still) {
          fish.side = fish.look = -fish.side;
        } else {
          fish.twirl = 1;
        }
      }
    }
    if (!_awake) _keep();
    notifyListeners();
  }

  // ---- Movimiento

  @override
  void step(double seconds) {
    if (!_awake) return;
    final time = motion == Motion.soft ? seconds * .6 : seconds;
    clock += time;
    _energy -= seconds;
    final tired = _energy <= 0 && _fingers.isEmpty;
    final wanted = swimmers.length.toDouble();
    room = room < wanted ? min(wanted, room + time * .8) : wanted;
    falling.updateAll((_, left) => left - time / .9);
    falling.removeWhere((_, left) => left <= 0);
    _sink(time, tired);
    _chase();
    var settled = room == wanted && falling.isEmpty && food.isEmpty;
    for (final (i, swimmer) in swimmers.indexed) {
      _swim(swimmer, i, time, tired);
      settled &=
          swimmer.arrived == 1 &&
          swimmer.twirl == 0 &&
          swimmer.happy == 0 &&
          swimmer.look == swimmer.side &&
          swimmer.speed == Offset.zero;
    }
    if (tired && settled) {
      _awake = false;
      _keep();
    }
    notifyListeners();
  }

  /// La comida baja despacio, espera un poco en la arena y se deshace.
  void _sink(double time, bool tired) {
    for (final flake in food) {
      if (flake.place.dy < _floor) {
        final drift = sin(clock * 1.6 + flake.color) * .012;
        flake.place += Offset(drift, .085) * time;
      } else {
        flake.rested += time;
      }
    }
    food.removeWhere((f) => tired || f.rested > 3);
  }

  /// Reparte la comida: elige antes quien menos ha comido, y cada uno va a
  /// por la suya sin cambiar de idea.
  void _chase() {
    final view = TankView.of(this);
    bool ready(Swimmer s) => !s._held && s.arrived == 1 && s.twirl == 0;
    for (final swimmer in swimmers) {
      final flake = swimmer._flake;
      if (flake == null) continue;
      final gap = flake.place - view.mouth(swimmer);
      if (!ready(swimmer) || !food.contains(flake)) {
        swimmer._flake = null;
      } else if (gap.dx.abs() < .03 && gap.dy.abs() < .075) {
        food.remove(flake);
        swimmer._flake = null;
        _grow(swimmer);
      }
    }
    final taken = {for (final swimmer in swimmers) ?swimmer._flake};
    final free = [
      for (final flake in food)
        if (flake.place.dy > .02 && !taken.contains(flake)) flake,
    ];
    final hungry = [
      for (final swimmer in swimmers)
        if (swimmer._flake == null && ready(swimmer)) swimmer,
    ]..sort((a, b) => a._eaten.compareTo(b._eaten));
    for (final swimmer in hungry) {
      if (free.isEmpty) break;
      final mouth = view.mouth(swimmer);
      swimmer._flake = free.reduce(
        (a, b) =>
            (a.place - mouth).distance <= (b.place - mouth).distance ? a : b,
      );
      free.remove(swimmer._flake);
    }
  }

  void _swim(Swimmer s, int index, double time, bool tired) {
    s
      ..happy = max(0, s.happy - time)
      ..twirl = max(0, s.twirl - time / .9)
      ..arrived = min(1, s.arrived + time / 1.6);
    if (s.look != s.side) {
      s.look = s.side > s.look
          ? min(s.side, s.look + time * 5)
          : max(s.side, s.look - time * 5);
    }
    s.wave += time * (2.4 + 26 * min(.25, s.speed.distance));
    if (s._held || s.arrived < 1) {
      s.speed = Offset.zero;
      return;
    }
    final view = TankView.of(this);
    final flake = s._flake;
    final Offset? goal;
    var top = .1 + .05 * sin(index * 2.4);
    if (tired || s.twirl > 0) {
      goal = null;
    } else if (flake != null) {
      // Gira solo si la tiene detrás, y lleva a ella la boca, no el centro.
      final reach = view.reach(s);
      if ((flake.place.dx - s.place.dx) * s.side < -reach * .3) {
        s.side = -s.side;
      }
      goal = flake.place - Offset(reach * s.side, 0);
      top = .32;
    } else if (_fingers.values.where((f) => f.fish == null && f.decor == null)
        case final calls when calls.isNotEmpty) {
      // Acuden al dedo y se reparten alrededor.
      final spread = Offset.fromDirection(index * 2.4, .05 + .012 * index);
      goal = view.placeOf(calls.last.at) + spread;
      top = .26;
    } else {
      final old = s._goal;
      if (old == null || (old - s.place).distance < .06) {
        s._goal = _somewhere(s);
      }
      goal = s._goal;
    }
    final way = goal == null ? Offset.zero : _inside(s, goal) - s.place;
    final distance = way.distance;
    final wish = distance < .004
        ? Offset.zero
        : way / distance * min(top, distance * 2.6);
    final push = tired ? Offset.zero : _apart(s, view);
    s.speed += (wish + push - s.speed) * min(1, time * 3.2);
    if (goal == null && s.speed.distance < .006) s.speed = Offset.zero;
    // Mira a donde va; un empujón de otro pez no le hace girar.
    if (flake == null && way.dx.abs() > .08) s.side = way.dx.sign;
    s.place = _inside(s, s.place + s.speed * time);
  }

  /// Se dejan sitio para que cada uno se vea y se pueda tocar.
  Offset _apart(Swimmer s, TankView view) {
    var push = Offset.zero;
    for (final other in swimmers) {
      if (other == s || other.arrived < 1) continue;
      final gap = (view.at(s.place) - view.at(other.place)) / view.unit;
      final near = 1 - gap.distance / .95;
      if (near > 0 && near < 1) push += gap / gap.distance * near * .16;
    }
    return push;
  }

  @override
  Widget build(BuildContext context, String Function(String) label) =>
      ListenableBuilder(
        listenable: layout,
        builder: (context, _) =>
            onPaper ? PaperView(this) : TankScene(this, label),
      );

  @override
  void dispose() {
    _keep();
    for (final swimmer in swimmers) {
      swimmer.dispose();
    }
    layout.dispose();
    super.dispose();
  }

  /// Pecera de muestra para la portada.
  static void pose(Activity activity) {
    final scene = activity as AquariumActivity;
    for (final (kind, base, stripes, place, side) in const [
      (FishKind.round, 1, 2, Offset(.36, .3), 1.0),
      (FishKind.angel, 3, 2, Offset(.72, .48), -1.0),
      (FishKind.puffer, 5, 6, Offset(.36, .7), 1.0),
    ]) {
      final fish = Fish(
        kind,
        base: colors[base].$2,
        strokes: [
          for (final x in const [300.0, 400.0])
            Stroke(colors[stripes].$2, [Offset(x, 60), Offset(x - 20, 400)]),
        ],
        growth: 1,
      );
      scene.tank.fish.add(fish);
      scene.swimmers.add(
        Swimmer(fish, place, 1)
          ..side = side
          ..look = side,
      );
    }
    scene
      ..tank.decor[Decor.plant] = DecorShape.all[Decor.plant]!.home
      ..tank.decor[Decor.castle] = DecorShape.all[Decor.castle]!.home
      ..room = 3
      ..onPaper = false;
  }
}
