# Tuki Más Juegos

Juegos para crear y cuidar, para niñas y niños que hablan con pictogramas. Es
hermana de **Tuki Juegos** y compañera de **Tuki Tuki**: puede usar los mismos
símbolos, fotos y voces, pero son aplicaciones separadas y ninguna necesita a
las otras.

Tuki Juegos tiene juegos cortos para practicar palabras. Aquí van los que
tienen un mundo propio que sigue ahí al volver. Son pocos, para que la portada
no se llene.

## «Mi pecera»

El niño pinta sus peces y los cuida en una pecera que sigue ahí al volver.

| Dónde | Palabras | Qué pasa |
| --- | --- | --- |
| Hoja | Ir · Otro · Parar | Ir lleva el pez al agua; Otro cambia de pez |
| Pecera | Dibujar · Comer · Poner · Parar | Trae la hoja, echa comida o enseña los adornos |

- Cualquier dibujo nada: no se juzga si parece un pez. Hay siete siluetas y
  una hoja en blanco, siete colores, pincel y balde.
- Los peces se tocan, se llevan de un sitio a otro y acuden al dedo. Al comer
  crecen un poco; nunca enferman, encogen ni pasan hambre.
- La pecera crece con cada pez hasta diez; después caben más, algo más
  pequeños. Con 30, «Dibujar» trae uno que ya estaba para pintarlo otra vez:
  ninguno desaparece sin que el niño lo vea.
- Los adornos se ponen y se quitan tocándolos, y se mueven con el dedo.
- «Parar» en la hoja vuelve a la pecera. Lo que quede a medio pintar espera
  en la hoja, también después de «Terminé».
- Se guardan los trazos en `pecera.json`, solo en el dispositivo. El adulto
  puede vaciarla.

## Reglas para todos los juegos

- Sin tiempo límite, puntos, errores ni castigos.
- Sin publicidad, compras ni conexión a internet.
- «Parar» siempre en el mismo sitio y con efecto inmediato.
- Las palabras del tablero del niño siempre al alcance.
- Movimiento normal, lento o sin animación; respeta «quitar animaciones» de
  Android. Sin sonidos sorpresa: solo suena la voz.
- El juego nunca empieza ni sigue solo: espera a que se lo pidan.
- Lo que hace el niño no se pierde: se guarda solo.

## Traer el tablero de Tuki Tuki

1. En Tuki Tuki: ajustes con PIN, **Copia y PIN**, **Guardar copia**.
2. En Tuki Más Juegos: mantener pulsado **Adulto** dos segundos y tocar
   **Traer una copia**.

Se lee el archivo `copia.json` (`tuki-tuki-copia`, versión 1). Lo importado
queda solo en el dispositivo y fuera de la copia automática de Android. Los
cambios posteriores en Tuki Tuki no llegan solos: hay que traer otra copia. Si
también se usa Tuki Juegos, hay que traerla en las dos aplicaciones.

## Añadir un juego

Es una clase que hereda de `Activity` (`lib/games/activity.dart`): qué palabras
usa, qué cambia con cada una, cómo se detiene y cómo se dibuja. Se registra en
`lib/games/games.dart` y las pruebas generales se le aplican solas. La
pantalla, la voz y los apoyos son comunes.

## Código que viene de Tuki Juegos

`lib/core` y `lib/app` nacieron como copia de Tuki Juegos 0.4.0, sin los
ajustes de sus juegos. Un arreglo en la voz, en los botones o en la lectura de
la copia hay que llevarlo a las dos. Si cambia el formato de la copia en Tuki
Tuki, hay que actualizar `lib/core/tuki_copy.dart` y volver a generar
`test/fixtures/copia_tuki.zip` con su `BackupService`.

## Desarrollo

```
flutter test
flutter build apk --release
```

## Créditos

Pictogramas de Sergio Palao, propiedad del Gobierno de Aragón, difundidos por
[ARASAAC](https://arasaac.org) con licencia Creative Commons BY-NC-SA: no se
permite el uso comercial. Detalle en `assets/pictograms/CREDITOS.md`. Los peces,
los adornos y el icono son propios.
