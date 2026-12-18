// Capturas de pantalla de la ayuda y del manual (assets/ayuda/capturas), con datos de ejemplo
// inventados (nunca catálogos reales). Solo se ejecuta si se pide:
//   TOTALTECA_LIB=../build/libtotalteca.so flutter test test/capturas_ayuda_test.dart \
//     --dart-define=CAPTURAS_AYUDA=true --update-goldens
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/nucleo/modelos.dart';
import 'package:totalteca/pantallas/acciones.dart';
import 'package:totalteca/pantallas/marcas.dart';
import 'package:totalteca/pantallas/propiedades.dart';
import 'package:totalteca/pantallas/rapida.dart';
import 'package:totalteca/pantallas/tutorial.dart';
import 'package:totalteca/util/conectadas.dart';

import 'fuentes_prueba.dart';

/// Disco que no se añade al catálogo de ejemplo (para la captura de «Añadir unidad»).
const nuevo = 'Documentales nuevos';
const activar = bool.fromEnvironment('CAPTURAS_AYUDA');
const tam = Size(1100, 700);

/// Archivos de ejemplo de cada «disco»: ruta relativa → tamaño en MB (se crean vacíos, sin ocupar disco).
const discos = <String, Map<String, double>>{
  'Fotos y vídeos 2024': {
    'Fotos/2024-07 Vacaciones en la playa/IMG_0001.jpg': 4.2,
    'Fotos/2024-07 Vacaciones en la playa/IMG_0002.jpg': 3.9,
    'Fotos/2024-07 Vacaciones en la playa/IMG_0003.jpg': 4.4,
    'Fotos/2024-12 Navidad/IMG_0450.jpg': 5.1,
    'Fotos/2024-12 Navidad/IMG_0451.jpg': 4.8,
    'Vídeos/Vacaciones en la playa.mp4': 850,
    'Vídeos/Cumpleaños.mp4': 420,
    'Documentos/Lista de viaje.docx': 0.03,
  },
  'Música': {
    'Clásica/Vivaldi - Las cuatro estaciones/01 - Primavera.flac': 32,
    'Clásica/Vivaldi - Las cuatro estaciones/02 - Verano.flac': 35,
    'Clásica/Vivaldi - Las cuatro estaciones/03 - Otoño.flac': 33,
    'Clásica/Vivaldi - Las cuatro estaciones/04 - Invierno.flac': 30,
    'Jazz/Grabaciones en directo/01 - Apertura.mp3': 8.1,
    'Jazz/Grabaciones en directo/02 - Balada.mp3': 9.4,
    'Listas/Favoritas.m3u': 0.01,
  },
  'Copia de seguridad': {
    'Documentos/Facturas 2024.xlsx': 0.2,
    'Documentos/Lista de viaje.docx': 0.03,
    'Documentos/Manual de la lavadora.pdf': 2.4,
    'Fotos/IMG_0001.jpg': 4.2,
    'Fotos/IMG_0002.jpg': 3.9,
    'Programas/Instalador.exe': 95,
    'Programas/Utilidades.zip': 38,
  },
  nuevo: {
    'Naturaleza/Las aves migratorias.mkv': 3200,
    'Naturaleza/Los bosques del norte.mkv': 2900,
    'Historia/Las primeras ciudades.mp4': 1800,
  },
  'Películas': {
    'Documentales/El océano.mkv': 4100,
    'Documentales/Los volcanes.mkv': 3700,
    'Cortometrajes/La primera lluvia.mp4': 650,
    'Cortometrajes/Subtítulos/La primera lluvia.srt': 0.05,
  },
};

