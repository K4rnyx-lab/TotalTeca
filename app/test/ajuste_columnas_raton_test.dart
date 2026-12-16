// Columnas del árbol con un ratón de verdad (como en Windows): arrastrar la raya y luego doble clic en ella
// ajusta la columna a lo más largo entre su título y lo escrito (pedido por el usuario el 16/12/2026). Con la
// barra a los lados, la barra vertical no tapa la raya de la última columna.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets(
    'Doble clic con el ratón en la raya de cada columna del árbol: se ajusta a lo más largo entre el título y lo escrito',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final dir = Directory.systemTemp.createTempSync('tt_columnas_arbol_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final datos = Directory(p.join(dir.path, 'datos'))..createSync();
      File(p.join(datos.path, 'a.txt')).writeAsStringSync('hola');
      final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
      await tester.pumpWidget(TotalTecaApp(estado: e));
      const largo = 'Colección de discos con un nombre muy largo que no cabe en el panel';
      await tester.runAsync(() async {
        await e.abrir(p.join(dir.path, 'Uno.tteca'));
        final g = e.sesion.catalogo!.crearGrupo(largo);
        await e.sesion.catalogo!.anadirUnidad(datos.path, nombre: 'USBDISK', grupo: g);
      });
      e.conectadas.parar();
      e.recargarSesion(e.sesion);
      e.verCatalogo();
      e.desplegarHasta(e.rutaUnidad(e.sesion.unidades.first.id));
      await tester.pumpAndSettle();

      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      for (final t in ['Tamaño', 'Unidades', 'Nombre']) {
        final titulo = find.ancestor(of: find.text(t).first, matching: find.byType(SizedBox)).first;
        final borde = tester.getTopRight(titulo) + const Offset(-4, 13);
        // Ensanchar a mano 80 px.
        final g = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await g.addPointer(location: borde - const Offset(30, 0));
        await g.moveTo(borde);
        await tester.pump(const Duration(milliseconds: 300));
        await g.down(borde);
        await g.moveTo(borde + const Offset(80, 0));
        await g.up();
        await tester.pumpAndSettle();
        final antes =
            e.ajustes.anchosColumnas['a.${t == 'Nombre'
                ? 'nombre'
                : t == 'Tamaño'
                ? 'tamano'
                : 'unidades'}'];
        expect(antes, isNotNull, reason: '$t: arrastrar la raya tiene que ensancharla');
        // Desplazar del todo a la derecha si hace falta.
        final h = find.byWidgetPredicate((w) => w is SingleChildScrollView && w.scrollDirection == Axis.horizontal);
        if (h.evaluate().isNotEmpty) {
          final sc = (h.evaluate().first.widget as SingleChildScrollView).controller!;
          sc.jumpTo(sc.position.maxScrollExtent);
          await tester.pumpAndSettle();
        }
        final borde2 = tester.getTopRight(titulo) + const Offset(-4, 13);
        await g.moveTo(borde2);
        await tester.pump(const Duration(milliseconds: 600));
        await g.down(borde2);
        await tester.pump(const Duration(milliseconds: 60));
        await g.up();
        await tester.pump(const Duration(milliseconds: 120));
        await g.moveTo(borde2 + const Offset(1, 0));
        await g.down(borde2 + const Offset(1, 0));
        await tester.pump(const Duration(milliseconds: 60));
        await g.up();
        await tester.pumpAndSettle();
        final id = t == 'Nombre'
            ? 'nombre'
            : t == 'Tamaño'
            ? 'tamano'
            : 'unidades';
        final ajustado = e.ajustes.anchosColumnas['a.$id']!;
        expect(ajustado, isNot(antes), reason: '$t: el doble clic con el ratón tiene que cambiar el ancho');
        // Cabe el título entero, con su margen y la flecha del orden (no sale cortado con «…»).
        final parrafo = tester.renderObject<RenderParagraph>(find.text(t).first);
        expect(parrafo.didExceedMaxLines, isFalse, reason: '$t: el título no puede quedar cortado');
        expect(parrafo.size.width, greaterThanOrEqualTo(parrafo.getMaxIntrinsicWidth(double.infinity) - 0.5));
        await g.removePointer();
      }
      // Lista de la derecha (archivos de la unidad): «Tamaño» con «4 B» escrito; el doble clic deja el título
      // entero (antes se ajustaba solo a lo escrito y el título salía cortado).
      e.irA(e.sesion.unidades.first.id, null);
      await tester.pumpAndSettle();
      final tituloLista = find.ancestor(of: find.text('Tamaño').last, matching: find.byType(SizedBox)).first;
      final bordeLista = tester.getTopRight(tituloLista) + const Offset(-4, 15);
      final g = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await g.addPointer(location: bordeLista - const Offset(30, 0));
      await g.moveTo(bordeLista);
      await tester.pump(const Duration(milliseconds: 600));
      await g.down(bordeLista);
      await tester.pump(const Duration(milliseconds: 60));
      await g.up();
      await tester.pump(const Duration(milliseconds: 120));
      await g.down(bordeLista);
      await tester.pump(const Duration(milliseconds: 60));
      await g.up();
      await tester.pumpAndSettle();
      await g.removePointer();
      expect(tester.renderObject<RenderParagraph>(find.text('Tamaño').last).didExceedMaxLines, isFalse);
      debugDefaultTargetPlatformOverride = null;
    },
  );
}
