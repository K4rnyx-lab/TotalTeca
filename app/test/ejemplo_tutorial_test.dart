// Crea el catálogo de ejemplo de la visita guiada (assets/tutorial/Catálogo de ejemplo.tteca o, en inglés,
// Sample catalog.tteca), con
// datos inventados (los mismos discos que las capturas de la ayuda; nunca catálogos reales). Solo se
// ejecuta si se pide:
//   TOTALTECA_LIB=../build/libtotalteca.so flutter test test/ejemplo_tutorial_test.dart \
//     --dart-define=EJEMPLO_TUTORIAL=true
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/pantallas/marcas.dart';

import 'datos_ejemplo.dart';

const activar = bool.fromEnvironment('EJEMPLO_TUTORIAL');

/// Con `--dart-define=EJEMPLO_EN=true`, el de la visita en inglés («Sample catalog.tteca»).
const ej = Ejemplo(bool.fromEnvironment('EJEMPLO_EN'));

void main() {
  test('Catálogo de ejemplo de la visita guiada', () async {
    final trabajo = Directory.systemTemp.createTempSync('tt_ejemplo_');
    // Rutas cortas, que se leen en la ficha.
    final datos = Directory(ej.carpetaDatos);
    if (datos.existsSync()) datos.deleteSync(recursive: true);
    for (final d in ej.discos.entries) {
      for (final a in d.value.entries) {
        final f = File(p.joinAll([datos.path, d.key, ...a.key.split('/')]))..createSync(recursive: true);
        // Vacíos y con el tamaño de ejemplo, sin ocupar disco.
        final r = f.openSync(mode: FileMode.write)..truncateSync((a.value * 1000000).round());
        r.closeSync();
      }
    }
    try {
      final ruta = p.join(trabajo.path, '${ej.catalogoEjemplo}.tteca');
      final e = EstadoApp(Ajustes.enMemoria());
      await e.abrir(ruta);
      final c = e.catalogo!;
      final duros = c.crearGrupo(ej.discosDuros);
      final pen = c.crearGrupo(ej.pendrives);
      final dvd = c.crearGrupo(ej.cdDvd);
      final grupoDe = {ej.fotos: duros, ej.copia: duros, ej.nuevo: duros, ej.musica: pen, ej.peliculas: dvd};
      final ids = <String, int>{};
      for (final d in ej.discos.keys) {
        ids[d] = await c.anadirUnidad(p.join(datos.path, d), nombre: d, grupo: grupoDe[d]);
      }
      final fam = c.crearEtiqueta(ej.familia, color: coloresEtiqueta[1]);
      c.marcarEtiqueta(fam, unidades: [ids[ej.fotos]!]);
      c.valorar(5, unidades: [ids[ej.fotos]!]);
      c.ponerNotas(ids[ej.fotos]!, ej.notas);
      await c.guardar();
      e.cerrarTodos();
      final destino = File('assets/tutorial/${ej.catalogoEjemplo}.tteca')..parent.createSync(recursive: true);
      File(ruta).copySync(destino.path);
    } finally {
      trabajo.deleteSync(recursive: true);
      datos.deleteSync(recursive: true);
    }
  }, skip: !activar);
}
