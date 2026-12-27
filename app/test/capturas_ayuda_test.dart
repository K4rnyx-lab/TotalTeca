// Capturas de pantalla de la ayuda y del manual (assets/ayuda/capturas), con datos de ejemplo
// inventados (nunca catálogos reales). Solo se ejecuta si se pide:
//   TOTALTECA_LIB=../build/libtotalteca.so flutter test test/capturas_ayuda_test.dart \
//     --dart-define=CAPTURAS_AYUDA=true --update-goldens   (en inglés, añade --dart-define=CAPTURAS_EN=true)
// Las de Android (ayuda táctil y manual para Android) van en capturas/android: tableta apaisada y móvil en vertical.
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/idioma/idioma.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/nucleo/catalogo.dart';
import 'package:totalteca/nucleo/modelos.dart';
import 'package:totalteca/pantallas/acciones.dart';
import 'package:totalteca/pantallas/marcas.dart';
import 'package:totalteca/pantallas/propiedades.dart';
import 'package:totalteca/pantallas/rapida.dart';
import 'package:totalteca/pantallas/tutorial.dart';
import 'package:totalteca/util/conectadas.dart';

import 'datos_ejemplo.dart';
import 'fuentes_prueba.dart';

const activar = bool.fromEnvironment('CAPTURAS_AYUDA');

/// Con `--dart-define=CAPTURAS_EN=true`, las capturas en inglés (assets/ayuda/en/capturas), con datos en inglés.
const ingles = bool.fromEnvironment('CAPTURAS_EN');
const ej = Ejemplo(ingles);
const tam = Size(1100, 700);

