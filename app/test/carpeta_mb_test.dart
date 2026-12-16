// Buscar en MusicBrainz el disco de una carpeta de archivos de audio y comparar sus pistas con los archivos
// (pedido por el usuario el 16/12/2026). musicbrainz.org no se alcanza aquí: respuestas de ejemplo.
//   TOTALTECA_LIB=../build/libtotalteca.so flutter test test/carpeta_mb_test.dart
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/pantallas/disco_musicbrainz.dart';
import 'package:totalteca/util/carpeta_mb.dart';
import 'package:totalteca/util/musicbrainz.dart';

import 'disco_musicbrainz_test.dart' show respuestasFalsas;
import 'fuentes_prueba.dart';

DiscoMB _disco(List<(String, int)> pistas, {int disco = 1, int discos = 1}) => DiscoMB(
  idEdicion: 'r1',
  titulo: 'Álbum',
  artista: 'Ana',
  anio: '1999',
  genero: '',
  codigoBarras: '',
  pais: '',
  disco: disco,
  discos: discos,
  pistas: [
    for (var i = 0; i < pistas.length; i++)
      PistaMB(numero: i + 1, titulo: pistas[i].$1, artista: 'Ana', ms: pistas[i].$2),
  ],
);

void main() {
  setUpAll(cargarFuentesReales);

  test('artista, álbum y año salen del nombre de la carpeta', () {
    expect(datosDeNombreCarpeta('Queen - A Night at the Opera - 1975'), (
      artista: 'Queen',
      album: 'A Night at the Opera',
      anio: '1975',
    ));
    expect(datosDeNombreCarpeta('Queen - A Night at the Opera (1975)'), (
      artista: 'Queen',
      album: 'A Night at the Opera',
      anio: '1975',
    ));
    expect(datosDeNombreCarpeta('Queen - A Night at the Opera [1975] [FLAC]'), (
      artista: 'Queen',
      album: 'A Night at the Opera',
      anio: '1975',
    ));
    expect(datosDeNombreCarpeta('(1975) - Queen - A Night at the Opera'), (
      artista: 'Queen',
      album: 'A Night at the Opera',
      anio: '1975',
    ));
    expect(datosDeNombreCarpeta('1975 - Queen - A Night at the Opera'), (
      artista: 'Queen',
      album: 'A Night at the Opera',
      anio: '1975',
    ));
    expect(datosDeNombreCarpeta('Mecano - Entre el cielo y el suelo'), (
      artista: 'Mecano',
      album: 'Entre el cielo y el suelo',
      anio: '',
    ));
    expect(datosDeNombreCarpeta('AC-DC - Back in Black - 1980'), (
      artista: 'AC-DC',
      album: 'Back in Black',
      anio: '1980',
    ));
    expect(datosDeNombreCarpeta('Grandes éxitos'), (artista: '', album: 'Grandes éxitos', anio: ''));
  });

  test('número de pista y título sacados del nombre del archivo', () {
    expect(numeroDeNombre('01 - Bohemian Rhapsody'), (disco: null, pista: 1));
    expect(numeroDeNombre('1-05 Love of My Life'), (disco: 1, pista: 5));
    expect(numeroDeNombre('Queen - 03 - Death on Two Legs'), (disco: null, pista: 3));
    expect(numeroDeNombre('Bohemian Rhapsody'), (disco: null, pista: null));
    expect(quitarNumero('01 - Bohemian Rhapsody'), 'Bohemian Rhapsody');
    expect(quitarNumero('05. Love of My Life'), 'Love of My Life');
    expect(quitarNumero('Queen - 03 - Death on Two Legs'), 'Death on Two Legs');
    expect(quitarNumero('2-01 Tie Your Mother Down'), 'Tie Your Mother Down');
  });

  test('comparar las pistas con los archivos: coincide, distinto, falta y de más', () {
    final d = _disco([('Uno', 200000), ('Dos', 180000), ('Tres', 100000), ('Cuatro', 0)]);
    final f = compararConArchivos(
      [d],
      const [
        ArchivoAudio(nombre: '01 - Uno.mp3', ms: 201000),
        ArchivoAudio(nombre: '02 - Otra cosa.mp3', ms: 180500),
        ArchivoAudio(nombre: '04 - Cuatro.mp3'),
        ArchivoAudio(nombre: '03 - Tres.mp3', ms: 130000),
        ArchivoAudio(nombre: 'Portada oculta.mp3'),
      ],
    );
    expect(
      [for (final x in f) x.estado],
      [
        Coincidencia.coincide, // 1: nombre igual, 1 s de diferencia
        Coincidencia.distinto, // 2: otro nombre
        Coincidencia.distinto, // 3: dura 30 s más
        Coincidencia.coincide, // 4: sin duración en MusicBrainz, solo el nombre
        Coincidencia.sobra, // un archivo sin número y ninguna pista libre
      ],
    );
    expect(f[1].aviso, 'nombre distinto');
    expect(f[2].aviso, 'dura 30 s más');
    expect(f.last.archivo!.nombre, 'Portada oculta.mp3');
    expect(resumenComparacion(f), '2 de 4 pistas coinciden · 2 distintas · 1 archivo de más');

    // Falta un archivo.
    final g = compararConArchivos(
      [d],
      const [ArchivoAudio(nombre: '01 Uno.flac'), ArchivoAudio(nombre: '02 Dos.flac')],
    );
    expect(g.where((x) => x.estado == Coincidencia.falta).length, 2);
    expect(resumenComparacion(g), '2 de 4 pistas coinciden · 2 sin archivo');

    // El título de la etiqueta manda sobre el nombre del archivo; sin números, por orden.
    final h = compararConArchivos(
      [d],
      const [
        ArchivoAudio(nombre: 'a.mp3', titulo: 'Uno'),
        ArchivoAudio(nombre: 'b.mp3', titulo: 'Dos'),
        ArchivoAudio(nombre: 'c.mp3', titulo: 'Tres'),
        ArchivoAudio(nombre: 'd.mp3', titulo: 'Cuatro'),
      ],
    );
    expect(h.every((x) => x.estado == Coincidencia.coincide), isTrue);
  });

  test('álbum de dos discos en subcarpetas CD1 y CD2', () {
    final d1 = _disco([('Uno', 0), ('Dos', 0)], disco: 1, discos: 2);
    final d2 = _disco([('Tres', 0), ('Cuatro', 0)], disco: 2, discos: 2);
    final f = compararConArchivos(
      [d1, d2],
      const [
        ArchivoAudio(nombre: '01 - Tres.mp3', subcarpeta: 'CD2'),
        ArchivoAudio(nombre: '02 - Cuatro.mp3', subcarpeta: 'CD2'),
        ArchivoAudio(nombre: '01 - Uno.mp3', subcarpeta: 'CD1'),
        ArchivoAudio(nombre: '02 - Dos.mp3', subcarpeta: 'CD1'),
      ],
    );
    expect(f.every((x) => x.estado == Coincidencia.coincide), isTrue, reason: '${[for (final x in f) x.aviso]}');
    expect(f[2].archivo!.ruta, 'CD2/01 - Tres.mp3');
  });

  // n257, punto 14: el usuario guarda los álbumes dobles en una carpeta y dentro una por disco, con el nombre
  // del álbum y «CD1», «CD 1»… escrito de alguna manera.
  test('el número de disco sale del nombre de la carpeta («CD1», «CD 2», «Disco 1»…)', () {
    for (final (nombre, n) in [
      ('CD1', 1),
      ('CD 2', 2),
      ('cd-3', 3),
      ('Álbum CD1', 1),
      ('Álbum (CD 2)', 2),
      ('Álbum [Disco 2]', 2),
      ('Disc 1 - Álbum', 1),
      ('Álbum - Disk 2', 2),
      ('Álbum DVD 1', 1),
    ]) {
      expect(numeroDiscoDeCarpeta(nombre), n, reason: nombre);
    }
    for (final nombre in ['Queen - A Night at the Opera - 1975', 'Disco Inferno', 'Mecano - Disco 2000', 'ABCD1']) {
      expect(numeroDiscoDeCarpeta(nombre), isNull, reason: nombre);
    }
    // La marca del disco no cuenta para buscar.
    expect(datosDeNombreCarpeta('Queen - Greatest Hits CD2 (1981)'), (
      artista: 'Queen',
      album: 'Greatest Hits',
      anio: '1981',
    ));
    expect(datosDeNombreCarpeta('Greatest Hits - CD 1'), (artista: '', album: 'Greatest Hits', anio: ''));
    expect(datosDeNombreCarpeta('CD1').album, isEmpty);
  });

  test('álbum doble con subcarpetas «Álbum CD 1» y «Álbum CD 2» (y otros nombres)', () {
    final d1 = _disco([('Uno', 0), ('Dos', 0)], disco: 1, discos: 2);
    final d2 = _disco([('Tres', 0), ('Cuatro', 0)], disco: 2, discos: 2);
    for (final (sub1, sub2) in [
      ('Álbum CD 1', 'Álbum CD 2'),
      ('Disco 1 - Álbum', 'Disco 2 - Álbum'),
      ('Álbum (CD2)', 'Álbum (CD1)'),
    ]) {
      // En el último, la carpeta que se ordena primero es la del disco 2: cuenta lo que dice su nombre.
      final (a, b) = sub1.contains('CD2') ? (sub2, sub1) : (sub1, sub2);
      final f = compararConArchivos(
        [d1, d2],
        [
          ArchivoAudio(nombre: '01 - Uno.mp3', subcarpeta: a),
          ArchivoAudio(nombre: '02 - Dos.mp3', subcarpeta: a),
          ArchivoAudio(nombre: '01 - Tres.mp3', subcarpeta: b),
          ArchivoAudio(nombre: '02 - Cuatro.mp3', subcarpeta: b),
        ],
      );
      expect(
        f.every((x) => x.estado == Coincidencia.coincide),
        isTrue,
        reason: '$sub1: ${[for (final x in f) x.aviso]}',
      );
    }
  });

  testWidgets('botón derecho en una carpeta con MP3: buscar el disco y compararlo con los archivos', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final pedidas = respuestasFalsas();
    final dir = Directory.systemTemp.createTempSync('tt_carpeta_mb_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final datos = Directory(p.join(dir.path, 'datos'))..createSync();
    final album = Directory(p.join(datos.path, 'Ana & Luis - Álbum doble - 1999'))..createSync();
    for (final (sub, f) in [
      ('CD1', '01 - Uno.mp3'),
      ('CD1', '02 - Dos.mp3'),
      ('CD1', '03 - Tres.mp3'),
      ('CD2', '01 - Cuatro.mp3'),
      ('CD2', '03 - Extra.mp3'),
    ]) {
      File(p.join((Directory(p.join(album.path, sub))..createSync()).path, f)).writeAsStringSync('no es audio');
    }
    Directory(p.join(datos.path, 'Documentos')).createSync();
    File(p.join(datos.path, 'Documentos', 'carta.txt')).writeAsStringSync('hola');

    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() async {
      await e.abrir(p.join(dir.path, 'Prueba.tteca'));
      await e.sesion.catalogo!.anadirUnidad(datos.path, nombre: 'Música');
    });
    e.conectadas.parar();
    e.recargarSesion(e.sesion);
    e.verCatalogo();
    final u = e.sesion.unidades.first;
    e.desplegarHasta(e.rutaUnidad(u.id));
    e.irA(u.id, null);
    await tester.pumpAndSettle();

    // Una carpeta sin audio no lo ofrece.
    await tester.tap(find.text('Documentos').last, buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.text('Buscar el disco en MusicBrainz…'), findsNothing);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    // La del álbum, sí (en la lista de la derecha).
    await tester.tap(find.text('Ana & Luis - Álbum doble - 1999').last, buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.text('Buscar la película en TMDb…'), findsNothing);
    await tester.tap(find.text('Buscar el disco en MusicBrainz…'));
    await tester.pumpAndSettle();
    expect(find.byType(DialogoDiscoMusicBrainz), findsOneWidget);
    expect(find.text('Buscar en MusicBrainz el disco de «Ana & Luis - Álbum doble - 1999»'), findsOneWidget);
    // Se buscó solo, con artista y álbum de la carpeta.
    final campoArtista = tester.widget<TextField>(find.byKey(const ValueKey('artista')));
    expect(campoArtista.controller!.text, 'Ana & Luis');
    expect(tester.widget<TextField>(find.byKey(const ValueKey('album'))).controller!.text, 'Álbum doble');
    expect(pedidas.first.path, endsWith('/release'));
    expect(pedidas.first.queryParameters['query'], contains('Ana & Luis'));

    await tester.tap(find.text('Siguiente'));
    await tester.pumpAndSettle();
    // Sin nombre de unidad ni grupo: no se añade nada.
    expect(find.byKey(const ValueKey('nombre')), findsNothing);
    expect(find.byKey(const ValueKey('grupo')), findsNothing);
    expect(find.text('Añadir'), findsNothing);
    await tester.tap(find.text('Comparar con los archivos de la carpeta'));
    await tester.pumpAndSettle();
    // CD1: 3 de 3; CD2: Cuatro sí, Cinco no, «Extra» de más.
    expect(find.text('4 de 5 pistas coinciden · 1 sin archivo · 1 archivo de más'), findsOneWidget);
    expect(find.textContaining('Las duraciones de los archivos no se leyeron'), findsOneWidget);
    expect(find.text('CD2/03 - Extra.mp3'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // El catálogo no ha cambiado.
    final antes = e.sesion.catalogo!.unidades().length;
    await tester.tap(find.text('Cerrar').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cerrar').last);
    await tester.pumpAndSettle();
    expect(e.sesion.catalogo!.unidades().length, antes);
  });
}
