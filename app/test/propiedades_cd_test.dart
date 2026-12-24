// Propiedades de un CD de audio: con la ventana maximizada se ve todo sin barra (punto 22); el texto se
// puede seleccionar y, desde un hueco, se desplaza arrastrando con el ratón (punto 23).
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:totalteca/pantallas/propiedades.dart';
import 'package:totalteca/pantallas/texto_separado.dart';

import 'fuentes_prueba.dart';

/// Lo que sale en Propiedades de un CD de audio con datos de MusicBrainz (los más que puede tener).
final _filasCd = <(String, Object)>[
  ('Álbum', 'The Dark Side of the Moon'),
  ('Artista', 'Pink Floyd'),
  ('Año', '1973'),
  ('Género', 'Rock progresivo'),
  ('Pistas', '10 · 42:59'),
  (
    'Lista de pistas',
    [
      for (var i = 1; i <= 14; i++) '${i.toString().padLeft(2, '0')} - Título de la pista número $i  (4:0$i)',
    ].join('\n'),
  ),
  ('Grupo', 'Catálogo › Música › Rock'),
  ('Etiqueta del volumen', 'Audio CD'),
  ('Número de serie', '8A0B5C0D'),
  ('Sistema de archivos', 'CDDA'),
  ('Conectada ahora', 'No (no se encuentra su número de serie)'),
  ('Capacidad', '476,3 MB (476.302.656 bytes)'),
  ('Usado', '476,3 MB (476.302.656 bytes) (100\u00A0%)'),
  ('Contenido', '0 carpetas, 10 archivos'),
  ('Añadida al catálogo', '12/12/2026 10:15'),
  ('Última actualización', '12/12/2026 10:15'),
  ('Archivo más reciente', 'Sin archivos con fecha'),
  ('Ubicación física', 'Estantería del salón, balda 2'),
  ('Prestada', 'A Juan desde el 01/12/2026, hasta el 20/12/2026'),
  ('Código', 'CD-0042'),
  ('Código de barras', '724352929023'),
];

/// Lo seleccionado en la ventana (como en Propiedades, toda ella es una SelectionArea).
String? _seleccion;

Future<void> _abrir(WidgetTester tester, Size tamano) async {
  _seleccion = null;
  debugDefaultTargetPlatformOverride = TargetPlatform.windows;
  addTearDown(() => debugDefaultTargetPlatformOverride = null);
  tester.view.physicalSize = tamano;
  tester.view.devicePixelRatio = 1;
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => SelectionArea(
                  onSelectionChanged: (c) => _seleccion = c?.plainText,
                  child: TextoSeparado(
                    child: AlertDialog(
                      title: const Text('Propiedades'),
                      // La portada no carga en las pruebas: se ve el hueco del mismo tamaño.
                      content: ContenidoPropiedades(
                        filas: _filasCd,
                        portada: 'http://localhost:1/no.jpg',
                        alGuardarCaratula: () {},
                        // Lo que ocupa el editor de valoración, etiquetas y notas.
                        extra: const SizedBox(
                          height: 260,
                          width: double.infinity,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [Text('Valoración'), Text('Etiquetas')],
                          ),
                        ),
                      ),
                      actions: [TextButton(onPressed: () {}, child: const Text('Cerrar'))],
                    ),
                  ),
                ),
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
}

ScrollPosition _desplazamiento(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(of: find.byType(ContenidoPropiedades), matching: find.byType(Scrollable)).first,
    )
    .position;

void main() {
  setUpAll(cargarFuentesReales);

  for (final tamano in const [Size(1920, 1040), Size(1600, 860)]) {
    testWidgets('CD de audio sin barra a ${tamano.width.toInt()}×${tamano.height.toInt()}', (tester) async {
      addTearDown(tester.view.reset);
      await _abrir(tester, tamano);
      expect(_desplazamiento(tester).maxScrollExtent, 0);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('arrastrar desde la carátula desplaza; desde un texto, selecciona', (tester) async {
    addTearDown(tester.view.reset);
    await _abrir(tester, const Size(1000, 600));
    final pos = _desplazamiento(tester);
    expect(pos.maxScrollExtent, greaterThan(100));

    // Sobre un dato: selecciona, no desplaza.
    await tester.dragFrom(
      tester.getCenter(find.text('Pink Floyd')),
      const Offset(0, -80),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(pos.pixels, 0);
    expect(_seleccion, isNotEmpty);

    // Desde la carátula: desplaza y no selecciona nada nuevo.
    _seleccion = null;
    final caratula = tester.getCenter(
      find.descendant(of: find.byType(ContenidoPropiedades), matching: find.byType(ClipRRect)).first,
    );
    final g = await tester.startGesture(caratula, kind: PointerDeviceKind.mouse);
    for (var i = 0; i < 8; i++) {
      await g.moveBy(const Offset(0, -10));
      await tester.pump();
    }
    await g.up();
    await tester.pumpAndSettle();
    expect(pos.pixels, closeTo(80, 1));
    expect(_seleccion ?? '', isEmpty);
  });

  testWidgets('se selecciona de una vez desde un nombre de dato hasta otro valor', (tester) async {
    addTearDown(tester.view.reset);
    await _abrir(tester, const Size(1920, 1040));
    // Desde el principio de «Álbum» hasta el final de «Pink Floyd» (dos filas, nombres y valores).
    final desde = tester.getTopLeft(find.text('Álbum')) + const Offset(1, 4);
    final hasta = tester.getBottomRight(find.text('Pink Floyd')) - const Offset(1, 4);
    final g = await tester.startGesture(desde, kind: PointerDeviceKind.mouse);
    await g.moveTo(hasta);
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
    expect(_seleccion, contains('Álbum'));
    expect(_seleccion, contains('The Dark Side of the Moon'));
    expect(_seleccion, contains('Artista'));
    expect(_seleccion, contains('Pink Floyd'));
    // Al copiar, cada nombre separado de su valor por un tabulador y cada dato en su línea.
    expect(_seleccion, contains('Álbum\tThe Dark Side of the Moon'));
    expect(_seleccion, contains('\nArtista\tPink Floyd'));
  });

  testWidgets('Propiedades: Ctrl+A copia también la valoración y lo de abajo, cada cosa en su línea', (tester) async {
    await _abrir(tester, const Size(1920, 1040));
    await tester.tapAt(tester.getCenter(find.text('Álbum')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(_seleccion, contains('\nValoración\nEtiquetas'));
    expect(_seleccion, isNot(contains('Valoración\tEtiquetas')));
    expect(find.text('Guardar carátula…'), findsOneWidget);
  });
}
