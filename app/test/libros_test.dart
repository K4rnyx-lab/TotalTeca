// Libros: ISBN/ISSN y búsqueda en cadena en Open Library y Google Books (con respuestas escritas a mano: en el
// entorno de desarrollo esas webs no se alcanzan).
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:totalteca/util/libros.dart';

Map<String, dynamic> _olIsbn(String isbn, {bool conPortada = true, bool conEditorial = true}) => {
  'ISBN:$isbn': {
    'url': 'https://openlibrary.org/books/OL1M/Libro_de_prueba',
    'title': 'Libro de prueba',
    'authors': [
      {'name': 'Autora Inventada', 'url': 'https://openlibrary.org/authors/OL1A'},
    ],
    if (conEditorial)
      'publishers': [
        {'name': 'Editorial Ejemplo'},
      ],
    'publish_date': 'March 1998',
    'number_of_pages': 320,
    'identifiers': {
      'isbn_13': [isbn],
    },
    if (conPortada)
      'cover': {
        'small': 'https://covers.openlibrary.org/b/id/1-S.jpg',
        'medium': 'https://covers.openlibrary.org/b/id/1-M.jpg',
        'large': 'https://covers.openlibrary.org/b/id/1-L.jpg',
      },
  },
};

Map<String, dynamic> _gb(List<Map<String, dynamic>> volumenes) => {
  'totalItems': volumenes.length,
  'items': [
    for (final v in volumenes) {'volumeInfo': v},
  ],
};

