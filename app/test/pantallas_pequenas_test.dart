// Revisión de que nada se salga de la pantalla: abre cada pantalla con ventanas pequeñas
// (800×600 y 1024×600) y muchos elementos, en castellano y en inglés, y falla si algo se desborda.
// En inglés, también falla si sale algún texto en castellano (sin traducir).
//   TOTALTECA_LIB=../build/libtotalteca.so flutter test test/pantallas_pequenas_test.dart
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/idioma/idioma.dart';
import 'package:totalteca/util/ayuda_raton.dart';
import 'package:totalteca/pantallas/rapida.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/pantallas/marcas.dart';
import 'package:totalteca/pantallas/menus.dart';
import 'package:totalteca/pantallas/propiedades.dart';
import 'package:totalteca/nucleo/modelos.dart';
import 'package:totalteca/util/conectadas.dart';

import 'fuentes_prueba.dart';
import 'palabras_partidas.dart';

const tamanos = [Size(800, 600), Size(1024, 600)];

/// Android (23/12/2026, revisión «nada fuera de pantalla» en el móvil y la tableta): móvil en vertical y en horizontal
/// (como el A55) y tableta en vertical y en horizontal (como la P605), con las pantallas táctiles.
const tamanosAndroid = [Size(411, 891), Size(891, 411), Size(800, 1280), Size(1280, 800)];

/// Trozos de los datos de prueba (nombres de unidades, carpetas…): no cuentan como textos sin traducir.
const _datosDePrueba = [
  'Beyoncé', // ejemplo de búsqueda sin tildes en inglés
  'nombre largo',
  'Disco de copia',
  'Etiqueta de prueba',
  'Catálogo de prueba',
  'Otro catálogo',
  'Catálogo ',
  'Unidad con un nombre',
  'Usuarios',
  'archivo de prueba',
  'Una canción',
  'Álbum',
  'Artista',
  'número',
];

final _palabrasCastellano = RegExp(
  r'[áéíóúñ¿¡]|\b(de|del|la|las|los|el|en|con|para|que|una|sin|por|y|o|al|se|su|sus|lo|es|está|hay|no hay|resultados?|grupos?|unidad|unidades|archivos?|carpetas?|copias|canales|meses|hoy|hace|unos|todos|buscar|guardar|cerrar|abrir|aceptar|cancelar|ahora)\b',
  // Solo en minúsculas: «Ctrl+Y», «Ctrl+O» no son palabras en castellano.
);

/// Textos de la pantalla que parecen estar en castellano (con el programa en inglés).
List<String> textosEnCastellano(WidgetTester tester) {
  final r = <String>{};
  void mirar(String? t) {
    if (t == null || t.trim().isEmpty) return;
    for (final linea in t.split('\n')) {
      if (_datosDePrueba.any(linea.contains)) continue;
      if (_palabrasCastellano.hasMatch(linea)) r.add(linea);
    }
  }

  for (final w in tester.allWidgets) {
    if (w is Text) mirar(w.data ?? w.textSpan?.toPlainText());
    if (w is RichText) mirar(w.text.toPlainText());
    if (w is Tooltip) mirar(w.message);
    if (w is AyudaRaton) mirar(w.mensajeDe?.call() ?? w.mensaje);
    if (w is TextField) {
      mirar(w.decoration?.hintText);
      mirar(w.decoration?.labelText);
    }
  }
  return [...r, for (final t in textosSinTraducir) 'sin traducir: $t'];
}

List<UnidadConectada> conectadasDePrueba() => [
  for (var i = 0; i < 14; i++)
    UnidadConectada(
      '${String.fromCharCode(68 + i)}:\\',
      Volumen.desdeJson({
        'root': '${String.fromCharCode(68 + i)}:\\',
        'label': 'Unidad con un nombre bastante largo número $i',
        'serial': 'ABCD-${1000 + i}',
        'filesystem': 'NTFS',
        'media_type': i % 4,
        'capacity': 64000000000,
        'free': 1000000000 * (i + 1),
        'external': i.isOdd,
      }),
      null,
    ),
];

