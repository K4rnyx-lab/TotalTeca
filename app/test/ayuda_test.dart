// Ayuda: el texto se lee bien, los enlaces e imágenes existen, F1 abre el tema de la pantalla
// y el buscador encuentra sin tildes.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/ayuda/texto_ayuda.dart';
import 'package:totalteca/pantallas/ayuda.dart';

List<TemaAyuda> leerTemas([String carpeta = 'assets/ayuda', bool tactil = false]) {
  final dir = Directory(carpeta);
  return [
    for (final f in dir.listSync().whereType<File>().where((f) => f.path.endsWith('.md')))
      if (TemaAyuda.esDelSistema(f.readAsStringSync(), tactil: tactil))
        TemaAyuda.desdeArchivo(p.basename(f.path), f.readAsStringSync(), tactil: tactil),
  ]..sort((a, b) => a.orden.compareTo(b.orden));
}

/// Palabras del ratón y del teclado que no pueden quedar en la ayuda de Android.
final _soloRaton = {
  'es': RegExp(
    r'\b(clic|doble clic|botón derecho|ratón|Mayús|Supr|(?<!No-)Intro|teclado|tecla|F\d+|Esc|Tab|AvPág|RePág)\b|\b(Ctrl|Alt)\s*\+',
  ),
  'en': RegExp(
    r'\b(click|double-click|right-click|right click|mouse|Shift|Delete key|keyboard|F\d+|Esc|Tab key|Page Up|Page Down)\b|\b(Ctrl|Alt)\s*\+',
  ),
};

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

  test('ayuda en inglés: los mismos temas, enlaces y capturas que en castellano, y traducida', () {
    final es = leerTemas();
    final en = leerTemas('assets/ayuda/en');
    expect([for (final t in en) t.id], [for (final t in es) t.id], reason: 'mismos temas y en el mismo orden');
    final ids = {for (final t in en) t.id};
    List<Trozo> trozos(Bloque b) => switch (b) {
      Titulo(:final trozos) || Parrafo(:final trozos) => trozos,
      Lista(:final elementos) => [for (final e in elementos) ...e.trozos],
      Tabla(:final filas) => [
        for (final f in filas)
          for (final c in f) ...c,
      ],
      Imagen() => const <Trozo>[],
    };
    for (var i = 0; i < en.length; i++) {
      final te = en[i], ts = es[i];
      expect(te.titulo, isNot(ts.titulo), reason: '${te.id}: título sin traducir');
      for (final b in te.bloques) {
        for (final x in trozos(b).where((x) => x.enlace != null)) {
          expect(ids, contains(x.enlace), reason: 'enlace roto en en/${te.id}: ${x.enlace}');
        }
      }
      // Las mismas capturas (se usan las de inglés y, si faltan, las de castellano).
      List<String> imagenes(TemaAyuda t) => [for (final b in t.bloques.whereType<Imagen>()) b.ruta];
      expect(imagenes(te), imagenes(ts), reason: '${te.id}: capturas distintas');
      // Mismos enlaces (a los mismos temas), para que la ayuda se recorra igual en los dos idiomas.
      Set<String> enlaces(TemaAyuda t) => {
        for (final b in t.bloques)
          for (final x in trozos(b).where((x) => x.enlace != null)) x.enlace!,
      };
      expect(enlaces(te), enlaces(ts), reason: '${te.id}: enlaces distintos');
      // Nada en castellano, salvo los nombres que se guardan así en los dos idiomas (comillas o negrita).
      final texto = File(
        'assets/ayuda/en/${te.orden.toString().padLeft(2, '0')}-${te.id}.md',
      ).readAsStringSync().replaceAll(RegExp(r'“[^”]*”|\*\*[^*]*\*\*'), '');
      expect(
        RegExp(r'\b(el|los|las|que|para|una|pulsa|archivo|unidad|catálogo)\b', caseSensitive: false).hasMatch(texto),
        isFalse,
        reason: '${te.id}: queda texto en castellano',
      );
    }
    expect(buscarEnAyuda(en, 'duplicates').first.tema.id, 'duplicados');
    expect(buscarEnAyuda(en, 'musicbrainz cover').take(3).map((x) => x.tema.id), contains('anadir'));
  });

  test('ayuda de Android: textos del dedo, sin ratón ni teclado, y los mismos temas en los dos idiomas', () {
    expect(paraSistema('a {{haz clic|toca}} b', tactil: true), 'a toca b');
    expect(paraSistema('a {{haz clic|toca}} b', tactil: false), 'a haz clic b');
    expect(paraSistema('x\n::: pc\nsolo pc\n:::\n::: tactil\nsolo dedo\n:::\ny', tactil: true), 'x\nsolo dedo\ny');
    expect(paraSistema('x\n::: pc\nsolo pc\n:::\n::: tactil\nsolo dedo\n:::\ny', tactil: false), 'x\nsolo pc\ny');
    // Los pasos se vuelven a numerar al quitar los del otro sistema.
    expect(paraSistema('1. a\n::: pc\n2. b\n:::\n3. c\n\n1. d', tactil: true), '1. a\n2. c\n\n1. d');
    expect(paraSistema('1. a\n::: pc\n2. b\n:::\n3. c', tactil: false), '1. a\n2. b\n3. c');
    expect(TemaAyuda.esDelSistema('<!-- solo pc -->\n# A', tactil: true), isFalse);
    expect(TemaAyuda.esDelSistema('<!-- solo tactil -->\n# A', tactil: true), isTrue);
    for (final (idioma, carpeta) in [('es', 'assets/ayuda'), ('en', 'assets/ayuda/en')]) {
      for (final tactil in [false, true]) {
        final temas = leerTemas(carpeta, tactil);
        final ids = {for (final t in temas) t.id};
        for (final t in temas) {
          final texto = t.textoPlano;
          expect(texto.contains('{{') || texto.contains(':::'), isFalse, reason: '$idioma/${t.id}: marca sin cerrar');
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
              expect(ids, contains(x.enlace), reason: 'enlace roto en $idioma/${t.id} (táctil: $tactil): ${x.enlace}');
            }
            if (b is Imagen && const bool.fromEnvironment('COMPROBAR_CAPTURAS', defaultValue: true)) {
              expect(File('assets/ayuda/${b.ruta}').existsSync(), isTrue, reason: 'falta ${b.ruta} (${t.id})');
            }
          }
          if (tactil) {
            // El nombre de la opción «Casillas… (con un ratón conectado)» sí habla del ratón, a propósito.
            final m = _soloRaton[idioma]!.firstMatch(
              texto.replaceAll(
                RegExp(r'Casillas al pasar el ratón[^.]*ratón conectado|Checkboxes when hovering[^.]*mouse'),
                '',
              ),
            );
            expect(
              m,
              isNull,
              reason:
                  '$idioma/${t.id}: «${m?.group(0)}» en la ayuda de Android: '
                  '«${texto.substring((m?.start ?? 0) - 40 < 0 ? 0 : m!.start - 40, ((m?.end ?? 0) + 40).clamp(0, texto.length))}»',
            );
          }
        }
      }
      // Los mismos temas en castellano y en inglés también en Android.
    }
    expect(
      [for (final t in leerTemas('assets/ayuda/en', true)) t.id],
      [for (final t in leerTemas('assets/ayuda', true)) t.id],
    );
  });

  test('buscar en la ayuda: sin tildes, todas las palabras, el título cuenta más', () {
    final temas = leerTemas();
    final r = buscarEnAyuda(temas, 'musicbrainz carátula');
    expect(r, isNotEmpty);
    // «Añadir» (datos de MusicBrainz al leer un CD) y «Organizar» (Propiedades: Guardar carátula), entre los
    // primeros (con «Consulta rápida», que también enseña la carátula al leer un CD).
    expect(r.take(3).map((x) => x.tema.id), containsAll(['anadir', 'organizar']));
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
    // El enlace «Buscar» de «Ver Buscar.» (es parte del párrafo: se pulsa sobre esa palabra).
    final parrafo = find.textContaining('Ver Buscar.', findRichText: true);
    await tester.ensureVisible(parrafo);
    await tester.pumpAndSettle();
    await tester.tapOnText(find.textRange.ofSubstring('Buscar.').first);
    await tester.pump(const Duration(milliseconds: 500));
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

  testWidgets('ventana de ayuda: el texto del tema está en una zona seleccionable', (tester) async {
    // El arrastre con el ratón se comprueba a mano en Windows (en la máquina de GitHub el gesto
    // simulado no llega a seleccionar; en Propiedades, la misma pieza sí se prueba arrastrando).
    tester.view.physicalSize = const Size(1024, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VentanaAyuda(temas: leerTemas(), inicial: 'bienvenida'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byType(SelectionArea), matching: find.byType(ContenidoAyuda)), findsOneWidget);
    expect(find.descendant(of: find.byType(SelectionArea), matching: find.text('Primeros pasos')), findsOneWidget);
  });
}
