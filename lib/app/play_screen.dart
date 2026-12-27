import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../core/app_state.dart';
import '../core/picto.dart';
import '../core/settings.dart';
import '../games/activity.dart';
import 'picto_button.dart';
import 'theme.dart';
import 'words_screen.dart';

/// Escena, palabras que la cambian y apoyos siempre en el mismo sitio.
class PlayScreen extends StatefulWidget {
  final AppState app;
  final ActivityInfo info;
  final Motion motion;
  final Random? random;
  const PlayScreen({
    super.key,
    required this.app,
    required this.info,
    required this.motion,
    this.random,
  });
  @override
  State<PlayScreen> createState() => _PlayScreenState();
}

class _PlayScreenState extends State<PlayScreen>
    with SingleTickerProviderStateMixin {
  late final Activity _scene = widget.info.create(
    ActivitySetup(
      motion: widget.motion,
      random: widget.random,
      say: (picto) => widget.app.voice.say([picto]),
      picto: widget.app.picto,
      tank: widget.app.tank,
      garden: widget.app.garden,
      saveTank: widget.app.saveTank,
      saveGarden: widget.app.saveGarden,
      play: widget.app.play,
      hush: widget.app.sound.stop,
    ),
  );
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  late List<Word> _words = _scene.words;
  Word? _suggested;
  Picto? _said;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    _scene.addListener(_wake);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _scene.dispose();
    super.dispose();
  }

  void _wake() {
    // También cambian al tocar la escena o cuando algo termina.
    if (!listEquals(_words, _scene.words)) {
      setState(() => _words = _scene.words);
    }
    // Una palabra señalada que ya no viene al caso confundiría.
    if (_suggested != null && _suggested != _scene.hint) {
      setState(() => _suggested = null);
    }
    if (_scene.moving && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration elapsed) {
    // Tras una pausa la escena sigue donde estaba, sin saltar.
    final seconds = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (_scene.moving) _scene.step(min(seconds, .05));
    if (!_scene.moving) _ticker.stop();
  }

  void _ask(Word word) {
    final picto = widget.app.picto(word);
    final Picto? extra;
    if (word == Words.stop) {
      _scene.stop();
      extra = null;
    } else {
      extra = _scene.ask(word);
    }
    widget.app.voice.say([picto, ?extra]);
    setState(() {
      _said = picto;
      _suggested = null;
    });
  }

  void _help() {
    final picto = widget.app.picto(Words.help);
    widget.app.voice.say([picto]);
    setState(() {
      _said = picto;
      _suggested = _scene.hint;
    });
    _scene.help();
  }

  void _finish() {
    // Nada de lo que estaba en marcha habla ya por encima.
    _ticker.stop();
    widget.app.sound.stop();
    widget.app.voice.say([widget.app.picto(Words.done)]);
    Navigator.pop(context);
  }

  void _openWords() {
    // Sus palabras se oyen sin música.
    widget.app.sound.stop();
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => WordsScreen(app: widget.app)),
    );
  }

  Widget _word(
    Word word, {
    VoidCallback? onTap,
    Axis direction = Axis.vertical,
    bool compact = false,
    bool tight = false,
    bool low = false,
  }) {
    final picto = widget.app.picto(word);
    return PictoButton(
      key: ValueKey(word.text),
      picto: picto,
      label: widget.app.label(picto.text),
      suggested: _suggested == word,
      direction: direction,
      compact: compact,
      tight: tight,
      low: low,
      onTap: onTap ?? () => _ask(word),
    );
  }

  Widget _stage() => ClipRRect(
    borderRadius: BorderRadius.circular(20),
    child: Stack(
      fit: StackFit.expand,
      children: [
        ListenableBuilder(
          listenable: _scene,
          builder: (_, child) =>
              Semantics(label: _scene.description, child: child),
          child: RepaintBoundary(
            child: _scene.build(context, widget.app.label),
          ),
        ),
        if (_said case final said?)
          // Solo informa: lo que haya debajo se puede seguir tocando.
          IgnorePointer(
            child: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: ExcludeSemantics(
                  child: Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 36,
                            height: 36,
                            child: PictoImage(said),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            widget.app.label(said.text),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final narrow = !landscape && MediaQuery.sizeOf(context).width < 720;
    // En un teléfono horizontal, el sitio es para los botones y la escena.
    final gap = MediaQuery.sizeOf(context).height < 420 ? 8.0 : 12.0;
    // «Parar» es siempre la última: su sitio no cambia entre actividades.
    final words = LayoutBuilder(
      builder: (context, box) {
        final all = [..._words, Words.stop];
        // Con poca altura, el símbolo va al lado de la palabra: siempre se ve.
        final low = landscape && box.maxHeight / all.length < 90;
        final tight = !landscape && box.maxWidth / all.length < 90;
        return Flex(
          direction: landscape ? Axis.vertical : Axis.horizontal,
          spacing: low || tight ? gap / 2 : gap,
          children: [
            for (final word in all)
              Expanded(
                child: SizedBox.expand(
                  child: _word(word, tight: tight, low: low),
                ),
              ),
          ],
        );
      },
    );
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(gap),
          child: Column(
            spacing: gap,
            children: [
              Expanded(
                child: landscape
                    ? Row(
                        spacing: gap,
                        children: [
                          Expanded(child: _stage()),
                          SizedBox(width: 176, child: words),
                        ],
                      )
                    : Column(
                        spacing: gap,
                        children: [
                          Expanded(child: _stage()),
                          SizedBox(height: 168, child: words),
                        ],
                      ),
              ),
              Material(
                color: AppTheme.bar,
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: EdgeInsets.all(gap - 4),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 8,
                      children: [
                        Expanded(
                          child: _word(
                            Words.help,
                            onTap: _help,
                            direction: Axis.horizontal,
                            compact: narrow,
                          ),
                        ),
                        Expanded(
                          child: PictoButton(
                            key: const ValueKey('Mis palabras'),
                            picto: Picto.bundled(
                              const Word('Mis palabras', 6517),
                            ),
                            label: widget.app.label('Mis palabras'),
                            direction: Axis.horizontal,
                            compact: narrow,
                            onTap: _openWords,
                          ),
                        ),
                        Expanded(
                          child: _word(
                            Words.done,
                            onTap: _finish,
                            direction: Axis.horizontal,
                            compact: narrow,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
