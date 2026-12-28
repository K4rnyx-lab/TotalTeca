// «Buscar disco en MusicBrainz»: añadir un CD de audio sin tenerlo en el lector. musicbrainz.org no se
// puede alcanzar desde el entorno de desarrollo: las respuestas son JSON de ejemplo escrito aquí.
//   TOTALTECA_LIB=../build/libtotalteca.so flutter test test/disco_musicbrainz_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/nucleo/catalogo.dart';
import 'package:totalteca/nucleo/ffi.dart';
import 'package:totalteca/pantallas/disco_musicbrainz.dart';
import 'package:totalteca/pantallas/iconos.dart';
import 'package:totalteca/util/formato.dart';
import 'package:totalteca/util/musicbrainz.dart';

import 'fuentes_prueba.dart';

/// Respuesta de ejemplo de `/ws/2/release?query=…` (recortada, con la forma de la de verdad).
final busqueda = <String, dynamic>{
  'created': '2026-12-13T10:00:00.000Z',
  'count': 120,
  'offset': 0,
  'releases': [
    {
      'id': 'r-doble',
      'score': 100,
      'title': 'Álbum doble',
      'status': 'Official',
      'disambiguation': 'remasterizado',
      'artist-credit': [
        {
          'name': 'Ana',
          'joinphrase': ' & ',
          'artist': {'id': 'a1', 'name': 'Ana'},
        },
        {
          'name': 'Luis',
          'artist': {'id': 'a2', 'name': 'Luis'},
        },
      ],
      'date': '1999-05-01',
      'country': 'ES',
      'barcode': '8435000000017',
      'label-info': [
        {
          'catalog-number': 'X1',
          'label': {'id': 'l1', 'name': 'Sello'},
        },
      ],
      'track-count': 5,
      'media': [
        {'format': 'CD', 'disc-count': 1, 'track-count': 3},
        {'format': 'CD', 'disc-count': 1, 'track-count': 2},
      ],
    },
    {
      'id': 'r-vinilo',
      'title': 'Álbum doble',
      'artist-credit': [
        {'name': 'Ana & Luis'},
      ],
      'date': '1999',
      'media': [
        {'format': '12" Vinyl', 'track-count': 5},
        {'format': 'DVD-Video', 'track-count': 1},
      ],
    },
  ],
};

/// Respuesta de ejemplo de `/ws/2/release/r-doble?inc=recordings+artist-credits+release-groups+genres+labels`.
final edicion = <String, dynamic>{
  'id': 'r-doble',
  'title': 'Álbum doble',
  'date': '1999-05-01',
  'country': 'ES',
  'barcode': '8435000000017',
  'artist-credit': [
    {'name': 'Ana', 'joinphrase': ' & '},
    {'name': 'Luis'},
  ],
  'genres': [
    {'name': 'pop', 'count': 1},
    {'name': 'rock', 'count': 4},
  ],
  'release-group': {'first-release-date': '1998-01-01'},
  'media': [
    {
      'position': 1,
      'format': 'CD',
      'title': '',
      'track-count': 3,
      'tracks': [
        {'position': 1, 'number': '1', 'title': 'Uno', 'length': 225000},
        {
          'position': 2,
          'number': '2',
          'title': 'Dos',
          'length': 1000,
          'artist-credit': [
            {'name': 'Invitada'},
          ],
        },
        {
          'position': 3,
          'number': '3',
          'title': 'Tres: ¿qué?',
          'recording': {'title': 'Tres', 'length': 500},
        },
      ],
    },
    {
      'position': 2,
      'format': 'CD',
      'title': 'Extras',
      'track-count': 2,
      'tracks': [
        {'position': 1, 'title': 'Cuatro', 'length': 60000},
        {'position': 2, 'title': 'Cinco', 'length': 120000},
      ],
    },
  ],
};

