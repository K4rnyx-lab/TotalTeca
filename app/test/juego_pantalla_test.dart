// «Buscar un juego»: por título da la lista, se elige y sale la ficha con Exportar; «Buscar en más bases» pregunta a
// las que faltan; sin claves lo dice y ofrece ponerlas; en el móvil en vertical el teclado no se cierra al escribir.
// Y en las fotos: la caja de un juego se reconoce como juego, con la consola. Webs simuladas, datos inventados.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:material_ui/material_ui.dart';
import 'package:totalteca/estado.dart';
import 'package:totalteca/pantallas/juego.dart';
import 'package:totalteca/util/codigo_producto.dart';
import 'package:totalteca/util/foto_disco.dart';
import 'package:totalteca/util/juegos.dart';
import 'package:totalteca/util/libros.dart';

import 'fuentes_prueba.dart';

const _vacioBne = '<searchRetrieveResponse><records></records></searchRetrieveResponse>';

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
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

TextoFoto _texto(List<(String, double)> l) => TextoFoto(
  [for (var i = 0; i < l.length; i++) LineaTexto(l[i].$1, x: 10, y: 20.0 + i * 60, ancho: 300, alto: l[i].$2)],
  ancho: 400,
  alto: 600,
);

void main() {
  setUpAll(cargarFuentesReales);
  late List<Uri> pedidas;

  setUp(() {
    pedidas = [];
    olvidarProductos();
    olvidarTokenIgdb();
    peticionLibros = (uri) async => (codigo: 200, cuerpo: _vacioBne);
    peticionProducto = (uri, cab) async => (codigo: 404, cuerpo: '');
    peticionJuegos = (uri, {cabeceras = const {}, cuerpo}) async {
      pedidas.add(uri);
      if (uri.host == 'api.screenscraper.fr') {
        return (
          codigo: 200,
          cuerpo: jsonEncode({
            'response': {
              'jeux': [
                {
                  'id': '1',
                  'noms': [
                    {'region': 'eu', 'text': 'Aventura Inventada'},
                  ],
                  'systeme': {'text': 'Megadrive'},
                  'editeur': {'text': 'Editora Ficticia'},
                  'dates': [
                    {'region': 'eu', 'text': '1993'},
                  ],
                },
                {
                  'id': '2',
                  'noms': [
                    {'region': 'eu', 'text': 'Aventura Inventada 2'},
                  ],
                  'systeme': {'text': 'Super Nintendo'},
                },
              ],
            },
          }),
        );
      }
      if (uri.host == 'api.rawg.io') {
        return (
          codigo: 200,
          cuerpo: jsonEncode({
            'results': [
              {'name': 'Aventura Inventada 3', 'slug': 'a3'},
            ],
          }),
        );
      }
      return (codigo: 404, cuerpo: '');
    };
  });

  tearDown(() => clavesJuegosActuales = () => ClavesJuegos.compiladas);

  testWidgets('por título: lista, ficha con Exportar y «Buscar en más bases»', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final e = EstadoApp(
      Ajustes.enMemoria()
        ..abrirUltimos = false
        ..ssDevId = 'd'
        ..ssDevClave = 'c'
        ..rawgClave = 'r',
    );
    await _abrir(tester, DialogoJuego(estado: e));
    await tester.enterText(find.byKey(const ValueKey('juego-titulo')), 'Aventura Inventada');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('buscar-juego')));
    await _esperar(tester, () => find.text('Aventura Inventada 2').evaluate().isNotEmpty);
    expect(find.text('Aventura Inventada'), findsWidgets);
    expect(pedidas.where((u) => u.host == 'api.rawg.io'), isEmpty);

    await tester.tap(find.byKey(const ValueKey('mas-bases')));
    await _esperar(tester, () => find.text('Aventura Inventada 3').evaluate().isNotEmpty);
    expect(find.text('Aventura Inventada 3'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('siguiente-juego')));
    await _esperar(tester, () => find.text('Exportar').evaluate().isNotEmpty);
    expect(find.textContaining('Editora Ficticia'), findsWidgets);
    expect(find.textContaining('Mega Drive'), findsWidgets);
  });

  testWidgets('«Añadir otro juego»: la segunda ficha también trae «Añadir al catálogo…» (portable n276)', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_otro_juego');
    addTearDown(() => dir.deleteSync(recursive: true));
    final e = EstadoApp(
      Ajustes.enMemoria()
        ..abrirUltimos = false
        ..ssDevId = 'd'
        ..ssDevClave = 'c',
    );
    await tester.runAsync(() => e.abrir(p.join(dir.path, 'Juegos.tteca')));
    await _abrir(tester, DialogoJuego(estado: e, anadible: true));
    for (var vuelta = 0; vuelta < 3; vuelta++) {
      await tester.enterText(find.byKey(const ValueKey('juego-titulo')), 'Aventura Inventada');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('buscar-juego')));
      await _esperar(tester, () => find.byKey(const ValueKey('siguiente-juego')).evaluate().isNotEmpty);
      await tester.tap(find.byKey(const ValueKey('siguiente-juego')));
      await _esperar(tester, () => find.byKey(const ValueKey('anadir-juego')).evaluate().isNotEmpty);
      expect(find.byKey(const ValueKey('anadir-juego')), findsOneWidget, reason: 'vuelta ${vuelta + 1}');
      await tester.tap(find.byKey(const ValueKey('anadir-juego')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('anadir-objeto')));
      await _esperar(tester, () => find.byKey(const ValueKey('anadir-otro')).evaluate().isNotEmpty);
      await tester.tap(find.byKey(const ValueKey('anadir-otro')));
      await tester.pumpAndSettle();
    }
    expect(e.sesion.unidades, hasLength(3));
  });

  testWidgets('solo el código y ninguna base lo conoce: lo dice y pide el título (juego de PC del A55)', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final e = EstadoApp(
      Ajustes.enMemoria()
        ..abrirUltimos = false
        ..ssDevId = 'd'
        ..ssDevClave = 'c',
    );
    await _abrir(tester, DialogoJuego(estado: e));
    await tester.enterText(find.byKey(const ValueKey('juego-codigo')), '023272003883');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('buscar-juego')));
    await _esperar(tester, () => find.textContaining('no está en la Biblioteca Nacional').evaluate().isNotEmpty);
    expect(find.textContaining('El código 023272003883 no está'), findsOneWidget);
    expect(find.textContaining('pon las claves'), findsNothing);
  });

  testWidgets('sin claves: solo la BNE y «Poner las claves…»', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await _abrir(tester, DialogoJuego(estado: e, titulo: 'Nada de nada'));
    await _esperar(tester, () => find.byKey(const ValueKey('poner-claves')).evaluate().isNotEmpty);
    expect(pedidas, isEmpty);
    expect(find.byKey(const ValueKey('poner-claves')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('poner-claves')));
    await tester.pumpAndSettle();
    expect(find.text('Claves de las bases de juegos'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('clave-rawg')), ' clave-rawg ');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(e.ajustes.rawgClave, 'clave-rawg');
    expect(clavesJuegosActuales().tiene(BaseJuegos.rawg), isTrue);
  });

  testWidgets('móvil en vertical (A55): el teclado sigue abierto al escribir el título', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await _abrir(tester, DialogoJuego(estado: e));
    await tester.tap(find.byKey(const ValueKey('juego-titulo')));
    await tester.pump();
    // El teclado ocupa media pantalla: la ventana se queda baja.
    tester.view.viewInsets = const FakeViewPadding(bottom: 560);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    final campo = tester.widget<EditableText>(
      find.descendant(of: find.byKey(const ValueKey('juego-titulo')), matching: find.byType(EditableText)),
    );
    expect(campo.focusNode.hasFocus, isTrue);
    expect(tester.takeException(), isNull);
  });

  test('las fotos de la caja de un juego se reconocen como juego, con la consola y sin el PEGI', () {
    final textos = [
      _texto([('PlayStation®2', 30), ('AVENTURA INVENTADA', 80), ('PEGI 12', 20), ('Editora Ficticia', 15)]),
    ];
    final a = adivinarMedio(const [], textos);
    expect(a.medio, MedioFoto.juego);
    expect(plataformaDeTexto('PlayStation®2')?.nombre, 'PlayStation 2');
    expect(esLineaTecnicaJuego('PlayStation®2'), isTrue);
    expect(esLineaTecnicaJuego('PEGI 12'), isTrue);
    expect(esLineaTecnicaJuego('NINTENDO DS™'), isTrue);
    expect(esLineaTecnicaJuego('1-4 jugadores'), isTrue);
    expect(esLineaTecnicaJuego('AVENTURA INVENTADA'), isFalse);
    expect(esLineaTecnicaJuego('Aventura™ Inventada'), isFalse);
  });
}
