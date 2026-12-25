// «Desde una foto…» en «Buscar disco en MusicBrainz»: se eligen la foto de la parte trasera (con código de barras y
// canciones) y la de la portada; se leen (el texto con un lector simulado, porque aquí no hay ML Kit ni el de Windows),
// se busca por el código de barras y la edición cuya carátula se parece a la foto de la portada va primero.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/pantallas/disco_musicbrainz.dart';
import 'package:totalteca/pantallas/foto_disco.dart';
import 'package:totalteca/util/codigo_producto.dart';
import 'package:totalteca/util/foto_disco.dart';
import 'package:totalteca/util/libros.dart';
import 'package:totalteca/util/musicbrainz.dart';
import 'package:zxing_lib/oned.dart' show EAN13Writer;
import 'package:zxing_lib/zxing.dart' show BarcodeFormat;

import 'fuentes_prueba.dart';

Map<String, dynamic> _edicion(String id, String titulo) => {
  'id': id,
  'title': titulo,
  'date': '2001',
  'country': 'ES',
  'track-count': 3,
  'barcode': '5099750442227',
  'artist-credit': [
    {'name': 'Los Ejemplos'},
  ],
  'media': [
    {'format': 'CD', 'track-count': 3},
  ],
};

img.Image _portada(int semilla) {
  final im = img.Image(width: 250, height: 250);
  img.fill(im, color: img.ColorRgb8(semilla * 40 % 255, 30, 200 - semilla * 30));
  img.fillCircle(im, x: 60 + semilla * 25, y: 125, radius: 50, color: img.ColorRgb8(250, 220, 40));
  img.fillRect(im, x1: 0, y1: 200, x2: 250, y2: 250, color: img.ColorRgb8(10, 10, 10));
  return im;
}

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('desde una foto: código de barras, texto y la carátula que se parece primero', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_foto_disco_');
    addTearDown(() => dir.deleteSync(recursive: true));

    // La trasera: el código de barras sobre fondo claro. La portada: la de «r-b» sobre una mesa.
    final codigo = EAN13Writer().encode('5099750442227', BarcodeFormat.ean13, 400, 160);
    final trasera = img.Image(width: 700, height: 500);
    img.fill(trasera, color: img.ColorRgb8(245, 245, 240));
    for (var y = 0; y < codigo.height; y++) {
      for (var x = 0; x < codigo.width; x++) {
        if (codigo.get(x, y)) trasera.setPixelRgb(x + 150, y + 300, 15, 15, 15);
      }
    }
    final rutaTrasera = p.join(dir.path, 'trasera.jpg');
    File(rutaTrasera).writeAsBytesSync(img.encodeJpg(trasera, quality: 85));
    final foto = img.Image(width: 400, height: 330);
    img.fill(foto, color: img.ColorRgb8(120, 90, 60));
    img.compositeImage(foto, img.copyResize(_portada(4), width: 230), dstX: 85, dstY: 50);
    final rutaPortada = p.join(dir.path, 'portada.jpg');
    File(rutaPortada).writeAsBytesSync(img.encodeJpg(foto, quality: 80));

    elegirFotosPrueba = () async => [rutaTrasera, rutaPortada];
    lectorTextoPrueba = (ruta) async => ruta == rutaPortada
        ? const TextoFoto([
            LineaTexto('LOS EJEMPLOS', alto: 60),
            LineaTexto('Canciones de prueba', alto: 40),
          ], alto: 330)
        : const TextoFoto([
            LineaTexto('1. Primera 3:01', alto: 12),
            LineaTexto('2. Segunda 2:45', alto: 12),
            LineaTexto('3. Tercera 4:10', alto: 12),
            LineaTexto('© 2001 Sello Inventado. SI 12345', alto: 8),
          ], alto: 500);
    descargaCaratulaPrueba = (url) async => Uint8List.fromList(img.encodeJpg(_portada(url.contains('r-b') ? 4 : 1)));
    addTearDown(() {
      elegirFotosPrueba = null;
      lectorTextoPrueba = null;
      descargaCaratulaPrueba = null;
    });
    final pedidas = <Uri>[];
    pausaMB = Duration.zero;
    peticionMB = (uri) async {
      pedidas.add(uri);
      return (
        codigo: 200,
        cuerpo: jsonEncode({
          'count': 2,
          'releases': [_edicion('r-a', 'Canciones de prueba'), _edicion('r-b', 'Canciones de prueba (reedición)')],
        }),
      );
    };

    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() => e.abrir(p.join(dir.path, 'Prueba.tteca')));
    e.verCatalogo();
    await tester.pump();
    final ctx = tester.element(find.byType(Scaffold).first);
    anadirDiscoMusicBrainz(ctx, e);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('desde-foto')));
    await tester.pumpAndSettle();
    expect(find.text('Reconocer el disco con fotos'), findsOneWidget);
    // En Windows no hay «Hacer una foto»: se eligen del PC.
    expect(find.byKey(const ValueKey('hacer-foto')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('elegir-fotos')));
    await tester.pump();
    await tester.pump();
    expect(find.text('Leyendo el código de barras y el texto…'), findsWidgets);
    // La lectura del código de barras va en otro Isolate: hay que dejarla correr de verdad.
    for (var i = 0; i < 100 && find.text('Leyendo el código de barras y el texto…').evaluate().isNotEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('Código de barras: 5099750442227 · 4 líneas de texto'), findsOneWidget);
    String campo(String k) => tester.widget<TextField>(find.byKey(ValueKey(k))).controller!.text;
    expect(campo('foto-codigo'), '5099750442227');
    expect(campo('foto-catalogo'), 'SI 12345');
    expect(campo('foto-artista'), 'LOS EJEMPLOS');
    expect(campo('foto-album'), 'Canciones de prueba');
    expect(find.textContaining('3 canciones leídas'), findsOneWidget);
    // La portada se ha marcado sola (la foto sin código de barras).
    final chips = tester
        .widgetList<FilterChip>(find.descendant(of: find.byType(DialogoFotoDisco), matching: find.byType(FilterChip)))
        .toList();
    expect(chips.map((c) => c.selected), [false, true]);

    // Una línea leída se puede usar como título.
    await tester.ensureVisible(find.widgetWithText(Chip, 'Canciones de prueba'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Chip, 'Canciones de prueba'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Usar como artista'));
    await tester.pumpAndSettle();
    expect(campo('foto-artista'), 'Canciones de prueba');

    await tester.tap(find.byKey(const ValueKey('buscar-foto')));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('Reconocer el disco con fotos'), findsNothing);
    expect(pedidas.first.queryParameters['query'], 'barcode:5099750442227');
    // Comparar las carátulas también va en otros Isolates.
    for (var i = 0; i < 100 && find.textContaining('Comparando tu foto').evaluate().isNotEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.textContaining('La carátula que más se parece a tu foto'), findsOneWidget);
    // «r-b» (la reedición, cuya carátula es la de la foto) va primera aunque MusicBrainz la diera segunda.
    final primera = tester.getTopLeft(find.textContaining('(reedición)')).dy;
    final segunda = tester.getTopLeft(find.text('Los Ejemplos - Canciones de prueba')).dy;
    expect(primera, lessThan(segunda));
    expect(tester.takeException(), isNull);
    e.cerrarTodos();
  });

  testWidgets('en el móvil, la ventana de las fotos va a pantalla completa con flecha atrás', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    ResultadoFotoDisco? r = const ResultadoFotoDisco(codigo: 'x');
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) => Scaffold(
            body: Center(
              child: TextButton(onPressed: () async => r = await reconocerDiscoConFotos(c), child: const Text('abrir')),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    expect(tester.getSize(find.byType(Dialog)), const Size(411, 891));
    expect(find.byKey(const ValueKey('elegir-fotos')), findsOneWidget);
    await tester.tap(find.byTooltip('Volver sin buscar'));
    await tester.pumpAndSettle();
    expect(r, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Depósito Legal: la Biblioteca Nacional da el número de catálogo y con él sale la edición', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_dl_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final bne = <Uri>[], mb = <Uri>[];
    peticionLibros = (uri) async {
      bne.add(uri);
      return (codigo: 200, cuerpo: _marcDisco);
    };
    pausaMB = Duration.zero;
    peticionMB = (uri) async {
      mb.add(uri);
      final q = uri.queryParameters['query'] ?? '';
      return (
        codigo: 200,
        cuerpo: jsonEncode({
          'count': q.contains('SI 12345') ? 1 : 0,
          'releases': [if (q.contains('SI 12345')) _edicion('r-dl', 'Canciones de prueba')],
        }),
      );
    };
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() => e.abrir(p.join(dir.path, 'Prueba.tteca')));
    e.verCatalogo();
    await tester.pump();
    anadirDiscoMusicBrainz(tester.element(find.byType(Scaffold).first), e);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Depósito legal'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('deposito')), 'm-30.146-94');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Buscar'));
    await tester.pumpAndSettle();
    expect(bne.single.queryParameters['query'], 'alma.all_for_ui="M 30146-1994"');
    expect(mb.map((u) => u.queryParameters['query']), ['catno:"SI 12345"']);
    expect(find.text('Los Ejemplos - Canciones de prueba'), findsOneWidget);
    expect(find.text('En la Biblioteca Nacional de España:'), findsOneWidget);
    expect(find.textContaining('M 30146-1994'), findsWidgets);
    expect(tester.takeException(), isNull);
    e.cerrarTodos();
  });
  testWidgets('Depósito Legal con MusicBrainz ocupado: la ficha de la BNE dice que no se pudo mirar (A55, APK 17)', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_dl_ocupado_');
    addTearDown(() => dir.deleteSync(recursive: true));
    peticionLibros = (uri) async => (codigo: 200, cuerpo: _marcDisco);
    pausaMB = Duration.zero;
    final esperas = esperasReintentoMB;
    esperasReintentoMB = const [Duration.zero];
    addTearDown(() => esperasReintentoMB = esperas);
    peticionMB = (uri) async => (codigo: 503, cuerpo: '');
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() => e.abrir(p.join(dir.path, 'Prueba.tteca')));
    e.verCatalogo();
    await tester.pump();
    anadirDiscoMusicBrainz(tester.element(find.byType(Scaffold).first), e);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Depósito legal'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('deposito')), 'm-30.146-94');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Buscar'));
    for (var i = 0; i < 50 && find.textContaining('No se ha podido mirar').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(seconds: 1));
    }
    expect(
      find.text('No se ha podido mirar en MusicBrainz. Datos de la Biblioteca Nacional de España:'),
      findsOneWidget,
    );
    expect(find.textContaining('MusicBrainz no tiene esta edición'), findsNothing);
    expect(find.textContaining('ocupado'), findsWidgets);
    expect(tester.takeException(), isNull);
    e.cerrarTodos();
  });
  group('tipo de lo que se busca', () {
    Future<String> trasera(Directory dir, String codigo) async {
      final c = EAN13Writer().encode(codigo, BarcodeFormat.ean13, 400, 160);
      final im = img.Image(width: 700, height: 500);
      img.fill(im, color: img.ColorRgb8(245, 245, 240));
      for (var y = 0; y < c.height; y++) {
        for (var x = 0; x < c.width; x++) {
          if (c.get(x, y)) im.setPixelRgb(x + 150, y + 300, 15, 15, 15);
        }
      }
      final ruta = p.join(dir.path, 'trasera-$codigo.jpg');
      File(ruta).writeAsBytesSync(img.encodeJpg(im, quality: 85));
      return ruta;
    }

    Future<Future<ResultadoFotoDisco?> Function()> abrir(WidgetTester tester, MedioFoto? medio) async {
      ResultadoFotoDisco? r;
      var hecho = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () async {
                    r = await reconocerConFotos(c, medio: medio);
                    hecho = true;
                  },
                  child: const Text('abrir'),
                ),
              ),
            ),
          ),
        ),
      );
      return () async => hecho ? r : null;
    }

    Future<void> esperarLectura(WidgetTester tester) async {
      await tester.pump();
      await tester.pump();
      for (var i = 0; i < 100 && find.text('Leyendo el código de barras y el texto…').evaluate().isNotEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }

    tearDown(() {
      elegirFotosPrueba = null;
      lectorTextoPrueba = null;
    });

    testWidgets('ventana de libros con un código de producto: «Buscarlo como disco» cambia el tipo y los campos', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final dir = Directory.systemTemp.createTempSync('tt_tipo_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final ruta = await tester.runAsync(() => trasera(dir, '3549540087654'));
      elegirFotosPrueba = () async => [ruta!];
      lectorTextoPrueba = (_) async => const TextoFoto([LineaTexto('Ref. 8765', alto: 20)], alto: 500);
      final resultado = await abrir(tester, MedioFoto.libro);
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      expect(find.text('Reconocer el libro con fotos'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('elegir-fotos')));
      await esperarLectura(tester);
      expect(find.byKey(const ValueKey('codigo-no-libro')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('buscar-como-disco')));
      await tester.pumpAndSettle();
      expect(find.text('Reconocer el disco con fotos'), findsOneWidget);
      expect(tester.widget<TextField>(find.byKey(const ValueKey('foto-codigo'))).controller!.text, '3549540087654');
      await tester.tap(find.byKey(const ValueKey('buscar-foto')));
      await tester.pumpAndSettle();
      final r = await resultado();
      expect(r?.medio, MedioFoto.disco);
      expect(r?.codigo, '3549540087654');
      expect(tester.takeException(), isNull);
    });

    testWidgets('«Buscar con fotos»: un código de producto sin más pistas se mira en la BNE (DVD, A55 con la APK 18)', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final dir = Directory.systemTemp.createTempSync('tt_tipo_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final ruta = await tester.runAsync(() => trasera(dir, '8436027571421'));
      final consultas = <String>[];
      peticionLibros = (uri) async {
        consultas.add(uri.queryParameters['query'] ?? '');
        return (codigo: 200, cuerpo: _marcVideo);
      };
      elegirFotosPrueba = () async => [ruta!];
      lectorTextoPrueba = (_) async => const TextoFoto([LineaTexto('Algo sin pistas', alto: 20)], alto: 500);
      final resultado = await abrir(tester, null);
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('elegir-fotos')));
      await esperarLectura(tester);
      for (var i = 0; i < 20 && find.text('Reconocer la película con fotos').evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
      expect(consultas.single, contains('alma.all_for_ui="8436027571421"'));
      expect(find.text('Reconocer la película con fotos'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('buscar-foto')));
      await tester.pumpAndSettle();
      expect((await resultado())?.medio, MedioFoto.pelicula);
      expect(tester.takeException(), isNull);
    });

    testWidgets('«Buscar con fotos»: solo el código de un DVD; UPCitemdb da el título y pasa a película (APK 19)', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final dir = Directory.systemTemp.createTempSync('tt_tipo_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final ruta = await tester.runAsync(() => trasera(dir, '8436027571421'));
      olvidarProductos();
      peticionLibros = (uri) async =>
          (codigo: 200, cuerpo: '<searchRetrieveResponse><records></records></searchRetrieveResponse>');
      peticionProducto = (uri, cab) async => (
        codigo: 200,
        cuerpo: jsonEncode({
          'code': 'OK',
          'items': [
            {'title': 'Película Inventada (DVD)', 'category': 'Media > DVDs & Videos'},
          ],
        }),
      );
      elegirFotosPrueba = () async => [ruta!];
      // Lo único legible junto a las barras: la distribuidora cortada por el borde.
      lectorTextoPrueba = (_) async => const TextoFoto([LineaTexto('edia s.', alto: 20)], alto: 500);
      final resultado = await abrir(tester, null);
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('elegir-fotos')));
      await esperarLectura(tester);
      for (var i = 0; i < 20 && find.text('Reconocer la película con fotos').evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
      expect(find.text('Reconocer la película con fotos'), findsOneWidget);
      expect(tester.widget<TextField>(find.byKey(const ValueKey('foto-album'))).controller!.text, 'Película Inventada');
      expect(find.byKey(const ValueKey('codigo-producto-encontrado')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('buscar-foto')));
      await tester.pumpAndSettle();
      final r = await resultado();
      expect(r?.medio, MedioFoto.pelicula);
      expect(r?.album, 'Película Inventada');
      expect(tester.takeException(), isNull);
    });

    testWidgets('película con solo un código que no tiene ninguna base: lo dice y pide la portada', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final dir = Directory.systemTemp.createTempSync('tt_tipo_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final ruta = await tester.runAsync(() => trasera(dir, '8436027571421'));
      olvidarProductos();
      peticionLibros = (uri) async =>
          (codigo: 200, cuerpo: '<searchRetrieveResponse><records></records></searchRetrieveResponse>');
      peticionProducto = (uri, cab) async => (codigo: 200, cuerpo: jsonEncode({'code': 'OK', 'items': []}));
      elegirFotosPrueba = () async => [ruta!];
      lectorTextoPrueba = (_) async => const TextoFoto([LineaTexto('edia s.', alto: 20)], alto: 500);
      await abrir(tester, MedioFoto.pelicula);
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('elegir-fotos')));
      await esperarLectura(tester);
      for (var i = 0; i < 20 && find.byKey(const ValueKey('codigo-producto-no')).evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
      expect(find.byKey(const ValueKey('codigo-producto-no')), findsOneWidget);
      // «edia s.» no se propone como título.
      expect(tester.widget<TextField>(find.byKey(const ValueKey('foto-album'))).controller!.text, '');
      expect(tester.takeException(), isNull);
    });

    testWidgets('película: el código de barras tiene campo y se puede escribir sin fotos (A55 con la APK 20)', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final resultado = await abrir(tester, MedioFoto.pelicula);
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      // Sin ninguna foto ya están los campos.
      expect(find.byKey(const ValueKey('foto-codigo')), findsOneWidget);
      // Un código escrito en el campo del Depósito Legal se toma como código de barras.
      await tester.enterText(find.byKey(const ValueKey('foto-deposito')), '5099750442227');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('buscar-foto')));
      await tester.pumpAndSettle();
      final r = await resultado();
      expect(r?.codigo, '5099750442227');
      expect(r?.depositoLegal, '');
      expect(r?.medio, MedioFoto.pelicula);
    });

    testWidgets('película: en la foto del código, «BCN» de la dirección no es el título (A55 con la APK 21)', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final dir = Directory.systemTemp.createTempSync('tt_tipo_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final ruta = await tester.runAsync(() => trasera(dir, '8436027571421'));
      olvidarProductos();
      peticionLibros = (uri) async =>
          (codigo: 200, cuerpo: '<searchRetrieveResponse><records></records></searchRetrieveResponse>');
      peticionProducto = (uri, cab) async => (codigo: 200, cuerpo: jsonEncode({'code': 'OK', 'items': []}));
      elegirFotosPrueba = () async => [ruta!];
      lectorTextoPrueba = (_) async => const TextoFoto([
        LineaTexto('BCN', alto: 30),
        LineaTexto('Calvet 30 08021• BCN', alto: 20),
        LineaTexto('distribución,', alto: 12),
      ], alto: 500);
      await abrir(tester, MedioFoto.pelicula);
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('elegir-fotos')));
      await esperarLectura(tester);
      expect(tester.widget<TextField>(find.byKey(const ValueKey('foto-codigo'))).controller!.text, '8436027571421');
      expect(tester.widget<TextField>(find.byKey(const ValueKey('foto-album'))).controller!.text, '');
      expect(tester.takeException(), isNull);
    });

    testWidgets('película con foto del código: el código sale en su campo', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final dir = Directory.systemTemp.createTempSync('tt_tipo_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final ruta = await tester.runAsync(() => trasera(dir, '8436027571421'));
      olvidarProductos();
      peticionLibros = (uri) async =>
          (codigo: 200, cuerpo: '<searchRetrieveResponse><records></records></searchRetrieveResponse>');
      peticionProducto = (uri, cab) async => (codigo: 200, cuerpo: jsonEncode({'code': 'OK', 'items': []}));
      elegirFotosPrueba = () async => [ruta!];
      lectorTextoPrueba = (_) async => const TextoFoto([], alto: 500);
      await abrir(tester, MedioFoto.pelicula);
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('elegir-fotos')));
      await esperarLectura(tester);
      expect(tester.widget<TextField>(find.byKey(const ValueKey('foto-codigo'))).controller!.text, '8436027571421');
      expect(tester.takeException(), isNull);
    });

    testWidgets('«Buscar con fotos»: reconoce una película por el texto y se puede cambiar a libro', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final dir = Directory.systemTemp.createTempSync('tt_tipo_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final ruta = await tester.runAsync(() => trasera(dir, '8420266912343'));
      elegirFotosPrueba = () async => [ruta!];
      lectorTextoPrueba = (_) async => const TextoFoto([
        LineaTexto('UNA PELÍCULA DE PRUEBA', alto: 60),
        LineaTexto('DVD', alto: 30),
        LineaTexto('No recomendada para menores de 12 años', alto: 12),
        LineaTexto('Formato pantalla 16:9', alto: 12),
      ], alto: 500);
      final resultado = await abrir(tester, null);
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      expect(find.text('Buscar con fotos'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('elegir-fotos')));
      await esperarLectura(tester);
      expect(find.text('Reconocer la película con fotos'), findsOneWidget);
      expect(find.byKey(const ValueKey('medio-reconocido')), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byKey(const ValueKey('foto-album'))).controller!.text,
        'UNA PELÍCULA DE PRUEBA',
      );
      // El juego también está arriba (pedido por el usuario: un juego de PC solo con su código se tomaba por disco).
      await tester.tap(find.byKey(const ValueKey('medio-juego')));
      await tester.pumpAndSettle();
      expect(find.text('Reconocer el juego con fotos'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('medio-libro')));
      await tester.pumpAndSettle();
      expect(find.text('Reconocer el libro con fotos'), findsOneWidget);
      // Elegido a mano: ya no se dice lo reconocido ni cambia solo.
      expect(find.byKey(const ValueKey('medio-reconocido')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('buscar-foto')));
      await tester.pumpAndSettle();
      expect((await resultado())?.medio, MedioFoto.libro);
      expect(tester.takeException(), isNull);
    });
  });
}

