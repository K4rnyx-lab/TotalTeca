import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/idioma/idioma.dart';
import 'package:totalteca/nucleo/modelos.dart';
import 'package:totalteca/pantallas/iconos.dart';
import 'package:totalteca/pantallas/panel_unidades.dart';
import 'package:totalteca/util/conectadas.dart';

void main() {
  test('primer arranque: sale marcado el idioma elegido en el instalador (idioma.ini)', () {
    final dir = Directory.systemTemp.createTempSync('tt_idioma_ini_');
    addTearDown(() => dir.deleteSync(recursive: true));
    File(p.join(dir.path, 'portable.txt')).writeAsStringSync('');
    File(p.join(dir.path, 'idioma.ini')).writeAsStringSync('[TotalTeca]\r\nidioma=en\r\n');
    final a = Ajustes.cargar(carpetaPrograma: dir.path);
    expect(a.idiomaPorElegir, isTrue);
    expect(a.idioma, Idioma.en);
    File(p.join(dir.path, 'idioma.ini')).writeAsStringSync('[TotalTeca]\nidioma=es\n');
    expect(idiomaDelInstalador(dir.path), Idioma.es);
    File(p.join(dir.path, 'idioma.ini')).deleteSync();
    expect(idiomaDelInstalador(dir.path), isNull);
  });

  test('modo portable: ajustes junto al programa y recientes relativos', () {
    final pendrive = Directory.systemTemp.createTempSync('tt_pendrive_');
    addTearDown(() => pendrive.deleteSync(recursive: true));
    final prog = Directory(p.join(pendrive.path, 'TotalTeca'))..createSync();
    File(p.join(prog.path, 'portable.txt')).writeAsStringSync('');
    final catalogo = p.join(pendrive.path, 'Catálogos', 'Mi catálogo.tteca');

    final a = Ajustes.cargar(carpetaPrograma: prog.path);
    expect(a.portable, isTrue);
    a.anotarReciente(catalogo);

    final guardado = File(p.join(prog.path, 'ajustes', 'ajustes.json'));
    expect(guardado.existsSync(), isTrue);
    final j = jsonDecode(guardado.readAsStringSync()) as Map<String, dynamic>;
    expect(j['recientes'], [p.join('..', 'Catálogos', 'Mi catálogo.tteca')]);

    // El pendrive se mueve a otra ruta (otra letra de unidad): los recientes siguen valiendo.
    final otro = Directory.systemTemp.createTempSync('tt_otro_pc_');
    addTearDown(() => otro.deleteSync(recursive: true));
    final prog2 = Directory(p.join(otro.path, 'TotalTeca'))..createSync(recursive: true);
    File(p.join(prog2.path, 'portable.txt')).writeAsStringSync('');
    Directory(p.join(prog2.path, 'ajustes')).createSync();
    guardado.copySync(p.join(prog2.path, 'ajustes', 'ajustes.json'));
    final b = Ajustes.cargar(carpetaPrograma: prog2.path);
    expect(b.recientes, [p.join(otro.path, 'Catálogos', 'Mi catálogo.tteca')]);
  });

  test('versión portable nueva junto a la anterior: hereda sus ajustes', () {
    final pendrive = Directory.systemTemp.createTempSync('tt_versiones_');
    addTearDown(() => pendrive.deleteSync(recursive: true));
    Directory carpeta(String n) {
      final d = Directory(p.join(pendrive.path, n))..createSync();
      File(p.join(d.path, 'portable.txt')).writeAsStringSync('');
      return d;
    }

    final vieja = carpeta('TotalTeca-1.0.0-20261207-2300-n10');
    final a = Ajustes.cargar(carpetaPrograma: vieja.path);
    final dentro = p.join(vieja.path, 'Mío.tteca'); // un catálogo guardado dentro de la carpeta vieja
    final fuera = p.join(pendrive.path, 'Catálogos', 'Mar25.tteca');
    a.anotarReciente(dentro);
    a.anotarReciente(fuera);
    a.abiertos = [fuera];
    a.guardar();

    final nueva = carpeta('TotalTeca-1.0.0-20261208-1200-n11');
    final b = Ajustes.cargar(carpetaPrograma: nueva.path);
    expect(b.recientes, [fuera, dentro]);
    expect(b.abiertos, [fuera]);
    expect(File(p.join(nueva.path, 'ajustes', 'ajustes.json')).existsSync(), isTrue);
  });

  test('portable: carpeta «DAT» junto al programa, con Léeme; la nueva versión copia los DAT de la anterior', () {
    final pendrive = Directory.systemTemp.createTempSync('tt_dats_');
    addTearDown(() => pendrive.deleteSync(recursive: true));
    Directory carpeta(String n) {
      final d = Directory(p.join(pendrive.path, n))..createSync();
      File(p.join(d.path, 'portable.txt')).writeAsStringSync('');
      return d;
    }

    final vieja = carpeta('TotalTeca-2.0.0-n1');
    final a = Ajustes.cargar(carpetaPrograma: vieja.path);
    expect(a.carpetaDatsUsada, p.join(vieja.path, 'DAT'));
    expect(a.prepararCarpetaDats(), p.join(vieja.path, 'DAT'));
    expect(File(p.join(vieja.path, 'DAT', 'Léeme.txt')).existsSync(), isTrue);
    File(p.join(vieja.path, 'DAT', 'No-Intro', 'Nintendo - Game Boy.dat'))
      ..createSync(recursive: true)
      ..writeAsStringSync('clrmamepro ( name "Game Boy" )');
    a.guardar();

    final nueva = carpeta('TotalTeca-2.0.0-n2');
    final b = Ajustes.cargar(carpetaPrograma: nueva.path);
    expect(b.carpetaDats, isNull);
    expect(b.carpetaDatsUsada, p.join(nueva.path, 'DAT'));
    expect(File(p.join(nueva.path, 'DAT', 'No-Intro', 'Nintendo - Game Boy.dat')).existsSync(), isTrue);
  });

  test('sin portable.txt no es portable', () {
    final dir = Directory.systemTemp.createTempSync('tt_inst_');
    addTearDown(() => dir.deleteSync(recursive: true));
    expect(Ajustes.cargar(carpetaPrograma: dir.path).portable, isFalse);
    expect(Directory(p.join(dir.path, 'ajustes')).existsSync(), isFalse);
  });

  test('orden de las unidades conectadas: se guarda y se carga', () {
    final dir = Directory.systemTemp.createTempSync('tt_orden_');
    addTearDown(() => dir.deleteSync(recursive: true));
    File(p.join(dir.path, 'portable.txt')).writeAsStringSync('');
    final a = Ajustes.cargar(carpetaPrograma: dir.path);
    expect(a.unidadesPorEspacioLibre, isFalse);
    a.unidadesPorEspacioLibre = true;
    a.guardar();
    expect(Ajustes.cargar(carpetaPrograma: dir.path).unidadesPorEspacioLibre, isTrue);
  });

  test('unidades conectadas: casi llenas, porcentaje y orden por espacio libre', () {
    expect(casiLleno(50000000000, 500000000000), isFalse); // 10 % justo
    expect(casiLleno(49000000000, 500000000000), isTrue); // menos del 10 %
    expect(casiLleno(900000000, 4000000000), isFalse); // pendrive de 4 GB con 0,9 GB libres: 22 %
    expect(casiLleno(900000000, 16000000000), isTrue); // menos de 1 GB en una de 16 GB
    expect(casiLleno(500000000, 512000000), isFalse); // pendrive pequeño casi vacío
    expect(casiLleno(2000000000, 4000000000), isFalse);
    expect(porcentajeLibre(1, 4), '25\u00A0%');
    expect(porcentajeLibre(4, 1000), '0,4\u00A0%');

    Volumen vol(String raiz, int capacidad, int libre) =>
        Volumen.desdeJson({'root': raiz, 'capacity': capacidad, 'free': libre, 'media_type': 4});
    final lista = [
      UnidadConectada('C:\\', vol('C:\\', 1000, 100), null),
      UnidadConectada('D:\\', vol('D:\\', 0, 0), null),
      UnidadConectada('E:\\', vol('E:\\', 1000, 900), null),
      UnidadConectada('F:\\', vol('F:\\', 1000, 500), null),
    ];
    expect([for (final u in ordenarPorEspacioLibre(lista)) u.letra], ['E:', 'F:', 'C:', 'D:']);
  });

  test('Blu-ray: los discos ópticos de más de 9 GB o que el lector dice BD', () {
    expect(soporteVisible(2, 4700000000), 2);
    expect(soporteVisible(2, 25000000000), soporteBluRay);
    expect(soporteVisible(1, 0, tipoDisco: 'BD-ROM'), soporteBluRay);
    expect(soporteVisible(4, 25000000000), 4);
  });
}
