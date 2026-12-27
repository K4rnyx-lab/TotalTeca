// Reconocer un disco con fotos (util/foto_disco.dart): qué se saca del texto leído y el parecido de la portada.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:totalteca/util/foto_disco.dart';
import 'package:totalteca/util/juegos.dart' show esEditoraJuego;
import 'package:totalteca/util/libros.dart' show depositoLegalEnTexto;
import 'package:totalteca/util/tmdb.dart' show variantesTitulo;

LineaTexto _l(String t, double alto) => LineaTexto(t, alto: alto);

void main() {
  test('portable n276 (lector de Windows): D.L. con la provincia leída como cifra, créditos de libro y editoras', () {
    expect(depositoLegalEnTexto('D.L. 8-20278-2005'), 'B 20278-2005');
    expect(depositoLegalEnTexto('D.L.: B-20278-2005'), 'B 20278-2005');
    expect(depositoLegalEnTexto('D,L. M-24.507-93'), 'M 24507-1993');
    expect(depositoLegalEnTexto('Modelo 8-20278-2005'), '');
    // Sin «D.L.» o con la marca mal leída: solo la forma completa con guiones y año de cuatro cifras.
    expect(depositoLegalEnTexto('Cameo Media B-20278-2005'), 'B 20278-2005');
    expect(depositoLegalEnTexto('0.L. B-20278-2005'), 'B 20278-2005');
    expect(depositoLegalEnTexto('Depósito Iegal: M-24.507-1993'), 'M 24507-1993');
    expect(depositoLegalEnTexto('Ref. CD 12345 2005'), '');
    expect(depositoLegalEnTexto('DM516CD 1993'), '');
    expect(depositoLegalEnTexto('XX-20278-2005'), '');
    expect(esLineaDeCreditos('COLECCIÓN BAL DE BERNERA, 4'), isTrue);
    expect(esLineaDeCreditos('Fotografías: Martín Blecua, Pedro C'), isTrue);
    expect(esLineaDeCreditos('Ilustraciones: Ana Ficticia'), isTrue);
    expect(esLineaDeCreditos('La gaita de boto aragonesa'), isFalse);
    expect(esLineaDeCreditos('Colección de cuentos'), isFalse);
    expect(esLineaTecnicaPelicula('Audio: V.O. Francés 5.1 y DTS,'), isTrue);
    expect(esLineaTecnicaPelicula('Para todos los públicos.'), isTrue);
    expect(esEditoraJuego('LUCASARTS'), isTrue);
    expect(esEditoraJuego('LUCASARTS-'), isTrue);
    expect(esEditoraJuego('Escape from Monkey Island'), isFalse);
    // «PC CD-ROM» es de un juego, no de un CD de música.
    final caja = [
      TextoFoto([_l('PC CD-ROM', 20), _l('LUCASARTS', 40), _l('Una súper aventura', 20)]),
    ];
    expect(adivinarMedio(const [''], caja).medio, MedioFoto.juego);
  });

  test('discos de España: el Depósito Legal (en la misma línea o en la siguiente), sin tomarlo por catálogo', () {
    final d = analizarTexto([
      TextoFoto([
        _l('© 1993 Sello Inventado ZF 50113053', 15),
        _l('D.L. M-24.507-93', 12),
        _l('LOS EJEMPLOS', 60),
      ], alto: 1000),
    ]);
    expect(d.depositoLegal, 'M 24507-1993');
    expect(d.catalogo, 'ZF 50113053');
    expect(d.artista, 'LOS EJEMPLOS');
    final e = analizarTexto([
      TextoFoto([_l('Depósito Legal:', 12), _l('B-42771-1971', 12)], alto: 1000),
    ]);
    expect(e.depositoLegal, 'B 42771-1971');
  });

  test('portada: las letras más grandes son artista y título', () {
    final d = analizarTexto([
      TextoFoto([_l('Remastered', 20), _l('LOS EJEMPLOS', 90), _l('Canciones de prueba', 60)], alto: 1000),
    ]);
    expect(d.artista, 'LOS EJEMPLOS');
    expect(d.album, 'Canciones de prueba');
    expect(d.codigo, isEmpty);
  });

  test('trasera: canciones, código escrito, número de catálogo y textos legales', () {
    final d = analizarTexto([
      TextoFoto([
        _l('1. Primera canción 3:45', 30),
        _l('2. Segunda canción 4:02', 30),
        _l('10 La décima (5:01)', 30),
        _l('© 1999 Sello Inventado. All rights reserved. CDP 7 46208 2', 15),
        _l('Made in EU', 15),
        _l('5 099750 442227', 18),
        _l('Los Ejemplos', 40),
      ], alto: 1000),
    ]);
    expect(d.pistas, ['Primera canción', 'Segunda canción', 'La décima']);
    expect(d.codigo, '5099750442227');
    expect(d.catalogo, 'CDP 7 46208 2');
    expect(d.artista, 'Los Ejemplos');
  });

  test('un número largo que no es un código de barras (cifra de control mal) no se toma por uno', () {
    expect(
      analizarTexto([
        TextoFoto([_l('5099750442228', 20)]),
      ]).codigo,
      isEmpty,
    );
  });

  test('consultas de catálogo', () {
    expect(consultaCatalogo('CDP 7 46208 2'), 'catno:"CDP 7 46208 2"');
  });

  test('la foto de una portada se parece más a su carátula que a otra', () {
    img.Image portada(int semilla) {
      final im = img.Image(width: 250, height: 250);
      img.fill(im, color: img.ColorRgb8(semilla * 40 % 255, 30, 200 - semilla * 30));
      img.fillCircle(im, x: 60 + semilla * 25, y: 125, radius: 50, color: img.ColorRgb8(250, 220, 40));
      img.fillRect(im, x1: 0, y1: 200, x2: 250, y2: 250, color: img.ColorRgb8(10, 10, 10));
      return im;
    }

    final buena = portada(1), otra = portada(4);
    // La foto: la portada un poco más pequeña sobre una mesa, y en JPG.
    final foto = img.Image(width: 400, height: 330);
    img.fill(foto, color: img.ColorRgb8(120, 90, 60));
    img.compositeImage(foto, img.copyResize(buena, width: 230), dstX: 85, dstY: 50);
    final huellas = huellasFoto(img.encodeJpg(foto, quality: 70));
    final pBuena = parecidoPortada(huellas, huellaCaratula(Uint8List.fromList(img.encodeJpg(buena)))!);
    final pOtra = parecidoPortada(huellas, huellaCaratula(Uint8List.fromList(img.encodeJpg(otra)))!);
    expect(pBuena, greaterThan(pOtra + 0.1));
    expect(pBuena, greaterThan(0.8));
  });

  group('qué es lo de la foto (adivinarMedio)', () {
    TextoFoto t(List<String> l) => TextoFoto([for (final x in l) _l(x, 20)], alto: 1000);
    test('ISBN en las barras o escrito: libro; ISSN (977): revista, también libro', () {
      expect(adivinarMedio(['9788420412146'], []).medio, MedioFoto.libro);
      expect(adivinarMedio(['9770212345008'], []).medio, MedioFoto.libro);
      expect(
        adivinarMedio(
          [''],
          [
            t(['ISBN 978-84-204-1214-6']),
          ],
        ).medio,
        MedioFoto.libro,
      );
    });
    test('película: DVD, edad recomendada, 16:9…', () {
      final r = adivinarMedio(
        ['8420266912345'],
        [
          t(['DVD', 'No recomendada para menores de 12 años', 'Formato pantalla 16:9', 'Dolby Digital 5.1']),
        ],
      );
      expect(r.medio, MedioFoto.pelicula);
      expect(r.producto, isFalse);
    });
    test('película: «DVD9» y «min aprox.» pegados al número (A55 con la APK 18)', () {
      final r = adivinarMedio(
        ['8436027571421'],
        [
          t(['120 min aprox. - DVD9']),
        ],
      );
      expect(r.medio, MedioFoto.pelicula);
      expect(
        adivinarMedio(
          ['8436027571421'],
          [
            t(['DVD-5']),
          ],
        ).medio,
        MedioFoto.pelicula,
      );
      expect(
        adivinarMedio(
          ['8436027571421'],
          [
            t(['Duración: 52 min']),
          ],
        ).producto,
        isTrue,
      );
    });
    test('tipo de la ficha de la BNE', () {
      expect(medioDeTipoBne('j'), MedioFoto.disco);
      expect(medioDeTipoBne('g'), MedioFoto.pelicula);
      expect(medioDeTipoBne('a'), MedioFoto.libro);
      expect(medioDeTipoBne('m'), MedioFoto.juego);
      expect(medioDeTipoBne(''), isNull);
    });
    test('disco: Compact Disc, ℗ y canciones con su duración', () {
      final r = adivinarMedio(
        ['5099750442227'],
        [
          t(['1. Primera canción 3:21', '2. Segunda canción 4:05', '3. Tercera 2:58', '℗ 1993', 'COMPACT DISC']),
        ],
      );
      expect(r.medio, MedioFoto.disco);
    });
    test('código de producto sin más pistas (la partitura de la P605): se prueba como disco', () {
      final r = adivinarMedio(
        ['3549540087654'],
        [
          t(['Ref. 8765']),
        ],
      );
      expect(r.medio, MedioFoto.disco);
      expect(r.producto, isTrue);
    });
    test('ni código ni pistas: no se sabe', () {
      expect(
        adivinarMedio(
          [''],
          [
            t(['Hola']),
          ],
        ).medio,
        isNull,
      );
    });
  });

  test('página de créditos de un libro: las etiquetas y los números no son título ni autor (A55, APK 17)', () {
    for (final l in [
      'SBN:',
      'ISBN 84-87333-31-1',
      '845/35331',
      'DL: Z 3080-98',
      'D.L.: Z 3080-98',
      'Depósito legal',
      'ReT. 080',
      'Ref. 8765',
    ]) {
      expect(esLineaDeCreditos(l), isTrue, reason: l);
    }
    for (final l in ['La gaita de boto aragonesa', 'Gloria Fuertes', 'Los mejores versos', 'Reflejos del alma']) {
      expect(esLineaDeCreditos(l), isFalse, reason: l);
    }
    final textos = sinLineasDeCreditos([
      const TextoFoto([LineaTexto('SBN:', alto: 30), LineaTexto('845/35331', alto: 30), LineaTexto('DL: Z 3080-98')]),
    ]);
    expect(textos.single.lineas, isEmpty);
    expect(analizarTexto(textos).artista, isEmpty);
  });

  test('disco: «KeT. 060» no es el artista, «U2» sí puede serlo (P605 con la APK 20)', () {
    const t = TextoFoto([LineaTexto('KeT. ö60', alto: 30), LineaTexto('U2', alto: 20)], alto: 500);
    final l = sinLineasDeCreditos([t], musica: true).first.lineas.map((l) => l.texto).toList();
    expect(l, ['U2']);
    expect(sinLineasDeCreditos([t]).first.lineas, isEmpty);
  });

  test('letra pequeña junto al código de barras fuera del título (A55 con la APK 26)', () {
    for (final l in [
      's0 personal.',
      'los términos',
      'len utilizarse',
      'rcas',
      'ly como se',
      'Todos los derechos reservados',
    ]) {
      expect(esLineaDeCreditos(l), isTrue, reason: l);
    }
    for (final l in ['Escape from Monkey Island', 'LOS CHICOS DEL CORO', 'iCarly', 'Super Mario World', 'eXistenZ']) {
      expect(esLineaDeCreditos(l), isFalse, reason: l);
    }
    const t = TextoFoto([LineaTexto('rcas', alto: 30), LineaTexto('s0 personal.', alto: 30)], alto: 500);
    expect(sinLineasDeCreditos([t], musica: true).first.lineas, isEmpty);
  });

  test('código escrito en trozos bajo las barras y «ameo.en» fuera del título (A55 con la APK 21)', () {
    const t = TextoFoto([
      LineaTexto('ameo.en', alto: 40),
      LineaTexto('8', alto: 12),
      LineaTexto('436027', alto: 12),
      LineaTexto('571421', alto: 12),
    ], alto: 500);
    expect(analizarTexto([t]).codigo, '8436027571421');
    expect(esLineaDeCreditos('ameo.en'), isTrue);
    expect(esLineaDeCreditos('www.media.es'), isTrue);
    expect(esLineaDeCreditos('S.W.A.T.'), isFalse);
    expect(esLineaDeCreditos('Calvet 30 08021• BCN'), isTrue);
    expect(esLineaDeCreditos('carmeo@cameo.es'), isTrue);
    expect(esLineaDeCreditos('Tel. +34 93 240 2360'), isTrue);
    expect(esLineaDeCreditos('Apollo 13'), isFalse);
    for (final l in [
      'Duración: 92 min aprox. - DVDg - Color',
      'Disco - La película',
      'audio: VO. Francés 5. I y DTS,',
      'Formato pantalla: 16/9 compatible 4/3',
      'Extras: tráiler, ficha artística,',
      'PAL. Zona 2 - Francia- 2004',
      'Contenido oculto, ¡encuéntralo!',
      'Andio: V.O. Francés ESTÉREO',
      'Castellano 5.1 y DTS',
      'Para todos los públhcos.',
      'N° Expediente 1CIC',
      'Nº Exp. 84.254',
    ]) {
      expect(esLineaTecnicaPelicula(l), isTrue, reason: l);
    }
    expect(esLineaTecnicaPelicula('Los chicos del coro'), isFalse);
    expect(esLineaTecnicaPelicula('Cuaderno de música: "Canto contracampo ,'), isTrue);
    expect(variantesTitulo('LOS CHICOSDELCORO'), contains('LOS CHICOS DEL CORO'));
    expect(esLineaDeCreditos('Blade Runner'), isFalse);
  });

  test('foto del código de barras: la letra pequeña no es el título (A55 con la APK 27)', () {
    for (final l in ['SO personal.', 's0 personal.', 'uso doméstico.']) {
      expect(esLineaDeCreditos(l), isTrue, reason: l);
    }
    for (final l in ['Dr. No', 'Monkey Island', 'Y tu mamá también...', 'Thriller']) {
      expect(esLineaDeCreditos(l), isFalse, reason: l);
    }
    // Primer plano del código: todas las líneas del mismo tamaño → ninguna es de letras grandes.
    const cerca = TextoFoto([
      LineaTexto('SO personal.', alto: 20),
      LineaTexto('Monkey Island Software', alto: 20),
      LineaTexto('0 023272 003883', alto: 22),
    ]);
    expect(soloLetrasGrandes(cerca).lineas, isEmpty);
    // Trasera entera: el título grande se queda; la letra pequeña, no.
    const trasera = TextoFoto([
      LineaTexto('PAVAROTTI', alto: 80),
      LineaTexto('Grandes éxitos', alto: 60),
      LineaTexto('Fabricado en la UE', alto: 18),
      LineaTexto('Todos los derechos reservados', alto: 18),
      LineaTexto('Prohibida la copia', alto: 20),
    ]);
    expect(soloLetrasGrandes(trasera).lineas.map((l) => l.texto), ['PAVAROTTI', 'Grandes éxitos']);
    // Sin alturas (otro lector): se dejan todas.
    const sinAlto = TextoFoto([LineaTexto('A'), LineaTexto('B')]);
    expect(soloLetrasGrandes(sinAlto).lineas, hasLength(2));
  });
}
