import 'package:flutter/material.dart';
import '../core/app_state.dart';
import '../core/picto.dart';
import 'picto_button.dart';
import 'theme.dart';

/// Las palabras del niño dentro del juego. El juego espera mientras habla.
class WordsScreen extends StatefulWidget {
  final AppState app;
  const WordsScreen({super.key, required this.app});
  @override
  State<WordsScreen> createState() => _WordsScreenState();
}

class _WordsScreenState extends State<WordsScreen> {
  late final _path = [?widget.app.board?.root];

  @override
  Widget build(BuildContext context) {
    final app = widget.app, board = app.board;
    final page = board == null ? null : board.pages[_path.last];
    final slots =
        page?.slots ?? [for (final word in Words.basics) app.picto(word)];
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    // Las mismas columnas que en Tuki Tuki: cada palabra sigue en su sitio.
    final columns = landscape
        ? board?.landscapeColumns ?? 6
        : board?.portraitColumns ?? 3;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(_path.length > 1 ? page!.name : 'Mis palabras'),
      ),
      body: GridView.builder(
        key: ValueKey(_path.lastOrNull),
        padding: const EdgeInsets.all(16),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: .9,
        ),
        itemCount: slots.length,
        itemBuilder: (context, index) {
          final picto = slots[index];
          if (picto == null) return const SizedBox();
          return PictoButton(
            picto: picto,
            label: app.label(picto.text),
            onTap: () => picto.opens == null
                ? app.voice.say([picto])
                : setState(() => _path.add(picto.opens!)),
          );
        },
      ),
      bottomNavigationBar: Material(
        color: AppTheme.bar,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                if (_path.length > 1)
                  OutlinedButton.icon(
                    onPressed: () => setState(_path.removeLast),
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('Página anterior'),
                  ),
                FilledButton.icon(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Volver al juego'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
