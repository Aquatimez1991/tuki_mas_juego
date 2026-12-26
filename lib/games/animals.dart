import 'dart:ui';

/// Invitados y pasajeros. Su símbolo mira a la derecha: hacia allí caminan.
enum Animal {
  dog('Perro', 7202, Offset(.84, .18), .82),
  cat('Gato', 7114, Offset(.88, .34), .854),
  bird('Pájaro', 2490, Offset(.8, .14), .88),
  rabbit('Conejo', 2351, Offset(.76, .33), .792),
  cow('Vaca', 2609, Offset(.82, .23), .816),
  pig('Cerdo', 24972, Offset(.84, .31), .748),
  lion('León', 25187, Offset(.84, .155), .848),
  elephant('Elefante', 2372, Offset(.8, .19), .822),
  monkey('Mono', 2477, Offset(.78, .16), .84),
  turtle('Tortuga', 2596, Offset(.84, .27), .792);

  final String label;
  final int symbol;

  /// Lo alto de su cabeza, donde apunta su globo, y dónde acaban las patas. En
  /// su imagen, de 0 a 1.
  final Offset head;
  final double feet;
  const Animal(this.label, this.symbol, this.head, this.feet);
}
