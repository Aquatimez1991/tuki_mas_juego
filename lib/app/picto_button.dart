import 'dart:math';
import 'package:flutter/material.dart';
import '../core/picto.dart';
import 'theme.dart';

class PictoImage extends StatelessWidget {
  final Picto picto;
  const PictoImage(this.picto, {super.key});
  @override
  Widget build(BuildContext context) => picto.image == null
      ? const Icon(Icons.image_outlined, color: Color(0xFF53665D))
      : Image(
          image: picto.image!,
          fit: BoxFit.contain,
          excludeFromSemantics: true,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) =>
              const Icon(Icons.image_outlined, color: Color(0xFF53665D)),
        );
}

/// Casilla con símbolo y palabra. Nunca se desactiva: decirla siempre vale.
class PictoButton extends StatelessWidget {
  final Picto picto;
  final String label;
  final VoidCallback onTap;

  /// Señalada por «Ayuda».
  final bool suggested;
  final Axis direction;

  /// Sitio estrecho: nombre en una línea debajo de un símbolo pequeño.
  final bool compact;

  /// Muchas palabras en poco ancho: el borde deja su sitio al símbolo.
  final bool tight;
  const PictoButton({
    super.key,
    required this.picto,
    required this.label,
    required this.onTap,
    this.suggested = false,
    this.direction = Axis.vertical,
    this.compact = false,
    this.tight = false,
  });

  @override
  Widget build(BuildContext context) {
    final name = _Name(
      label,
      oneLine: compact,
      fitted: direction == Axis.vertical,
    );
    return Semantics(
      button: true,
      label: picto.opens == null ? picto.text : 'Abrir ${picto.text}',
      hint: suggested ? 'Prueba con esta palabra' : null,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: picto.color,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: suggested
              ? const BorderSide(color: AppTheme.accent, width: 6)
              : const BorderSide(color: AppTheme.outline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: tight
                ? const EdgeInsets.symmetric(horizontal: 3, vertical: 10)
                : const EdgeInsets.all(10),
            child: compact
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 4,
                    children: [
                      SizedBox(width: 32, height: 32, child: PictoImage(picto)),
                      name,
                    ],
                  )
                : direction == Axis.vertical
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: PictoImage(picto)),
                      const SizedBox(height: 4),
                      if (picto.opens != null)
                        const Icon(Icons.folder_open_outlined, size: 20),
                      name,
                    ],
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(width: 40, height: 40, child: PictoImage(picto)),
                      const SizedBox(width: 8),
                      Flexible(child: name),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Nombre en una o dos líneas. En un botón vertical, que puede ser muy
/// estrecho, las palabras no se parten: se encoge todo el nombre.
class _Name extends StatelessWidget {
  static const _style = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: AppTheme.ink,
  );
  final String label;
  final bool oneLine, fitted;
  const _Name(this.label, {required this.oneLine, required this.fitted});

  Widget _shrunk(String text) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      text,
      textAlign: TextAlign.center,
      softWrap: false,
      style: _style,
    ),
  );

  /// En dos líneas de largo parecido.
  static String _halved(List<String> words) {
    var best = words.join(' '), longest = best.length;
    for (var cut = 1; cut < words.length; cut++) {
      final first = words.take(cut).join(' ');
      final second = words.skip(cut).join(' ');
      final length = max(first.length, second.length);
      if (length < longest) (best, longest) = ('$first\n$second', length);
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final words = label.trim().split(RegExp(r'\s+'));
    if (oneLine || words.length == 1) return _shrunk(label);
    final text = Text(
      label,
      textAlign: TextAlign.center,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: _style,
    );
    if (!fitted) return text;
    return LayoutBuilder(
      builder: (context, box) {
        final style = DefaultTextStyle.of(context).style.merge(_style);
        final fits = words.every((word) {
          final painter = TextPainter(
            text: TextSpan(text: word, style: style),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          )..layout();
          final width = painter.width;
          painter.dispose();
          return width <= box.maxWidth;
        });
        return fits ? text : _shrunk(_halved(words));
      },
    );
  }
}
