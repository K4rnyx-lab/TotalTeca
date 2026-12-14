// Ver los datos de MusicBrainz de un disco del lector antes de añadirlo (pedido por el usuario: primero se
// ven y añadirlo es opcional) y limpieza de la carpeta temporal al arrancar.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/nucleo/catalogo.dart';
import 'package:totalteca/pantallas/disco_musicbrainz.dart';
import 'package:totalteca/util/musicbrainz.dart';

import 'disco_musicbrainz_test.dart' show edicion;

void main() {
  testWidgets('ver los datos del disco: añadir, no añadir u otra edición', (tester) async {
    final d = discosDeEdicion(edicion).first;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: Builder(builder: (c) => const SizedBox())),
      ),
    );
    final ctx = tester.element(find.byType(SizedBox).first);

    RespuestaDatosMB? r;
    verDatosDiscoMB(ctx, d, anadir: 'Añadir a la sesión rápida', otraEdicion: true).then((x) => r = x);
    await tester.pumpAndSettle();
    expect(find.text('Ana & Luis - Álbum doble'), findsOneWidget);
    expect(find.textContaining('todavía no se ha añadido nada'), findsOneWidget);
    expect(find.text('Uno'), findsOneWidget);
    expect(find.textContaining('1999', findRichText: true), findsOneWidget);
    await tester.tap(find.text('Añadir a la sesión rápida'));
    await tester.pumpAndSettle();
    expect(r, RespuestaDatosMB.anadir);

    verDatosDiscoMB(ctx, d, anadir: 'Añadir a la sesión rápida', otraEdicion: true).then((x) => r = x);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Otra edición'));
    await tester.pumpAndSettle();
    expect(r, RespuestaDatosMB.otraEdicion);

    verDatosDiscoMB(ctx, d, anadir: 'Añadir a la sesión rápida').then((x) => r = x);
    await tester.pumpAndSettle();
    expect(find.text('Otra edición'), findsNothing);
    await tester.tap(find.text('No añadirlo'));
    await tester.pumpAndSettle();
    expect(r, RespuestaDatosMB.noAnadir);

    // Solo para ver (al añadir a un catálogo): un único botón, «Cerrar».
    verDatosDiscoMB(ctx, d).then((x) => r = x);
    await tester.pumpAndSettle();
    expect(find.text('Añadir a la sesión rápida'), findsNothing);
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    expect(r, RespuestaDatosMB.noAnadir);
  });

  test('al arrancar se borran las copias de trabajo que quedaron atrás (no las recientes)', () {
    final dir = Directory.systemTemp.createTempSync('tt_limpiar_');
    addTearDown(() => dir.deleteSync(recursive: true));
    File crear(String nombre, {bool viejo = false}) {
      final f = File(p.join(dir.path, nombre))..writeAsStringSync('x');
      if (viejo) f.setLastModifiedSync(DateTime.now().subtract(const Duration(days: 2)));
      return f;
    }

    final viejos = [
      crear('Mis discos-1.db', viejo: true),
      crear('Mis discos-1.db-wal', viejo: true),
      crear('Mis discos-1.db-shm', viejo: true),
      crear('Mis discos-1.db${Catalogo.extDeshacer}', viejo: true),
      crear('Antiguo-2.ttecadb', viejo: true),
    ];
    final rapida = crear('${Catalogo.prefijoRapida}3.db');
    final reciente = [crear('Otro-4.db'), crear('Otro-4.db-wal')];
    // Una copia reciente con un archivo viejo (p. ej. su deshacer) se deja entera.
    final mezcla = [crear('Mixto-5.db'), crear('Mixto-5.db${Catalogo.extDeshacer}', viejo: true)];

    expect(Catalogo.limpiarTemporales(carpeta: dir.path), viejos.length + 1);
    for (final f in [...viejos, rapida]) {
      expect(f.existsSync(), isFalse, reason: f.path);
    }
    for (final f in [...reciente, ...mezcla]) {
      expect(f.existsSync(), isTrue, reason: f.path);
    }
    expect(Catalogo.limpiarTemporales(carpeta: p.join(dir.path, 'no existe')), 0);
  });
}
