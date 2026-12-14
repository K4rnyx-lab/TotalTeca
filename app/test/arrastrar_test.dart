// Ordenar y arrastrar en el árbol (bloque 2). Necesita la biblioteca compilada:
//   TOTALTECA_LIB=../build/libtotalteca.so flutter test
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/pantallas/arrastrar.dart';
import 'package:totalteca/util/orden_arbol.dart';

void main() {
  late Directory trabajo, datos;

  setUp(() {
    trabajo = Directory.systemTemp.createTempSync('tt_orden_');
    datos = Directory.systemTemp.createTempSync('tt_orden_datos_');
    File(p.join(datos.path, 'a.txt')).writeAsStringSync('hola');
  });
  tearDown(() {
    SesionCatalogo.orden = OrdenArbol.nombre;
    trabajo.deleteSync(recursive: true);
    datos.deleteSync(recursive: true);
  });

  test('orden del árbol: por nombre, manual y guardado en los ajustes', () async {
    final e = EstadoApp(Ajustes.enMemoria());
    await e.abrir(p.join(trabajo.path, 'Uno.tteca'));
    final c = e.catalogo!;
    final b = c.crearGrupo('Bravo'), a = c.crearGrupo('Alfa'), z = c.crearGrupo('Zulú');
    e.recargar();
    expect(e.gruposHijos(null).map((g) => g.nombre), ['Alfa', 'Bravo', 'Zulú']);
    // Manual: lo ordenado primero; si no hay orden, por nombre.
    e.cambiarOrdenArbol(OrdenArbol.manual);
    expect(e.ajustes.ordenArbol, OrdenArbol.manual);
    c.ordenar(grupos: true, ids: [z, b]);
    e.recargar();
    expect(e.gruposHijos(null).map((g) => g.nombre), ['Zulú', 'Bravo', 'Alfa']);
    expect(c.cambiosSinGuardar, isTrue);
    // Arrastrar «Alfa» por el borde de arriba de «Zulú»: va el primero, sin preguntar.
    final s = e.sesion;
    final alfa = Arrastre(s, NodoGrupo(a), null, 'Alfa');
    expect(zonaPermitida(alfa, s, NodoGrupo(z), null, Zona.antes), Zona.antes);
    // Por el centro: dentro del grupo.
    expect(zonaPermitida(alfa, s, NodoGrupo(z), null, Zona.dentro), Zona.dentro);
    // Un grupo no puede ir dentro de sí mismo ni de sus subgrupos.
    final sub = c.crearGrupo('Sub', padre: a);
    e.recargar();
    expect(zonaPermitida(alfa, s, NodoGrupo(sub), a, Zona.dentro), isNull);
    // Con el orden por nombre, el borde no ordena (va dentro).
    e.cambiarOrdenArbol(OrdenArbol.nombre);
    expect(zonaPermitida(alfa, s, NodoGrupo(z), null, Zona.antes), Zona.dentro);
    // Sin Mayús solo se ordena (también con el orden por nombre): bordes de filas del mismo nivel, nunca dentro.
    expect(zonaPermitida(alfa, s, NodoGrupo(z), null, Zona.antes, mover: false), Zona.antes);
    expect(zonaPermitida(alfa, s, NodoGrupo(z), null, Zona.despues, mover: false), Zona.despues);
    expect(zonaPermitida(alfa, s, NodoGrupo(z), null, Zona.dentro, mover: false), isNull);
    expect(zonaPermitida(alfa, s, NodoGrupo(sub), a, Zona.antes, mover: false), isNull);
    e.cerrarTodos();
  });

  test('unidades: por tamaño y arrastres permitidos entre grupos y catálogos', () async {
    final e = EstadoApp(Ajustes.enMemoria());
    await e.abrir(p.join(trabajo.path, 'Uno.tteca'));
    final c = e.catalogo!;
    final g = c.crearGrupo('Discos');
    final u = await c.anadirUnidad(datos.path, nombre: 'Uno', grupo: g);
    e.recargar();
    final s = e.sesion;
    final arr = Arrastre(s, NodoUnidad(u), g, 'Uno');
    // A su propio grupo, nada; a «Sin grupo» o a la raíz, mover.
    expect(zonaPermitida(arr, s, NodoGrupo(g), null, Zona.dentro), isNull);
    expect(zonaPermitida(arr, s, const NodoRaiz(), null, Zona.dentro), Zona.dentro);
    // A otro catálogo abierto: se puede soltar en su raíz (copiar o mover).
    await e.abrir(p.join(trabajo.path, 'Dos.tteca'));
    final otra = e.sesion;
    expect(zonaPermitida(arr, otra, const NodoRaiz(), null, Zona.dentro), Zona.dentro);
    // Sin Mayús, ni a otro grupo ni a otro catálogo.
    expect(zonaPermitida(arr, s, const NodoRaiz(), null, Zona.dentro, mover: false), isNull);
    expect(zonaPermitida(arr, otra, const NodoRaiz(), null, Zona.antes, mover: false), isNull);
    e.cerrarTodos();
  });

  test('catálogos: subir o bajar en el árbol; el candado se guarda', () async {
    final e = EstadoApp(Ajustes.enMemoria());
    await e.abrir(p.join(trabajo.path, 'Uno.tteca'));
    final uno = e.sesion;
    await e.abrir(p.join(trabajo.path, 'Dos.tteca'));
    final dos = e.sesion;
    final arr = Arrastre(dos, const NodoRaiz(), null, 'Dos');
    expect(zonaPermitida(arr, uno, const NodoRaiz(), null, Zona.dentro), Zona.antes);
    expect(zonaPermitida(arr, dos, const NodoRaiz(), null, Zona.antes), isNull);
    e.moverSesion(dos, uno, antes: true);
    expect(e.sesiones.map((s) => s.catalogo!.nombre), ['Dos', 'Uno']);
    expect(p.basename(e.ajustes.abiertos.first), 'Dos.tteca');
    expect(e.ajustes.arrastrar, isFalse);
    e.cambiarArrastrar(true);
    expect(e.ajustes.arrastrar, isTrue);
    e.cerrarTodos();
  });
}
