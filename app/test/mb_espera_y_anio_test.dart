// MusicBrainz (aceptado por el usuario el 18/12/2026): mientras está muy ocupado, la ventana dice qué pasa con
// una cuenta atrás y reintenta unos 30 s antes de rendirse; y el año escrito a mano («(1975) - Queen») pone
// primero las ediciones de ese año. musicbrainz.org no se alcanza aquí: respuestas escritas a mano.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/pantallas/disco_musicbrainz.dart';
import 'package:totalteca/util/musicbrainz.dart';

import 'fuentes_prueba.dart';

Map<String, dynamic> edicion(String id, String fecha) => {
  'id': id,
  'title': 'A Night at the Opera',
  'artist-credit': [
    {'name': 'Queen'},
  ],
  'date': fecha,
  'country': 'GB',
  'media': [
    {'format': 'CD', 'track-count': 12},
  ],
};

void main() {
  setUpAll(cargarFuentesReales);

  test('el año pegado al artista o al álbum', () {
    expect(anioEscrito('(1975) - Queen'), '1975');
    expect(anioEscrito('A Night at the Opera (1975)'), '1975');
    expect(anioEscrito('Queen - 1975'), '1975');
    expect(anioEscrito('The 1975'), '');
    expect(anioEscrito('Queen'), '');
  });

  test('ocupado: cuenta atrás mientras espera, reintenta y al responder sigue en el acto', () async {
    pausaMB = Duration.zero;
    esperasReintentoMB = const [Duration(milliseconds: 1500), Duration(milliseconds: 1500)];
    expect(
      const [
        Duration(seconds: 2),
        Duration(seconds: 4),
        Duration(seconds: 8),
        Duration(seconds: 16),
      ].fold<int>(0, (s, d) => s + d.inSeconds),
      30,
      reason: 'unos 30 s en total antes de rendirse',
    );
    final vistos = <String>[];
    void anotar() => vistos.add(esperaMB.value);
    esperaMB.addListener(anotar);
    addTearDown(() => esperaMB.removeListener(anotar));
    var veces = 0;
    peticionMB = (uri) async =>
        ++veces < 2 ? (codigo: 503, cuerpo: '') : (codigo: 200, cuerpo: jsonEncode({'count': 0, 'releases': []}));
    await buscarEdiciones('barcode:1');
    expect(veces, 2, reason: 'el segundo intento ya responde: no se agotan los reintentos');
    expect(vistos, contains('MusicBrainz está muy ocupado; reintento 1 de 2 en 2 s…'));
    expect(vistos, contains('MusicBrainz está muy ocupado; reintento 1 de 2 en 1 s…'));
    expect(esperaMB.value, '', reason: 'al terminar ya no se dice nada');
  });

  testWidgets('el año escrito pone primero sus ediciones y el aviso sale bajo la barra', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    pausaMB = Duration.zero;
    esperasReintentoMB = const [Duration.zero];
    final respuesta = Completer<RespuestaMB>();
    peticionMB = (uri) => respuesta.future;
    final dir = Directory.systemTemp.createTempSync('tt_mb_anio_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() => e.abrir(p.join(dir.path, 'Prueba.tteca')));
    e.verCatalogo();
    await tester.pump();
    anadirDiscoMusicBrainz(tester.element(find.byType(Scaffold).first), e);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('artista')), '(1975) - Queen');
    await tester.enterText(find.byKey(const ValueKey('album')), 'A Night at the Opera');
    await tester.pump();
    await tester.tap(find.descendant(of: find.byType(DialogoDiscoMusicBrainz), matching: find.text('Buscar')));
    await tester.pump();
    // Mientras espera con MusicBrainz ocupado, se dice bajo la barra.
    esperaMB.value = 'MusicBrainz está muy ocupado; reintento 1 de 4 en 3 s…';
    await tester.pump();
    expect(find.byKey(const ValueKey('espera-mb')), findsOneWidget);
    expect(find.textContaining('reintento 1 de 4 en 3 s'), findsOneWidget);
    esperaMB.value = '';
    respuesta.complete((
      codigo: 200,
      cuerpo: jsonEncode({
        'count': 3,
        'releases': [edicion('r-1992', '1992-10-09'), edicion('r-2005', '2005-11-21'), edicion('r-1975', '1975-11-21')],
      }),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('espera-mb')), findsNothing);
    final y1975 = tester.getTopLeft(find.textContaining('21/11/1975')).dy;
    final y1992 = tester.getTopLeft(find.textContaining('09/10/1992')).dy;
    expect(y1975, lessThan(y1992), reason: 'las ediciones de 1975 van primero');
  });
}