void main() {
  late Directory trabajo, datos, otroVolumen;
  late String catalogo;

  setUpAll(() async {
    if (!activar) return;
    await cargarFuentesReales();
    trabajo = Directory.systemTemp.createTempSync('tt_capturas_');
    // Rutas cortas y sin nombres raros, que se leen en las capturas.
    datos = Directory('/Discos de ejemplo');
    if (datos.existsSync()) datos.deleteSync(recursive: true);
    datos.createSync();
    otroVolumen = Directory('/dev/shm');
    for (final d in discos.entries) {
      for (final a in d.value.entries) {
        // El disco nuevo, en otro volumen (si no, la ventana avisa de que el volumen ya está en el catálogo).
        final base = d.key == nuevo ? otroVolumen.path : datos.path;
        final f = File(p.joinAll([base, d.key, ...a.key.split('/')]))..createSync(recursive: true);
        // (los archivos se crean vacíos y con el tamaño de ejemplo, sin ocupar disco)
        final r = f.openSync(mode: FileMode.write)..truncateSync((a.value * 1000000).round());
        r.closeSync();
      }
    }
    catalogo = p.join(trabajo.path, 'Mis discos.tteca');
    final e = EstadoApp(Ajustes.enMemoria());
    await e.abrir(catalogo);
    final c = e.catalogo!;
    final duros = c.crearGrupo('Discos duros');
    final pen = c.crearGrupo('Pendrives');
    final dvd = c.crearGrupo('CD y DVD');
    final grupoDe = {'Fotos y vídeos 2024': duros, 'Música': pen, 'Copia de seguridad': duros, 'Películas': dvd};
    final ids = <String, int>{};
    for (final d in discos.keys.where((d) => d != nuevo)) {
      ids[d] = await c.anadirUnidad(p.join(datos.path, d), nombre: d, grupo: grupoDe[d]);
    }
    final fam = c.crearEtiqueta('Familia', color: coloresEtiqueta[1]);
    c.crearEtiqueta('Trabajo', color: coloresEtiqueta[3]);
    c.marcarEtiqueta(fam, unidades: [ids['Fotos y vídeos 2024']!]);
    c.valorar(5, unidades: [ids['Fotos y vídeos 2024']!]);
    c.valorar(4, unidades: [ids['Música']!]);
    c.ponerNotas(ids['Fotos y vídeos 2024']!, 'Disco externo de 2 TB, en el cajón del salón.');
    await c.guardar();
    e.cerrarTodos();
  });
  tearDownAll(() {
    if (!activar) return;
    trabajo.deleteSync(recursive: true);
    datos.deleteSync(recursive: true);
    Directory(p.join(otroVolumen.path, nuevo)).deleteSync(recursive: true);
  });

  /// Las unidades conectadas de ejemplo (en vez de las de este equipo).
  void ponerConectadas(EstadoApp e) {
    e.conectadas.parar();
    e.conectadas.lista = [
      UnidadConectada(
        'E:\\',
        Volumen.desdeJson({
          'root': 'E:\\',
          'label': 'Copia de seguridad',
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

  Future<EstadoApp> montar(WidgetTester tester) async {
    tester.view.physicalSize = tam;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final a = Ajustes.enMemoria()
      ..abrirUltimos = false
      ..recientes = [catalogo, r'D:\Catálogos\Colección de CD.tteca', r'D:\Catálogos\Trabajo.tteca'];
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
    ponerConectadas(e);
    await tester.pump();
    await expectLater(find.byType(TotalTecaApp), matchesGoldenFile('../assets/ayuda/capturas/$nombre.png'));
  }

  testWidgets('capturas de la ayuda', skip: !activar, (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    final e = await montar(tester);
    await esperar(tester, e);
    await captura(tester, e, 'inicio');

    await tester.runAsync(() => e.abrir(catalogo));
    final s = e.sesiones.first;
    s.desplegados.addAll(['r', for (final g in s.grupos) s.rutaGrupo(g.id)]);
    final u = e.unidades.firstWhere((x) => x.nombre == 'Fotos y vídeos 2024');
    e.seleccionar(NodoUnidad(u.id));
    await esperar(tester, e);
    await captura(tester, e, 'catalogo');

    // Botón derecho de la unidad en el árbol (la fila más a la izquierda con ese nombre).
    final filas =
        find.text('Fotos y vídeos 2024').evaluate().map((x) => tester.getCenter(find.byWidget(x.widget))).toList()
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

    unawaited(anadirUnidad(ctx, e, p.join(otroVolumen.path, nuevo)));
    await esperar(tester, e, 8);
    await tester.enterText(
      find.descendant(of: find.byType(Dialog).last, matching: find.byType(TextField)).first,
      'Documentales nuevos',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await captura(tester, e, 'anadir');
    Navigator.of(tester.element(find.byType(Dialog).last)).pop();
    await tester.pumpAndSettle();

    e.cambiarModulo(Modulo.buscar);
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, 'vacaciones');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await esperar(tester, e);
    if (e.resultados == null || e.resultados!.isEmpty) {
      e.resultados = await tester.runAsync(() => e.catalogo!.buscar('vacaciones'));
      await esperar(tester, e);
    }
    await captura(tester, e, 'buscar');

    e.cambiarModulo(Modulo.duplicados);
    await tester.pump();
    await tester.tap(find.text('Buscar duplicados').last);
    await esperar(tester, e);
    await captura(tester, e, 'duplicados');

    e.cambiarModulo(Modulo.estadisticas);
    await tester.pump();
    await tester.tap(find.text('Calcular'));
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
      final g = c.crearGrupo('Pendrives y tarjetas');
      await c.anadirUnidad(p.join(datos.path, 'Música'), nombre: 'Música', grupo: g);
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
      await tester.tap(find.text('Siguiente'));
      await esperar(tester, e, 8);
    }
    await captura(tester, e, 'tutorial');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await esperar(tester, e);

    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });
}
