// Aviso «esto es de otro tipo» en las ventanas de búsqueda (pedido por el usuario el 24/12/2026): un ISBN en la de
// discos, un código de producto en la de libros (la Biblioteca Nacional dice que es una película y se pasa a TMDb con
// su título) y, sin resultados, botones para buscarlo como lo otro o con fotos. Webs simuladas.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:totalteca/estado.dart';
import 'package:totalteca/pantallas/foto_disco.dart' show ResultadoFotoDisco;
import 'package:totalteca/pantallas/libro.dart';
import 'package:totalteca/pantallas/otro_tipo.dart';
import 'package:totalteca/pantallas/pelicula_tmdb.dart';
import 'package:totalteca/util/codigo_producto.dart';
import 'package:totalteca/util/foto_disco.dart';
import 'package:totalteca/util/libros.dart';
import 'package:totalteca/util/tmdb.dart';

import 'fuentes_prueba.dart';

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
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 250));
}

const _marcVideo = '''<searchRetrieveResponse><records><record><recordData><record>
<leader>01314ngm a2200361   4500</leader>
<datafield ind1=" " ind2=" " tag="024"><subfield code="a">8436027571421</subfield></datafield>
<datafield ind1="1" ind2="0" tag="245"><subfield code="a">Película inventada</subfield></datafield>
<datafield ind1=" " ind2=" " tag="264"><subfield code="c">2004</subfield></datafield>
</record></recordData></record></records></searchRetrieveResponse>''';

