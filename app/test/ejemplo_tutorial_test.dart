// Crea el catálogo de ejemplo de la visita guiada (assets/tutorial/Catálogo de ejemplo.tteca), con
// datos inventados (los mismos discos que las capturas de la ayuda; nunca catálogos reales). Solo se
// ejecuta si se pide:
//   TOTALTECA_LIB=../build/libtotalteca.so flutter test test/ejemplo_tutorial_test.dart \
//     --dart-define=EJEMPLO_TUTORIAL=true
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/pantallas/marcas.dart';

import 'capturas_ayuda_test.dart' show discos;

const activar = bool.fromEnvironment('EJEMPLO_TUTORIAL');

void main() {
  test('Catálogo de ejemplo de la visita guiada', () async {
    final trabajo = Directory.systemTemp.createTempSync('tt_ejemplo_');
    // Rutas cortas, que se leen en la ficha.
    final datos = Directory('/Discos de ejemplo');
    if (datos.existsSync()) datos.deleteSync(recursive: true);
    for (final d in discos.entries) {
      for (final a in d.value.entries) {
        final f = File(p.joinAll([datos.path, d.key, ...a.key.split('/')]))..createSync(recursive: true);
        // Vacíos y con el tamaño de ejemplo, sin ocupar disco.
        final r = f.openSync(mode: FileMode.write)..truncateSync((a.value * 1000000).round());
        r.closeSync();
      }
    }
    try {
      final ruta = p.join(trabajo.path, 'Catálogo de ejemplo.tteca');
      final e = EstadoApp(Ajustes.enMemoria());
      await e.abrir(ruta);
      final c = e.catalogo!;
      final duros = c.crearGrupo('Discos duros');
      final pen = c.crearGrupo('Pendrives');
      final dvd = c.crearGrupo('CD y DVD');
      final grupoDe = {
        'Fotos y vídeos 2024': duros,
        'Copia de seguridad': duros,
        'Documentales nuevos': duros,
        'Música': pen,
        'Películas': dvd,
      };
      final ids = <String, int>{};
      for (final d in discos.keys) {
        ids[d] = await c.anadirUnidad(p.join(datos.path, d), nombre: d, grupo: grupoDe[d]);
      }
      final fam = c.crearEtiqueta('Familia', color: coloresEtiqueta[1]);
      c.marcarEtiqueta(fam, unidades: [ids['Fotos y vídeos 2024']!]);
      c.valorar(5, unidades: [ids['Fotos y vídeos 2024']!]);
      c.ponerNotas(ids['Fotos y vídeos 2024']!, 'Disco externo de 2 TB, en el cajón del salón.');
      await c.guardar();
      e.cerrarTodos();
      final destino = File('assets/tutorial/Catálogo de ejemplo.tteca')..parent.createSync(recursive: true);
      File(ruta).copySync(destino.path);
    } finally {
      trabajo.deleteSync(recursive: true);
      datos.deleteSync(recursive: true);
    }
  }, skip: !activar);
}
