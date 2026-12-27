import 'dart:io';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../core/app_state.dart';
import '../core/picto.dart';
import '../core/settings.dart';
import '../core/tank.dart';
import '../core/tuki_copy.dart';

/// Abre el selector de Android. Devuelve nulo si se cancela.
Future<Uint8List?> pickCopy() async {
  final file = await openFile(
    acceptedTypeGroups: const [
      XTypeGroup(
        label: 'Copia de Tuki Tuki',
        extensions: ['zip'],
        // Algunas aplicaciones no etiquetan bien los ZIP.
        mimeTypes: ['application/zip', 'application/octet-stream'],
      ),
    ],
  );
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  try {
    // El selector deja otra copia, con fotos y voces, en la caché.
    final copy = File(file.path);
    await copy.delete();
    // Su carpeta, solo si queda vacía.
    await copy.parent.delete();
  } on FileSystemException {
    // Android también vacía esa carpeta.
  }
  return bytes;
}

class AdultScreen extends StatefulWidget {
  final AppState app;
  final Future<Uint8List?> Function() pick;
  const AdultScreen({super.key, required this.app, this.pick = pickCopy});
  @override
  State<AdultScreen> createState() => _AdultScreenState();
}

class _AdultScreenState extends State<AdultScreen> {
  bool _busy = false;
  String? _message;
  late double _volume = widget.app.settings.volume;

