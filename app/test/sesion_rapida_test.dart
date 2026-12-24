// Sesión rápida (acciones rápidas, 1.1): consultar catálogos sin guardar nada y sin dejar rastro.
// Necesita la biblioteca compilada:
//   TOTALTECA_LIB=../build/libtotalteca.so flutter test test/sesion_rapida_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/nucleo/catalogo.dart';
import 'package:totalteca/pantallas/rapida.dart';

void main() {
  late Directory trabajo, datos;

  setUp(() {
    trabajo = Directory.systemTemp.createTempSync('tt_rapida_');
    datos = Directory.systemTemp.createTempSync('tt_rapida_datos_');
    File(p.join(datos.path, 'a.txt')).writeAsStringSync('hola');
    Directory(p.join(datos.path, 'Fotos')).createSync();
    File(p.join(datos.path, 'Fotos', 'b.jpg')).writeAsStringSync('foto');
  });
  tearDown(() {
    trabajo.deleteSync(recursive: true);
    datos.deleteSync(recursive: true);
  });

  /// «Uno.tteca» con el grupo «Discos» (y dentro «Viejos» con «Disco A») y la unidad suelta «Suelta».
  Future<String> catalogoDePrueba() async {
    final ruta = p.join(trabajo.path, 'Uno.tteca');
    final c = await Catalogo.abrir(ruta);
    final g = c.crearGrupo('Discos');
    final v = c.crearGrupo('Viejos', padre: g);
    await c.anadirUnidad(datos.path, nombre: 'Disco A', grupo: v);
    await c.anadirUnidad(datos.path, nombre: 'Suelta');
    await c.guardar();
    c.cerrar();
    return ruta;
  }

  testWidgets('consultar catálogos: cada uno como un catálogo aparte, sin rastro y sin tocar el archivo', (
    tester,
  ) async {
    final e = EstadoApp(Ajustes.enMemoria());
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (c) {
              ctx = c;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    final ruta = (await tester.runAsync(catalogoDePrueba))!;
    final bytes = File(ruta).readAsBytesSync();
    final fecha = File(ruta).lastModifiedSync();

    // Un catálogo normal abierto al lado y la sesión rápida (con lo leído al momento) delante.
    await tester.runAsync(() => e.abrir(p.join(trabajo.path, 'Mio.tteca')));
    e.ajustes.recientes.clear();
    e.ajustes.abiertos.clear();
    await tester.runAsync(() => e.abrirRapida());

    await tester.runAsync(() => consultarCatalogos(ctx, e, [ruta]));
    await tester.runAsync(() => consultarCatalogos(ctx, e, [ruta]));
    await tester.pump();
    // Orden del árbol: sesión rápida, las dos consultas («Uno» y «Uno (2)») y el catálogo normal.
    expect([for (final s in e.sesiones) s.catalogo!.nombre], [EstadoApp.nombreRapida, 'Uno', 'Uno (2)', 'Mio']);
    expect([for (final s in e.sesiones) s.esConsulta], [false, true, true, false]);
    expect(e.sesionRapida!.catalogo!.nombre, EstadoApp.nombreRapida);
    final s = e.sesiones[2];
    expect(identical(e.sesion, s), isTrue);
    expect(s.rapida, isTrue);
    expect(s.catalogo!.consultaDe, ruta);
    // Igual que el original: sus grupos y unidades en la raíz.
    final discos = s.grupos.singleWhere((g) => g.padre == null);
    expect(discos.nombre, 'Discos');
    final viejos = s.gruposHijos(discos.id).single;
    expect(s.unidadesDeGrupo(viejos.id).single.nombre, 'Disco A');
    expect(s.unidadesSinGrupo().single.nombre, 'Suelta');
    // Lo cargado no se «deshace».
    expect(s.catalogo!.historial.deshacer, isEmpty);

    // Sin rastro: ni recientes, ni abiertos, ni «cambios sin guardar»; el archivo no cambia.
    expect(e.ajustes.recientes, isEmpty);
    expect(e.ajustes.abiertos, isEmpty);
    expect(e.conCambios.where((x) => x.rapida), isEmpty);
    expect(File(ruta).readAsBytesSync(), bytes);
    expect(File(ruta).lastModifiedSync(), fecha);
    expect(() => s.catalogo!.guardar(), throwsA(anything));
    expect(File(p.join(Directory.systemTemp.path, 'TotalTeca', 'Uno (2).tteca')).existsSync(), isFalse);
    expect(p.basename(s.catalogo!.rutaTrabajo), startsWith(Catalogo.prefijoRapida));

    // Pasar: sin marcas, todo; con marcas, solo lo marcado (sin repetir lo que va dentro).
    var q = queSePasa(s);
    expect(q.todo, isTrue);
    expect([for (final g in q.grupos) g.nombre], ['Discos']);
    expect([for (final u in q.unidades) u.nombre], ['Suelta']);
    s.marcados.addAll({'g${discos.id}', 'g${viejos.id}', 'u${s.unidadesDeGrupo(viejos.id).single.id}'});
    q = queSePasa(s);
    expect(q.todo, isFalse);
    expect([for (final g in q.grupos) g.nombre], ['Discos']);
    expect(q.unidades, isEmpty);
    expect(q.texto, '1 grupo');

    // Cerrar una consulta: sin preguntar, se borra su copia de trabajo; las demás siguen.
    final copia = s.catalogo!.rutaTrabajo;
    final otra = e.sesiones[1].catalogo!.rutaTrabajo;
    expect(File(copia).existsSync(), isTrue);
    expect(await tester.runAsync(() => puedeCerrarRapida(ctx, e, s)), isTrue);
    e.cerrar(cual: s);
    expect(File(copia).existsSync(), isFalse);
    expect(File(otra).existsSync(), isTrue);
    expect(e.sesionRapida, isNotNull);
    e.cerrarTodos();
    expect(File(otra).existsSync(), isFalse);
  });

  testWidgets('un .cba que no es de CD Bank da error y no deja nada abierto ni copias temporales', (tester) async {
    final e = EstadoApp(Ajustes.enMemoria());
    final falso = File(p.join(trabajo.path, 'falso.cba'))..writeAsStringSync('no soy un catálogo');
    final dir = Directory(p.join(Directory.systemTemp.path, 'TotalTeca'))..createSync(recursive: true);
    Set<String> rapidas() => {
      for (final f in dir.listSync())
        if (p.basename(f.path).startsWith(Catalogo.prefijoRapida)) f.path,
    };
    final antes = rapidas();
    Object? error;
    await tester.runAsync(() async {
      try {
        await consultarUno(e, falso.path);
      } catch (x) {
        error = x;
      }
    });
    expect(error, isNotNull);
    expect(e.sesiones, isEmpty);
    // Solo las nuevas: otras pruebas en paralelo crean y borran las suyas en la misma carpeta.
    expect(rapidas().difference(antes), isEmpty);
  });

  testWidgets('una lectura que no termina no deja en la sesión rápida el grupo creado para ella', (tester) async {
    // P605, APK 15: al cancelar la lectura de un pendrive quedaba «Pendrives y tarjetas» vacío.
    final e = EstadoApp(Ajustes.enMemoria());
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (c) {
              ctx = c;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    // Muchas carpetas, para que dé tiempo a cancelar la lectura mientras se hace.
    final mucho = Directory(p.join(trabajo.path, 'Pendrive'))..createSync();
    for (var i = 0; i < 400; i++) {
      final d = Directory(p.join(mucho.path, 'c$i'))..createSync();
      for (var j = 0; j < 10; j++) {
        File(p.join(d.path, 'f$j.txt')).writeAsStringSync('x');
      }
    }
    await tester.runAsync(() async {
      var acabada = false;
      final lectura = leerRutasEnRapida(ctx, e, [mucho.path]).whenComplete(() => acabada = true);
      while (!acabada) {
        Catalogo.cancelarLectura();
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      await lectura;
    });
    await tester.pump();
    expect(find.text('Lectura cancelada. El catálogo no ha cambiado.'), findsOneWidget);
    // La sesión rápida se abrió para esta lectura y se queda vacía: no queda en el árbol (A55, APK 17).
    expect(e.sesionRapida, isNull);
    expect(e.sesiones, isEmpty);
    // Si ya estaba abierta con algo, cancelar otra lectura la deja como estaba.
    await tester.runAsync(() async {
      await leerRutasEnRapida(ctx, e, [datos.path]);
      var acabada = false;
      final lectura = leerRutasEnRapida(ctx, e, [mucho.path]).whenComplete(() => acabada = true);
      while (!acabada) {
        Catalogo.cancelarLectura();
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      await lectura;
    });
    await tester.pump();
    final c = e.sesionRapida!.catalogo!;
    expect(c.unidades(), hasLength(1));
    expect(c.grupos(), hasLength(1));
    e.cerrarTodos();
  });

  test('al arrancar se borran las sesiones rápidas que quedaron atrás', () {
    final dir = Directory(p.join(Directory.systemTemp.path, 'TotalTeca'))..createSync(recursive: true);
    final vieja = File(p.join(dir.path, '${Catalogo.prefijoRapida}123$extTrabajo'))..writeAsStringSync('x');
    final otra = File(p.join(dir.path, 'otra-123$extTrabajo'))..writeAsStringSync('x');
    Catalogo.borrarRapidasViejas();
    expect(vieja.existsSync(), isFalse);
    expect(otra.existsSync(), isTrue);
    otra.deleteSync();
  });
}
