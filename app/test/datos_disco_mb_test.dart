// Ver los datos de MusicBrainz de un disco del lector antes de añadirlo (pedido por el usuario: primero se
// ven y añadirlo es opcional) y limpieza de la carpeta temporal al arrancar.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/nucleo/catalogo.dart';
import 'package:totalteca/estado.dart';
import 'package:totalteca/pantallas/disco_musicbrainz.dart';
import 'package:totalteca/pantallas/exportar_disco.dart';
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
    File crear(String nombre, {bool viejo = false, Duration? hace}) {
      final f = File(p.join(dir.path, nombre))..writeAsStringSync('x');
      if (viejo) f.setLastModifiedSync(DateTime.now().subtract(const Duration(days: 2)));
      if (hace != null) f.setLastModifiedSync(DateTime.now().subtract(hace));
      return f;
    }

    final viejos = [
      crear('Mis discos-1.db', viejo: true),
      crear('Mis discos-1.db-wal', viejo: true),
      crear('Mis discos-1.db-shm', viejo: true),
      crear('Mis discos-1.db${Catalogo.extDeshacer}', viejo: true),
      crear('Antiguo-2.ttecadb', viejo: true),
      // De hace unos minutos (cerrar y volver a abrir el programa enseguida): también se borra.
      crear('Mis discos-6.db', hace: const Duration(minutes: 10)),
    ];
    final rapida = crear('${Catalogo.prefijoRapida}3.db');
    final reciente = [crear('Otro-4.db'), crear('Otro-4.db-wal')];
    // Una copia reciente con un archivo viejo (p. ej. su deshacer) se deja entera.
    final mezcla = [crear('Mixto-5.db'), crear('Mixto-5.db${Catalogo.extDeshacer}', viejo: true)];

    final visita = Directory(p.join(dir.path, 'Visita guiada'))..createSync();
    File(p.join(visita.path, 'Catálogo de ejemplo.tteca')).writeAsStringSync('x');

    expect(Catalogo.limpiarTemporales(carpeta: dir.path), viejos.length + 2);
    expect(visita.existsSync(), isFalse, reason: 'la carpeta de la visita guiada también se borra');
    for (final f in [...viejos, rapida]) {
      expect(f.existsSync(), isFalse, reason: f.path);
    }
    for (final f in [...reciente, ...mezcla]) {
      expect(f.existsSync(), isTrue, reason: f.path);
    }
    expect(Catalogo.limpiarTemporales(carpeta: p.join(dir.path, 'no existe')), 0);
  });

  test('exportar los datos de un disco en los 8 formatos, con la carátula en Word', () async {
    final dir = Directory.systemTemp.createTempSync('tt_exportar_disco_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final png = p.join(dir.path, 'caratula.png');
    File(png).writeAsBytesSync(img.encodePng(img.Image(width: 40, height: 40)));
    final discos = discosDeEdicion(edicion);
    final t = tablaDiscosMB(
      discos,
      formato: '2×CD',
      sello: 'Sello',
      caratula: (ruta: png, ancho: 40, alto: 40),
      etiqueta: (d) => 'CD ${d.disco}',
    );
    // Como texto: cada dato en su línea, separado de su valor por un tabulador.
    expect(t.texto, contains('Artista\tAna & Luis'));
    expect(t.texto, contains('01\tUno'));
    expect(t.texto, contains('CD 2'));
    expect(t.texto, contains('Total: 5 pistas'));
    for (final f in ['xlsx', 'docx', 'txt', 'csv', 'html', 'rtf', 'ods', 'odt']) {
      final ruta = p.join(dir.path, 'Disco.$f');
      await Catalogo.informeTabla(t.spec, f, ruta);
      expect(File(ruta).lengthSync(), greaterThan(100), reason: f);
    }
    final txt = File(p.join(dir.path, 'Disco.txt')).readAsStringSync();
    expect(txt, contains('Ana & Luis - Álbum doble'));
    expect(txt, contains('Cinco'));
    // Los nombres de los archivos de un ZIP van sin comprimir: la carátula está en word/media/.
    final docx = latin1.decode(File(p.join(dir.path, 'Disco.docx')).readAsBytesSync());
    expect(docx, contains('word/media/'), reason: 'la carátula va dentro');
  });

  testWidgets('ventana de datos del disco: «Exportar» → «Copiar todo»', (tester) async {
    final d = discosDeEdicion(edicion).first;
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    String? copiado;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') copiado = (c.arguments as Map)['text'] as String?;
      return null;
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: Builder(builder: (c) => const SizedBox())),
      ),
    );
    final ctx = tester.element(find.byType(SizedBox).first);
    verDatosDiscoMB(ctx, d, estado: e);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Exportar'));
    await tester.pumpAndSettle();
    expect(find.text('Exportar todo (Word, Excel, texto…)…'), findsOneWidget);
    expect(find.text('Guardar lo seleccionado como texto (.txt)…'), findsNothing);
    await tester.tap(find.text('Copiar todo'));
    await tester.pumpAndSettle();
    expect(copiado, contains('Álbum\tÁlbum doble'));
    expect(copiado, contains('02\tDos'));
  });
}
