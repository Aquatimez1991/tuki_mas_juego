import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../core/app_state.dart';
import '../core/picto.dart';
import '../core/settings.dart';
import '../games/activity.dart';
import '../games/games.dart';
import 'adult_screen.dart';
import 'play_screen.dart';
import 'theme.dart';

class HomeScreen extends StatelessWidget {
  final AppState app;
  const HomeScreen({super.key, required this.app});

  void _play(BuildContext context, ActivityInfo info) {
    // Decir a qué se va a jugar anticipa el cambio de pantalla.
    app.voice.say([Picto(info.name)]);
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (context) =>
            PlayScreen(app: app, info: info, motion: app.motionFor(context)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('¿A qué jugamos?'),
      actions: [
        AdultButton(
          onOpen: () => Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => AdultScreen(app: app)),
          ),
        ),
        const SizedBox(width: 8),
      ],
    ),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: app,
        builder: (context, _) => LayoutBuilder(
          builder: (context, box) {
            final tile = tileSize(box.biggest, games.length);
            return Center(
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: _gap,
                runSpacing: _gap,
                children: [
                  for (final info in games)
                    SizedBox.fromSize(
                      size: tile,
                      child: _Tile(
                        info: info,
                        label: app.label(info.name),
                        onTap: () => _play(context, info),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    ),
  );
}

const _gap = 16.0;

/// Tamaño de cada ficha con las columnas que las dejan más grandes: todas
/// iguales, se vean en una fila o en varias, y siempre sin desplazarse.
Size tileSize(Size screen, int count) {
  var best = Size.zero;
  for (var columns = 1; columns <= count; columns++) {
    final rows = (count / columns).ceil();
    final size = Size(
      ((screen.width - _gap * (columns + 1)) / columns).floorToDouble(),
      ((screen.height - _gap * (rows + 1)) / rows).floorToDouble(),
    );
    if (min(size.width * .9, size.height) > min(best.width * .9, best.height)) {
      best = size;
    }
  }
  return best;
}

class _Tile extends StatefulWidget {
  final ActivityInfo info;
  final String label;
  final VoidCallback onTap;
  const _Tile({required this.info, required this.label, required this.onTap});
  @override
  State<_Tile> createState() => _TileState();
}

class _TileState extends State<_Tile> {
  // Escena quieta: la portada enseña lo mismo que se verá al entrar.
  late final Activity _scene = widget.info.create(
    ActivitySetup(motion: Motion.still, random: Random(3)),
  );
  @override
  void initState() {
    super.initState();
    widget.info.pose(_scene);
  }

  @override
  void dispose() {
    _scene.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Jugar a ${widget.info.name}',
    onTap: widget.onTap,
    excludeSemantics: true,
    child: Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppTheme.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onTap,
        child: LayoutBuilder(
          builder: (context, box) {
            // Con poca altura, el nombre va al lado del dibujo.
            final low = box.maxHeight < 110;
            // En un sitio estrecho, los nombres largos van en dos líneas.
            final split =
                (low || box.maxWidth < 180) && widget.label.length > 8;
            final name = Padding(
              padding: const EdgeInsets.all(8),
              child: Container(
                width: low ? box.maxWidth * .42 : null,
                constraints: BoxConstraints(maxHeight: box.maxHeight * .4),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    split ? widget.label.replaceAll(' ', '\n') : widget.label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            );
            return Flex(
              direction: low ? Axis.horizontal : Axis.vertical,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: IgnorePointer(child: _scene.build(context, (t) => t)),
                ),
                name,
              ],
            );
          },
        ),
      ),
    ),
  );
}

/// Se abre manteniéndolo pulsado: evita entrar por accidente y no hay una
/// clave que olvidar. Detrás no hay nada que deje al niño sin sus palabras.
class AdultButton extends StatefulWidget {
  static const hold = Duration(seconds: 2);
  final VoidCallback onOpen;
  const AdultButton({super.key, required this.onOpen});
  @override
  State<AdultButton> createState() => _AdultButtonState();
}

class _AdultButtonState extends State<AdultButton> {
  Timer? _timer;

  void _press() => _timer = Timer(AdultButton.hold, () {
    _timer = null;
    widget.onOpen();
  });

  void _release() {
    if (_timer == null) return;
    _timer!.cancel();
    _timer = null;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Para entrar, mantén pulsado «Adulto» dos segundos.'),
        ),
      );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Adulto',
    onTap: widget.onOpen,
    excludeSemantics: true,
    child: Listener(
      onPointerDown: (_) => _press(),
      onPointerUp: (_) => _release(),
      onPointerCancel: (_) => _release(),
      child: const Padding(
        padding: EdgeInsets.all(12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [Icon(Icons.lock_outline), Text('Adulto')],
        ),
      ),
    ),
  );
}
