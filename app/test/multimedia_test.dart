// Propiedades de audio y vídeo al catalogar (núcleo real). Usa los archivos de core/tests/media.
//   TOTALTECA_LIB=../build/libtotalteca.so flutter test
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/nucleo/catalogo.dart';

void main() {
  test('al añadir una unidad se leen duración, códecs, resolución y etiquetas', () async {
    final trabajo = Directory.systemTemp.createTempSync('tt_media_');
    addTearDown(() => trabajo.deleteSync(recursive: true));
    final datos = p.normalize(p.join(Directory.current.path, '..', 'core', 'tests', 'media'));
    final c = await Catalogo.abrir(p.join(trabajo.path, 'Media.tteca'));
    Catalogo.nivelMultimedia = 2;
    final u = await c.anadirUnidad(datos, nombre: 'Muestras');
    final todo = {for (final x in c.contenido(u, null)) x.nombre: x};
    final mp4 = todo['video.mp4']!;
    expect(mp4.duracion, inInclusiveRange(2900, 3100));
    expect(mp4.multimedia.resolucion, '64 × 48');
    expect(mp4.multimedia.codecVideo, 'H.264');
    expect(mp4.multimedia.codecAudio, 'AAC');
    expect(mp4.multimedia.titulo, 'Canción');
    final mp3 = todo['cbr.mp3']!;
    expect(mp3.multimedia.artista, 'Artista');
    expect(mp3.multimedia.album, 'Álbum');
    expect(mp3.multimedia.canalesLegible, 'Mono');
    expect(mp3.multimedia.bitrateLegible, '32 kbps');
    expect(mp3.multimedia.frecuenciaLegible, '22,1 kHz');
    // Desactivado: no se lee nada.
    Catalogo.nivelMultimedia = 0;
    final u2 = await c.anadirUnidad(datos, nombre: 'Sin leer');
    expect(c.contenido(u2, null).every((x) => x.multimedia.vacia && x.duracion == 0), isTrue);
    // Solo duración y calidad: sin etiquetas.
    Catalogo.nivelMultimedia = 1;
    final u3 = await c.anadirUnidad(datos, nombre: 'Sin etiquetas');
    final sin = {for (final x in c.contenido(u3, null)) x.nombre: x};
    expect(sin['video.mp4']!.multimedia.codecVideo, 'H.264');
    expect(sin['video.mp4']!.duracion, inInclusiveRange(2900, 3100));
    expect(sin['video.mp4']!.multimedia.titulo, isEmpty);
    expect(sin['cbr.mp3']!.multimedia.artista, isEmpty);
    Catalogo.nivelMultimedia = 2;
    c.cerrar();
  });
}