const _marcDisco = '''<searchRetrieveResponse><records><record><recordData><record>
<leader>01314njm a2200361   4500</leader>
<datafield ind1=" " ind2=" " tag="017"><subfield code="a">M 30146-1994</subfield></datafield>
<datafield ind1=" " ind2=" " tag="028"><subfield code="a">Sello Inventado: SI 12345</subfield></datafield>
<datafield ind1="1" ind2=" " tag="100"><subfield code="a">Ejemplos, Los</subfield></datafield>
<datafield ind1="1" ind2="0" tag="245"><subfield code="a">Canciones de prueba</subfield><subfield code="h">[Grabación sonora]</subfield></datafield>
<datafield ind1=" " ind2=" " tag="260"><subfield code="a">Madrid</subfield><subfield code="b">editado y distribuido por Sello Inventado</subfield><subfield code="c">D.L. 1994</subfield></datafield>
<datafield ind1=" " ind2=" " tag="300"><subfield code="a">1 disco (CD-DA)</subfield></datafield>
</record></recordData></record></records></searchRetrieveResponse>''';

const _marcVideo = '''<searchRetrieveResponse><records><record><recordData><record>
<leader>01314ngm a2200361   4500</leader>
<datafield ind1=" " ind2=" " tag="024"><subfield code="a">8436027571421</subfield></datafield>
<datafield ind1="1" ind2="0" tag="245"><subfield code="a">Película inventada</subfield><subfield code="h">[Videograbación]</subfield></datafield>
<datafield ind1=" " ind2=" " tag="300"><subfield code="a">1 disco (DVD)</subfield></datafield>
</record></recordData></record></records></searchRetrieveResponse>''';