void main() {
  test('títulos parecidos: Open Library con otro libro bajo el mismo ISBN no se mezcla (portable n276)', () {
    expect(titulosParecidos('La gaita de boto aragonesa', 'Aragón en la monarquía de Felipe II'), isFalse);
    expect(titulosParecidos('Los mejores versos', 'Los mejores versos de Gloria Fuertes'), isTrue);
    expect(titulosParecidos('', 'Cualquiera'), isTrue);
    final bne = Libro(titulo: 'La gaita de boto aragonesa', isbn13: '9788487333316');
    bne.completarCon(
      Libro(titulo: 'Aragón en la monarquía de Felipe II', subtitulo: 'historia', isbn13: '9788487333316'),
    );
    expect(bne.subtitulo, '');
    expect(esIsbnEspanol('9788487333316'), isTrue);
    expect(esIsbnEspanol('9780140449136'), isFalse);
  });

  group('ISBN e ISSN', () {
    test('valida y convierte', () {
      expect(isbn13Valido('978-0-14-032872-1'), isTrue);
      expect(isbn13Valido('9780140328722'), isFalse);
      expect(isbn10Valido('0-14-032872-6'), isTrue);
      expect(isbn10Valido('080442957X'), isTrue);
      expect(isbn13De10('0140328726'), '9780140328721');
      expect(isbn10De13('9780140328721'), '0140328726');
      expect(isbn10De13('9791032305690'), '');
      expect(issnValido('0378-5955'), isTrue);
      expect(issnValido('0378-5956'), isFalse);
      expect(issnDeCodigo('9770317847001'), '0317-8471');
    });

    test('reconoce lo escrito o leído del código de barras', () {
      expect(codigoLibro('978-0-14-032872-1'), const CodigoIsbn('9780140328721'));
      expect(codigoLibro('0140328726'), const CodigoIsbn('9780140328721'));
      expect(codigoLibro('9770317847001'), const CodigoIssn('0317-8471'));
      expect(codigoLibro('977031784700105'), const CodigoIssn('0317-8471')); // con el suplemento de 2 cifras
      expect(codigoLibro('ISSN 0378-5955'), const CodigoIssn('0378-5955'));
      expect(codigoLibro('5099750442227'), isNull); // un CD, no un libro
      expect(codigoLibro('hola'), isNull);
    });

    test('saca los ISBN e ISSN del texto de una foto', () {
      expect(codigosEnTexto('Primera edición, 1998\nISBN: 978-0-14-032872-1\nDepósito legal: M-1234-1998'), [
        const CodigoIsbn('9780140328721'),
      ]);
      expect(codigosEnTexto('ISBN 0-14-032872-6 (rústica)'), [const CodigoIsbn('9780140328721')]);
      expect(codigosEnTexto('Revista mensual · ISSN 0378-5955'), [const CodigoIssn('0378-5955')]);
      // Debajo del código de barras, sin «ISBN» delante.
      expect(codigosEnTexto('9 780140 328721'), [const CodigoIsbn('9780140328721')]);
      expect(codigosEnTexto('Teléfono 976 123 456'), isEmpty);
    });
  });

  test('Depósito Legal: se reconoce y se escribe como en la BNE', () {
    // También como código de un libro (campo «ISBN, ISSN o depósito legal» y texto de las fotos); un ISBN-10 con X no
    // se toma por depósito legal.
    expect(codigoLibro('M-24.507-93'), const CodigoDepositoLegal('M 24507-1993'));
    expect(codigoLibro('D.L. B 1234-1985'), const CodigoDepositoLegal('B 1234-1985'));
    expect(codigoLibro('843760494X'), isA<CodigoIsbn>());
    expect(codigosEnTexto('Impreso en España. Depósito legal: M. 30.146-1994'), [
      const CodigoDepositoLegal('M 30146-1994'),
    ]);
    expect(normalizarDepositoLegal('M-24.507-93'), 'M 24507-1993');
    expect(normalizarDepositoLegal('b 42771-1971'), 'B 42771-1971');
    expect(normalizarDepositoLegal('SE-123-05'), 'SE 123-2005');
    expect(normalizarDepositoLegal('XX-123-1990'), '');
    expect(depositoLegalEnTexto('D.L. M-30146-1994 Made in Spain'), 'M 30146-1994');
    expect(depositoLegalEnTexto('Dep. Legal: V 123-85'), 'V 123-1985');
    // Sin «D.L.» delante no se toma (podría ser un número de catálogo).
    expect(depositoLegalEnTexto('CZN 8-111-72'), '');
  });

  group('búsqueda en cadena', () {
    final pedidas = <Uri>[];
    tearDown(pedidas.clear);

    test('por ISBN: si Open Library lo da completo, no pregunta a Google Books', () async {
      peticionLibros = (uri) async {
        pedidas.add(uri);
        return (codigo: 200, cuerpo: jsonEncode(_olIsbn('9780140328721')));
      };
      final r = await buscarLibros(const ConsultaLibro(codigo: CodigoIsbn('9780140328721')));
      expect(pedidas.map((u) => u.host), ['openlibrary.org']);
      expect(r.libros, hasLength(1));
      final l = r.libros.first;
      expect(l.titulo, 'Libro de prueba');
      expect(l.autor, 'Autora Inventada');
      expect(l.editorial, 'Editorial Ejemplo');
      expect(l.anio, '1998');
      expect(l.completo, isTrue);
      expect(r.quedanBases, isTrue);

      // «Buscar en más bases»: pregunta a Google Books y completa (la sinopsis solo la tiene Google).
      peticionLibros = (uri) async {
        pedidas.add(uri);
        return (
          codigo: 200,
          cuerpo: jsonEncode(
            _gb([
              {
                'title': 'Libro de prueba',
                'authors': ['Autora Inventada'],
                'description': 'Una <b>sinopsis</b> de prueba.',
                'industryIdentifiers': [
                  {'type': 'ISBN_13', 'identifier': '9780140328721'},
                ],
              },
            ]),
          ),
        );
      };
      final mas = await buscarLibros(const ConsultaLibro(codigo: CodigoIsbn('9780140328721')), anterior: r);
      expect(pedidas.last.host, 'www.googleapis.com');
      expect(pedidas.last.queryParameters['q'], 'isbn:9780140328721');
      expect(mas.libros, hasLength(1));
      expect(mas.libros.first.descripcion, 'Una sinopsis de prueba.');
      expect(mas.libros.first.datos.last.$2, 'Open Library, Google Books');
      expect(mas.quedanBases, isFalse);
    });

    test('por ISBN: si a Open Library le falta algo, sigue con Google Books y lo completa', () async {
      peticionLibros = (uri) async {
        pedidas.add(uri);
        if (uri.host == 'openlibrary.org') {
          return (codigo: 200, cuerpo: jsonEncode(_olIsbn('9780140328721', conPortada: false, conEditorial: false)));
        }
        return (
          codigo: 200,
          cuerpo: jsonEncode(
            _gb([
              {
                'title': 'Libro de prueba',
                'authors': ['Autora Inventada'],
                'publisher': 'Editorial Ejemplo',
                'imageLinks': {'thumbnail': 'http://books.google.com/books/content?id=x&zoom=1&edge=curl'},
                'industryIdentifiers': [
                  {'type': 'ISBN_10', 'identifier': '0140328726'},
                ],
              },
            ]),
          ),
        );
      };
      final r = await buscarLibros(const ConsultaLibro(codigo: CodigoIsbn('9780140328721')));
      // Open Library dos veces (sin portada, también su buscador por ISBN), luego la BNE y Google Books.
      expect(pedidas.map((u) => u.host), [
        'openlibrary.org',
        'openlibrary.org',
        'catalogo.bne.es',
        'www.googleapis.com',
      ]);
      expect(r.libros, hasLength(1));
      expect(r.libros.first.editorial, 'Editorial Ejemplo');
      expect(r.libros.first.portada, 'https://books.google.com/books/content?id=x&zoom=1');
      expect(r.libros.first.completo, isTrue);
    });

    test('por título y autor: una lista donde elegir; si juntos no dan nada, con todo el texto suelto', () async {
      peticionLibros = (uri) async {
        pedidas.add(uri);
        if (uri.queryParameters.containsKey('title')) {
          return (codigo: 200, cuerpo: jsonEncode({'numFound': 0, 'docs': []}));
        }
        return (
          codigo: 200,
          cuerpo: jsonEncode({
            'numFound': 2,
            'docs': [
              {
                'key': '/works/OL1W',
                'title': 'Libro de prueba',
                'author_name': ['Autora Inventada'],
                'first_publish_year': 1998,
                'isbn': ['0140328726'],
                'cover_i': 7,
              },
              {
                'key': '/works/OL2W',
                'title': 'Libro de prueba, segunda parte',
                'author_name': ['Autora Inventada'],
              },
            ],
          }),
        );
      };
      final r = await buscarLibros(const ConsultaLibro(titulo: 'Libro de prueva', autor: 'Autora Inventada'));
      expect(pedidas.map((u) => u.queryParameters['q'] ?? 'title'), ['title', 'Libro de prueva Autora Inventada']);
      expect(r.libros, hasLength(2));
      expect(r.libros.first.isbn13, '9780140328721');
      expect(r.libros.first.portada, 'https://covers.openlibrary.org/b/id/7-M.jpg');
      // Con una lista ya no sigue con Google Books (queda para «Buscar en más bases»).
      expect(pedidas.every((u) => u.host == 'openlibrary.org'), isTrue);
    });

    test('revista por ISSN: va a la BNE y a Google Books; si Google no deja buscar sin clave, lo dice', () async {
      peticionLibros = (uri) async {
        pedidas.add(uri);
        return (codigo: 429, cuerpo: '{}');
      };
      final r = await buscarLibros(const ConsultaLibro(codigo: CodigoIssn('0378-5955')));
      expect(pedidas.map((u) => u.host), ['catalogo.bne.es', 'www.googleapis.com']);
      expect(pedidas.first.queryParameters['query'], 'alma.issn=0378-5955');
      expect(pedidas.last.queryParameters['q'], 'issn:03785955');
      expect(r.libros, isEmpty);
      expect(r.limiteGoogle, isTrue);
    });

    test(
      'Biblioteca Nacional de España: ficha MARC 21 (título, autor al derecho, editorial, año, páginas, idioma)',
      () async {
        peticionLibros = (uri) async {
          pedidas.add(uri);
          if (uri.host == 'openlibrary.org') return (codigo: 404, cuerpo: '');
          if (uri.host == 'catalogo.bne.es') return (codigo: 200, cuerpo: _marc);
          return (codigo: 429, cuerpo: '{}');
        };
        final r = await buscarLibros(const ConsultaLibro(titulo: 'Libro de prueba', autor: 'Inventada'));
        final q = pedidas.firstWhere((u) => u.host == 'catalogo.bne.es').queryParameters['query'];
        expect(q, 'alma.title=libro AND alma.title=de AND alma.title=prueba AND alma.creator=inventada');
        expect(r.libros, hasLength(2));
        // Primero la edición en castellano.
        final l = r.libros.first;
        expect(l.titulo, 'Libro de prueba');
        expect(l.subtitulo, 'una novela');
        expect(l.autores, ['Autora Inventada']);
        expect(l.editorial, 'Editorial Ejemplo & Cía');
        expect(l.anio, '2016');
        expect(l.isbn13, '9780140328721');
        expect(l.paginas, 575);
        expect(l.idioma, 'spa');
        expect(l.temas, ['Novela']);
        expect(l.enlaces[BaseLibros.bne], contains('docid=alma991'));
        expect(r.libros.last.idioma, 'cat');
      },
    );
  });
}

