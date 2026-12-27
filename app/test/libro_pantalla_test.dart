// «Buscar un libro o una revista»: por ISBN va directo a la ficha; por título da una lista y «Buscar en más bases»
// pregunta a Google Books; «Desde una foto…» lee el ISBN, el título y el autor. Y la foto de la carátula en TMDb pone
// primero la película cuyo póster se parece. Webs y lector de texto simulados (aquí no se alcanzan ni hay ML Kit).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/pantallas/libro.dart';
import 'package:totalteca/pantallas/pelicula_tmdb.dart';
import 'package:totalteca/util/foto_disco.dart';
import 'package:totalteca/util/libros.dart';
import 'package:totalteca/util/tmdb.dart';
import 'package:zxing_lib/oned.dart' show EAN13Writer;
import 'package:zxing_lib/zxing.dart' show BarcodeFormat;

import 'fuentes_prueba.dart';

Map<String, dynamic> _olIsbn(String isbn) => {
  'ISBN:$isbn': {
    'url': 'https://openlibrary.org/books/OL1M/Libro_de_prueba',
    'title': 'Libro de prueba',
    'authors': [
      {'name': 'Autora Inventada'},
    ],
    'publishers': [
      {'name': 'Editorial Ejemplo'},
    ],
    'publish_date': '1998',
    'number_of_pages': 320,
    'identifiers': {
      'isbn_13': [isbn],
    },
    'cover': {'medium': 'https://covers.openlibrary.org/b/id/1-M.jpg'},
  },
};

img.Image _cartel(int semilla) {
  final im = img.Image(width: 200, height: 300);
  img.fill(im, color: img.ColorRgb8(semilla * 40 % 255, 30, 200 - semilla * 30));
  img.fillCircle(im, x: 50 + semilla * 25, y: 150, radius: 45, color: img.ColorRgb8(250, 220, 40));
  img.fillRect(im, x1: 0, y1: 250, x2: 200, y2: 300, color: img.ColorRgb8(10, 10, 10));
  return im;
}

Future<void> _abrir(WidgetTester tester, Widget dialogo) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (c) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => showDialog<void>(context: c, builder: (_) => dialogo),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
}