/// Sustituye la red por estas respuestas (y anota las direcciones pedidas).
List<Uri> respuestasFalsas({bool sinRed = false, int codigo = 200}) {
  final pedidas = <Uri>[];
  pausaMB = Duration.zero;
  esperasReintentoMB = const [Duration.zero, Duration.zero, Duration.zero];
  esperasFalloRedMB = const [Duration.zero];
  peticionMB = (uri) async {
    pedidas.add(uri);
    if (sinRed) throw const SocketException('Sin red');
    if (codigo != 200) return (codigo: codigo, cuerpo: '');
    final j = uri.path.endsWith('/release') ? busqueda : edicion;
    return (codigo: 200, cuerpo: jsonEncode(j));
  };
  return pedidas;
}

/// Solo dentro del diálogo (la ventana también tiene, por ejemplo, el módulo «Buscar»).
Finder enDialogo(Finder f) => find.descendant(of: find.byType(DialogoDiscoMusicBrainz), matching: f);

void main() {
  test('convierte la respuesta de una búsqueda', () {
    final l = edicionesDesdeJson(busqueda);
    expect(l, hasLength(2));
    final e = l.first;
    expect(e.id, 'r-doble');
    expect(e.nombre, 'Ana & Luis - Álbum doble');
    expect(e.anio, '1999');
    expect(e.pais, 'ES');
    expect(e.formato, '2×CD');
    expect(e.pistas, 5);
    expect(e.discos, 2);
    expect(e.codigoBarras, '8435000000017');
    expect(e.aclaracion, 'remasterizado');
    expect(e.sello, 'Sello');
    expect(e.caratula, 'https://coverartarchive.org/release/r-doble/front-250');
    expect(l[1].formato, '12" Vinyl + DVD-Video');
    expect(l[1].pistas, 6); // sin «track-count» de la edición: la suma de sus discos
    expect(formatoMedios(const [{}, {}]), '');
  });

  test('nombre de la unidad: «Artista - Álbum - Año», con mayúscula en cada palabra', () {
    expect(
      nombreUnidadMB('los secretos', 'grandes éxitos (en directo)', '1996'),
      'Los Secretos - Grandes Éxitos (En Directo) - 1996',
    );
    expect(nombreUnidadMB('', 'Recopilatorio', ''), 'Recopilatorio');
    expect(nombreUnidadMB('AC/DC', 'back in black', ''), 'AC/DC - Back In Black');
  });

  test('orden natural por nombre (1 = 01, 2 antes que 10)', () {
    final l = ['Pista 10', 'pista 2', 'Pista 01', 'Pista 1b', 'Pista 003'];
    l.sort(compararNombres);
    expect(l, ['Pista 01', 'Pista 1b', 'pista 2', 'Pista 003', 'Pista 10']);
    expect(compararNombres('CD 9', 'cd 10'), lessThan(0));
  });

  test('consultas para MusicBrainz', () {
    expect(
      consultaArtistaAlbum(' Queen ', 'A Night at the Opera'),
      'artist:"Queen" AND release:"A Night at the Opera"',
    );
    expect(consultaArtistaAlbum('', 'Disco "raro"'), r'release:"Disco \"raro\""');
    expect(consultaArtistaAlbum('AC\\DC', ''), r'artist:"AC\\DC"');
    expect(consultaArtistaAlbum(' ', ''), '');
    expect(consultaCodigoBarras('8 435000-000017'), 'barcode:8435000000017');
    // UPC-A y EAN-13 con 0 delante son el mismo código: se buscan las dos formas.
    expect(consultaCodigoBarras('724384960650'), 'barcode:(724384960650 OR 0724384960650)');
    expect(consultaCodigoBarras('0724384960650'), 'barcode:(0724384960650 OR 724384960650)');
    expect(limpiarCodigoBarras(' - '), '');
  });

  test('convierte una edición con dos discos', () {
    final d = discosDeEdicion(edicion);
    expect(d, hasLength(2));
    expect(d[0].nombre, 'Ana & Luis - Álbum doble');
    expect(d[0].anio, '1999');
    expect(d[0].genero, 'Rock');
    expect(d[0].codigoBarras, '8435000000017');
    expect([d[0].disco, d[0].discos, d[1].disco], [1, 2, 2]);
    expect(d[0].pistas.map((x) => x.ms), [225000, 1000, 500]); // la 3, con la duración de la grabación
    expect(d[0].pistas[1].artista, 'Invitada');
    expect(d[1].pistas.map((x) => x.titulo), ['Cuatro', 'Cinco']);
    expect(formatosDeEdicion(edicion), ['CD', 'CD']);
    expect(nombreDiscoMB('A - B', d[1]), 'A - B (CD 2)');
    expect(nombreDiscoMB('A - B', d[1], formato: 'DVD-Video'), 'A - B (Disco 2)');
  });

  test('búsqueda y edición por la «red» (respuestas falsas), sin conexión y servidor ocupado', () async {
    final pedidas = respuestasFalsas();
    final b = await buscarEdiciones(consultaArtistaAlbum('Ana', 'Álbum doble'));
    expect(b.problema, isEmpty);
    expect(b.total, 120);
    expect(b.ediciones.first.id, 'r-doble');
    expect(pedidas.single.host, 'musicbrainz.org');
    expect(pedidas.single.queryParameters['query'], 'artist:"Ana" AND release:"Álbum doble"');
    expect(pedidas.single.queryParameters['fmt'], 'json');
    final e = await pedirEdicion('r-doble');
    expect(e.discos, hasLength(2));
    expect(e.titulos, ['', 'Extras']);
    expect(pedidas.last.path, '/ws/2/release/r-doble');
    expect(pedidas.last.queryParameters['inc'], contains('recordings'));

    final intentos = respuestasFalsas(sinRed: true);
    final sinRed = await buscarEdiciones('barcode:1');
    expect(intentos, hasLength(2), reason: 'un fallo de red se reintenta solo');
    expect(sinRed.problema, startsWith(sinConexionMB));
    expect(sinRed.problema, contains('Motivo: sin conexión'));
    expect((await pedirEdicion('x')).problema, startsWith(sinConexionMB));
    final ocupado = respuestasFalsas(codigo: 503);
    expect((await buscarEdiciones('barcode:1')).problema, contains('ocupado'));
    expect(ocupado, hasLength(4), reason: 'una petición y tres reintentos');
    // El siguiente paso de una búsqueda en cadena ya no vuelve a empezar los reintentos (portable n276).
    final siguiente = respuestasFalsas(codigo: 503);
    expect((await buscarEdiciones('catno:1')).problema, contains('ocupado'));
    expect(siguiente, hasLength(1), reason: 'los reintentos se comparten mientras siga ocupado');
    // Si al reintentar ya responde, no se nota nada.
    var veces = 0;
    reiniciarReintentosMB();
    peticionMB = (uri) async => ++veces < 3 ? (codigo: 503, cuerpo: '') : (codigo: 200, cuerpo: jsonEncode(busqueda));
    expect((await buscarEdiciones('barcode:1')).problema, isEmpty);
    expect(veces, 3);
    expect((await buscarEdiciones('')).problema, isNotEmpty);
    // Saturado: unas veces «ocupado» y otras sin respuesta (24/12/2026): se sigue reintentando y se dice «ocupado».
    veces = 0;
    reiniciarReintentosMB();
    peticionMB = (uri) async {
      if ((++veces).isOdd) return (codigo: 503, cuerpo: '');
      throw const SocketException('Connection reset by peer');
    };
    final saturado = await buscarEdiciones('barcode:1');
    expect(saturado.problema, contains('ocupado'));
    expect(veces, 4, reason: 'una petición y tres reintentos, también tras los cortes');
    veces = 0;
    reiniciarReintentosMB();
    peticionMB = (uri) async {
      if (++veces == 1) return (codigo: 503, cuerpo: '');
      if (veces == 2) throw const SocketException('Connection reset by peer');
      return (codigo: 200, cuerpo: jsonEncode(busqueda));
    };
    expect((await buscarEdiciones('barcode:1')).problema, isEmpty);
  });

  test('se espera entre peticiones (una por segundo como mucho)', () async {
    respuestasFalsas();
    pausaMB = const Duration(milliseconds: 300);
    final reloj = Stopwatch()..start();
    await Future.wait([buscarEdiciones('barcode:1'), buscarEdiciones('barcode:2'), pedirEdicion('r-doble')]);
    expect(reloj.elapsedMilliseconds, greaterThanOrEqualTo(590));
    pausaMB = Duration.zero;
  });

  group('con el núcleo', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('tt_disco_mb_'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('crea las unidades con pistas, duraciones, datos y código de barras, y se deshace de una vez', () async {
      final c = await Catalogo.abrir(p.join(dir.path, 'Prueba.tteca'));
      addTearDown(c.cerrar);
      final d = discosDeEdicion(edicion);
      final ids = await crearUnidadesMB(c, [
        (disco: d[0], nombre: nombreDiscoMB(d[0].nombre, d[0])),
        (disco: d[1], nombre: nombreDiscoMB(d[1].nombre, d[1])),
      ], grupoNuevo: grupoMusicaMB);
      expect(ids, hasLength(2));
      expect(c.historial.deshacer, 'Añadir 2 discos');

      final grupos = c.grupos();
      final musica = grupos.singleWhere((g) => g.nombre == 'Música');
      expect(grupoMusicaDe(grupos), musica.id);
      expect(musica.unidadesDirectas, ids);

      final us = {for (final u in c.unidades()) u.id: u};
      final u1 = us[ids[0]]!;
      expect(u1.nombre, 'Ana & Luis - Álbum doble (CD 1)');
      expect(us[ids[1]]!.nombre, 'Ana & Luis - Álbum doble (CD 2)');
      expect(u1.tipoSoporte, 5);
      expect(u1.serie, isEmpty);
      expect(u1.rutaOrigen, isEmpty);
      expect(u1.codigoBarras, '8435000000017');
      expect(u1.archivos, 3);
      // 225 s × 176 400 + 1 s × 176 400 + 0,5 s (38 sectores de 2352 bytes).
      expect(u1.usado, 225 * 176400 + 176400 + 38 * 2352);

      final pistas = c.contenido(ids[0], null);
      expect(pistas.map((x) => x.nombre), ['01 - Uno', '02 - Dos', '03 - Tres- ¿qué-']);
      expect(pistas.map((x) => x.duracion), [225000, 1000, 500]);
      expect(pistas.first.tamano, 225 * 176400);
      expect(pistas.first.extension, 'cda');
      expect(iconoEntrada(pistas.first), Icons.music_note);
      final m = pistas[1].multimedia;
      expect(
        [m.titulo, m.artista, m.album, m.anio, m.genero, m.idMusicBrainz],
        ['Dos', 'Invitada', 'Álbum doble', '1999', 'Rock', 'r-doble'],
      );
      expect(c.contenido(ids[1], null).map((x) => x.nombre), ['01 - Cuatro', '02 - Cinco']);

      // Ctrl+Z quita las dos unidades y el grupo nuevo a la vez.
      await c.deshacer();
      expect(c.unidades(), isEmpty);
      expect(c.grupos(), isEmpty);
    });

    test('en un grupo dado y sin pistas: error sin dejar nada', () async {
      final c = await Catalogo.abrir(p.join(dir.path, 'Prueba.tteca'));
      addTearDown(c.cerrar);
      final g = c.crearGrupo('Discos');
      final d = discosDeEdicion(edicion);
      final ids = await crearUnidadesMB(c, [(disco: d[1], nombre: 'Solo el segundo')], grupo: g);
      expect(c.grupos().single.unidadesDirectas, ids);
      expect(c.unidades().single.nombre, 'Solo el segundo');

      final vacio = discosDeEdicion({
        'id': 'v',
        'title': 'Vacío',
        'media': [
          {'position': 1, 'tracks': []},
        ],
      }).single;
      await expectLater(
        crearUnidadesMB(c, [(disco: vacio, nombre: 'Vacío')], grupoNuevo: grupoMusicaMB),
        throwsA(isA<ErrorNucleo>()),
      );
      expect(c.unidades(), hasLength(1));
      expect(c.grupos(), hasLength(1)); // el grupo «Música» se ha deshecho
    });
  });

  group('pantalla', () {
    setUpAll(cargarFuentesReales);

    for (final escala in [1.0, 1.3]) {
      testWidgets('buscar, elegir y añadir a 800×600 sin que nada se salga (texto $escala)', (tester) async {
        respuestasFalsas();
        debugDefaultTargetPlatformOverride = TargetPlatform.windows;
        tester.view.physicalSize = const Size(800, 600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        // Un desbordamiento (o cualquier otro error de Flutter) hace fallar la prueba.
        final dir = Directory.systemTemp.createTempSync('tt_disco_mb_pant_');
        final e = EstadoApp(
          Ajustes.enMemoria()
            ..abrirUltimos = false
            ..escalaTexto = escala,
        );
        await tester.pumpWidget(TotalTecaApp(estado: e));
        await tester.runAsync(() => e.abrir(p.join(dir.path, 'Prueba.tteca')));
        e.verCatalogo();
        await tester.pump();

        final ctx = tester.element(find.byType(Scaffold).first);
        int? creada = -1;
        anadirDiscoMusicBrainz(ctx, e).then((id) => creada = id);
        await tester.pumpAndSettle();
        expect(find.text('Buscar disco en MusicBrainz'), findsOneWidget);

        await tester.enterText(find.byKey(const ValueKey('artista')), 'Ana');
        await tester.enterText(find.byKey(const ValueKey('album')), 'Álbum doble');
        await tester.pump();
        await tester.tap(enDialogo(find.text('Buscar')));
        await tester.pumpAndSettle();
        expect(find.textContaining('MusicBrainz tiene 120 ediciones'), findsOneWidget);
        expect(find.textContaining('2×CD'), findsOneWidget);

        // El código de barras también se puede buscar.
        await tester.tap(enDialogo(find.text('Código de barras')));
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(const ValueKey('codigo')), '8435000000017');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(find.textContaining('remasterizado'), findsOneWidget);

        await tester.tap(enDialogo(find.text('Siguiente')));
        await tester.pumpAndSettle();
        expect(find.textContaining('Esta edición tiene 2 discos'), findsOneWidget);
        // Solo el primer disco.
        await tester.ensureVisible(find.byType(Checkbox).last);
        await tester.tap(find.byType(Checkbox).last);
        await tester.pumpAndSettle();
        // Nombre propuesto: «Artista - Álbum - Año», con mayúscula en cada palabra (pedido por el usuario).
        expect(
          tester.widget<TextField>(find.byKey(const ValueKey('nombre'))).controller!.text,
          'Ana & Luis - Álbum Doble - 1999',
        );
        // Con texto grande, además, en un grupo nuevo con otro nombre.
        final grupoNuevo = escala > 1;
        if (grupoNuevo) {
          await tester.ensureVisible(find.byKey(const ValueKey('grupo')));
          await tester.tap(find.byKey(const ValueKey('grupo')));
          await tester.pumpAndSettle();
          expect(find.text('Sin grupo').last, findsOneWidget);
          await tester.tap(find.text('Grupo nuevo…').last);
          await tester.pumpAndSettle();
          // Sin nombre, no se puede añadir.
          expect(
            tester
                .widget<FilledButton>(find.ancestor(of: find.text('Añadir'), matching: find.byType(FilledButton)))
                .onPressed,
            isNull,
          );
          await tester.enterText(find.byKey(const ValueKey('nombreGrupo')), 'Bandas sonoras');
          await tester.pump();
        }
        // El catálogo también se elige aquí, con «Abrir otro catálogo…» y «Catálogo nuevo…», como en películas,
        // libros y juegos (pedido por el usuario el 26/12/2026).
        final campoCatalogo = find.byWidgetPredicate(
          (w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('catalogo-mb'),
        );
        await tester.ensureVisible(campoCatalogo);
        await tester.tap(campoCatalogo);
        await tester.pumpAndSettle();
        expect(find.text('Abrir otro catálogo…'), findsOneWidget);
        expect(find.text('Catálogo nuevo…'), findsOneWidget);
        await tester.tap(find.text('Prueba').last);
        await tester.pumpAndSettle();
        await tester.tap(enDialogo(find.text('Añadir')));
        await tester.pumpAndSettle();

        // «¿Añadir otro?» (como CD Bank): «Añadir otro disco» vuelve a la búsqueda; Esc allí termina sin añadir más.
        expect(find.textContaining('¿Quieres añadir otro?'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const ValueKey('anadir-otro')));
        await tester.pumpAndSettle();
        expect(find.text('Buscar disco en MusicBrainz'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();

        expect(find.text('Buscar disco en MusicBrainz'), findsNothing);
        final u = e.unidades.single;
        expect(creada, u.id);
        expect(u.nombre, 'Ana & Luis - Álbum Doble - 1999 (CD 1)');
        expect(e.grupos.single.nombre, grupoNuevo ? 'Bandas sonoras' : 'Música');
        expect((e.seleccion as NodoUnidad).id, u.id);
        expect(e.catalogo!.historial.deshacer, 'Añadir «Ana & Luis - Álbum Doble - 1999 (CD 1)»');

        // Esc cierra el diálogo sin añadir nada (también con el cursor en un cuadro de texto).
        int? otra = -1;
        anadirDiscoMusicBrainz(ctx, e).then((id) => otra = id);
        await tester.pumpAndSettle();
        expect(find.text('Buscar disco en MusicBrainz'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('Buscar disco en MusicBrainz'), findsNothing);
        expect(otra, isNull);
        expect(e.unidades, hasLength(1));

        e.cerrarTodos();
        await tester.pumpWidget(const SizedBox());
        debugDefaultTargetPlatformOverride = null;
        dir.deleteSync(recursive: true);
      });
    }

    for (final (nombre, tam) in [
      ('móvil en vertical (A55)', const Size(411, 891)),
      ('tableta en horizontal (P605)', const Size(1280, 800)),
    ]) {
      testWidgets('$nombre: al abrir el teclado el campo del artista no pierde el foco', (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        tester.view.physicalSize = tam;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final dir = Directory.systemTemp.createTempSync('tt_disco_mb_teclado_');
        addTearDown(() => dir.deleteSync(recursive: true));
        final c = await tester.runAsync(() => Catalogo.abrir(p.join(dir.path, 'Prueba.tteca')));
        addTearDown(() => c!.cerrar());
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: Dialog(child: DialogoDiscoMusicBrainz(catalogo: c!)),
              ),
            ),
          ),
        );
        const clave = ValueKey('artista');
        await tester.tap(find.byKey(clave));
        await tester.pump();
        bool conFoco() => tester
            .widget<EditableText>(find.descendant(of: find.byKey(clave), matching: find.byType(EditableText)))
            .focusNode
            .hasFocus;
        expect(conFoco(), isTrue);
        if (tam.width < 600) {
          // Artista y Álbum a todo el ancho, uno debajo del otro (A55 con la APK 37: se veían unas diez letras).
          final artista = tester.getRect(find.byKey(clave));
          final album = tester.getRect(find.byKey(const ValueKey('album')));
          expect(artista.width, greaterThan(250));
          expect(album.top, greaterThan(artista.bottom - 1));
        }
        tester.view.viewInsets = FakeViewPadding(bottom: tam.height * 0.55);
        await tester.pumpAndSettle();
        expect(conFoco(), isTrue, reason: 'el teclado no se esconde solo');
        await tester.enterText(find.byKey(clave), 'Hevia');
        expect(conFoco(), isTrue);
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }

    testWidgets('sin conexión: mensaje claro', (tester) async {
      respuestasFalsas(sinRed: true);
      final dir = Directory.systemTemp.createTempSync('tt_disco_mb_red_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final c = await tester.runAsync(() => Catalogo.abrir(p.join(dir.path, 'Prueba.tteca')));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: DialogoDiscoMusicBrainz(catalogo: c!)),
        ),
      );
      await tester.enterText(find.byKey(const ValueKey('artista')), 'Ana');
      await tester.pump();
      await tester.tap(enDialogo(find.text('Buscar')));
      await tester.pumpAndSettle();
      expect(find.textContaining(sinConexionMB), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      c.cerrar();
    });
  });
}