void main() {
  setUpAll(cargarFuentesReales);
  setUp(() {
    esperaOtroTipo = Duration.zero;
    olvidarProductos();
    peticionProducto = (uri, cab) async => (codigo: 200, cuerpo: '{"items":[]}');
  });

  test('tipo por el código, sin red', () {
    expect(medioDeCodigo('9788430524037'), MedioFoto.libro);
    expect(medioDeCodigo('9770212345008'), MedioFoto.libro);
    expect(medioDeCodigo('8436027571421'), isNull);
    expect(esCodigoProducto('8436027571421'), isTrue);
    expect(esCodigoProducto('028945210025'), isTrue);
    expect(esCodigoProducto('9788430524037'), isFalse);
    expect(esCodigoProducto('M 1234-1990'), isFalse);
  });

  testWidgets('libros: un código de producto que la BNE dice que es una película lleva a TMDb con su título', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bne = <String>[];
    peticionLibros = (uri) async {
      bne.add(uri.queryParameters['query'] ?? '');
      return (codigo: 200, cuerpo: _marcVideo);
    };
    final tmdb = <String>[];
    peticionTmdb = (uri, token) async {
      tmdb.add(uri.queryParameters['query'] ?? '');
      return (
        codigo: 200,
        cuerpo: jsonEncode({
          'total_results': 1,
          'results': [
            {'id': 1, 'title': 'Película inventada', 'release_date': '2004-01-01'},
          ],
        }),
      );
    };
    final e = EstadoApp(Ajustes.enMemoria()..tmdbToken = 'clave-de-prueba');
    await _abrir(tester, DialogoLibro(estado: e));
    await tester.enterText(find.byKey(const ValueKey('libro-codigo')), '8436027571421');
    await tester.pump();
    await _esperar(tester, () => find.textContaining('Según la Biblioteca Nacional').evaluate().isNotEmpty);
    expect(bne.single, contains('alma.all_for_ui="8436027571421"'));
    expect(
      find.text('Según la Biblioteca Nacional de España, esto es una película: «Película inventada» (2004).'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('otro-tipo-pelicula')));
    await _esperar(tester, () => tmdb.isNotEmpty);
    await tester.pumpAndSettle();
    expect(find.byType(DialogoLibro), findsNothing);
    expect(find.byType(DialogoPeliculaTmdb), findsOneWidget);
    expect(tmdb.first, 'Película inventada');
    expect(tester.takeException(), isNull);
  });

  testWidgets('libros: un ISBN que no tiene ninguna base: «¿No es un libro…?» con los otros tipos y fotos', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    peticionLibros = (uri) async => (
      codigo: 200,
      cuerpo: uri.host == 'catalogo.bne.es' ? '<searchRetrieveResponse/>' : jsonEncode({'docs': [], 'items': []}),
    );
    final e = EstadoApp(Ajustes.enMemoria());
    await _abrir(tester, DialogoLibro(estado: e));
    await tester.enterText(find.byKey(const ValueKey('libro-titulo')), 'Un título que no existe');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Buscar'));
    await _esperar(tester, () => find.textContaining('¿No es').evaluate().isNotEmpty);
    expect(find.text('¿No es un libro o una revista?'), findsOneWidget);
    expect(find.byKey(const ValueKey('otro-tipo-disco')), findsOneWidget);
    expect(find.byKey(const ValueKey('otro-tipo-pelicula')), findsOneWidget);
    expect(find.byKey(const ValueKey('otro-tipo-fotos')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TMDb con un código de libro leído en la foto: «Este código es un ISBN»', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    peticionTmdb = (uri, token) async => (codigo: 200, cuerpo: jsonEncode({'total_results': 0, 'results': []}));
    final e = EstadoApp(Ajustes.enMemoria()..tmdbToken = 'clave-de-prueba');
    await _abrir(
      tester,
      DialogoPeliculaTmdb(
        estado: e,
        foto: const ResultadoFotoDisco(codigo: '9788430524037', album: 'Algo', medio: MedioFoto.pelicula),
      ),
    );
    await _esperar(tester, () => find.textContaining('ISBN').evaluate().isNotEmpty);
    expect(find.text('Este código es un ISBN: es un libro.'), findsOneWidget);
    expect(find.byKey(const ValueKey('otro-tipo-libro')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TMDb: con el código de barras, UPCitemdb da el título y se busca; si no lo tiene, se dice', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    peticionLibros = (uri) async =>
        (codigo: 200, cuerpo: '<searchRetrieveResponse><records></records></searchRetrieveResponse>');
    peticionProducto = (uri, cab) async {
      final upc = uri.queryParameters['upc'];
      return (
        codigo: 200,
        cuerpo: jsonEncode({
          'items': [
            if (upc == '8436027571421') {'title': 'Película Inventada (DVD, 2004)', 'category': 'Movies'},
          ],
        }),
      );
    };
    final tmdb = <String>[];
    peticionTmdb = (uri, token) async {
      tmdb.add(uri.queryParameters['query'] ?? '');
      return (
        codigo: 200,
        cuerpo: jsonEncode({
          'total_results': 1,
          'results': [
            {'id': 1, 'title': 'Película Inventada', 'release_date': '2004-01-01'},
          ],
        }),
      );
    };
    final e = EstadoApp(Ajustes.enMemoria()..tmdbToken = 'clave-de-prueba');
    await _abrir(tester, DialogoPeliculaTmdb(estado: e));
    await tester.enterText(find.byKey(const ValueKey('codigoTmdb')), '8436027571421');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Buscar'));
    await _esperar(tester, () => tmdb.isNotEmpty);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byKey(const ValueKey('tituloTmdb'))).controller!.text, 'Película Inventada');
    expect(tmdb.single, 'Película Inventada');
    // Otro código que nadie tiene, con el título que salió del anterior: se dice y el título se queda.
    await tester.enterText(find.byKey(const ValueKey('codigoTmdb')), '8412345678905');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Buscar'));
    await _esperar(tester, () => find.byKey(const ValueKey('codigo-tmdb-no')).evaluate().isNotEmpty);
    expect(find.byKey(const ValueKey('codigo-tmdb-no')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'TMDb: con título ya puesto (de la BNE por el Depósito Legal), un código que nadie tiene no se avisa en rojo',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final tmdb = <String>[];
      peticionTmdb = (uri, token) async {
        tmdb.add(uri.queryParameters['query'] ?? '');
        return (
          codigo: 200,
          cuerpo: jsonEncode({
            'total_results': 1,
            'results': [
              {'id': 1, 'title': 'Película Inventada', 'release_date': '2004-01-01'},
            ],
          }),
        );
      };
      final e = EstadoApp(Ajustes.enMemoria()..tmdbToken = 'clave-de-prueba');
      await _abrir(tester, DialogoPeliculaTmdb(estado: e));
      await tester.enterText(find.byKey(const ValueKey('tituloTmdb')), 'Película Inventada');
      await tester.enterText(find.byKey(const ValueKey('codigoTmdb')), '8412345678905');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Buscar'));
      await _esperar(tester, () => tmdb.isNotEmpty);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('codigo-tmdb-no')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('TMDb: el Depósito Legal escrito da el título de la BNE y se busca con él (portable n278)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bne = <String>[];
    peticionLibros = (uri) async {
      bne.add(uri.toString());
      return (
        codigo: 200,
        cuerpo: _marcVideo.replaceFirst(
          '<datafield ind1=" " ind2=" " tag="024">',
          '<datafield ind1=" " ind2=" " tag="017"><subfield code="a">B 20278-2005</subfield></datafield>'
              '<datafield ind1=" " ind2=" " tag="024">',
        ),
      );
    };
    final tmdb = <String>[];
    peticionTmdb = (uri, token) async {
      tmdb.add(uri.queryParameters['query'] ?? '');
      return (
        codigo: 200,
        cuerpo: jsonEncode({
          'total_results': 1,
          'results': [
            {'id': 1, 'title': 'Película Inventada', 'release_date': '2004-01-01'},
          ],
        }),
      );
    };
    final e = EstadoApp(Ajustes.enMemoria()..tmdbToken = 'clave-de-prueba');
    await _abrir(tester, DialogoPeliculaTmdb(estado: e));
    await tester.enterText(find.byKey(const ValueKey('depositoTmdb')), 'B-20278-2005');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Buscar'));
    await _esperar(tester, () => tmdb.isNotEmpty);
    await tester.pumpAndSettle();
    expect(bne, isNotEmpty);
    expect(tester.widget<TextField>(find.byKey(const ValueKey('tituloTmdb'))).controller!.text, 'Película inventada');
    expect(tester.widget<TextField>(find.byKey(const ValueKey('depositoTmdb'))).controller!.text, 'B 20278-2005');
    expect(tmdb.single, 'Película inventada');
    // Algo que no es un Depósito Legal: se dice cómo se escribe, sin buscar.
    await tester.enterText(find.byKey(const ValueKey('depositoTmdb')), 'hola');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Buscar'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('codigo-tmdb-no')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('a libros con un ISBN solo va el código', () {
    expect(medioDeCodigo('9788430524037'), MedioFoto.libro);
  });
}
