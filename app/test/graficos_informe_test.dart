// Informe de Estadísticas con los mismos gráficos de la pantalla (imágenes en Word, Writer, RTF y HTML).
//   TOTALTECA_LIB=../build/libtotalteca.so flutter test test/graficos_informe_test.dart
// Con --dart-define=CAPTURAS=true deja el informe y los PNG en test/capturas/informe_graficos (para mirarlos).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/main.dart' show tema;
import 'package:totalteca/nucleo/catalogo.dart';
import 'package:totalteca/nucleo/estadisticas.dart';
import 'package:totalteca/pantallas/estadisticas.dart';

import 'estadisticas_test.dart' show ejemploJson;
import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('dibuja un PNG por apartado elegido y el informe de Word los lleva', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: tema(Brightness.dark),
        home: const Scaffold(body: SizedBox()),
      ),
    );
    final ctx = tester.element(find.byType(Scaffold));
    final dir = Directory.systemTemp.createTempSync('tt_graficos_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final d = EstadisticasDetalle.desdeJson(ejemploJson);
    final elegidos = ApartadoEstadisticas.tipos.bit | ApartadoEstadisticas.anios.bit | ApartadoEstadisticas.totales.bit;
    String? lineas;
    dibujarGraficosEstadisticas(ctx, d, Medida.tamano, elegidos, dir).then((v) => lineas = v);
    for (var i = 0; i < 200 && lineas == null; i++) {
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    }
    expect(lineas, isNotNull);
    final filas = lineas!.trim().split('\n');
    expect(filas.length, 3);
    for (final f in filas) {
      final c = f.split('\t');
      expect(int.parse(c[1]), 1360); // 680 puntos al doble
      expect(int.parse(c[2]), greaterThan(100));
      expect(File(c[3]).readAsBytesSync().take(4), [0x89, 0x50, 0x4E, 0x47]); // PNG
    }
    // Nada se ha quedado en la ventana.
    expect(find.text('Por tipo de archivo'), findsNothing);

    // Informe real con el núcleo.
    final salida = const bool.fromEnvironment('CAPTURAS')
        ? (Directory('test/capturas/informe_graficos')..createSync(recursive: true))
        : dir;
    await tester.runAsync(() async {
      final datos = Directory(p.join(dir.path, 'datos'))..createSync();
      File(p.join(datos.path, 'a.mp3')).writeAsBytesSync(List.filled(3000, 1));
      final c = await Catalogo.abrir(p.join(dir.path, 'Prueba.tteca'));
      await c.anadirUnidad(datos.path, nombre: 'Disco');
      for (final f in ['docx', 'html', 'odt', 'rtf']) {
        await c.informeEstadisticas(f, p.join(salida.path, 'est.$f'), apartados: elegidos, graficos: lineas!);
      }
      c.cerrar();
    });
    final docx = File(p.join(salida.path, 'est.docx')).readAsBytesSync();
    expect(String.fromCharCodes(docx).contains('word/media/grafico3.png'), isTrue);
    final html = File(p.join(salida.path, 'est.html')).readAsStringSync();
    expect('data:image/png;base64,'.allMatches(html).length, 3);
    if (const bool.fromEnvironment('CAPTURAS')) {
      for (final f in filas) {
        final c = f.split('\t');
        File(c[3]).copySync(p.join(salida.path, p.basename(c[3])));
      }
    }
  });
}