void main() {
  late Directory trabajo, datos;
  late String catalogo;
  final errores = <String>[], problemas = <String>[];
  FlutterExceptionHandler? anterior;

  setUpAll(() async {
    // Fuentes reales (las de prueba tienen todas las letras igual de anchas y exageran).
    await cargarFuentesReales();
    trabajo = Directory.systemTemp.createTempSync('tt_pantallas_');
    datos = Directory.systemTemp.createTempSync('tt_pantallas_datos_');
    for (var i = 0; i < 30; i++) {
      final d = Directory(p.join(datos.path, 'Carpeta con un nombre largo $i'))..createSync();
      File(p.join(d.path, 'archivo de prueba con nombre largo $i.txt')).writeAsStringSync('x' * (i + 1));
    }
    catalogo = p.join(trabajo.path, 'Catálogo de prueba con un nombre bastante largo.tteca');
    final e = EstadoApp(Ajustes.enMemoria());
    await e.abrir(catalogo);
    final c = e.catalogo!;
    final grupos = [for (var i = 0; i < 12; i++) c.crearGrupo('Grupo con nombre largo $i')];
    for (var i = 0; i < 25; i++) {
      await c.anadirUnidad(datos.path, nombre: 'Disco de copia de seguridad número $i', grupo: grupos[i % 12]);
    }
    for (var i = 0; i < 30; i++) {
      c.crearEtiqueta('Etiqueta de prueba $i', color: coloresEtiqueta[i % coloresEtiqueta.length]);
    }
    await c.guardar();
    e.cerrarTodos();
    for (var i = 1; i < 5; i++) {
      File(catalogo).copySync(p.join(trabajo.path, 'Otro catálogo también con nombre largo $i.tteca'));
    }
  });
  tearDownAll(() {
    trabajo.deleteSync(recursive: true);
    datos.deleteSync(recursive: true);
  });

  Future<EstadoApp> montar(
    WidgetTester tester,
    Size tam, {
    double escala = 1.0,
    Idioma idioma = Idioma.es,
    TargetPlatform plataforma = TargetPlatform.windows,
  }) async {
    idiomaActual = idioma;
    textosSinTraducir.clear();
    addTearDown(() => idiomaActual = Idioma.es);
    // Como en Windows (en las pruebas, por defecto, Flutter se comporta como en Android).
    debugDefaultTargetPlatformOverride = plataforma;
    tester.view.physicalSize = tam;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    errores.clear();
    problemas.clear();
    anterior = FlutterError.onError;
    FlutterError.onError = (d) => errores.add(d.toString().split('\n').take(40).join('\n'));
    final a = Ajustes.enMemoria()
      ..abrirUltimos = false
      ..idioma = idioma
      ..escalaTexto = escala
      ..recientes = [for (var i = 0; i < 40; i++) 'C:\\Usuarios\\Alguien\\Documentos\\Catálogos\\Catálogo $i.tteca'];
    final e = EstadoApp(a);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    e.conectadas.lista = conectadasDePrueba();
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    e.conectadas.notifyListeners();
    await tester.pump();
    return e;
  }

  Future<void> revisar(WidgetTester tester, String donde) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    if (const bool.fromEnvironment('CAPTURAS') && tester.view.physicalSize.width == 800) {
      await expectLater(
        find.byType(TotalTecaApp),
        matchesGoldenFile(
          'capturas/${donde.replaceAll(' ', '_')}_${MediaQuery.textScalerOf(tester.element(find.byType(Scaffold).first)).scale(10).round()}.png',
        ),
      );
    }
    for (final x in errores) {
      problemas.add('[$donde] $x');
    }
    // Ningún texto partido a media palabra (APK 36: «Consult / a rápida», el aviso de unidad letra a letra).
    for (final x in palabrasPartidas(tester)) {
      problemas.add('[$donde] partido: $x');
    }
    errores.clear();
    if (enIngles) {
      for (final t in textosEnCastellano(tester)) {
        problemas.add('[$donde] en castellano: «$t»');
      }
      textosSinTraducir.clear();
    }
  }

  Future<void> terminar(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    FlutterError.onError = anterior;
    debugDefaultTargetPlatformOverride = null;
    if (problemas.isNotEmpty) debugPrint(problemas.join('\n---\n'));
    expect(problemas, isEmpty);
  }

  for (final (idioma, tam, plataforma) in [
    for (final i in Idioma.values)
      for (final t in tamanos) (i, t, TargetPlatform.windows),
    for (final t in tamanosAndroid) (Idioma.es, t, TargetPlatform.android),
  ]) {
    {
      for (final escala in [1.0, 1.3]) {
        final nombre =
            '${tam.width.toInt()}×${tam.height.toInt()} texto $escala ${idioma.name}'
            '${plataforma == TargetPlatform.android ? ' Android' : ''}';
        testWidgets('Inicio sin catálogo, $nombre', (tester) async {
          final e = await montar(tester, tam, escala: escala, idioma: idioma, plataforma: plataforma);
          await revisar(tester, 'Inicio');
          e.cerrarTodos();
          await terminar(tester);
        });

        testWidgets('módulos con catálogo, $nombre', (tester) async {
          final e = await montar(tester, tam, escala: escala, idioma: idioma, plataforma: plataforma);
          await tester.runAsync(() => e.abrir(catalogo));
          await revisar(tester, 'Catálogo');
          e.verInicio();
          await revisar(tester, 'Inicio con catálogo');
          for (final m in Modulo.values) {
            e.cambiarModulo(m);
            await tester.pump();
            for (var i = 0; i < 20 && (i < 2 || e.tarea != null); i++) {
              await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
              await tester.pump();
            }
            await revisar(tester, m.name);
          }
          e.cerrarTodos();
          await terminar(tester);
        });

        testWidgets('sesión rápida, $nombre', (tester) async {
          final e = await montar(tester, tam, escala: escala, idioma: idioma, plataforma: plataforma);
          BuildContext ctx() => tester.element(find.byType(Scaffold).first);
          await tester.runAsync(() => consultarCatalogos(ctx(), e, [catalogo]));
          await revisar(tester, 'Consulta');
          await tester.runAsync(() => e.abrirRapida());
          e.avisarRapida(tr('La sesión rápida no se guarda. Para conservar algo, usa «Pasar a un catálogo…».'));
          await revisar(tester, 'Sesión rápida con aviso');
          for (final m in Modulo.values) {
            e.cambiarModulo(m);
            await tester.pump();
            for (var i = 0; i < 20 && (i < 2 || e.tarea != null); i++) {
              await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
              await tester.pump();
            }
            await revisar(tester, 'rápida ${m.name}');
          }
          e.verCatalogo();
          e.verInicio();
          await revisar(tester, 'Inicio con sesión rápida');
          e.verCatalogo();
          await tester.pump();
          // Las ventanas de las acciones rápidas.
          for (final (donde, abrir) in <(String, void Function())>[
            ('Consulta rápida', () => consultaRapida(ctx(), e)),
            ('Leer unidades', () => leerVariasRapido(ctx(), e, discos: false)),
            ('Pasar a un catálogo', () => pasarACatalogo(ctx(), e)),
            ('Cerrar sesión rápida', () => cerrarRapida(ctx(), e)),
          ]) {
            abrir();
            await revisar(tester, donde);
            Navigator.of(ctx()).pop();
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 400));
          }
          e.cerrarTodos();
          await terminar(tester);
        });

        testWidgets('casos con muchos elementos, $nombre', (tester) async {
          final e = await montar(tester, tam, escala: escala, idioma: idioma, plataforma: plataforma);
          final otros = trabajo.listSync().whereType<File>().map((f) => f.path).where((x) => x != catalogo).toList();
          for (final r in [...otros, catalogo]) {
            await tester.runAsync(() => e.abrir(r));
          }
          // Todo desplegado y una unidad elegida (lista de su contenido y ficha).
          for (final s in e.sesiones) {
            s.desplegados.addAll(['r', for (final g in s.grupos) s.rutaGrupo(g.id)]);
          }
          final u = e.unidades.first;
          e.seleccionar(NodoUnidad(u.id));
          await revisar(tester, 'árbol desplegado');
          // Muchos avisos de unidades conectadas a la vez.
          e.conectadas.alCambiar!(e.conectadas.lista, {});
          await revisar(tester, 'avisos de unidades');
          e.verInicio();
          await revisar(tester, 'Inicio con varios catálogos y avisos');
          e.conectadas.alCambiar!(const [], {for (final x in e.conectadas.lista) x.raiz});
          // Resultados de búsqueda.
          e.cambiarModulo(Modulo.buscar);
          e.resultados = await tester.runAsync(() => e.catalogo!.buscar('archivo'));
          await revisar(tester, 'resultados de búsqueda');
          // Resultados de duplicados.
          e.cambiarModulo(Modulo.duplicados);
          await tester.pump();
          await tester.tap(find.text(tr('Buscar duplicados')).last);
          for (var i = 0; i < 10 && e.tarea != null; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
            await tester.pump();
          }
          await revisar(tester, 'resultados de duplicados');
          // Cuadros de diálogo con muchos datos.
          e.cambiarModulo(Modulo.catalogo);
          await tester.pump();
          final ctx = tester.element(find.byType(Scaffold).first);
          // Un archivo de audio con carátula (MusicBrainz): carátula fija a la izquierda y datos a la derecha.
          final carpeta = e.catalogo!.contenido(u.id, null).first;
          final cancion = e.catalogo!.contenido(u.id, carpeta.id).first;
          e.catalogo!.ponerMultimedia(
            cancion.id,
            'ti=Una canción con un título bastante largo\nar=Artista\nal=Álbum\ny=1999\n'
            'g=Rock\nv=H.264\na=AAC\nw=1920\nh=1080\nch=2\nhz=44100\nbr=192\nmb=00000000-0000-0000-0000-000000000000',
          );
          final cancionLeida = e.catalogo!.contenido(u.id, carpeta.id).firstWhere((x) => x.id == cancion.id);
          for (final (nombre, abrir) in [
            ('Propiedades de unidad', () => mostrarPropiedadesNodo(ctx, e, NodoUnidad(u.id))),
            ('Propiedades de grupo', () => mostrarPropiedadesNodo(ctx, e, NodoGrupo(e.grupos.first.id))),
            ('Propiedades de audio con carátula', () => mostrarPropiedadesEntrada(ctx, e, cancionLeida)),
            ('Mover grupo', () => moverGrupo(ctx, e, e.grupos.last)),
            ('Mover unidad', () => moverUnidad(ctx, e, u)),
            ('Eliminar unidad', () => eliminarNodo(ctx, e, NodoUnidad(u.id))),
            ('Etiquetas', () => gestionarEtiquetas(ctx, e)),
          ]) {
            unawaited(abrir());
            for (var i = 0; i < 4; i++) {
              await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
              await tester.pump();
            }
            // En el móvil, Propiedades va a pantalla completa (Dialog.fullscreen).
            final ventana = find.byWidgetPredicate((w) => w is AlertDialog || w is Dialog).first;
            expect(ventana, findsOneWidget, reason: nombre);
            await revisar(tester, nombre);
            Navigator.of(tester.element(ventana)).pop();
            await tester.pumpAndSettle();
          }
          e.cerrarTodos();
          await terminar(tester);
        });
      }
    }
  }
}
