// Pruebas del enlace con el núcleo real. Necesitan la biblioteca compilada:
//   TOTALTECA_LIB=../build/libtotalteca.so flutter test
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/nucleo/catalogo.dart';
import 'package:totalteca/nucleo/ffi.dart';
import 'package:totalteca/nucleo/modelos.dart';
import 'package:totalteca/util/formato.dart';

/// Crea una carpeta de prueba con música y una ROM.
Directory carpetaDePrueba() {
  final base = Directory.systemTemp.createTempSync('tt_prueba_');
  final musica = Directory(p.join(base.path, 'Música', 'Queen'))..createSync(recursive: true);
  File(p.join(musica.path, '01 Bohemian Rhapsody.flac')).writeAsBytesSync(List.filled(3000, 1));
  File(p.join(musica.path, '02 Canción del verano.mp3')).writeAsBytesSync(List.filled(1500, 2));
  final juegos = Directory(p.join(base.path, 'Juegos'))..createSync();
  File(p.join(juegos.path, 'Super Mario 64 (Europe).z64')).writeAsBytesSync(List.filled(8000, 3));
  File(p.join(base.path, 'léeme.txt')).writeAsStringSync('hola');
  return base;
}

void main() {
  late Directory datos;
  late Directory trabajo;

  setUp(() {
    datos = carpetaDePrueba();
    trabajo = Directory.systemTemp.createTempSync('tt_cat_');
  });
  tearDown(() {
    datos.deleteSync(recursive: true);
    trabajo.deleteSync(recursive: true);
  });

  test('formato legible', () {
    expect(tamanoLegible(512), '512 B');
    expect(tamanoLegible(1500), '1,50 KB');
    expect(tamanoLegible(1094680942000), '1,09 TB');
    expect(tamanoLegible(999999), '1,00 MB');
    expect(miles(2515553), '2.515.553');
    expect(cuenta(1, 'archivo', 'archivos'), '1 archivo');
    expect(fechaIsoLegible('2025-01-03'), '03/01/2025');
    expect(fechaIsoLegible('2025-01-03T00:00:00'), '03/01/2025');
    expect(fechaIsoLegible('2026-12-07T18:05:00'), '07/12/2026 18:05');
  });

  test('versión del núcleo', () {
    expect(Catalogo.version(), startsWith('TotalTeca 2026'));
  });

  test('crear, leer unidad, navegar, buscar, informe y guardar comprimido', () async {
    final ruta = p.join(trabajo.path, 'Prueba.tteca');
    final c = await Catalogo.abrir(ruta);
    expect(c.estadisticas().unidades, 0);

    final g = c.crearGrupo('Discos duros');
    final sub = c.crearGrupo('Externos', padre: g);
    expect(() => c.crearGrupo(''), throwsA(isA<ErrorNucleo>()));

    final plan = await c.planLectura(datos.path);
    expect(plan.unidadCoincidente, 0);
    expect(plan.elementos, greaterThanOrEqualTo(7));

    final u = await c.anadirUnidad(datos.path, nombre: 'USB de prueba', grupo: g);
    expect(u, greaterThan(0));
    c.ponerEnGrupo(u, sub);
    final grupos = c.grupos();
    expect(grupos.firstWhere((x) => x.id == sub).padre, g);
    expect(grupos.firstWhere((x) => x.id == g).unidades, [u]);
    expect(grupos.firstWhere((x) => x.id == g).unidadesDirectas, [u]);
    expect(grupos.firstWhere((x) => x.id == sub).unidadesDirectas, [u]);

    final s = c.estadisticas();
    expect(s.archivos, 4);
    expect(s.bytes, 3000 + 1500 + 8000 + 4);

    final raiz = c.contenido(u, null);
    expect(raiz.first.esCarpeta, isTrue);
    expect(raiz.map((e) => e.nombre), containsAll(['Música', 'Juegos', 'léeme.txt']));
    final musica = raiz.firstWhere((e) => e.nombre == 'Música');
    final queen = c.contenido(u, musica.id).single;
    final canciones = c.contenido(u, queen.id);
    expect(canciones.map((e) => e.nombre), ['01 Bohemian Rhapsody.flac', '02 Canción del verano.mp3']);
    expect(c.antepasados(canciones.first.id).map((e) => e.nombre), ['Música', 'Queen']);
    expect(c.rutaDe(canciones.first.id), contains('Bohemian'));

    // Búsqueda: sin tildes, frase exacta, extensiones, dentro de carpeta, tamaño.
    expect((await c.buscar('cancion')).single.nombre, '02 Canción del verano.mp3');
    expect((await c.buscar('"super mario 64"')).single.extension, 'z64');
    expect(await c.buscar('cancion', extensiones: 'flac'), isEmpty);
    expect((await c.buscar('queen', que: 2)).single.esCarpeta, isTrue);
    expect(await c.buscar('mario', dentroDe: musica.id), isEmpty);
    expect((await c.buscar('bohemian O mario', tamanoMin: 5000)).single.nombre, contains('Mario'));

    // Volver a leer: ya catalogada, sin cambios.
    final otra = await c.planLectura(datos.path);
    expect(otra.unidadCoincidente, u);
    expect(otra.cambios!.nuevos, 0);
    File(p.join(datos.path, 'nuevo.txt')).writeAsStringSync('x');
    expect((await c.planLectura(datos.path)).cambios!.nuevos, 1);
    await c.actualizarUnidad(datos.path, u);
    expect(c.estadisticas().archivos, 5);
    // Al actualizar, las entradas de la unidad se renumeran: buscar de nuevo la carpeta.
    final musica2 = c.contenido(u, null).firstWhere((e) => e.nombre == 'Música');

    for (final f in ['html', 'xlsx', 'csv']) {
      final destino = p.join(trabajo.path, 'informe.$f');
      await c.informe('unidades', f, destino);
      expect(File(destino).lengthSync(), greaterThan(0));
    }
    final lista = p.join(trabajo.path, 'lista.txt');
    await c.informe('lista', 'txt', lista, unidad: u, carpeta: musica2.id);
    expect(File(lista).readAsStringSync(), contains('Bohemian'));
    await expectLater(c.informe('otro', 'html', p.join(trabajo.path, 'x.html')), throwsA(isA<ErrorNucleo>()));

    // Informe de lo seleccionado: este catálogo (un grupo y una carpeta) y otro catálogo entero.
    final otro = await Catalogo.abrir(p.join(trabajo.path, 'Otro.tteca'));
    otro.crearGrupo('Grupo del otro');
    final sel = p.join(trabajo.path, 'seleccion.txt');
    await Catalogo.informeSeleccion([c, otro], ['0 group $sub', '0 folder ${musica2.id}', '1 catalog 0'], 'txt', sel);
    final texto = File(sel).readAsStringSync();
    expect(texto, contains('Grupo: Externos'));
    expect(texto, contains('Carpeta: Música'));
    expect(texto, contains('Catálogo: Otro'));
    expect(texto, contains('Grupo: Grupo del otro'));
    otro.cerrar();
    await expectLater(Catalogo.informeSeleccion([c], [], 'txt', sel), throwsA(isA<ErrorNucleo>()));

    final comprimido = p.join(trabajo.path, 'Copia.ttecaz');
    await c.guardarComo(comprimido);
    c.cerrar();

    final c2 = await Catalogo.abrir(comprimido);
    expect(c2.comprimido, isTrue);
    expect(c2.estadisticas().archivos, 5);
    c2.crearGrupo('Nuevo');
    await c2.guardar();
    final trabajoTemporal = c2.rutaTrabajo;
    c2.cerrar();
    expect(File(trabajoTemporal).existsSync(), isFalse);
    final c3 = await Catalogo.abrir(comprimido);
    expect(c3.grupos().map((x) => x.nombre), contains('Nuevo'));
    c3.cerrar();
  });

  test('cambiar nombre, mover y eliminar; un .ttcz avisa de cambios sin guardar', () async {
    final comprimido = p.join(trabajo.path, 'Cambios.ttcz');
    final c0 = await Catalogo.abrir(p.join(trabajo.path, 'Base.ttc'));
    await c0.guardarComo(comprimido);
    c0.cerrar();

    final c = await Catalogo.abrir(comprimido);
    expect(c.cambiosSinGuardar, isFalse);
    final g = c.crearGrupo('Discos');
    expect(c.cambiosSinGuardar, isTrue);
    final u = await c.anadirUnidad(datos.path, nombre: 'USB', grupo: g);
    await c.guardar();
    expect(c.cambiosSinGuardar, isFalse);

    c.renombrar('unidad', u, 'Pendrive');
    expect(c.unidades().single.nombre, 'Pendrive');
    expect(c.cambiosSinGuardar, isTrue);
    expect(() => c.renombrar('grupo', g, '   '), throwsA(isA<ErrorNucleo>()));

    final queen = (await c.buscar('queen', que: 2)).single;
    c.renombrar('entrada', queen.id, 'Queen (1975)');
    expect(c.entrada(queen.id).nombre, 'Queen (1975)');

    final sub = c.crearGrupo('Externos', padre: g);
    expect(() => c.moverGrupo(g, sub), throwsA(isA<ErrorNucleo>()));
    c.moverUnidad(u, sub);
    expect(c.grupos().firstWhere((x) => x.id == sub).unidadesDirectas, [u]);
    c.moverUnidad(u, null);
    expect(c.grupos().every((x) => x.unidades.isEmpty), isTrue);

    await c.eliminarEntrada(queen.id);
    expect(await c.buscar('bohemian'), isEmpty);
    await expectLater(c.eliminarEntrada(queen.id), throwsA(isA<ErrorNucleo>()));
    await c.eliminarGrupo(g, conUnidades: false);
    expect(c.grupos(), isEmpty);
    expect(c.unidades(), hasLength(1));
    await c.eliminarUnidad(u);
    expect(c.unidades(), isEmpty);
    expect(await c.buscar('mario'), isEmpty);
    c.cerrar();

    // Sin guardar, el .ttcz sigue como estaba.
    final c2 = await Catalogo.abrir(comprimido);
    expect(c2.unidades().single.nombre, 'USB');
    c2.cerrar();
  });

  test('un .tteca solo cambia al guardar (se trabaja en una copia)', () async {
    final ruta = p.join(trabajo.path, 'Manual.tteca');
    final c = await Catalogo.abrir(ruta);
    expect(File(ruta).existsSync(), isTrue);
    expect(c.rutaTrabajo, isNot(ruta));
    c.crearGrupo('Discos');
    expect(c.cambiosSinGuardar, isTrue);
    c.cerrar(); // sin guardar
    expect(File(c.rutaTrabajo).existsSync(), isFalse);

    final c2 = await Catalogo.abrir(ruta);
    expect(c2.grupos(), isEmpty);
    c2.crearGrupo('Discos');
    await c2.guardar();
    expect(c2.cambiosSinGuardar, isFalse);
    c2.cerrar();

    final c3 = await Catalogo.abrir(ruta);
    expect(c3.grupos().single.nombre, 'Discos');
    // «Guardar como» pasa a trabajar en el archivo nuevo.
    final otro = p.join(trabajo.path, 'Otro.ttecaz');
    c3.crearGrupo('Más');
    await c3.guardarComo(otro);
    expect(c3.ruta, otro);
    expect(c3.cambiosSinGuardar, isFalse);
    c3.cerrar();
    final c4 = await Catalogo.abrir(ruta);
    expect(c4.grupos(), hasLength(1));
    c4.cerrar();
  });

  test('copiar una unidad o una carpeta a otro catálogo', () async {
    final a = await Catalogo.abrir(p.join(trabajo.path, 'A.tteca'));
    final u = await a.anadirUnidad(datos.path, nombre: 'USB');
    final b = await Catalogo.abrir(p.join(trabajo.path, 'B.ttc'));
    final g = b.crearGrupo('Copias');
    final cu = await a.copiarA(b, u, grupo: g);
    expect(b.unidades().single.nombre, 'USB');
    expect(b.grupos().single.unidadesDirectas, [cu]);
    expect(b.cambiosSinGuardar, isTrue);
    final musica = (await a.buscar('musica', que: 2)).single;
    final cm = await a.copiarA(b, u, carpeta: musica.id, nombre: 'Solo música');
    expect(b.contenido(cm, null).single.nombre, 'Queen');
    expect((await b.buscar('bohemian')), hasLength(2));
    // Dentro del mismo catálogo también.
    await a.copiarA(a, u, carpeta: musica.id);
    expect(a.unidades(), hasLength(2));
    a.cerrar();
    b.cerrar();
  });

  test('duplicados: grupos, copias, filtros e informe', () async {
    final c = await Catalogo.abrir(p.join(trabajo.path, 'Dup.tteca'));
    final u1 = await c.anadirUnidad(datos.path, nombre: 'USB');
    final u2 = await c.anadirUnidad(datos.path, nombre: 'Copia');
    final r = await c.duplicados();
    expect(r.encontrados, 4);
    expect(r.copiasDeMas, 4);
    expect(r.ahorroTotal, 3000 + 1500 + 8000 + 4);
    final mario = r.grupos.first; // el que más espacio libera
    expect(mario.nombre, 'Super Mario 64 (Europe).z64');
    expect(mario.tipo, TipoDuplicado.nombreYTamano);
    expect(mario.copias.map((x) => x.nombreUnidad), unorderedEquals(['USB', 'Copia']));
    final copia = mario.copias.first;
    expect(copia.rutaEnUnidad, r'\Juegos\Super Mario 64 (Europe).z64');
    expect(copia.ubicacion, r'\Juegos');
    expect(c.entrada(copia.padre!).nombre, 'Juegos');
    final leeme = r.grupos.firstWhere((g) => g.nombre == 'léeme.txt');
    expect(leeme.copias.first.padre, isNull);
    expect(leeme.copias.first.ubicacion, r'\');
    // Tamaño mínimo, unidades y límite.
    expect((await c.duplicados(tamanoMin: 2000)).grupos, hasLength(2));
    expect((await c.duplicados(unidades: [u1])).grupos, isEmpty);
    final dos = await c.duplicados(unidades: [u1, u2], limite: 1);
    expect(dos.encontrados, 4);
    expect(dos.grupos.single.ahorro, 8000);
    // Carpetas duplicadas: «Música» y «Queen» (2 archivos) en las dos unidades.
    final carpetas = await c.duplicados(que: Catalogo.dupCarpetas);
    expect(carpetas.grupos.every((g) => g.tipo == TipoDuplicado.carpeta), isTrue);
    expect(carpetas.grupos, isNotEmpty);
    expect(carpetas.grupos.first.copias, hasLength(2));
    await expectLater(c.duplicados(que: 0), throwsA(isA<ErrorNucleo>()));
    // Informe.
    for (final f in ['xlsx', 'csv', 'html', 'txt']) {
      final destino = p.join(trabajo.path, 'Duplicados.$f');
      await c.informeDuplicados(f, destino, unidades: [u1, u2]);
      expect(File(destino).lengthSync(), greaterThan(0));
    }
    final txt = File(p.join(trabajo.path, 'Duplicados.txt')).readAsStringSync();
    expect(txt, contains('Informe de duplicados'));
    expect(txt, contains('Unidades: USB, Copia'));
    c.cerrar();
  });

  test('añadir solo algunas carpetas y actualizar solo esas', () async {
    final c = await Catalogo.abrir(p.join(trabajo.path, 'Solo.tteca'));
    final plan = await c.planLectura(datos.path, solo: ['Música']);
    expect(plan.soloCarpetas, ['Música']);
    final id = await c.anadirUnidad(datos.path, nombre: 'Solo música', solo: ['Música']);
    final u = c.unidades().firstWhere((u) => u.id == id);
    expect(u.soloCarpetas, ['Música']);
    expect(u.archivos, 2);
    File(p.join(datos.path, 'Juegos', 'otro.z64')).writeAsBytesSync([1]);
    File(p.join(datos.path, 'Música', 'nueva.mp3')).writeAsBytesSync([1]);
    await c.actualizarUnidad(datos.path, id);
    expect(c.unidades().firstWhere((u) => u.id == id).archivos, 3);
    c.cerrar();
  });

  test('extensiones: .tteca comprimido y .ttecadb; los de antes se abren por su contenido', () async {
    expect(conExtensionCatalogo('/x/Mi catálogo'), '/x/Mi catálogo.tteca');
    expect(conExtensionCatalogo('/x/Mi catálogo', comprimido: false), '/x/Mi catálogo.ttecadb');
    expect(conExtensionCatalogo('/x/viejo.TTCZ'), '/x/viejo.TTCZ');
    expect(guardaComprimido('a.tteca') && guardaComprimido('a.ttecaz') && guardaComprimido('a.ttcz'), isTrue);
    expect(guardaComprimido('a.ttecadb') || guardaComprimido('a.ttc'), isFalse);
    // Un .tteca de antes (sin comprimir) se reconoce por su contenido y se sigue abriendo.
    final viejo = p.join(trabajo.path, 'Viejo.tteca');
    final c0 = await Catalogo.abrir(p.join(trabajo.path, 'Base.ttecadb'));
    c0.crearGrupo('De antes');
    await c0.guardar();
    expect(esCatalogoComprimido(c0.ruta), isFalse);
    File(c0.ruta).copySync(viejo);
    c0.cerrar();
    expect(esCatalogoComprimido(viejo), isFalse);
    final c = await Catalogo.abrir(viejo);
    expect(c.comprimido, isFalse);
    expect(c.grupos().single.nombre, 'De antes');
    // Al guardarlo pasa al formato principal (comprimido).
    await c.guardar();
    expect(c.comprimido, isTrue);
    expect(esCatalogoComprimido(viejo), isTrue);
    c.cerrar();
    final c2 = await Catalogo.abrir(viejo);
    expect(c2.grupos().single.nombre, 'De antes');
    c2.cerrar();
  });

  test('copias de seguridad al guardar: se guardan las 3 últimas versiones', () async {
    Catalogo.copiasDeSeguridad = 3;
    final ruta = p.join(trabajo.path, 'ConCopias.tteca');
    final c = await Catalogo.abrir(ruta);
    for (var i = 0; i < 5; i++) {
      c.crearGrupo('Grupo $i');
      await c.guardar();
      await Future<void>.delayed(const Duration(milliseconds: 1100)); // nombres con segundos distintos
    }
    c.cerrar();
    final copias = Directory(Catalogo.carpetaCopias(ruta)).listSync().whereType<File>().toList();
    expect(copias.length, 3);
    // La copia más reciente es la versión anterior a la última: 4 grupos.
    copias.sort((a, b) => b.path.compareTo(a.path));
    final anterior = await Catalogo.abrir(copias.first.path);
    expect(anterior.grupos().length, 4);
    anterior.cerrar();
    final actual = await Catalogo.abrir(ruta);
    expect(actual.grupos().length, 5);
    actual.cerrar();
  });

  test('añadir archivos sueltos (no solo carpetas)', () async {
    final c = await Catalogo.abrir(p.join(trabajo.path, 'Sueltos.tteca'));
    final id = await c.anadirUnidad(datos.path, solo: ['Música/Queen/01 Bohemian Rhapsody.flac', 'léeme.txt']);
    final u = c.unidades().firstWhere((u) => u.id == id);
    expect(u.archivos, 2);
    final raiz = c.contenido(id, null).map((e) => e.nombre).toList();
    expect(raiz, containsAll(['Música', 'léeme.txt']));
    expect(raiz, isNot(contains('Juegos')));
    c.cerrar();
  });

  test('no permite dos tareas a la vez en el mismo catálogo', () async {
    final c = await Catalogo.abrir(p.join(trabajo.path, 'Ocupado.tteca'));
    final f = c.anadirUnidad(datos.path);
    expect(c.ocupado, isTrue);
    expect(() => c.estadisticas(), throwsA(isA<ErrorNucleo>()));
    await f;
    expect(c.estadisticas().unidades, 1);
    c.cerrar();
  });

  test('importar un .cba que no es de CD Bank da un error en castellano', () async {
    final c = await Catalogo.abrir(p.join(trabajo.path, 'Imp.tteca'));
    final falso = File(p.join(trabajo.path, 'falso.cba'))..writeAsStringSync('no soy un catálogo');
    await expectLater(c.importarCdBank(falso.path), throwsA(isA<ErrorNucleo>()));
    c.cerrar();
  });
}
