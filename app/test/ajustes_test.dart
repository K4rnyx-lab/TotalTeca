import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';

void main() {
  test('modo portable: ajustes junto al programa y recientes relativos', () {
    final pendrive = Directory.systemTemp.createTempSync('tt_pendrive_');
    addTearDown(() => pendrive.deleteSync(recursive: true));
    final prog = Directory(p.join(pendrive.path, 'TotalTeca'))..createSync();
    File(p.join(prog.path, 'portable.txt')).writeAsStringSync('');
    final catalogo = p.join(pendrive.path, 'Catálogos', 'Mi catálogo.ttc');

    final a = Ajustes.cargar(carpetaPrograma: prog.path);
    expect(a.portable, isTrue);
    a.anotarReciente(catalogo);

    final guardado = File(p.join(prog.path, 'ajustes', 'ajustes.json'));
    expect(guardado.existsSync(), isTrue);
    final j = jsonDecode(guardado.readAsStringSync()) as Map<String, dynamic>;
    expect(j['recientes'], [p.join('..', 'Catálogos', 'Mi catálogo.ttc')]);

    // El pendrive se mueve a otra ruta (otra letra de unidad): los recientes siguen valiendo.
    final otro = Directory.systemTemp.createTempSync('tt_otro_pc_');
    addTearDown(() => otro.deleteSync(recursive: true));
    final prog2 = Directory(p.join(otro.path, 'TotalTeca'))..createSync(recursive: true);
    File(p.join(prog2.path, 'portable.txt')).writeAsStringSync('');
    Directory(p.join(prog2.path, 'ajustes')).createSync();
    guardado.copySync(p.join(prog2.path, 'ajustes', 'ajustes.json'));
    final b = Ajustes.cargar(carpetaPrograma: prog2.path);
    expect(b.recientes, [p.join(otro.path, 'Catálogos', 'Mi catálogo.ttc')]);
  });

  test('sin portable.txt no es portable', () {
    final dir = Directory.systemTemp.createTempSync('tt_inst_');
    addTearDown(() => dir.deleteSync(recursive: true));
    expect(Ajustes.cargar(carpetaPrograma: dir.path).portable, isFalse);
    expect(Directory(p.join(dir.path, 'ajustes')).existsSync(), isFalse);
  });
}
