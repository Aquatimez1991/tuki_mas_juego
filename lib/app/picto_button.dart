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

  /// Poca altura: el símbolo va al lado y el nombre se encoge para caber.
  final bool low;
  const PictoButton({
    super.key,
    required this.picto,
    required this.label,
    required this.onTap,
    this.suggested = false,
    this.direction = Axis.vertical,
    this.compact = false,
    this.tight = false,
    this.low = false,
  });

  @override
  Widget build(BuildContext context) {
    final name = _Name(
      label,
      oneLine: compact,
      fitted: low || direction == Axis.vertical,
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
            padding: EdgeInsets.symmetric(
              horizontal: tight ? 3 : 10,
              vertical: low ? 4 : 10,
            ),
            child: compact
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 4,
                    children: [
                      SizedBox(width: 32, height: 32, child: PictoImage(picto)),
                      name,
                    ],
                  )
                : direction == Axis.vertical && !low
                ? LayoutBuilder(
                    builder: (context, box) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: PictoImage(picto)),
                        const SizedBox(height: 4),
                        if (picto.opens != null)
                          const Icon(Icons.folder_open_outlined, size: 20),
                        // Con el texto muy grande, el símbolo no desaparece.
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight: max(
                              0,
                              box.maxHeight - (picto.opens == null ? 36 : 56),
                            ),
                          ),
                          child: name,
                        ),
                      ],
                    ),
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

/// Nombre en una o dos líneas. Donde el sitio es justo no se parten las
/// palabras ni se corta nada: se encoge lo menos posible.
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
    if (!fitted) {
      return Text(
        label,
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: _style,
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        /// Cuánto hay que encoger [text] para que quepa.
        double scale(String text) {
          final painter = TextPainter(
            text: TextSpan(
              text: text,
              style: DefaultTextStyle.of(context).style.merge(_style),
            ),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          )..layout();
          final size = painter.size;
          painter.dispose();
          return min(
            1,
            min(box.maxWidth / size.width, box.maxHeight / size.height),
          );
        }

        final halved = _halved(words);
        return _shrunk(scale(label) >= scale(halved) ? label : halved);
      },
    );
  }
}
