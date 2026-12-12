// Ayuda: el texto se lee bien, los enlaces e imágenes existen, F1 abre el tema de la pantalla
// y el buscador encuentra sin tildes.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/ayuda/texto_ayuda.dart';
import 'package:totalteca/pantallas/ayuda.dart';

List<TemaAyuda> leerTemas() {
  final dir = Directory('assets/ayuda');
  return [
    for (final f in dir.listSync().whereType<File>().where((f) => f.path.endsWith('.md')))
      TemaAyuda.desdeArchivo(p.basename(f.path), f.readAsStringSync()),
  ]..sort((a, b) => a.orden.compareTo(b.orden));
}

void main() {
  test('Markdown sencillo: títulos, listas, tablas, imágenes, negrita y enlaces', () {
    final b = analizarAyuda('''
# Título

Texto con **negrita** y un [enlace](#otro).

1. Uno
   - Dentro
2. Dos

| A | B |
|---|---|
| x | y |

![Pie](capturas/a.png)
''');
    expect(b[0], isA<Titulo>());
    final par = b[1] as Parrafo;
    expect(par.trozos.where((t) => t.negrita).single.texto, 'negrita');
    expect(par.trozos.where((t) => t.enlace != null).single.enlace, 'otro');
    final l = b[2] as Lista;
    expect([for (final e in l.elementos) (e.nivel, e.numero)], [(0, 1), (1, null), (0, 2)]);
    expect((b[3] as Tabla).filas.length, 2);
    expect((b[4] as Imagen).ruta, 'capturas/a.png');
  });

  test('todos los temas: título, enlaces que llevan a un tema y capturas que existen', () {
    final temas = leerTemas();
    expect(temas.length, greaterThanOrEqualTo(15));
    final ids = {for (final t in temas) t.id};
    expect(ids.length, temas.length, reason: 'ids repetidos');
    for (final t in temas) {
      expect(t.titulo, isNot(t.id), reason: '${t.id} sin «# Título»');
      for (final b in t.bloques) {
        final trozos = switch (b) {
          Titulo(:final trozos) || Parrafo(:final trozos) => trozos,
          Lista(:final elementos) => [for (final e in elementos) ...e.trozos],
          Tabla(:final filas) => [
            for (final f in filas)
              for (final c in f) ...c,
          ],
          Imagen() => const <Trozo>[],
        };
        for (final x in trozos.where((x) => x.enlace != null)) {
          expect(ids, contains(x.enlace), reason: 'enlace roto en ${t.id}: ${x.enlace}');
        }
        if (b is Imagen && const bool.fromEnvironment('COMPROBAR_CAPTURAS', defaultValue: true)) {
          expect(File('assets/ayuda/${b.ruta}').existsSync(), isTrue, reason: 'falta ${b.ruta} (${t.id})');
        }
      }
    }
    // Cada pantalla tiene su tema (F1).
    for (final id in [
      'bienvenida',
      'inicio',
      'ventana',
      'buscar',
      'duplicados',
      'estadisticas',
      'prestamos',
      'informes',
    ]) {
      expect(ids, contains(id));
    }
  });

  test('buscar en la ayuda: sin tildes, todas las palabras, el título cuenta más', () {
    final temas = leerTemas();
    final r = buscarEnAyuda(temas, 'musicbrainz carátula');
    expect(r, isNotEmpty);
    // «Añadir» (datos de MusicBrainz al leer un CD) y «Organizar» (Propiedades: Guardar carátula), los primeros.
    expect(r.take(2).map((x) => x.tema.id), containsAll(['anadir', 'organizar']));
    expect(buscarEnAyuda(temas, 'duplicados').first.tema.id, 'duplicados');
    expect(buscarEnAyuda(temas, 'palabraquenoexiste'), isEmpty);
  });

  testWidgets('ventana de ayuda: abre el tema pedido, enlaces, atrás y buscador', (tester) async {
    tester.view.physicalSize = const Size(1024, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final temas = leerTemas();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VentanaAyuda(temas: temas, inicial: 'bienvenida'),
        ),
      ),
    );
    expect(find.text('Bienvenida'), findsWidgets);
    // Un enlace lleva a su tema y «Atrás» vuelve.
    // El enlace «Buscar» del texto (el índice no lo ha construido aún: está más abajo).
    final enlace = find.text('Buscar').last;
    await tester.ensureVisible(enlace);
    await tester.pumpAndSettle();
    await tester.tap(enlace);
    await tester.pumpAndSettle();
    expect(find.text('Cómo escribir la búsqueda'), findsOneWidget);
    await tester.tap(find.byTooltip('Atrás'));
    await tester.pumpAndSettle();
    expect(find.text('Primeros pasos'), findsOneWidget);
    // Buscador.
    await tester.enterText(find.byKey(const Key('buscar-ayuda')), 'prestamo');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Préstamos y ubicaciones').first);
    await tester.pumpAndSettle();
    expect(find.text('Exportar e importar'), findsOneWidget);
  });

  testWidgets('ventana de ayuda: el texto se selecciona (Ctrl+A) y se copia con Ctrl+C', (tester) async {
    // Como en el programa (Windows), aquí y en la compilación de GitHub.
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1024, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    String? copiado;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (llamada) async {
      if (llamada.method == 'Clipboard.setData') copiado = (llamada.arguments as Map)['text'] as String?;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VentanaAyuda(temas: leerTemas(), inicial: 'bienvenida'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // Un clic en el texto (lo deja con el foco) y Ctrl+A: todo el tema seleccionado.
    await tester.tapAt(tester.getCenter(find.text('Primeros pasos')), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft, platform: 'windows');
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA, platform: 'windows');
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft, platform: 'windows');
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft, platform: 'windows');
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC, platform: 'windows');
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft, platform: 'windows');
    await tester.pumpAndSettle();
    expect(copiado, isNotNull);
    expect(copiado, allOf(contains('Primeros pasos'), contains('Esta ayuda')));
  });
}
