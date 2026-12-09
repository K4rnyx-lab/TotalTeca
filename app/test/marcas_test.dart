// Etiquetas propias, valoración con estrellas y notas de unidades. Necesita la biblioteca compilada:
//   TOTALTECA_LIB=../build/libtotalteca.so flutter test
import 'dart:io';

import 'por_icono.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/nucleo/catalogo.dart';
import 'package:totalteca/nucleo/ffi.dart';
import 'package:totalteca/pantallas/marcas.dart';
import 'package:totalteca/util/columnas.dart';

void main() {
  late Directory trabajo, datos;

  setUp(() {
    trabajo = Directory.systemTemp.createTempSync('tt_marcas_');
    datos = Directory.systemTemp.createTempSync('tt_marcas_datos_');
    Directory(p.join(datos.path, 'Fotos')).createSync();
    File(p.join(datos.path, 'Fotos', 'playa.jpg')).writeAsStringSync('x' * 300);
    File(p.join(datos.path, 'notas.txt')).writeAsStringSync('hola');
  });
  tearDown(() {
    trabajo.deleteSync(recursive: true);
    datos.deleteSync(recursive: true);
  });

  test('columnas «Valoración» y «Etiquetas» en «Del catálogo»', () {
    expect(columnaArchivos('valoracion')!.grupo, 'Del catálogo');
    expect(columnaArchivos('etiquetas')!.grupo, 'Del catálogo');
    expect(estrellasTexto(0), '');
    expect(estrellasTexto(3), '★★★');
  });

  test('etiquetas, estrellas y notas en el catálogo; buscar por ellas', () async {
    final c = await Catalogo.abrir(p.join(trabajo.path, 'Marcas.tteca'));
    addTearDown(c.cerrar);
    final u = await c.anadirUnidad(datos.path, nombre: 'USB');
    c.cambiosSinGuardar = false;
    final raiz = c.contenido(u, null);
    final fotos = raiz.firstWhere((x) => x.nombre == 'Fotos');
    final notas = raiz.firstWhere((x) => x.nombre == 'notas.txt');
    expect(notas.valoracion, 0);
    expect(notas.etiquetas, isEmpty);

    final fav = c.crearEtiqueta('Favoritos', color: 0xFFF59E0B);
    expect(c.cambiosSinGuardar, isTrue, reason: 'crear una etiqueta es un cambio sin guardar');
    expect(() => c.crearEtiqueta('FAVORITOS'), throwsA(isA<ErrorNucleo>()));
    final rev = c.crearEtiqueta('Revisar');
    expect([for (final t in c.etiquetas()) t.nombre], ['Favoritos', 'Revisar']);

    c.cambiosSinGuardar = false;
    c.marcarEtiqueta(fav, unidades: [u], entradas: [fotos.id, notas.id]);
    c.valorar(4, unidades: [u], entradas: [notas.id]);
    expect(c.cambiosSinGuardar, isTrue);
    expect(c.unidades().single.valoracion, 4);
    expect(c.unidades().single.etiquetas, [fav]);
    expect(c.entrada(notas.id).etiquetas, [fav]);
    expect(c.entrada(notas.id).valoracion, 4);
    expect(c.etiquetas().firstWhere((t) => t.id == fav).usos, 3);

    // Notas de la unidad.
    c.ponerNotas(u, 'Caja azul, estante 2');
    expect(c.unidades().single.notas, 'Caja azul, estante 2');

    // Buscar solo por etiqueta o por estrellas (sin texto).
    var r = await c.buscar('', etiquetas: [fav]);
    expect({for (final x in r) x.nombre}, {'Fotos', 'notas.txt'});
    r = await c.buscar('', valoracionMin: 3);
    expect([for (final x in r) x.nombre], ['notas.txt']);
    r = await c.buscar('', etiquetas: [fav, rev]);
    expect(r, isEmpty);

    // Quitar, cambiar y eliminar.
    c.marcarEtiqueta(fav, entradas: [fotos.id], poner: false);
    expect(c.entrada(fotos.id).etiquetas, isEmpty);
    c.cambiarEtiqueta(rev, 'Pendiente', 0xFF2563EB);
    expect(c.etiquetas().firstWhere((t) => t.id == rev).nombre, 'Pendiente');
    c.eliminarEtiqueta(fav);
    expect(c.unidades().single.etiquetas, isEmpty);
    expect(c.entrada(notas.id).etiquetas, isEmpty);
    expect(c.entrada(notas.id).valoracion, 4, reason: 'eliminar una etiqueta no toca las estrellas');
    expect(() => c.valorar(7, entradas: [notas.id]), throwsA(isA<ErrorNucleo>()));
  });

  test('copiar a otro catálogo lleva estrellas y etiquetas', () async {
    final a = await Catalogo.abrir(p.join(trabajo.path, 'A.tteca'));
    final b = await Catalogo.abrir(p.join(trabajo.path, 'B.tteca'));
    addTearDown(a.cerrar);
    addTearDown(b.cerrar);
    final u = await a.anadirUnidad(datos.path, nombre: 'USB');
    final t = a.crearEtiqueta('Copia de seguridad');
    final notas = a.contenido(u, null).firstWhere((x) => x.nombre == 'notas.txt');
    a.marcarEtiqueta(t, unidades: [u], entradas: [notas.id]);
    a.valorar(5, unidades: [u], entradas: [notas.id]);
    final nu = await a.copiarA(b, u);
    final tb = b.etiquetas().single;
    expect(tb.nombre, 'Copia de seguridad');
    final ub = b.unidades().single;
    expect(ub.id, nu);
    expect(ub.valoracion, 5);
    expect(ub.etiquetas, [tb.id]);
    final nb = b.contenido(nu, null).firstWhere((x) => x.nombre == 'notas.txt');
    expect(nb.valoracion, 5);
    expect(nb.etiquetas, [tb.id]);
  });

  test('en la ventana: varios marcados a la vez y la búsqueda se pone al día', () async {
    final e = EstadoApp(Ajustes.enMemoria());
    await e.abrir(p.join(trabajo.path, 'Ventana.tteca'));
    addTearDown(e.cerrarTodos);
    final c = e.catalogo!;
    final u = await c.anadirUnidad(datos.path, nombre: 'USB');
    e.recargar();
    final raiz = e.sesion.contenido(u, null);
    final fotos = raiz.firstWhere((x) => x.nombre == 'Fotos');
    final notas = raiz.firstWhere((x) => x.nombre == 'notas.txt');

    // Botón derecho sobre algo no marcado: solo eso.
    var o = objetivosDe(e, 'f${notas.id}');
    expect(o.entradas, [notas.id]);
    expect(o.unidades, isEmpty);
    // Sobre una de las filas marcadas: todas las marcadas (los grupos y el catálogo no cuentan).
    e.ponerMarcas(['u$u', 'c${fotos.id}', 'f${notas.id}', 'r'], true);
    o = objetivosDe(e, 'c${fotos.id}');
    expect(o.unidades, [u]);
    expect(o.entradas.toSet(), {fotos.id, notas.id});
    expect(o.total, 3);
    // En los resultados de búsqueda, siempre solo la fila.
    expect(objetivosDe(e, 'c${fotos.id}', conMarcados: false).total, 1);

    e.resultados = await c.buscar('notas');
    final t = c.crearEtiqueta('Revisar');
    c.marcarEtiqueta(t, unidades: o.unidades, entradas: o.entradas);
    c.valorar(2, unidades: o.unidades, entradas: o.entradas);
    refrescarMarcas(e);
    expect(e.sesion.etiquetas.single.nombre, 'Revisar');
    expect(e.unidad(u)!.valoracion, 2);
    expect(e.sesion.contenido(u, null).firstWhere((x) => x.nombre == 'notas.txt').etiquetas, [t]);
    // La búsqueda sigue ahí, con su ruta, y con las marcas nuevas.
    final r = e.resultados!.single;
    expect(r.valoracion, 2);
    expect(r.etiquetas, [t]);
    expect(r.ruta, isNotEmpty);
    expect(nombresEtiquetas(e.sesion, r.etiquetas), 'Revisar');
    expect(c.cambiosSinGuardar, isTrue);
  });

  testWidgets('estrellas: pulsar una pone esa valoración y pulsar la misma la quita', (tester) async {
    var valor = 3;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, set) => Estrellas(valor: valor, tamano: 20, alCambiar: (n) => set(() => valor = n)),
          ),
        ),
      ),
    );
    expect(porIcono(Icons.star), findsNWidgets(3));
    await tester.tap(find.byType(InkResponse).at(4));
    await tester.pump();
    expect(valor, 5);
    expect(porIcono(Icons.star), findsNWidgets(5));
    await tester.tap(find.byType(InkResponse).at(4));
    await tester.pump();
    expect(valor, 0);
    expect(porIcono(Icons.star), findsNothing);
  });
}
