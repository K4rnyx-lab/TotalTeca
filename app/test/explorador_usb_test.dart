// Explorador de carpetas de Android con un pendrive NTFS que lee TotalTeca por USB (P605 con la APK 30: NTFS1 no
// salía en «Añadir carpetas…» de la Consulta rápida).
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/nucleo/catalogo.dart';
import 'package:totalteca/pantallas/carpetas_android.dart';
import 'package:totalteca/util/lectores_usb.dart';

Future<void> esperar(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
  }
}

void main() {
  testWidgets('el pendrive NTFS sale en el explorador y se entra en sus carpetas', (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('totalteca/unidades'),
      (c) async => c.method == 'volumenes' ? <Object?>[] : null,
    );
    final dir = Directory.systemTemp.createTempSync('tt_explorador_usb_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final img = File(p.join(dir.path, 'pendrive.img'))
      ..writeAsBytesSync(gzip.decode(File('../core/tests/discos/mbr.img.gz').readAsBytesSync()));
    final raiz = LectoresUsb.raizDe(9003);
    expect(Catalogo.conectarDiscoPrueba(raiz, img.path), [raiz]);
    addTearDown(() => Catalogo.desconectarLectorUsb(raiz));

    String? elegida = 'sin elegir';
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async => elegida = await showDialog<String>(
                  context: context,
                  builder: (_) => exploradorCarpetasPrueba(boton: 'Elegir'),
                ),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await esperar(tester);
    expect(find.text('NTFS PRUEBA'), findsOneWidget);

    await tester.tap(find.text('NTFS PRUEBA'));
    await esperar(tester);
    expect(find.text('Música'), findsOneWidget);

    await tester.tap(find.text('Música'));
    await esperar(tester);
    expect(find.text('NTFS PRUEBA › Música'), findsOneWidget);
    expect(find.text('Álbum Ñandú'), findsOneWidget);

    await tester.tap(find.text('Elegir'));
    await tester.pumpAndSettle();
    expect(elegida, '$raiz/Música');
  });
}
