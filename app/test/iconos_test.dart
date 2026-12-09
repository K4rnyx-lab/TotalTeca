// Iconos de colores: todos los dibujos existen y el ajuste «Iconos clásicos» vuelve a los de siempre.
import 'dart:io';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:totalteca/pantallas/emoji.dart';

void main() {
  test('cada dibujo tiene su archivo en assets/emoji', () {
    for (final a in archivosDeDibujos) {
      expect(File('assets/emoji/$a.svg').existsSync(), isTrue, reason: a);
    }
  });

  testWidgets('de colores o clásicos', (tester) async {
    Widget app(bool colores) => MaterialApp(
      home: EstiloIconos(
        colores: colores,
        child: const Scaffold(body: Row(children: [Icono(Icons.folder), Icono(Icons.close)])),
      ),
    );
    await tester.pumpWidget(app(true));
    expect(find.byType(SvgPicture), findsOneWidget); // la carpeta; cerrar no tiene dibujo
    expect(find.byIcon(Icons.close), findsOneWidget);
    await tester.pumpWidget(app(false));
    expect(find.byType(SvgPicture), findsNothing);
    expect(find.byIcon(Icons.folder), findsOneWidget);
  });
}
