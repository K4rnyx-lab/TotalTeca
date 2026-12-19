// Idioma del núcleo: informes y errores que escribe el núcleo salen en el idioma del programa.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/idioma/idioma.dart';
import 'package:totalteca/nucleo/catalogo.dart';

void main() {
  late Directory trabajo;
  setUp(() => trabajo = Directory.systemTemp.createTempSync('tt_idioma_'));
  tearDown(() {
    idiomaActual = Idioma.es;
    Catalogo.idioma = Idioma.es;
    trabajo.deleteSync(recursive: true);
  });

  Future<String> informeEspacio(Catalogo c, String nombre) async {
    final destino = p.join(trabajo.path, nombre);
    await c.informe('espacio', 'txt', destino);
    return File(destino).readAsStringSync();
  }

  test('Informes y errores del núcleo en castellano y en inglés', () async {
    final c = await Catalogo.abrir(p.join(trabajo.path, 'Prueba.tteca'));
    c.crearGrupo('Discos');

    final es = await informeEspacio(c, 'es.txt');
    expect(es, contains('Espacio en las unidades'));
    expect(es, contains('Generado el'));
    expect(() => c.crearGrupo(''), throwsA(predicate((e) => '$e'.contains('El grupo necesita un nombre.'))));

    idiomaActual = Idioma.en;
    Catalogo.idioma = Idioma.en;
    final en = await informeEspacio(c, 'en.txt');
    expect(en, contains('Space on the drives'));
    expect(en, contains('Generated on'));
    expect(en, isNot(contains('Espacio')));
    expect(() => c.crearGrupo(''), throwsA(predicate((e) => '$e'.contains('The group needs a name.'))));
    c.cerrar();
  });
}
