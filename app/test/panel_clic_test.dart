// Unidades conectadas: un clic elige la unidad y el botón derecho abre su menú (pedido por el usuario el 16/12/2026,
// como en el Explorador). Sin catálogo abierto el menú ofrece añadirla a un catálogo nuevo o a uno que ya tengas, y
// «Propiedades del disco». Al cerrar el menú sigue elegida.
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/nucleo/modelos.dart';
import 'package:totalteca/pantallas/panel_unidades.dart';
import 'package:totalteca/util/conectadas.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('clic en una unidad conectada sin catálogo abierto', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    tester.view.physicalSize = const Size(1366, 728);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    e.conectadas.lista = [
      UnidadConectada(
        'E:\\',
        Volumen.desdeJson({
          'root': 'E:\\',
          'label': 'USBDISK',
          'serial': 'ABCD-1234',
          'filesystem': 'exFAT',
          'media_type': 3,
          'capacity': 64000000000,
          'free': 20000000000,
        }),
        null,
      ),
    ];
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    e.conectadas.notifyListeners();
    await tester.pump(const Duration(milliseconds: 400));

    BoxDecoration? resaltado() => tester
        .widgetList<Container>(find.descendant(of: find.byType(PanelUnidades), matching: find.byType(Container)))
        .map((c) => c.decoration)
        .whereType<BoxDecoration>()
        .where((d) => d.border != null)
        .firstOrNull;

    // Un clic solo la elige.
    await tester.tap(find.text('E:  USBDISK'));
    await tester.pumpAndSettle();
    expect(find.text('Propiedades del disco'), findsNothing);
    expect(resaltado(), isNotNull, reason: 'un clic la elige');

    // Botón derecho: el menú.
    await tester.tap(find.text('E:  USBDISK'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.text('Añadir a un catálogo nuevo…'), findsOneWidget);
    expect(find.text('Añadir a un catálogo que ya tengo…'), findsOneWidget);
    expect(find.text('Propiedades del disco'), findsOneWidget);
    expect(resaltado(), isNotNull, reason: 'mientras el menú está abierto se ve de qué unidad es');

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Propiedades del disco'), findsNothing);
    expect(resaltado(), isNotNull, reason: 'al cerrar el menú sigue elegida');

    await tester.tap(find.text('E:  USBDISK'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Propiedades del disco'));
    await tester.pumpAndSettle();
    expect(find.text('Número de serie: ABCD-1234'), findsOneWidget);
    expect(find.text('Sistema de archivos: exFAT'), findsOneWidget);
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    expect(resaltado(), isNotNull);
    debugDefaultTargetPlatformOverride = null;
  });
}
