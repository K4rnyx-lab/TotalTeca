import 'dart:ui' show PointerDeviceKind, Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:totalteca/pantallas/texto_separado.dart';
import 'package:flutter/foundation.dart';

void main() {
  test('dos trozos cortos en la misma línea van separados por tabulador', () {
    expect(separadorEntre(const Rect.fromLTWH(0, 0, 80, 20), const Rect.fromLTWH(100, 2, 200, 20)), '\t');
  });
  test('una viñeta junto a un párrafo largo sigue en la misma línea', () {
    expect(separadorEntre(const Rect.fromLTWH(0, 0, 10, 20), const Rect.fromLTWH(20, 0, 600, 120)), '\t');
  });
  test('dos columnas altas una al lado de otra van en líneas distintas', () {
    expect(separadorEntre(const Rect.fromLTWH(0, 0, 300, 400), const Rect.fromLTWH(320, 0, 300, 300)), '\n');
  });
  test('trozos a distinta altura van en líneas distintas', () {
    expect(separadorEntre(const Rect.fromLTWH(0, 0, 80, 20), const Rect.fromLTWH(0, 30, 80, 20)), '\n');
  });

  // n257, punto 9: en una lista con desplazamiento (datos de un disco, película, comparar carpeta) el texto
  // copiado salía todo seguido, porque la ListView junta sola el de sus filas.
  testWidgets('ListaSeparada: al copiar, tabulador entre columnas y salto entre filas', (tester) async {
    String? copiado;
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SelectionArea(
            onSelectionChanged: (c) => copiado = c?.plainText,
            child: ListaSeparada(
              primary: true,
              children: [
                for (final (n, t) in [('1', 'Bohemian Rhapsody'), ('2', 'Love Of My Life')])
                  Row(
                    children: [
                      SizedBox(width: 40, child: Text(n)),
                      Text(t),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    final g = await tester.startGesture(
      tester.getTopLeft(find.text('1')) + const Offset(1, 4),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    await g.moveTo(tester.getBottomRight(find.text('Love Of My Life')) - const Offset(1, 4));
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
    expect(copiado, '1\tBohemian Rhapsody\n2\tLove Of My Life');
  });
}
