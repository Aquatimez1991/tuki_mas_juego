import 'package:flutter/material.dart';
import '../app/theme.dart';

/// Reparte [count] casillas para que sean lo más grandes posible.
List<Rect> grid(Rect area, int count) {
  final gap = area.height < 160 ? 6.0 : 12.0;
  Size edge(int columns) {
    final rows = (count / columns).ceil();
    return Size(
      (area.width - gap * (columns - 1)) / columns,
      (area.height - gap * (rows - 1)) / rows,
    );
  }

  // Mejor sin huecos, aunque salgan algo más pequeñas.
  double score(int columns) =>
      edge(columns).shortestSide * (count % columns == 0 ? 1 : .75);
  var columns = 1;
  for (var i = 2; i <= count; i++) {
    if (score(i) > score(columns)) columns = i;
  }
  final size = edge(columns);
  return [
    for (var i = 0; i < count; i++)
      area.topLeft +
              Offset(
                i % columns * (size.width + gap),
                i ~/ columns * (size.height + gap),
              ) &
          size,
  ];
}

/// Responde al apoyar el dedo, sin esperar a que se levante.
class Touchable extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final Widget child;
  const Touchable({
    super.key,
    required this.label,
    required this.onTap,
    required this.child,
  });
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    onTap: onTap,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => onTap(),
      child: child,
    ),
  );
}

class CellFrame extends StatelessWidget {
  final bool strong, marked;
  final Color color, edge;
  final Widget child;
  const CellFrame({
    super.key,
    this.strong = false,
    this.marked = false,
    this.color = Colors.white,
    this.edge = AppTheme.accent,
    required this.child,
  });
  @override
  Widget build(BuildContext context) => Material(
    color: color,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: strong
          ? BorderSide(color: edge, width: 6)
          : marked
          ? const BorderSide(color: AppTheme.ink, width: 3)
          : const BorderSide(color: AppTheme.outline),
    ),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

/// Nombre en una línea, más pequeño si no cabe.
class CellName extends StatelessWidget {
  final String text;
  final double size;
  const CellName(this.text, {super.key, this.size = 18});
  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      text,
      maxLines: 1,
      style: TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w600,
        color: AppTheme.ink,
      ),
    ),
  );
}
