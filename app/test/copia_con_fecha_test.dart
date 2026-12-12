// Conservar los originales (punto 29): nombre de la copia con fecha y aviso al arrancar.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/pantallas/acciones.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  test('nombre de la copia con fecha', () {
    final dir = Directory.systemTemp.createTempSync('tt_copia_fecha_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final hoy = DateTime(2026, 12, 12);
    String n(String nombre) => p.basename(nombreCopiaConFecha(p.join(dir.path, nombre), hoy));
    expect(n('Discos.tteca'), 'Discos (12-12-2026).tteca');
    // Una copia de otro día: se cambia la fecha, no se añade otra.
    expect(n('Discos (01-11-2026).tteca'), 'Discos (12-12-2026).tteca');
    expect(n('Discos (01-11-2026) (3).tteca'), 'Discos (12-12-2026).tteca');
    // Un «(2)» que es parte del nombre se queda.
    expect(n('Música (2).tteca'), 'Música (2) (12-12-2026).tteca');
    // Si ya hay una copia de hoy: (2), (3)…
    File(p.join(dir.path, 'Discos (12-12-2026).tteca')).writeAsStringSync('x');
    expect(n('Discos.tteca'), 'Discos (12-12-2026) (2).tteca');
    expect(n('Discos (12-12-2026).tteca'), 'Discos (12-12-2026) (2).tteca');
    expect(p.dirname(nombreCopiaConFecha(p.join(dir.path, 'Discos.tteca'), hoy)), dir.path);
  });

  testWidgets('aviso al arrancar hasta marcar «No volver a mostrar»', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final a = Ajustes.enMemoria()
      ..abrirUltimos = false
      ..avisoOriginales = true;
    final e = EstadoApp(a);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.pumpAndSettle();
    e.conectadas.parar();
    expect(find.text('Conserva tus catálogos originales'), findsOneWidget);
    await tester.tap(find.text('No volver a mostrar'));
    await tester.tap(find.text('Entendido'));
    await tester.pumpAndSettle();
    expect(find.text('Conserva tus catálogos originales'), findsNothing);
    expect(a.avisoOriginales, isFalse);

    // Se vuelve a activar en el menú «Tema y avisos».
    await tester.tap(find.byTooltip('Tema y avisos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recordar al arrancar cómo conservar los originales'));
    await tester.pumpAndSettle();
    expect(a.avisoOriginales, isTrue);
  });
}
