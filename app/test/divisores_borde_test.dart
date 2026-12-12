// Los separadores (↕ ↔) no pueden salirse del borde: arrastrados al extremo siguen a la vista y se pueden volver a mover.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/pantallas/divisor.dart';

import 'pantallas_pequenas_test.dart' show conectadasDePrueba;

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  for (final escala in const [1.0, 1.3]) {
    for (final tam in const [Size(1280, 800), Size(1024, 600), Size(800, 600)]) {
      testWidgets('Separadores al extremo (letra $escala) en ${tam.width.toInt()}×${tam.height.toInt()}', (
        tester,
      ) async {
        final viejo = FlutterError.onError;
        FlutterError.onError = (d) {
          FlutterError.dumpErrorToConsole(d, forceReport: true);
          viejo?.call(d);
        };
        addTearDown(() => FlutterError.onError = viejo);
        tester.view.physicalSize = tam;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final dir = Directory.systemTemp.createTempSync('tt_borde_');
        addTearDown(() => dir.deleteSync(recursive: true));
        final datos = Directory(p.join(dir.path, 'datos'))..createSync();
        File(p.join(datos.path, 'a.txt')).writeAsStringSync('x');
        final e = EstadoApp(
          Ajustes.enMemoria()
            ..abrirUltimos = false
            ..escalaTexto = escala,
        );
        await tester.pumpWidget(TotalTecaApp(estado: e));
        await tester.runAsync(() async {
          await e.abrir(p.join(dir.path, 'Prueba.tteca'));
          await e.catalogo!.anadirUnidad(datos.path, nombre: 'Datos');
        });
        e.conectadas.parar();
        e.conectadas.lista = conectadasDePrueba();
        // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
        e.conectadas.notifyListeners();
        e.recargar();
        e.verCatalogo();
        e.irA(e.unidades.first.id, null);
        await tester.pumpAndSettle();

        for (final m in Modulo.values) {
          e.cambiarModulo(m);
          await tester.pumpAndSettle();
          final n = find.byType(Divisor).evaluate().length;
          for (var i = 0; i < n; i++) {
            for (final lejos in const [Offset(0, -3000), Offset(0, 3000), Offset(-3000, 0), Offset(3000, 0)]) {
              final d = find.byType(Divisor).at(i);
              final w = tester.widget<Divisor>(d);
              if (w.horizontal != (lejos.dy == 0)) continue;
              await tester.drag(d, lejos, warnIfMissed: false);
              await tester.pumpAndSettle();
              final r = tester.getRect(find.byType(Divisor).at(i));
              // ignore: avoid_print
              debugPrint(
                '${m.name} ${tam.width.toInt()}x${tam.height.toInt()} divisor $i ${w.horizontal ? '↔' : '↕'} $lejos → $r',
              );
              expect(
                r.top >= 0 && r.bottom <= tam.height && r.left >= 0 && r.right <= tam.width,
                isTrue,
                reason: 'divisor $i fuera: $r',
              );
              final ex = tester.takeException();
              expect(ex, isNull);
            }
          }
        }
        e.cerrarTodos();
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
}