  Future<void> _run(Future<String?> Function() action) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    String? message;
    try {
      message = await action();
    } on CopyException catch (error) {
      message = error.message;
    } catch (_) {
      message = 'No se pudo completar. No se cambió nada.';
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _message = message;
        _volume = widget.app.settings.volume;
      });
    }
  }

  Future<String?> _import() async {
    final bytes = await widget.pick();
    if (bytes == null) return null;
    final profiles = await compute(readTukiCopy, bytes);
    if (!mounted) return null;
    final profile = profiles.length == 1
        ? profiles.single
        : await showDialog<CopyProfile>(
            context: context,
            builder: (context) => SimpleDialog(
              title: const Text('¿Quién va a jugar?'),
              children: [
                for (final profile in profiles)
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(context, profile),
                    padding: const EdgeInsets.all(20),
                    child: Text(profile.name),
                  ),
              ],
            ),
          );
    if (profile == null) return null;
    await widget.app.useBoard(profile);
    return 'Listo. Los juegos ya usan el tablero de ${profile.name}.';
  }

  Future<bool> _confirm(String title, String content, String action) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Conservar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<String?> _emptyTank() async {
    final confirmed = await _confirm(
      'Vaciar la pecera',
      'Se borran los peces pintados y los adornos. No se pueden recuperar. '
          'Conviene que el niño lo sepa antes.',
      'Vaciar',
    );
    if (confirmed) await widget.app.emptyTank();
    return null;
  }

  Future<String?> _emptyGarden() async {
    final confirmed = await _confirm(
      'Vaciar el huerto',
      'Se quitan las plantas y lo que hay en la cesta. No se puede recuperar. '
          'Conviene que el niño lo sepa antes.',
      'Vaciar',
    );
    if (confirmed) await widget.app.emptyGarden();
    return null;
  }

  Future<String?> _remove() async {
    final confirmed = await _confirm(
      'Quitar el tablero',
      'Se borra de los juegos, con sus fotos y voces. En Tuki Tuki no '
          'cambia nada y puedes volver a traerlo.',
      'Quitar',
    );
    if (!confirmed) return null;
    await widget.app.removeBoard();
    return 'Los juegos usan ahora los símbolos incluidos.';
  }

  void _update(Settings settings) =>
      _run(() => widget.app.update(settings).then((_) => null));

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    Widget title(String text) => Padding(
      padding: const EdgeInsets.only(top: 28, bottom: 8),
      child: Text(text, style: Theme.of(context).textTheme.titleLarge),
    );
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: const Text('Para el adulto')),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: Listenable.merge([app, app.voice.available]),
            builder: (context, _) {
              final board = app.board, settings = app.settings;
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                children: [
                  title('Tablero de Tuki Tuki'),
                  Text(
                    board == null
                        ? 'Los juegos usan los símbolos incluidos. Trae una copia para '
                              'usar los mismos símbolos, fotos y voces que en Tuki Tuki.'
                        : 'Se usa el tablero de ${board.child}: '
                              '${_count(board.words.length, 'palabra', 'palabras')}, '
                              '${_count(board.photos.length, 'foto propia', 'fotos propias')} y '
                              '${_count(board.recordings, 'voz grabada', 'voces grabadas')}. '
                              'Si cambias algo en Tuki Tuki, trae una copia nueva.',
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'En Tuki Tuki: Acceso de adulto → Copia y PIN → Guardar copia.',
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: _busy ? null : () => _run(_import),
                        icon: const Icon(Icons.folder_open),
                        label: Text(
                          board == null
                              ? 'Traer una copia'
                              : 'Traer otra copia',
                        ),
                      ),
                      if (board != null)
                        OutlinedButton(
                          onPressed: _busy ? null : () => _run(_remove),
                          child: const Text('Quitar el tablero'),
                        ),
                    ],
                  ),
                  if (_message != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          _message!,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    ),
                  title('Movimiento'),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: SegmentedButton<Motion>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: Motion.normal,
                          label: Text('Normal'),
                        ),
                        ButtonSegment(value: Motion.soft, label: Text('Lento')),
                        ButtonSegment(
                          value: Motion.still,
                          label: Text('Sin animación'),
                        ),
                      ],
                      selected: {settings.motion},
                      onSelectionChanged: _busy
                          ? null
                          : (v) => _update(settings.copyWith(motion: v.single)),
                    ),
                  ),
                  title('Mi pecera'),
                  Text(
                    app.tank.isEmpty
                        ? 'Todavía no hay peces. Se guardan solos en este '
                              'dispositivo.'
                        : 'Hay ${_count(app.tank.fish.length, 'pez', 'peces')} y '
                              '${_count(app.tank.decor.length, 'adorno', 'adornos')}. '
                              'Se guardan solos en este dispositivo.',
                  ),
                  if (!app.tank.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton(
                          onPressed: _busy ? null : () => _run(_emptyTank),
                          child: const Text('Vaciar la pecera'),
                        ),
                      ),
                    ),
                  title('El huerto'),
                  Text(
                    app.garden.isEmpty
                        ? 'Todavía no hay nada sembrado. Se guarda solo en este '
                              'dispositivo.'
                        : 'Hay ${_count(app.garden.plots.where((p) => p.crop != null).length, 'planta', 'plantas')} y '
                              '${_count(app.garden.basket.length, 'cosecha', 'cosechas')} en la cesta. '
                              'Se guarda solo en este dispositivo.',
                  ),
                  if (!app.garden.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton(
                          onPressed: _busy ? null : () => _run(_emptyGarden),
                          child: const Text('Vaciar el huerto'),
                        ),
                      ),
                    ),
                  title('Voz'),
                  if (!app.voice.available.value)
                    const Text(
                      'Este dispositivo no tiene voz en español. Instálala en los '
                      'ajustes de Android; las voces grabadas sí suenan.',
                    ),
                  Row(
                    children: [
                      const Icon(Icons.volume_down),
                      Expanded(
                        child: Slider(
                          value: _volume,
                          divisions: 10,
                          label: '${(_volume * 100).round()} %',
                          semanticFormatterCallback: (v) =>
                              'Volumen ${(v * 100).round()} %',
                          onChanged: _busy
                              ? null
                              : (v) => setState(() => _volume = v),
                          onChangeEnd: (v) =>
                              _update(settings.copyWith(volume: v)),
                        ),
                      ),
                      const Icon(Icons.volume_up),
                    ],
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton(
                      onPressed: () => app.voice.say([app.picto(Words.more)]),
                      child: const Text('Probar con «Más»'),
                    ),
                  ),
                  title('Música'),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Que suene «La banda»'),
                    subtitle: const Text(
                      'Solo cuando la pide, más bajo que la voz y nunca a la '
                      'vez que ella. Sin música, la banda se mueve igual.',
                    ),
                    value: settings.music,
                    onChanged: _busy
                        ? null
                        : (v) => _update(settings.copyWith(music: v)),
                  ),
                  title('Cómo jugar'),
                  const Text(
                    '• Espera unos segundos antes de ayudar. No hay respuestas malas ni prisa.\n'
                    '• «Ayuda» señala qué puede probar.\n'
                    '• Si toca «Terminé», el juego se cierra. Conviene respetarlo.\n\n'
                    'Mi pecera\n'
                    '• Cualquier dibujo puede nadar: no hace falta que parezca un pez ni corregirlo.\n'
                    '• Los peces no enferman ni pasan hambre. Se cuidan por gusto, no por obligación.\n'
                    '• Se tocan, se llevan de un sitio a otro y acuden al dedo. Los adornos también se mueven.\n'
                    '• Todo se guarda solo. Con ${Tank.capacity} peces, «Dibujar» trae uno para pintarlo otra vez.\n\n'
                    'La mesa\n'
                    '• Un animal pide en su globo. En «Cocina» se elige la comida, se echan los ingredientes y «Dar» se la sirve.\n'
                    '• Los ingredientes se tocan. También vale repetir la palabra: «Sopa» otra vez echa el siguiente.\n'
                    '• Si le da otra cosa, se la come igual y sigue pidiendo la suya. No está mal: es otra forma de probar.\n'
                    '• «Ven» trae más animales, hasta tres. Esperan sin prisa.\n\n'
                    'El huerto\n'
                    '• Sembrar, regar, esperar; regar y esperar otra vez, y cosechar. «Ayuda» señala cuál sigue.\n'
                    '• Al «Esperar», el sol se pone y vuelve a salir. Son unos seis segundos: buen momento para mirar juntos y no decir nada.\n'
                    '• Las plantas nunca se secan ni se estropean. La gota avisa de que quieren agua, sin prisa.\n'
                    '• Tocar una planta hace lo que le toca, y tocar el sol es esperar.\n'
                    '• Lo que cosecha para la sopa y el jugo aparece en su cesta en la cocina de «La mesa». Si no tiene, también se puede cocinar.\n\n'
                    'El autobús\n'
                    '• «Ven» sube a quien espera, «Ir» lo lleva adonde dice su globo y «Adiós» lo baja. «Ayuda» señala cuál sigue.\n'
                    '• Arriba están las cuatro paradas. Tocar una es ir allí, aunque nadie la haya pedido.\n'
                    '• Quien no baja sigue dentro tan tranquilo: se puede volver otro rato a su parada.\n'
                    '• Casa, Escuela, Parque y Tienda salen con las fotos de su tablero, si las tiene. Sirve para contar adónde van a ir hoy.\n\n'
                    'A dormir\n'
                    '• «Ducharse», «Toalla», «Dientes» y «Dormir» preparan a cada animal. «Ayuda» señala cuál sigue.\n'
                    '• Ningún paso es obligatorio. Si el agua o el cepillo le cuestan, puede ir directo a «Dormir»: se duermen igual.\n'
                    '• También vale tocar la bañera, la toalla, el cepillo o la puerta.\n'
                    '• Con los tres en la cama se hace de noche poco a poco y todo queda en calma. Es buen momento para «Terminé».\n'
                    '• Las palabras salen con las fotos de su tablero, si las tiene. Con su toalla y su cepillo se parece más a su noche.\n\n'
                    'El armario\n'
                    '• Por la ventana se ve si hay sol, lluvia o nieve. «Poner» y «Quitar» visten al osito, e «Ir» lo saca a la calle.\n'
                    '• Fuera dice cómo se siente. Con «Tengo frío» le llega algo que abriga y con «Tengo calor» se quita algo.\n'
                    '• Ninguna ropa está mal: puede salir sin abrigo a la nieve o con abrigo al sol, y ver qué pasa.\n'
                    '• Cada prenda se toca, en el armario o en el osito. Fuera, tocar el sol o la nube cambia el tiempo.\n'
                    '• Al volver a casa contento es otro día, con otro tiempo.\n'
                    '• Sirve para hablar de su cuerpo: «El osito tiene frío. ¿Y tú?».\n\n'
                    'La tienda\n'
                    '• En el mostrador hay una lista con dibujos. «Buscar» lleva la lupa a lo que falta y «Quiero» lo echa a la cesta.\n'
                    '• «Dar» paga con la moneda. Al dar las gracias, el osito contesta «De nada», la compra se va a casa y llega otra lista.\n'
                    '• Se puede tocar lo del estante, aunque no esté en la lista, y tocar su hueco para devolverlo. Nada está mal.\n'
                    '• Todo está siempre en el mismo sitio y sale con las fotos de su tablero, si las tiene.\n'
                    '• Antes de ir a comprar, jueguen una vez y lleven a la tienda una lista de verdad con dos o tres dibujos.\n\n'
                    'El cohete\n'
                    '• «Abrir» y «Cerrar» son la puerta, «Ver» enseña adónde se puede ir e «Ir» cuenta tres, dos, uno, y despega.\n'
                    '• La cuenta es para practicar la espera: se ve cuánto falta y siempre llega. Pueden contar juntos, sin prisa.\n'
                    '• Sirve igual fuera del juego: «tres, dos, uno» antes de salir de casa, de apagar la luz o de cambiar de actividad.\n'
                    '• «Parar» detiene también la cuenta, y «Abrir» antes de despegar deja el viaje para otro momento.\n'
                    '• En la Tierra, quien viajó baja y sube otro. Ningún planeta es obligatorio: se puede ir a uno y volver.\n\n'
                    'La banda\n'
                    '• «Música» toca una canción, «Rápido» y «Despacio» la cambian y «Otro» trae a otro músico.\n'
                    '• Es el único juego con música. Antes de la primera vez, pruébenlo ustedes y ajusten el volumen de la tableta.\n'
                    '• Si se tapa los oídos o se aparta, «Parar» la calla al momento. También se puede quitar aquí arriba, en «Música».\n'
                    '• En silencio, tocar a un músico enseña cómo suena su instrumento. Con música, descansa o vuelve a tocar.\n'
                    '• Los puntos de abajo enseñan cuánto falta para que acabe. No vuelve a empezar sola.\n'
                    '• Sirve para moverse juntos: palmas rápido, palmas despacio y quietos al parar.',
                  ),
                  title('Símbolos'),
                  const Text(
                    'Pictogramas: Sergio Palao · ARASAAC (arasaac.org) · Gobierno de Aragón · CC BY-NC-SA.',
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  static String _count(int n, String one, String many) =>
      '$n ${n == 1 ? one : many}';
}
