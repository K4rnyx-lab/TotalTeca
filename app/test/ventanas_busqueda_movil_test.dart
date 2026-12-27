// Ventanas de búsqueda (juegos y libros) en el móvil (como el A55, en vertical y en horizontal) y en la tableta, con la
// letra normal y grande, después de una búsqueda sin resultados y sin claves: es cuando más cosas lleva la cabecera
// («¿No es un juego?», el aviso de las claves). Falla si algo se desborda (en la APK 36 el aviso de las claves se
// montaba encima del pie) o si un texto se parte a media palabra. Webs simuladas, sin datos reales.
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:totalteca/estado.dart';
import 'package:totalteca/pantallas/dialogo_movible.dart';
import 'package:totalteca/pantallas/juego.dart';
import 'package:totalteca/pantallas/libro.dart';
import 'package:totalteca/util/codigo_producto.dart';
import 'package:totalteca/util/juegos.dart';
import 'package:totalteca/util/libros.dart';

import 'fuentes_prueba.dart';
import 'palabras_partidas.dart';

const _vacioBne = '<searchRetrieveResponse><records></records></searchRetrieveResponse>';

const _tamanos = [Size(411, 891), Size(891, 411), Size(360, 640), Size(800, 1280)];

Future<void> _esperar(WidgetTester tester, bool Function() hasta) async {
  for (var i = 0; i < 100 && !hasta(); i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
  }
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

void main() {
  setUpAll(cargarFuentesReales);
  setUp(() {
    olvidarProductos();
    peticionLibros = (uri) async => uri.host.contains('openlibrary')
        ? (codigo: 200, cuerpo: '{"docs": []}')
        : uri.host.contains('googleapis')
        ? (codigo: 200, cuerpo: '{"totalItems": 0}')
        : (codigo: 200, cuerpo: _vacioBne);
    peticionProducto = (uri, cab) async => (codigo: 404, cuerpo: '');
    peticionJuegos = (uri, {cabeceras = const {}, cuerpo}) async => (codigo: 404, cuerpo: '');
  });

  for (final tam in _tamanos) {
    for (final escala in [1.0, 1.3]) {
      for (final ventana in ['juego', 'libro']) {
        testWidgets('$ventana sin resultados, ${tam.width.toInt()}×${tam.height.toInt()} letra $escala', (
          tester,
        ) async {
          debugDefaultTargetPlatformOverride = TargetPlatform.android;
          addTearDown(() => debugDefaultTargetPlatformOverride = null);
          tester.view.physicalSize = tam;
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = escala;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          addTearDown(tester.view.reset);
          final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
          await tester.pumpWidget(
            MaterialApp(
              home: Builder(
                builder: (c) => Scaffold(
                  body: Center(
                    child: TextButton(
                      onPressed: () => mostrarDialogo<void>(
                        context: c,
                        builder: (_) => ventana == 'juego'
                            ? DialogoJuego(estado: e, titulo: 'Un juego que no existe en ninguna base')
                            : DialogoLibro(estado: e, titulo: 'Un libro que no existe', autor: 'Nadie'),
                      ),
                      child: const Text('abrir'),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.tap(find.text('abrir'));
          await tester.pumpAndSettle();
          if (ventana == 'libro') {
            await tester.tap(find.text('Buscar').last);
          }
          await _esperar(tester, () => find.byKey(const ValueKey('aviso-otro-tipo')).evaluate().isNotEmpty);
          if (find.byKey(const ValueKey('aviso-otro-tipo')).evaluate().isEmpty) {
            debugPrint([for (final t in tester.widgetList<Text>(find.byType(Text))) t.data ?? ''].join(' | '));
          }
          expect(find.byKey(const ValueKey('aviso-otro-tipo')), findsOneWidget);
          if (ventana == 'juego') expect(find.byKey(const ValueKey('poner-claves')), findsOneWidget);
          expect(tester.takeException(), isNull);
          expect(palabrasPartidas(tester), isEmpty);
        });
      }
    }
  }
}
