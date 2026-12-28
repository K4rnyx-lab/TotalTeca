import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/pantallas/bajar_dats.dart';
import 'package:totalteca/util/dats.dart';

/// GitHub simulado: dos DAT de No-Intro y uno de Redump. [version] cambia la huella y el contenido del de Game Boy.
List<Uri> _simularGithub({int version = 1}) {
  final pedidas = <Uri>[];
  final contenido = {
    'Nintendo - Game Boy.dat': 'clrmamepro ( name "Game Boy v$version" )',
    'Sega - Mega Drive - Genesis.dat': 'clrmamepro ( name "Mega Drive" )',
    'Sony - PlayStation.dat': 'clrmamepro ( name "PlayStation" )',
  };
  Map<String, Object> entrada(String ruta, String nombre) => {
    'name': nombre,
    'type': 'file',
    'size': contenido[nombre]!.length,
    'sha': nombre.contains('Game Boy') ? 'gb$version' : 'fijo-$nombre',
    'download_url': 'https://raw.githubusercontent.com/$repositorioDats/master/$ruta/${Uri.encodeComponent(nombre)}',
  };
  peticionDats = (uri) async {
    pedidas.add(uri);
    if (uri.host == 'api.github.com') {
      final lista = uri.path.endsWith('no-intro')
          ? [
              entrada('metadat/no-intro', 'Nintendo - Game Boy.dat'),
              entrada('metadat/no-intro', 'Sega - Mega Drive - Genesis.dat'),
              {'name': 'README.md', 'type': 'file', 'size': 3, 'sha': 'x'},
            ]
          : [entrada('metadat/redump', 'Sony - PlayStation.dat')];
      return (codigo: 200, cuerpo: utf8.encode(jsonEncode(lista)));
    }
    final nombre = Uri.decodeComponent(uri.pathSegments.last);
    return (codigo: 200, cuerpo: utf8.encode(contenido[nombre]!));
  };
  return pedidas;
}

void main() {
  test('lista de GitHub, bajar y saber qué ha cambiado', () async {
    final dir = Directory.systemTemp.createTempSync('tt_dats_');
    addTearDown(() => dir.deleteSync(recursive: true));
    _simularGithub();
    final l = await listaDatsRemotos();
    expect(l.map((d) => d.relativa), [
      'No-Intro/Nintendo - Game Boy.dat',
      'No-Intro/Sega - Mega Drive - Genesis.dat',
      'Redump/Sony - PlayStation.dat',
    ]);
    final gb = l.first;
    expect(gb.consola, 'Nintendo - Game Boy');
    expect(IndiceDats.de(dir.path).estado(gb), EstadoDat.falta);
    await bajarDat(dir.path, gb);
    final f = File(p.join(dir.path, 'No-Intro', 'Nintendo - Game Boy.dat'));
    expect(f.readAsStringSync(), contains('v1'));
    expect(IndiceDats.de(dir.path).estado(gb), EstadoDat.alDia);

    // Nueva versión en GitHub.
    _simularGithub(version: 2);
    final gb2 = (await listaDatsRemotos()).first;
    expect(IndiceDats.de(dir.path).estado(gb2), EstadoDat.nuevo);
    await bajarDat(dir.path, gb2);
    expect(f.readAsStringSync(), contains('v2'));
    expect(IndiceDats.de(dir.path).estado(gb2), EstadoDat.alDia);

    // Cambiado a mano: se ofrece otra vez.
    f.writeAsStringSync('otro contenido más largo que el original');
    expect(IndiceDats.de(dir.path).estado(gb2), EstadoDat.nuevo);
    // Un DAT del mismo nombre puesto a mano (sin índice) también se ofrece.
    final ps = File(p.join(dir.path, 'Redump', 'Sony - PlayStation.dat'))
      ..createSync(recursive: true)
      ..writeAsStringSync('a mano');
    expect(ps.existsSync(), isTrue);
    expect(IndiceDats.de(dir.path).estado((await listaDatsRemotos()).last), EstadoDat.nuevo);
  });

  test('sin conexión o con GitHub limitado, un mensaje claro', () async {
    peticionDats = (_) async => throw const SocketException('sin red');
    expect(listaDatsRemotos, throwsA(sinConexionDats));
    peticionDats = (_) async => (codigo: 403, cuerpo: utf8.encode('{}'));
    expect(listaDatsRemotos, throwsA(contains('dentro de una hora')));
  });

  test('GitHub lento: reintenta una vez y si no, lo dice en castellano (no «TimeoutException…»)', () async {
    final dir = Directory.systemTemp.createTempSync('tt_dats_t_');
    addTearDown(() => dir.deleteSync(recursive: true));
    _simularGithub();
    final d = (await listaDatsRemotos()).first;
    var veces = 0;
    peticionDats = (_) async {
      veces++;
      if (veces == 1) throw TimeoutException('lento');
      return (codigo: 200, cuerpo: utf8.encode('clrmamepro ()'));
    };
    await bajarDat(dir.path, d);
    expect(veces, 2);
    expect(IndiceDats.de(dir.path).estado(d), EstadoDat.alDia);
    peticionDats = (_) async => throw TimeoutException('lento');
    await expectLater(
      bajarDat(dir.path, d),
      throwsA(allOf(contains(d.consola), contains('tardado demasiado'), isNot(contains('Timeout')))),
    );
  });

  testWidgets('ventana: marcar, bajar y luego «Al día»', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_dats_v_');
    // En Windows un archivo recién escrito puede seguir abierto un momento (n282): no es un fallo de la prueba.
    addTearDown(() {
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException catch (_) {}
    });
    _simularGithub();
    var bajados = -1;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async => bajados = await bajarDats(c, dir.path),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.text('Nintendo - Game Boy'), findsOneWidget);
    expect(find.text('Sony - PlayStation'), findsOneWidget);
    expect(find.text('README'), findsNothing);
    expect(find.text('Nada que bajar: marca las consolas que quieras.'), findsOneWidget);

    // Filtro y marcar una consola.
    await tester.enterText(find.byKey(const ValueKey('dats-filtro')), 'game boy');
    await tester.pump();
    expect(find.text('Sony - PlayStation'), findsNothing);
    await tester.tap(find.text('Nintendo - Game Boy'));
    await tester.enterText(find.byKey(const ValueKey('dats-filtro')), '');
    await tester.pump();
    // Todos los de Redump con su botón.
    await tester.tap(find.byKey(const ValueKey('dats-todos-redump')));
    await tester.pump();
    expect(find.textContaining('Se bajarán 2'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('dats-bajar')));
    // Hasta 10 s: en el Windows de GitHub escribir los archivos tarda más que aquí (n282 falló con medio segundo).
    for (var i = 0; i < 200 && find.byKey(const ValueKey('dats-resumen')).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect(find.text('Bajados: 2.'), findsOneWidget);
    expect(File(p.join(dir.path, 'No-Intro', 'Nintendo - Game Boy.dat')).existsSync(), isTrue);
    expect(File(p.join(dir.path, 'Redump', 'Sony - PlayStation.dat')).existsSync(), isTrue);
    expect(File(p.join(dir.path, 'No-Intro', 'Sega - Mega Drive - Genesis.dat')).existsSync(), isFalse);
    expect(find.textContaining('Al día'), findsNWidgets(2));
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    expect(bajados, 2);

    // Al volver a abrir con una versión nueva del de Game Boy, sale marcado para actualizar.
    _simularGithub(version: 2);
    await tester.tap(find.text('abrir'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.textContaining('Hay versión nueva'), findsOneWidget);
    expect(find.textContaining('Se bajarán 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
