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
    // Una palabra sola no se parte: se encoge si no cabe.
    final single = compact || !label.contains(' ');
    final text = Text(
      label,
      textAlign: TextAlign.center,
      maxLines: single ? 1 : 2,
      softWrap: !single,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: AppTheme.ink,
      ),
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
                      FittedBox(fit: BoxFit.scaleDown, child: text),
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
                      single
                          ? FittedBox(fit: BoxFit.scaleDown, child: text)
                          : text,
                    ],
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(width: 40, height: 40, child: PictoImage(picto)),
                      const SizedBox(width: 8),
                      Flexible(
                        child: single
                            ? FittedBox(fit: BoxFit.scaleDown, child: text)
                            : text,
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
