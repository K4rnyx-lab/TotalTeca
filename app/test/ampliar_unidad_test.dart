// Ampliar una unidad añadida solo con algunas carpetas: «Actualizar» con otra selección la lee
// y la unidad la recuerda.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/nucleo/catalogo.dart';
import 'package:totalteca/nucleo/modelos.dart';

void main() {
  test('Actualizar con más carpetas amplía la unidad', () async {
    final dir = Directory.systemTemp.createTempSync('tt_ampliar_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final disco = Directory(p.join(dir.path, 'KINGSTON'))..createSync();
    for (final c in ['Fotos', 'Música', 'Vídeos']) {
      final d = Directory(p.join(disco.path, c))..createSync();
      File(p.join(d.path, '$c.txt')).writeAsStringSync(c);
    }
    final cat = await Catalogo.abrir(p.join(dir.path, 'Prueba.tteca'));
    late int id;
    Unidad u() => cat.unidades().firstWhere((x) => x.id == id);
    id = await cat.anadirUnidad(disco.path, nombre: 'KINGSTON', solo: ['Fotos']);
    expect(u().archivos, 1);
    await cat.actualizarUnidad(disco.path, id, solo: ['Fotos', 'Música']);
    expect(u().archivos, 2);
    expect(u().soloCarpetas, ['Fotos', 'Música']);
    // Sin decir nada, se vuelven a leer las que recuerda.
    await cat.actualizarUnidad(disco.path, id);
    expect(u().archivos, 2);
    // Toda la unidad.
    await cat.actualizarUnidad(disco.path, id, solo: const []);
    expect(u().archivos, 3);
    expect(u().soloCarpetas, isEmpty);
    cat.cerrar();
  });
}