const _marc =
    '''<?xml version="1.0" encoding="UTF-8"?><searchRetrieveResponse><numberOfRecords>2</numberOfRecords><records>
<record><recordData><record xmlns="http://www.loc.gov/MARC21/slim"><controlfield tag="001">991000000000000002</controlfield>
<controlfield tag="008">161028s2016    sp            000 f cat^^</controlfield>
<datafield ind1="1" ind2="3" tag="245"><subfield code="a">Llibre de prova</subfield></datafield>
<datafield ind1="1" ind2=" " tag="100"><subfield code="a">Inventada, Autora</subfield></datafield></record></recordData></record>
<record><recordData><record xmlns="http://www.loc.gov/MARC21/slim"><controlfield tag="001">991000000000000001</controlfield>
<controlfield tag="008">161028s2016    sp            000 f spa^^</controlfield>
<datafield ind1=" " ind2=" " tag="020"><subfield code="a">0-14-032872-6</subfield></datafield>
<datafield ind1="1" ind2=" " tag="100"><subfield code="a">Inventada, Autora</subfield><subfield code="d">1964-</subfield></datafield>
<datafield ind1="1" ind2="3" tag="245"><subfield code="a">Libro de prueba :</subfield><subfield code="b">una novela /</subfield><subfield code="c">Autora Inventada</subfield></datafield>
<datafield ind1=" " ind2=" " tag="260"><subfield code="a">[Barcelona] :</subfield><subfield code="b">Editorial Ejemplo &amp; Cía,</subfield><subfield code="c">[2016].</subfield></datafield>
<datafield ind1=" " ind2=" " tag="300"><subfield code="a">575 p.</subfield></datafield>
<datafield ind1=" " ind2="4" tag="650"><subfield code="a">Novela.</subfield></datafield>
</record></recordData></record></records></searchRetrieveResponse>''';
