// Préstamos y ubicaciones, exportar/importar y «Comparar con lo catalogado». Necesita la
// biblioteca compilada:
//   TOTALTECA_LIB=../build/libtotalteca.so flutter test
import 'dart:io';

import 'por_icono.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/nucleo/ffi.dart' show ErrorNucleo;
import 'package:totalteca/nucleo/modelos.dart';
import 'package:totalteca/pantallas/comparar.dart';
import 'package:totalteca/pantallas/menus.dart';
import 'package:totalteca/pantallas/prestamos.dart';

void main() {
  late Directory trabajo, datos;

  setUp(() {
    trabajo = Directory.systemTemp.createTempSync('tt_pres_');
    datos = Directory.systemTemp.createTempSync('tt_pres_datos_');
    Directory(p.join(datos.path, 'Fotos')).createSync();
    File(p.join(datos.path, 'Fotos', 'playa.jpg')).writeAsBytesSync(List.filled(5000, 1));
    File(p.join(datos.path, 'notas.txt')).writeAsStringSync('hola');
  });
  tearDown(() {
    trabajo.deleteSync(recursive: true);
    datos.deleteSync(recursive: true);
  });

  Widget envolver(EstadoApp e, Widget Function() hijo) => MaterialApp(
    home: Scaffold(
      body: ListenableBuilder(listenable: e, builder: (_, _) => hijo()),
    ),
  );

  test('fechas: leer, mostrar y estado del préstamo', () {
    expect(leerFecha('7/1/2027'), '2027-01-07');
    expect(leerFecha('07-01-27'), '2027-01-07');
    expect(leerFecha('2027-01-07'), '2027-01-07');
    expect(leerFecha('31/02/2027'), isNull);
    expect(leerFecha('mañana'), isNull);
    expect(fechaCorta('2027-01-07'), '07/01/2027');
    final ayer = isoDe(DateTime.now().subtract(const Duration(days: 1)));
    final x = Prestamo.desdeJson({
      'id': 1,
      'unit_id': 1,
      'unit_name': 'Disco',
      'borrower_id': 1,
      'borrower_name': 'Ana',
      'lent_at': '2026-01-01',
      'due_at': ayer,
      'returned_at': null,
      'notes': '',
    });
    expect(estaVencido(x), isTrue);
    expect(estadoPrestamo(x), 'Vencido hace 1 día');
  });

  test('ubicaciones, personas, préstamos, exportar e importar', () async {
    final e = EstadoApp(Ajustes.enMemoria());
    await e.abrir(p.join(trabajo.path, 'Uno.tteca'));
    final c = e.catalogo!;
    final u = await c.anadirUnidad(datos.path, nombre: 'Disco A');
    e.recargar();
    final l = c.crearUbicacion('Estantería 2', descripcion: 'Salón');
    c.ponerUbicacion(u, l);
    e.recargar();
    expect(e.unidad(u)!.ubicacion, 'Estantería 2');
    expect(e.unidad(u)!.ubicacionId, l);
    expect(c.ubicaciones().single.unidades, 1);
    final ana = c.crearPersona('Ana', contacto: '600 000 000');
    final pr = c.prestar(u, ana, prestadoEl: '2026-01-10', dias: 10);
    expect(() => c.prestar(u, ana), throwsA(isA<ErrorNucleo>()));
    expect(c.prestamoActivo(u)!.devolverEl, '2026-01-20');
    expect(c.prestamos(ConsultaPrestamos.vencidos, aFecha: '2026-02-01'), hasLength(1));
    expect(c.prestamos(ConsultaPrestamos.vencidos, aFecha: '2026-01-15'), isEmpty);
    expect(c.personas().single.activos, 1);
    expect(() => c.eliminarPersona(ana), throwsA(isA<ErrorNucleo>()));

    // Exportar y volver a importar en otro catálogo con la misma unidad.
    for (final f in ['xlsx', 'csv']) {
      await c.exportarPrestamos(f, p.join(trabajo.path, 'p.$f'));
      expect(File(p.join(trabajo.path, 'p.$f')).lengthSync(), greaterThan(100));
    }
    c.devolver(pr, el: '2026-01-18');
    expect(c.prestamoActivo(u), isNull);
    expect(c.prestamos(ConsultaPrestamos.todos).single.devueltoEl, '2026-01-18');

    await e.abrir(p.join(trabajo.path, 'Dos.tteca'));
    final d = e.catalogo!;
    expect(identical(c, d), isFalse);
    await d.anadirUnidad(datos.path, nombre: 'Disco A');
    final plan = await d.importarPrestamos(p.join(trabajo.path, 'p.xlsx'));
    d.cambiosSinGuardar = false;
    expect(plan.anadir, 3); // ubicación, persona y préstamo
    expect(plan.actualizar, 1); // la ubicación de «Disco A»
    expect(plan.acciones.map((a) => a.tipoLegible), containsAll(['Ubicación', 'Persona', 'Unidad', 'Préstamo']));
    expect(d.ubicaciones(), isEmpty); // la vista previa no cambia nada
    expect(d.cambiosSinGuardar, isFalse);
    final hecho = await d.importarPrestamos(p.join(trabajo.path, 'p.csv'), aplicar: true);
    expect(hecho.hayCambios, isTrue);
    expect(d.cambiosSinGuardar, isTrue);
    e.recargar();
    expect(e.unidades.single.ubicacion, 'Estantería 2');
    expect(d.prestamos(ConsultaPrestamos.activos).single.nombrePersona, 'Ana');
    expect((await d.importarPrestamos(p.join(trabajo.path, 'p.xlsx'))).hayCambios, isFalse);
    e.cerrarTodos();
  });

  test('comparar una unidad con lo catalogado', () async {
    final e = EstadoApp(Ajustes.enMemoria());
    await e.abrir(p.join(trabajo.path, 'Uno.tteca'));
    final c = e.catalogo!;
    final u = await c.anadirUnidad(datos.path, nombre: 'Disco A');
    c.cambiosSinGuardar = false;
    File(p.join(datos.path, 'nuevo.txt')).writeAsStringSync('nuevo');
    File(p.join(datos.path, 'Fotos', 'playa.jpg')).writeAsBytesSync(List.filled(6000, 1));
    File(p.join(datos.path, 'notas.txt')).deleteSync();
    final r = await c.comparar(datos.path, u);
    expect(r.nuevos.single.ruta, 'nuevo.txt');
    expect(r.eliminados.single.nombre, 'notas.txt');
    expect(r.cambiados.single.ruta, 'Fotos/playa.jpg');
    expect(r.cambiados.single.cambiaTamano, isTrue);
    expect(r.cambiados.single.tamanoAntes, 5000);
    expect(r.cambiados.single.carpeta, r'\Fotos');
    expect(r.iguales, 1); // la carpeta Fotos
    expect(r.igualesLista.single.ruta, 'Fotos');
    expect(r.sinCambios, isFalse);
    expect(c.cambiosSinGuardar, isFalse); // comparar no cambia el catálogo
    await c.actualizarUnidad(datos.path, u);
    expect((await c.comparar(datos.path, u)).sinCambios, isTrue);
    e.cerrarTodos();
  });

  testWidgets('pantalla de comparación: pestañas y botón Actualizar', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final e = EstadoApp(Ajustes.enMemoria());
    late Comparacion r;
    await tester.runAsync(() async {
      await e.abrir(p.join(trabajo.path, 'Uno.tteca'));
      final u = await e.catalogo!.anadirUnidad(datos.path, nombre: 'Disco A');
      File(p.join(datos.path, 'nuevo.txt')).writeAsStringSync('nuevo');
      File(p.join(datos.path, 'notas.txt')).deleteSync();
      r = await e.catalogo!.comparar(datos.path, u);
    });
    bool? actualizar;
    await tester.pumpWidget(
      envolver(
        e,
        () => Builder(
          builder: (context) => TextButton(
            onPressed: () async => actualizar = await showDialog<bool>(
              context: context,
              builder: (_) => DialogoComparacion(estado: e, comparacion: r),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(find.textContaining('comparada con lo catalogado'), findsOneWidget);
    expect(find.text('Nuevos (1)'), findsOneWidget);
    expect(find.text('Ya no están (1)'), findsOneWidget);
    expect(find.text('nuevo.txt'), findsOneWidget);
    expect(find.text('notas.txt'), findsOneWidget);
    // Pestañas: «Todas» enseña todo (también lo igual); «Ya no están» solo lo eliminado; «Cambiados» (0) está en gris
    // y no se elige; «Iguales» tiene su lista.
    expect(find.textContaining('Todas ('), findsOneWidget);
    if (const bool.fromEnvironment('CAPTURAS')) {
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('capturas/comparar.png'));
    }
    expect(find.text('Fotos'), findsWidgets);
    await tester.tap(find.text('Ya no están (1)'));
    await tester.pump();
    expect(find.text('nuevo.txt'), findsNothing);
    expect(find.text('notas.txt'), findsOneWidget);
    await tester.tap(find.text('Cambiados (0)'));
    await tester.pump();
    expect(find.text('notas.txt'), findsOneWidget);
    await tester.tap(find.textContaining('Iguales ('));
    await tester.pump();
    expect(find.text('notas.txt'), findsNothing);
    expect(find.text('Fotos'), findsWidgets);
    expect(find.text('Igual'), findsWidgets);
    await tester.tap(find.text('Actualizar la unidad…'));
    await tester.pumpAndSettle();
    expect(actualizar, isTrue);
    await tester.runAsync(() async => e.cerrarTodos());
  });

  testWidgets('pantalla Préstamos y ubicaciones: pestañas, vencidos y borrar con confirmación', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final e = EstadoApp(Ajustes.enMemoria());
    await tester.runAsync(() async {
      await e.abrir(p.join(trabajo.path, 'Uno.tteca'));
      final c = e.catalogo!;
      final u = await c.anadirUnidad(datos.path, nombre: 'Disco A');
      final u2 = await c.anadirUnidad(datos.path, nombre: 'Disco B');
      c.ponerUbicacion(u2, c.crearUbicacion('Caja azul'));
      final ana = c.crearPersona('Ana');
      c.prestar(u, ana, prestadoEl: '2026-01-01', dias: 5); // vencido
    });
    e.recargar();
    e.verPrestamos(pestana: 1);
    expect(e.modulo, Modulo.prestamos);
    await tester.pumpWidget(envolver(e, () => VistaPrestamos(estado: e)));
    await tester.pumpAndSettle();
    expect(find.text('Disco A'), findsOneWidget);
    expect(find.textContaining('Vencido hace'), findsOneWidget);
    expect(porIcono(Icons.warning_amber_rounded), findsOneWidget);
    expect(find.text('1'), findsOneWidget); // insignia de vencidos en la pestaña

    // Ubicaciones: la que hay, con su unidad.
    await tester.tap(find.text('Ubicaciones (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Caja azul'));
    await tester.pump(const Duration(milliseconds: 400)); // la fila también tiene doble clic
    await tester.pumpAndSettle();
    expect(find.textContaining('En «Caja azul»: 1 unidad'), findsOneWidget);
    // Eliminar pide confirmación; al cancelar no pasa nada.
    await tester.tap(find.text('Eliminar…'));
    await tester.pumpAndSettle();
    expect(find.text('Eliminar la ubicación'), findsOneWidget);
    expect(find.textContaining('se quedará sin ubicación'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(e.catalogo!.ubicaciones(), hasLength(1));
    await tester.tap(find.text('Eliminar…'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
    await tester.pumpAndSettle();
    expect(e.catalogo!.ubicaciones(), isEmpty);
    expect(e.unidades.where((u) => u.ubicacion.isNotEmpty), isEmpty);

    // Personas.
    await tester.tap(find.text('Personas (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Ana'), findsOneWidget);
    await tester.runAsync(() async => e.cerrarTodos());
  });

  testWidgets('botón derecho de una unidad: Prestar, Devolver y Ubicación', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final e = EstadoApp(Ajustes.enMemoria());
    late int u;
    await tester.runAsync(() async {
      await e.abrir(p.join(trabajo.path, 'Uno.tteca'));
      u = await e.catalogo!.anadirUnidad(datos.path, nombre: 'Disco A');
      e.catalogo!.crearUbicacion('Caja azul');
    });
    e.recargar();
    await tester.pumpWidget(
      envolver(
        e,
        () => Builder(
          builder: (context) => TextButton(
            onPressed: () => menuNodo(context, e, NodoUnidad(u), const Offset(20, 20)),
            child: const Text('menú'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('menú'));
    await tester.pumpAndSettle();
    expect(find.text('Comparar con lo catalogado…'), findsOneWidget);
    expect(find.text('Prestar…'), findsOneWidget);
    await tester.tap(find.text('Ubicación ▸'));
    await tester.pumpAndSettle();
    expect(find.text('Nueva ubicación…'), findsOneWidget);
    await tester.tap(find.text('Caja azul'));
    await tester.pumpAndSettle();
    expect(e.unidad(u)!.ubicacion, 'Caja azul');

    // Prestada: el menú ofrece «Devolver» con el nombre de la persona.
    e.catalogo!.prestar(u, e.catalogo!.crearPersona('Luis'));
    e.recargar();
    await tester.tap(find.text('menú'));
    await tester.pumpAndSettle();
    expect(find.text('Prestar…'), findsNothing);
    expect(find.text('Devolver (prestada a Luis)…'), findsOneWidget);
    expect(find.text('Ubicación: Caja azul ▸'), findsOneWidget);
    await tester.tap(find.text('Devolver (prestada a Luis)…'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Devolver'));
    await tester.pumpAndSettle();
    expect(e.catalogo!.prestamoActivo(u), isNull);
    await tester.runAsync(() async => e.cerrarTodos());
  });
}