void main() {
  late Directory trabajo, datos, otroVolumen;
  late String catalogo;

  setUpAll(() async {
    if (!activar) return;
    idiomaActual = ingles ? Idioma.en : Idioma.es;
    Catalogo.idioma = idiomaActual;
    await cargarFuentesReales();
    trabajo = Directory.systemTemp.createTempSync('tt_capturas_');
    // Rutas cortas y sin nombres raros, que se leen en las capturas.
    datos = Directory(ej.carpetaDatos);
    if (datos.existsSync()) datos.deleteSync(recursive: true);
    datos.createSync();
    otroVolumen = Directory('/dev/shm');
    for (final d in ej.discos.entries) {
      for (final a in d.value.entries) {
        // El disco nuevo, en otro volumen (si no, la ventana avisa de que el volumen ya está en el catálogo).
        final base = d.key == ej.nuevo ? otroVolumen.path : datos.path;
        final f = File(p.joinAll([base, d.key, ...a.key.split('/')]))..createSync(recursive: true);
        // (los archivos se crean vacíos y con el tamaño de ejemplo, sin ocupar disco)
        final r = f.openSync(mode: FileMode.write)..truncateSync((a.value * 1000000).round());
        r.closeSync();
      }
    }
    catalogo = p.join(trabajo.path, '${ej.misDiscos}.tteca');
    final e = EstadoApp(Ajustes.enMemoria());
    await e.abrir(catalogo);
    final c = e.catalogo!;
    final duros = c.crearGrupo(ej.discosDuros);
    final pen = c.crearGrupo(ej.pendrives);
    final dvd = c.crearGrupo(ej.cdDvd);
    final grupoDe = {ej.fotos: duros, ej.musica: pen, ej.copia: duros, ej.peliculas: dvd};
    final ids = <String, int>{};
    for (final d in ej.discos.keys.where((d) => d != ej.nuevo)) {
      ids[d] = await c.anadirUnidad(p.join(datos.path, d), nombre: d, grupo: grupoDe[d]);
    }
    final fam = c.crearEtiqueta(ej.familia, color: coloresEtiqueta[1]);
    c.crearEtiqueta(ej.trabajo, color: coloresEtiqueta[3]);
    c.marcarEtiqueta(fam, unidades: [ids[ej.fotos]!]);
    c.valorar(5, unidades: [ids[ej.fotos]!]);
    c.valorar(4, unidades: [ids[ej.musica]!]);
    c.ponerNotas(ids[ej.fotos]!, ej.notas);
    await c.guardar();
    e.cerrarTodos();
  });
  tearDownAll(() {
    if (!activar) return;
    trabajo.deleteSync(recursive: true);
    datos.deleteSync(recursive: true);
    Directory(p.join(otroVolumen.path, ej.nuevo)).deleteSync(recursive: true);
    idiomaActual = Idioma.es;
    Catalogo.idioma = Idioma.es;
  });

  /// Las unidades conectadas de ejemplo (en vez de las de este equipo). En Android, como las da Android: sin letra.
  void ponerConectadas(EstadoApp e) {
    e.conectadas.parar();
    if (defaultTargetPlatform == TargetPlatform.android) {
      e.conectadas.lista = [
        for (final (raiz, etiqueta, serie, sa, soporte, cap, libre) in [
          ('/storage/6132-6535', ingles ? 'SD card' : 'Tarjeta SD', '6132-6535', 'exFAT', 3, 128000000000, 97000000000),
          ('/storage/5E6F-7A8B', 'PENDRIVE', '5E6F-7A8B', 'exFAT', 3, 64000000000, 51000000000),
        ])
          UnidadConectada(
            raiz,
            Volumen.desdeJson({
              'root': raiz,
              'label': etiqueta,
              'serial': serie,
              'filesystem': sa,
              'media_type': soporte,
              'capacity': cap,
              'free': libre,
              'external': true,
            }),
            null,
          ),
      ];
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      e.conectadas.notifyListeners();
      return;
    }
    e.conectadas.lista = [
      UnidadConectada(
        'E:\\',
        Volumen.desdeJson({
          'root': 'E:\\',
          'label': ej.copia,
          'serial': '1A2B-3C4D',
          'filesystem': 'NTFS',
          'media_type': 4,
          'capacity': 1000000000000,
          'free': 412000000000,
          'external': true,
        }),
        null,
      ),
      UnidadConectada(
        'F:\\',
        Volumen.desdeJson({
          'root': 'F:\\',
          'label': 'PENDRIVE',
          'serial': '5E6F-7A8B',
          'filesystem': 'exFAT',
          'media_type': 3,
          'capacity': 64000000000,
          'free': 51000000000,
          'external': true,
        }),
        null,
      ),
    ];
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    e.conectadas.notifyListeners();
  }

  Future<EstadoApp> montar(WidgetTester tester, {Size tamano = tam, bool recientes = true}) async {
    tester.view.physicalSize = tamano;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final a = Ajustes.enMemoria()
      ..idioma = idiomaActual
      ..abrirUltimos = false
      ..recientes = recientes ? [catalogo, ...ej.recientes] : [];
    final e = EstadoApp(a);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    // Sin mirar las unidades de este equipo: solo las de ejemplo.
    e.conectadas.parar();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    ponerConectadas(e);
    await tester.pump();
    return e;
  }

  Future<void> esperar(WidgetTester tester, EstadoApp e, [int veces = 4]) async {
    for (var i = 0; i < 30 && (i < veces || e.tarea != null); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> captura(WidgetTester tester, EstadoApp e, String nombre) async {
    // (nombre puede llevar carpeta: «android/movil-catalogo»)
    ponerConectadas(e);
    await tester.pump();
    await expectLater(
      find.byType(TotalTecaApp),
      matchesGoldenFile('../assets/ayuda/${ingles ? 'en/' : ''}capturas/$nombre.png'),
    );
  }

  testWidgets('capturas de la ayuda', skip: !activar, (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    final e = await montar(tester);
    await esperar(tester, e);
    await captura(tester, e, 'inicio');

    await tester.runAsync(() => e.abrir(catalogo));
    final s = e.sesiones.first;
    s.desplegados.addAll(['r', for (final g in s.grupos) s.rutaGrupo(g.id)]);
    final u = e.unidades.firstWhere((x) => x.nombre == ej.fotos);
    e.seleccionar(NodoUnidad(u.id));
    await esperar(tester, e);
    await captura(tester, e, 'catalogo');

    // Botón derecho de la unidad en el árbol (la fila más a la izquierda con ese nombre).
    final filas = find.text(ej.fotos).evaluate().map((x) => tester.getCenter(find.byWidget(x.widget))).toList()
      ..sort((a, b) => a.dx.compareTo(b.dx));
    await tester.tapAt(filas.first, buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    await captura(tester, e, 'menu');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    final ctx = tester.element(find.byType(Scaffold).first);
    unawaited(mostrarPropiedadesNodo(ctx, e, NodoUnidad(u.id)));
    await esperar(tester, e);
    await captura(tester, e, 'propiedades');
    Navigator.of(tester.element(find.byType(AlertDialog))).pop();
    await tester.pumpAndSettle();

    unawaited(anadirUnidad(ctx, e, p.join(otroVolumen.path, ej.nuevo)));
    await esperar(tester, e, 8);
    await tester.enterText(
      find.descendant(of: find.byType(Dialog).last, matching: find.byType(TextField)).first,
      ej.nuevo,
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await captura(tester, e, 'anadir');
    Navigator.of(tester.element(find.byType(Dialog).last)).pop();
    await tester.pumpAndSettle();

    e.cambiarModulo(Modulo.buscar);
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, ej.buscar);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await esperar(tester, e);
    if (e.resultados == null || e.resultados!.isEmpty) {
      e.resultados = await tester.runAsync(() => e.catalogo!.buscar(ej.buscar));
      await esperar(tester, e);
    }
    await captura(tester, e, 'buscar');

    e.cambiarModulo(Modulo.duplicados);
    await tester.pump();
    await tester.tap(find.text(tr('Buscar duplicados')).last);
    await esperar(tester, e);
    await captura(tester, e, 'duplicados');

    e.cambiarModulo(Modulo.estadisticas);
    await tester.pump();
    await tester.tap(find.text(tr('Calcular')));
    await esperar(tester, e, 6);
    await captura(tester, e, 'estadisticas');

    e.cambiarModulo(Modulo.informes);
    await esperar(tester, e);
    await captura(tester, e, 'informes');

    // Sesión rápida: el mismo catálogo de ejemplo consultado (sale aparte, «Mis discos (2)») y, en la sesión
    // rápida, un disco leído al momento.
    e.cambiarModulo(Modulo.catalogo);
    await tester.runAsync(() => consultarCatalogos(tester.element(find.byType(Scaffold).first), e, [catalogo]));
    final r = await tester.runAsync(() => e.abrirRapida());
    await tester.runAsync(() async {
      final c = r!.catalogo!;
      final g = c.crearGrupo(ej.pendrivesTarjetas);
      await c.anadirUnidad(p.join(datos.path, ej.musica), nombre: ej.musica, grupo: g);
    });
    e.recargarSesion(r!);
    r.desplegados.addAll(['r', for (final g in r.grupos) r.rutaGrupo(g.id)]);
    e.seleccionar(NodoUnidad(r.unidades.single.id));
    e.quitarAvisoRapida();
    await esperar(tester, e);
    await captura(tester, e, 'rapida');

    // Visita guiada: el paso del árbol, sobre el catálogo de ejemplo.
    e.cerrarTodos();
    e.verInicio();
    await tester.pump();
    unawaited(verVisitaGuiada(tester.element(find.byType(Scaffold).first), e));
    await esperar(tester, e);
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text(tr('Siguiente')));
      await esperar(tester, e, 8);
    }
    await captura(tester, e, 'tutorial');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await esperar(tester, e);

    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('capturas de la ayuda de Android', skip: !activar, (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    // Tableta apaisada (como la Galaxy Note 10.1, a la mitad de su resolución).
    var e = await montar(tester, tamano: const Size(1280, 800), recientes: false);
    await esperar(tester, e);
    await captura(tester, e, 'android/tableta-inicio');

    await tester.runAsync(() => e.abrir(catalogo));
    var s = e.sesiones.first;
    s.desplegados.addAll(['r', for (final g in s.grupos) s.rutaGrupo(g.id)]);
    var u = e.unidades.firstWhere((x) => x.nombre == ej.fotos);
    e.seleccionar(NodoUnidad(u.id));
    await esperar(tester, e);
    await captura(tester, e, 'android/tableta-catalogo');

    // Mantener pulsada la unidad en el árbol: el menú sale como hoja desde abajo.
    final filas = find.text(ej.fotos).evaluate().map((x) => tester.getCenter(find.byWidget(x.widget))).toList()
      ..sort((a, b) => a.dx.compareTo(b.dx));
    await tester.longPressAt(filas.first);
    await tester.pumpAndSettle();
    await captura(tester, e, 'android/tableta-menu');
    await tester.tapAt(const Offset(640, 40));
    await tester.pumpAndSettle();

    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());

    // Móvil en vertical.
    e = await montar(tester, tamano: const Size(411, 891), recientes: false);
    await esperar(tester, e);
    await tester.runAsync(() => e.abrir(catalogo));
    s = e.sesiones.first;
    s.desplegados.addAll(['r', for (final g in s.grupos) s.rutaGrupo(g.id)]);
    u = e.unidades.firstWhere((x) => x.nombre == ej.fotos);
    e.seleccionar(NodoUnidad(u.id));
    e.cambiarModulo(Modulo.catalogo);
    await esperar(tester, e);
    await captura(tester, e, 'android/movil-catalogo');

    e.cambiarModulo(Modulo.buscar);
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, ej.buscar);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await esperar(tester, e);
    if (e.resultados == null || e.resultados!.isEmpty) {
      e.resultados = await tester.runAsync(() => e.catalogo!.buscar(ej.buscar));
      await esperar(tester, e);
    }
    FocusManager.instance.primaryFocus?.unfocus();
    await esperar(tester, e);
    await captura(tester, e, 'android/movil-buscar');

    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });
}