Future<void> _esperar(WidgetTester tester, bool Function() hasta) async {
  for (var i = 0; i < 100 && !hasta(); i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
  }
  // Sin pumpAndSettle: las barras de progreso que quedan (comparar portadas) no dejan de moverse.
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

void main() {
  setUpAll(cargarFuentesReales);

  tearDown(() {
    elegirFotosPrueba = null;
    lectorTextoPrueba = null;
    descargaCaratulaPrueba = null;
  });

  testWidgets('por ISBN, directo a la ficha; por título, lista y «Buscar en más bases»', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final pedidas = <Uri>[];
    peticionLibros = (uri) async {
      pedidas.add(uri);
      if (uri.host == 'openlibrary.org' && uri.path == '/api/books') {
        return (codigo: 200, cuerpo: jsonEncode(_olIsbn('9780140328721')));
      }
      if (uri.host == 'openlibrary.org') {
        return (
          codigo: 200,
          cuerpo: jsonEncode({
            'docs': [
              {
                'key': '/works/OL1W',
                'title': 'Libro de prueba',
                'author_name': ['Autora Inventada'],
                'isbn': ['9780140328721'],
              },
              {
                'key': '/works/OL2W',
                'title': 'Otro libro de prueba',
                'author_name': ['Autor Inventado'],
              },
            ],
          }),
        );
      }
      return (
        codigo: 200,
        cuerpo: jsonEncode({
          'items': [
            {
              'volumeInfo': {
                'title': 'Libro de prueba en Google',
                'authors': ['Alguien'],
              },
            },
          ],
        }),
      );
    };
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await _abrir(tester, DialogoLibro(estado: e));

    await tester.enterText(find.byKey(const ValueKey('libro-codigo')), '978-0-14-032872-2');
    await tester.pump();
    expect(find.text('No es un ISBN, un ISSN ni un depósito legal válido'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('libro-codigo')), '978-0-14-032872-1');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('buscar-libro')));
    await _esperar(tester, () => find.text('Editorial: ').evaluate().isNotEmpty);
    // Completo en Open Library: ya no pregunta a Google Books (el botón queda para pedirlo).
    expect(pedidas.map((u) => u.host), ['openlibrary.org']);
    expect(find.textContaining('Editorial Ejemplo'), findsWidgets);
    expect(find.textContaining('978-0-14032872'), findsWidgets);
    expect(find.text('Exportar'), findsOneWidget);
    expect(find.byKey(const ValueKey('mas-bases-ficha')), findsOneWidget);

    await tester.tap(find.text('Atrás'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('libro-codigo')), '');
    await tester.enterText(find.byKey(const ValueKey('libro-titulo')), 'Libro de prueba');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('buscar-libro')));
    await _esperar(tester, () => find.text('2 resultados. Elige el tuyo.').evaluate().isNotEmpty);
    expect(find.text('Otro libro de prueba'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('mas-bases')));
    await _esperar(tester, () => find.text('3 resultados. Elige el tuyo.').evaluate().isNotEmpty);
    expect(pedidas.last.host, 'www.googleapis.com');
    expect(find.text('Libro de prueba en Google'), findsOneWidget);
    expect(find.byKey(const ValueKey('mas-bases')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('«Añadir otro libro» tres veces seguidas: la ficha siempre trae «Añadir al catálogo…» (portable n276)', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_otro_libro');
    addTearDown(() => dir.deleteSync(recursive: true));
    peticionLibros = (uri) async {
      if (uri.host == 'openlibrary.org' && uri.path == '/search.json') {
        return (
          codigo: 200,
          cuerpo: jsonEncode({
            'docs': [
              {
                'key': '/works/OL1W',
                'title': 'Libro de prueba',
                'author_name': ['Autora Inventada'],
              },
            ],
          }),
        );
      }
      return (codigo: 200, cuerpo: '<searchRetrieveResponse><records></records></searchRetrieveResponse>');
    };
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.runAsync(() => e.abrir(p.join(dir.path, 'Libros.tteca')));
    await _abrir(tester, DialogoLibro(estado: e, anadible: true));
    for (var vuelta = 0; vuelta < 3; vuelta++) {
      await tester.enterText(find.byKey(const ValueKey('libro-titulo')), 'Libro de prueba');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('buscar-libro')));
      await _esperar(tester, () => find.byKey(const ValueKey('siguiente-libro')).evaluate().isNotEmpty);
      await tester.tap(find.byKey(const ValueKey('siguiente-libro')));
      await _esperar(tester, () => find.byKey(const ValueKey('anadir-libro')).evaluate().isNotEmpty);
      expect(find.byKey(const ValueKey('anadir-libro')), findsOneWidget, reason: 'vuelta ${vuelta + 1}');
      await tester.tap(find.byKey(const ValueKey('anadir-libro')));
      await _esperar(tester, () => find.byKey(const ValueKey('anadir-objeto')).evaluate().isNotEmpty);
      await tester.tap(find.byKey(const ValueKey('anadir-objeto')));
      await _esperar(tester, () => find.byKey(const ValueKey('anadir-otro')).evaluate().isNotEmpty);
      await tester.tap(find.byKey(const ValueKey('anadir-otro')));
      await tester.pumpAndSettle();
    }
    expect(e.sesion.unidades, hasLength(3));
  });

  testWidgets('desde una foto: ISBN de los créditos, título y autor solo al marcarla como portada', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_foto_libro_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final ruta = p.join(dir.path, 'portada.jpg');
    File(ruta).writeAsBytesSync(img.encodeJpg(_cartel(2)));
    elegirFotosPrueba = () async => [ruta];
    lectorTextoPrueba = (_) async => const TextoFoto([
      LineaTexto('LIBRO DE PRUEBA', alto: 50),
      LineaTexto('Autora Inventada', alto: 25),
      LineaTexto('ISBN: 978-0-14-032872-1', alto: 6),
    ], alto: 300);
    final pedidas = <Uri>[];
    peticionLibros = (uri) async {
      pedidas.add(uri);
      return (codigo: 200, cuerpo: jsonEncode(_olIsbn('9780140328721')));
    };
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await _abrir(tester, DialogoLibro(estado: e));
    await tester.tap(find.byKey(const ValueKey('libro-foto')));
    await tester.pumpAndSettle();
    expect(find.text('Reconocer el libro con fotos'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('elegir-fotos')));
    await _esperar(tester, () => find.textContaining('línea').evaluate().isNotEmpty);
    String campo(String k) => tester.widget<TextField>(find.byKey(ValueKey(k))).controller!.text;
    expect(campo('foto-codigo'), '9780140328721');
    // Con el ISBN escrito no se toma sola por la portada (era la página de créditos, portable n279): sin título.
    expect(campo('foto-album'), '');
    expect(campo('foto-artista'), '');
    await tester.tap(find.widgetWithText(FilterChip, 'Portada'));
    await tester.pumpAndSettle();
    expect(campo('foto-album'), 'LIBRO DE PRUEBA');
    expect(campo('foto-artista'), 'Autora Inventada');
    expect(find.byKey(const ValueKey('foto-catalogo')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('buscar-foto')));
    await _esperar(tester, () => find.text('Editorial: ').evaluate().isNotEmpty);
    expect(pedidas.first.queryParameters['bibkeys'], 'ISBN:9780140328721');
    expect(find.textContaining('Editorial Ejemplo'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('película desde una foto: el póster que se parece va primero', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_foto_peli_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final ruta = p.join(dir.path, 'caratula.jpg');
    final foto = img.Image(width: 400, height: 420);
    img.fill(foto, color: img.ColorRgb8(120, 90, 60));
    img.compositeImage(foto, img.copyResize(_cartel(4), width: 240), dstX: 80, dstY: 30);
    File(ruta).writeAsBytesSync(img.encodeJpg(foto, quality: 85));
    elegirFotosPrueba = () async => [ruta];
    lectorTextoPrueba = (_) async => const TextoFoto([LineaTexto('PELÍCULA DE PRUEBA', alto: 50)], alto: 420);
    descargaCaratulaPrueba = (url) async => Uint8List.fromList(img.encodeJpg(_cartel(url.contains('b.jpg') ? 4 : 1)));
    final pedidas = <Uri>[];
    peticionTmdb = (uri, token) async {
      pedidas.add(uri);
      return (
        codigo: 200,
        cuerpo: jsonEncode({
          'total_results': 2,
          'results': [
            {'id': 1, 'title': 'Película de prueba', 'release_date': '2001-01-01', 'poster_path': '/a.jpg'},
            {'id': 2, 'title': 'Película de prueba 2', 'release_date': '2005-01-01', 'poster_path': '/b.jpg'},
          ],
        }),
      );
    };
    final e = EstadoApp(Ajustes.enMemoria()..tmdbToken = 'clave-de-prueba');
    await _abrir(tester, DialogoPeliculaTmdb(estado: e));
    await tester.tap(find.byKey(const ValueKey('tmdb-foto')));
    await tester.pumpAndSettle();
    expect(find.text('Reconocer la película con fotos'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('elegir-fotos')));
    await _esperar(tester, () => find.textContaining('línea').evaluate().isNotEmpty);
    expect(tester.widget<TextField>(find.byKey(const ValueKey('foto-album'))).controller!.text, 'PELÍCULA DE PRUEBA');
    await tester.tap(find.byKey(const ValueKey('buscar-foto')));
    await _esperar(tester, () => find.textContaining('El póster que más se parece').evaluate().isNotEmpty);
    expect(pedidas.first.queryParameters['query'], 'PELÍCULA DE PRUEBA');
    final primera = tester.getTopLeft(find.text('Película de prueba 2 (2005)')).dy;
    final segunda = tester.getTopLeft(find.text('Película de prueba (2001)')).dy;
    expect(primera, lessThan(segunda));
    expect(tester.takeException(), isNull);
  });

  testWidgets('tableta en horizontal: al abrir el teclado (poco alto) el campo no pierde el foco', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await _abrir(tester, DialogoLibro(estado: e));
    await tester.tap(find.byKey(const ValueKey('libro-codigo')));
    await tester.pump();
    bool conFoco() => tester
        .widget<EditableText>(
          find.descendant(of: find.byKey(const ValueKey('libro-codigo')), matching: find.byType(EditableText)),
        )
        .focusNode
        .hasFocus;
    expect(conFoco(), isTrue);
    // El teclado ocupa media pantalla: la ventana se queda baja y pasa a desplazarse todo junto.
    tester.view.viewInsets = const FakeViewPadding(bottom: 450);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('libro-codigo')), findsOneWidget);
    expect(conFoco(), isTrue, reason: 'el campo sigue con el foco y el teclado no se esconde');
    await tester.enterText(find.byKey(const ValueKey('libro-codigo')), '9780140328721');
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(conFoco(), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('móvil en vertical (A55): al abrir el teclado el campo del título no pierde el foco', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await _abrir(tester, DialogoLibro(estado: e));
    const clave = ValueKey('libro-titulo');
    await tester.tap(find.byKey(clave));
    await tester.pump();
    bool conFoco() => tester
        .widget<EditableText>(find.descendant(of: find.byKey(clave), matching: find.byType(EditableText)))
        .focusNode
        .hasFocus;
    expect(conFoco(), isTrue);
    tester.view.viewInsets = const FakeViewPadding(bottom: 360);
    await tester.pumpAndSettle();
    expect(conFoco(), isTrue, reason: 'el teclado no se esconde solo');
    await tester.enterText(find.byKey(clave), 'El principito');
    expect(conFoco(), isTrue);
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('móvil en vertical (A55): al abrir el teclado el título de TMDb no pierde el foco', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final e = EstadoApp(Ajustes.enMemoria()..tmdbToken = 'clave-de-prueba');
    await _abrir(tester, DialogoPeliculaTmdb(estado: e));
    const clave = ValueKey('tituloTmdb');
    expect(tester.getSize(find.byKey(clave)).width, greaterThan(300), reason: 'el título va a lo ancho');
    await tester.tap(find.byKey(clave));
    await tester.pump();
    bool conFoco() => tester
        .widget<EditableText>(find.descendant(of: find.byKey(clave), matching: find.byType(EditableText)))
        .focusNode
        .hasFocus;
    expect(conFoco(), isTrue);
    tester.view.viewInsets = const FakeViewPadding(bottom: 360);
    await tester.pumpAndSettle();
    expect(conFoco(), isTrue, reason: 'el teclado no se esconde solo');
    await tester.enterText(find.byKey(clave), 'Hulk');
    expect(conFoco(), isTrue);
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('foto de un código de barras que no es de libro (producto): se avisa y el ISBN queda vacío', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_foto_producto_');
    addTearDown(() => dir.deleteSync(recursive: true));
    // El de la P605: una partitura con «Ref. 8765» y el código 3549540087654 (Francia), sin ISBN.
    final codigo = EAN13Writer().encode('3549540087654', BarcodeFormat.ean13, 400, 160);
    final trasera = img.Image(width: 700, height: 500);
    img.fill(trasera, color: img.ColorRgb8(245, 245, 240));
    for (var y = 0; y < codigo.height; y++) {
      for (var x = 0; x < codigo.width; x++) {
        if (codigo.get(x, y)) trasera.setPixelRgb(x + 150, y + 300, 15, 15, 15);
      }
    }
    final ruta = p.join(dir.path, 'trasera.jpg');
    File(ruta).writeAsBytesSync(img.encodeJpg(trasera, quality: 85));
    elegirFotosPrueba = () async => [ruta];
    lectorTextoPrueba = (_) async =>
        const TextoFoto([LineaTexto('Ref. 8765', alto: 20), LineaTexto('3 549540 087654', alto: 12)], alto: 500);
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await _abrir(tester, DialogoLibro(estado: e));
    await tester.tap(find.byKey(const ValueKey('libro-foto')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('elegir-fotos')));
    await _esperar(tester, () => find.byKey(const ValueKey('codigo-no-libro')).evaluate().isNotEmpty);
    expect(find.textContaining('Código de barras: 3549540087654'), findsOneWidget);
    expect(tester.widget<TextField>(find.byKey(const ValueKey('foto-codigo'))).controller!.text, isEmpty);
    expect(find.textContaining('no es de un libro'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
