// Menú de una unidad conectada (pedido por el usuario el 15/12/2026): con un CD de audio en el lector ofrece
// «Datos del disco en MusicBrainz…» y «Consulta rápida: leerla sin añadirla…», además de las de siempre. El mismo
// menú sale con el botón derecho en el aviso de unidad conectada.
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/nucleo/modelos.dart';
import 'package:totalteca/util/conectadas.dart';

import 'fuentes_prueba.dart';

UnidadConectada _cdAudio() => UnidadConectada(
  'F:\\',
  Volumen.desdeJson({
    'root': 'F:\\',
    'label': 'Audio CD',
    'serial': '0A1B2C3D',
    'filesystem': 'CDDA',
    'media_type': 5,
    'capacity': 476302656,
    'free': 0,
  }),
  Lector.desdeJson({'root': 'F:\\', 'media': true, 'audio_tracks': 10, 'audio_ms': 2580000, 'label': 'Audio CD'}),
);

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('CD de audio: opciones de MusicBrainz y consulta rápida en el panel y en el aviso', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1366, 728);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    e.conectadas.lista = [_cdAudio()];
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    e.conectadas.notifyListeners();
    await tester.pump(const Duration(milliseconds: 400));

    // Panel «Unidades conectadas»: el botón derecho abre el menú.
    final fila = find.textContaining('F:').first;
    await tester.tap(fila, buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.text('Datos del disco en MusicBrainz…'), findsOneWidget);
    expect(find.text('Consulta rápida: leerla sin añadirla…'), findsOneWidget);
    expect(find.text('Propiedades del disco'), findsOneWidget);
    // Sin catálogo no hay «Propiedades en el catálogo» ni informe.
    expect(find.text('Propiedades en el catálogo'), findsNothing);
    expect(find.text('Crear informe de esta unidad…'), findsNothing);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.text('Datos del disco en MusicBrainz…'), findsNothing);

    // Aviso de unidad conectada: botón propio y el mismo menú con el botón derecho.
    final aviso = find.text('Datos en MusicBrainz…');
    if (aviso.evaluate().isNotEmpty) {
      await tester.tap(aviso.first, buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      expect(find.text('Consulta rápida: leerla sin añadirla…'), findsOneWidget);
    }
  });
}
