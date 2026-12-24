// TotalTeca 2026 – datos de libros y publicaciones (pedido por el usuario el 24/12/2026): por ISBN (ISBN-10,
// ISBN-13 o el código de barras EAN 978/979 de la contracubierta), por ISSN (revistas: código de barras 977) o por
// título y autor. Bases, en este orden: Open Library (gratis y sin registro) y Google Books (sin clave tiene un
// límite diario compartido; con clave, gratis, no). Búsqueda en cadena: en cuanto una base da el libro completo, se
// para; «Buscar en más bases» pregunta a las que faltan. Solo consulta: no cambia el catálogo.
import 'dart:convert';
import 'dart:io';

import '../idioma/idioma.dart';
import 'red.dart';
import 'tmdb.dart' show normalizarTitulo;

/// Clave de Google Books con la que se compila el programa ('' si no se dio: se busca sin clave).
const googleBooksClaveCompilada = String.fromEnvironment('GOOGLE_BOOKS_KEY');

// --- ISBN e ISSN -------------------------------------------------------------------------------------------

String _soloCifras(String s) => s.toUpperCase().replaceAll(RegExp(r'[^0-9X]'), '');

/// ISBN-10 con su cifra de control bien (la última puede ser X).
bool isbn10Valido(String s) {
  final c = _soloCifras(s);
  if (!RegExp(r'^\d{9}[\dX]$').hasMatch(c)) return false;
  var suma = 0;
  for (var i = 0; i < 10; i++) {
    final v = c[i] == 'X' ? 10 : int.parse(c[i]);
    suma += v * (10 - i);
  }
  return suma % 11 == 0;
}

/// Código EAN-13 (también ISBN-13) con su cifra de control bien.
bool ean13Valido(String s) {
  final c = s.replaceAll(RegExp(r'\D'), '');
  if (c.length != 13) return false;
  var suma = 0;
  for (var i = 0; i < 12; i++) {
    suma += int.parse(c[i]) * (i.isEven ? 1 : 3);
  }
  return (10 - suma % 10) % 10 == int.parse(c[12]);
}

/// ISBN-13: EAN-13 válido que empieza por 978 o 979.
bool isbn13Valido(String s) {
  final c = s.replaceAll(RegExp(r'\D'), '');
  return ean13Valido(c) && (c.startsWith('978') || c.startsWith('979'));
}

/// ISBN-10 → ISBN-13 (978 delante y otra cifra de control).
String isbn13De10(String isbn10) {
  final base = '978${_soloCifras(isbn10).substring(0, 9)}';
  var suma = 0;
  for (var i = 0; i < 12; i++) {
    suma += int.parse(base[i]) * (i.isEven ? 1 : 3);
  }
  return '$base${(10 - suma % 10) % 10}';
}

/// ISBN-13 de 978 → ISBN-10 ('' si es de 979, que no tiene ISBN-10).
String isbn10De13(String isbn13) {
  final c = isbn13.replaceAll(RegExp(r'\D'), '');
  if (!c.startsWith('978') || c.length != 13) return '';
  final base = c.substring(3, 12);
  var suma = 0;
  for (var i = 0; i < 9; i++) {
    suma += int.parse(base[i]) * (10 - i);
  }
  final r = (11 - suma % 11) % 11;
  return '$base${r == 10 ? 'X' : r}';
}

/// ISSN (8 cifras, la última puede ser X) con su cifra de control bien.
bool issnValido(String s) {
  final c = _soloCifras(s);
  if (!RegExp(r'^\d{7}[\dX]$').hasMatch(c)) return false;
  var suma = 0;
  for (var i = 0; i < 7; i++) {
    suma += int.parse(c[i]) * (8 - i);
  }
  final r = (11 - suma % 11) % 11;
  return (r == 10 ? 'X' : '$r') == c[7];
}

/// «12345679» → «1234-5679».
String issnConGuion(String s) {
  final c = _soloCifras(s);
  return c.length == 8 ? '${c.substring(0, 4)}-${c.substring(4)}' : s;
}

/// El ISSN de un código de barras de revista (EAN-13 que empieza por 977: 977 + 7 cifras del ISSN + 2 de
/// variante + control); '' si no lo es.
String issnDeCodigo(String ean) {
  final c = ean.replaceAll(RegExp(r'\D'), '');
  if (c.length != 13 || !c.startsWith('977') || !ean13Valido(c)) return '';
  final base = c.substring(3, 10);
  var suma = 0;
  for (var i = 0; i < 7; i++) {
    suma += int.parse(base[i]) * (8 - i);
  }
  final r = (11 - suma % 11) % 11;
  return issnConGuion('$base${r == 10 ? 'X' : r}');
}

/// Qué es lo que se ha escrito o leído: un ISBN (siempre como ISBN-13), un ISSN o nada de eso.
sealed class CodigoLibro {
  const CodigoLibro();
}

class CodigoIsbn extends CodigoLibro {
  const CodigoIsbn(this.isbn13);
  final String isbn13;
  @override
  bool operator ==(Object other) => other is CodigoIsbn && other.isbn13 == isbn13;
  @override
  int get hashCode => isbn13.hashCode;
  @override
  String toString() => 'ISBN $isbn13';
}

class CodigoIssn extends CodigoLibro {
  const CodigoIssn(this.issn);
  final String issn;
  @override
  bool operator ==(Object other) => other is CodigoIssn && other.issn == issn;
  @override
  int get hashCode => issn.hashCode;
  @override
  String toString() => 'ISSN $issn';
}

/// Reconoce un código escrito o leído del código de barras: ISBN-10, ISBN-13 (con guiones o espacios), EAN de
/// revista (977) o ISSN. null si no es ninguno válido.
CodigoLibro? codigoLibro(String s) {
  final c = _soloCifras(s);
  if (c.length == 13 && isbn13Valido(c)) return CodigoIsbn(c);
  if (c.length == 10 && isbn10Valido(c)) return CodigoIsbn(isbn13De10(c));
  // Código de barras de revista con suplemento de 2 o 5 cifras pegado (lo da a veces el lector).
  if (c.length >= 13 && c.startsWith('977')) {
    final issn = issnDeCodigo(c.substring(0, 13));
    if (issn.isNotEmpty) return CodigoIssn(issn);
  }
  if (c.length == 8 && issnValido(c)) return CodigoIssn(issnConGuion(c));
  return null;
}

/// Los ISBN e ISSN que aparecen en un texto leído de una foto (la página de créditos o la contracubierta:
/// «ISBN: 978-84-376-0494-7», «ISBN 84-376-0494-X», «ISSN 0213-4721»), sin repetir. Valen también los números
/// de 13 cifras que empiezan por 978/979 aunque no lleven «ISBN» delante (debajo del código de barras).
List<CodigoLibro> codigosEnTexto(String texto) {
  final vistos = <CodigoLibro>{};
  final t = texto.replaceAll('\n', ' ');
  for (final m in RegExp(
    r'ISBN(?:[-‐ ]?1[03])?\s*[:.]?\s*((?:97[89][\s‐-]*)?[\dXx][\d\s‐-]{7,16}[\dXx])',
    caseSensitive: false,
  ).allMatches(t)) {
    // El número puede ir seguido de otro (otra edición): se prueba primero entero y luego recortado.
    final crudo = m.group(1)!;
    final c = _soloCifras(crudo);
    for (final n in [c, if (c.length > 13) c.substring(0, 13), if (c.length > 10) c.substring(0, 10)]) {
      final r = codigoLibro(n);
      if (r is CodigoIsbn) {
        vistos.add(r);
        break;
      }
    }
  }
  for (final m in RegExp(r'ISSN\s*[:.]?\s*(\d{4}\s*[-‐]?\s*\d{3}[\dXx])', caseSensitive: false).allMatches(t)) {
    final r = codigoLibro(m.group(1)!);
    if (r is CodigoIssn) vistos.add(r);
  }
  for (final m in RegExp(r'(?<!\d)(9[\s‐-]?7[\s‐-]?[789](?:[\s‐-]?\d){10})(?!\d)').allMatches(t)) {
    final r = codigoLibro(m.group(1)!);
    if (r != null) vistos.add(r);
  }
  return vistos.toList();
}

// --- el libro --------------------------------------------------------------------------------------------

/// Las bases que se consultan, en su orden.
enum BaseLibros {
  openLibrary('Open Library'),
  googleBooks('Google Books');

  const BaseLibros(this.nombre);
  final String nombre;
}

class Libro {
  Libro({
    this.titulo = '',
    this.subtitulo = '',
    this.autores = const [],
    this.editorial = '',
    this.fecha = '',
    this.isbn13 = '',
    this.issn = '',
    this.paginas = 0,
    this.idioma = '',
    this.temas = const [],
    this.descripcion = '',
    this.portada = '',
    this.portadaGrande = '',
    Map<BaseLibros, String>? enlaces,
  }) : enlaces = enlaces ?? {};

  String titulo, subtitulo, editorial, fecha, isbn13, issn, idioma, descripcion;

  /// Carátula pequeña (para la lista) y grande (para la ficha y para guardarla); '' si no hay.
  String portada, portadaGrande;
  List<String> autores, temas;
  int paginas;

  /// Página del libro en cada base que lo ha dado (y así se sabe de dónde salen los datos).
  final Map<BaseLibros, String> enlaces;

  String get anio => RegExp(r'\b(1[5-9]\d\d|20\d\d)\b').firstMatch(fecha)?.group(1) ?? '';
  String get isbn10 => isbn10De13(isbn13);
  String get autor => autores.join(', ');

  /// Con lo que importa: título, autor, editorial, año y portada.
  bool get completo =>
      titulo.isNotEmpty && autores.isNotEmpty && editorial.isNotEmpty && anio.isNotEmpty && portada.isNotEmpty;

  /// «Título - Autor (Año)»: para los nombres de los informes y de la portada guardada.
  String get nombre {
    final b = StringBuffer(titulo);
    if (autores.isNotEmpty) b.write(' - ${autores.first}');
    if (anio.isNotEmpty) b.write(' ($anio)');
    return b.toString();
  }

  /// Para no repetir el mismo libro que dan dos bases: su ISBN o, sin él, título y primer autor.
  String get clave => isbn13.isNotEmpty
      ? isbn13
      : '${normalizarTitulo(titulo)}|${normalizarTitulo(autores.isEmpty ? '' : autores.first)}';

  /// Completa los datos que faltan con los de [o] (el mismo libro según otra base).
  void completarCon(Libro o) {
    if (titulo.isEmpty) titulo = o.titulo;
    if (subtitulo.isEmpty) subtitulo = o.subtitulo;
    if (autores.isEmpty) autores = o.autores;
    if (editorial.isEmpty) editorial = o.editorial;
    if (anio.isEmpty && o.fecha.isNotEmpty) fecha = o.fecha;
    if (isbn13.isEmpty) isbn13 = o.isbn13;
    if (issn.isEmpty) issn = o.issn;
    if (paginas == 0) paginas = o.paginas;
    if (idioma.isEmpty) idioma = o.idioma;
    if (temas.isEmpty) temas = o.temas;
    if (descripcion.isEmpty) descripcion = o.descripcion;
    if (portada.isEmpty) portada = o.portada;
    if (portadaGrande.isEmpty) portadaGrande = o.portadaGrande;
    o.enlaces.forEach((k, v) => enlaces.putIfAbsent(k, () => v));
  }

  /// Los datos para la ficha y los informes, en orden y sin los vacíos.
  List<(String, String)> get datos => [
    (tr('Título'), titulo),
    if (subtitulo.isNotEmpty) (tr('Subtítulo'), subtitulo),
    if (autores.isNotEmpty) (autores.length == 1 ? tr('Autor') : tr('Autores'), autor),
    if (editorial.isNotEmpty) (tr('Editorial'), editorial),
    if (fecha.isNotEmpty) (tr('Fecha de publicación'), fecha),
    if (isbn13.isNotEmpty) ('ISBN-13', isbn13ConGuiones(isbn13)),
    if (isbn10.isNotEmpty) ('ISBN-10', isbn10),
    if (issn.isNotEmpty) ('ISSN', issn),
    if (paginas > 0) (tr('Páginas'), '$paginas'),
    if (idioma.isNotEmpty) (tr('Idioma'), nombreIdioma(idioma)),
    if (temas.isNotEmpty) (tr('Temas'), temas.take(8).join(', ')),
    (
      tr('Datos de'),
      [
        for (final b in BaseLibros.values)
          if (enlaces.containsKey(b)) b.nombre,
      ].join(', '),
    ),
  ];
}

/// «9788437604947» → «978-84-37604947» (prefijo y país; el resto sin partir, que depende de cada editorial).
String isbn13ConGuiones(String isbn) {
  final c = isbn.replaceAll(RegExp(r'\D'), '');
  if (c.length != 13) return isbn;
  // Países de 2 cifras más habituales en castellano (84 España; 950 Argentina, 956 Chile… son de 3).
  final pais = c.substring(3, 5) == '84' ? 2 : (c[3] == '0' || c[3] == '1' ? 1 : (c.substring(3, 5) == '95' ? 3 : 0));
  if (pais == 0) return '${c.substring(0, 3)}-${c.substring(3)}';
  return '${c.substring(0, 3)}-${c.substring(3, 3 + pais)}-${c.substring(3 + pais)}';
}

/// Nombre de un idioma por su código («es», «spa», «eng»…); el código si no se conoce.
String nombreIdioma(String c) => switch (c.toLowerCase()) {
  'es' || 'spa' => tr('Castellano'),
  'en' || 'eng' => tr('Inglés'),
  'ca' || 'cat' => tr('Catalán'),
  'gl' || 'glg' => tr('Gallego'),
  'eu' || 'baq' || 'eus' => tr('Euskera'),
  'fr' || 'fre' || 'fra' => tr('Francés'),
  'it' || 'ita' => tr('Italiano'),
  'pt' || 'por' => tr('Portugués'),
  'de' || 'ger' || 'deu' => tr('Alemán'),
  _ => c,
};

// --- peticiones ------------------------------------------------------------------------------------------

typedef RespuestaLibros = ({int codigo, String cuerpo});

/// Hace la petición. Las pruebas lo sustituyen (en el entorno de desarrollo estas webs no se alcanzan).
Future<RespuestaLibros> Function(Uri uri) peticionLibros = _peticionRed;

Future<RespuestaLibros> _peticionRed(Uri uri) async {
  final cliente = await clienteHttp();
  try {
    final pet = await cliente.getUrl(uri);
    pet.headers
      ..set(HttpHeaders.userAgentHeader, 'TotalTeca/1.1.0 (catalogador)')
      ..set(HttpHeaders.acceptHeader, 'application/json');
    final resp = await pet.close().timeout(const Duration(seconds: 15));
    final cuerpo = await resp.transform(utf8.decoder).join().timeout(const Duration(seconds: 30));
    return (codigo: resp.statusCode, cuerpo: cuerpo);
  } finally {
    cliente.close(force: true);
  }
}

/// Google Books pide ir más despacio o no admite más búsquedas sin clave hoy (429/403).
class LimiteGoogleBooks implements Exception {
  const LimiteGoogleBooks();
}

String get sinConexionLibros =>
    tr('No se puede conectar con las bases de libros. Comprueba la conexión a Internet y vuelve a intentarlo.');

Future<Map<String, dynamic>?> _json(Uri uri, BaseLibros base) async {
  final r = await peticionLibros(uri);
  if (base == BaseLibros.googleBooks && (r.codigo == 429 || r.codigo == 403)) throw const LimiteGoogleBooks();
  if (r.codigo == 404) return null;
  if (r.codigo != 200) {
    throw tr('{base} no respondió bien (código {codigo}). Vuelve a intentarlo dentro de un rato.', {
      'base': base.nombre,
      'codigo': r.codigo,
    });
  }
  final j = jsonDecode(r.cuerpo);
  return j is Map<String, dynamic> ? j : null;
}

String _https(String url) => url.startsWith('http://') ? 'https://${url.substring(7)}' : url;

String _texto(Object? o) => o is String ? o.trim() : '';

List<String> _textos(Object? o) => [
  for (final x in o is List ? o : const []) ?(x is String ? x.trim() : (x is Map ? _texto(x['name']) : null)),
].where((s) => s.isNotEmpty).toList();

// Open Library -------------------------------------------------------------------------------------------

Libro? _olDeIsbn(Map<String, dynamic> j, String isbn13) {
  final d = j['ISBN:$isbn13'];
  if (d is! Map) return null;
  final ids = d['identifiers'] is Map ? d['identifiers'] as Map : const {};
  final isbns = [..._textos(ids['isbn_13']), ..._textos(ids['isbn_10']).map(isbn13De10)];
  final cover = d['cover'] is Map ? d['cover'] as Map : const {};
  return Libro(
    titulo: _texto(d['title']),
    subtitulo: _texto(d['subtitle']),
    autores: _textos(d['authors']),
    editorial: _textos(d['publishers']).join(', '),
    fecha: _texto(d['publish_date']),
    isbn13: isbns.firstWhere(isbn13Valido, orElse: () => isbn13),
    paginas: (d['number_of_pages'] as num?)?.toInt() ?? 0,
    temas: _textos(d['subjects']),
    portada: _https(_texto(cover['medium'])),
    portadaGrande: _https(_texto(cover['large']).isNotEmpty ? _texto(cover['large']) : _texto(cover['medium'])),
    enlaces: {BaseLibros.openLibrary: _https(_texto(d['url']))},
  );
}

Libro _olDeBusqueda(Map d) {
  final isbns = _textos(d['isbn']);
  final isbn = isbns.firstWhere(
    (s) => s.length == 13 && isbn13Valido(s),
    orElse: () {
      final diez = isbns.firstWhere(isbn10Valido, orElse: () => '');
      return diez.isEmpty ? '' : isbn13De10(diez);
    },
  );
  final cover = (d['cover_i'] as num?)?.toInt();
  final idioma = _textos(d['language']);
  return Libro(
    titulo: _texto(d['title']),
    subtitulo: _texto(d['subtitle']),
    autores: _textos(d['author_name']),
    editorial: _textos(d['publisher']).take(1).join(),
    fecha: d['first_publish_year'] == null ? '' : '${d['first_publish_year']}',
    isbn13: isbn,
    paginas: (d['number_of_pages_median'] as num?)?.toInt() ?? 0,
    idioma: idioma.length == 1 ? idioma.first : '',
    temas: _textos(d['subject']).take(8).toList(),
    portada: cover == null ? '' : 'https://covers.openlibrary.org/b/id/$cover-M.jpg',
    portadaGrande: cover == null ? '' : 'https://covers.openlibrary.org/b/id/$cover-L.jpg',
    enlaces: {BaseLibros.openLibrary: 'https://openlibrary.org${_texto(d['key'])}'},
  );
}

Future<List<Libro>> _openLibrary({String isbn13 = '', String titulo = '', String autor = '', String libre = ''}) async {
  if (isbn13.isNotEmpty) {
    final j = await _json(
      Uri.https('openlibrary.org', '/api/books', {'bibkeys': 'ISBN:$isbn13', 'format': 'json', 'jscmd': 'data'}),
      BaseLibros.openLibrary,
    );
    final l = j == null ? null : _olDeIsbn(j, isbn13);
    return l == null || l.titulo.isEmpty ? [] : [l];
  }
  final j = await _json(
    Uri.https('openlibrary.org', '/search.json', {
      if (titulo.isNotEmpty) 'title': titulo,
      if (autor.isNotEmpty) 'author': autor,
      if (libre.isNotEmpty) 'q': libre,
      'limit': '25',
      'fields':
          'key,title,subtitle,author_name,first_publish_year,isbn,cover_i,publisher,number_of_pages_median,language,subject',
    }),
    BaseLibros.openLibrary,
  );
  return [for (final d in (j?['docs'] as List? ?? const []).whereType<Map>()) _olDeBusqueda(d)];
}

// Google Books -------------------------------------------------------------------------------------------

Libro _gbDeVolumen(Map v) {
  final i = v['volumeInfo'] is Map ? v['volumeInfo'] as Map : const {};
  var isbn13 = '', issn = '';
  for (final id in (i['industryIdentifiers'] as List? ?? const []).whereType<Map>()) {
    final tipo = _texto(id['type']), n = _texto(id['identifier']);
    if (tipo == 'ISBN_13' && isbn13Valido(n)) isbn13 = n;
    if (tipo == 'ISBN_10' && isbn13.isEmpty && isbn10Valido(n)) isbn13 = isbn13De10(n);
    if (tipo == 'ISSN' && issnValido(n)) issn = issnConGuion(n);
  }
  final img = i['imageLinks'] is Map ? i['imageLinks'] as Map : const {};
  final peq = _https(
    _texto(img['thumbnail']).isNotEmpty ? _texto(img['thumbnail']) : _texto(img['smallThumbnail']),
  ).replaceAll('&edge=curl', '');
  // La «thumbnail» es de unos 128 px de ancho; con zoom=0 Google da la mayor que tiene.
  final grande = _https(
    [img['extraLarge'], img['large'], img['medium']].map(_texto).firstWhere((s) => s.isNotEmpty, orElse: () => ''),
  );
  return Libro(
    titulo: _texto(i['title']),
    subtitulo: _texto(i['subtitle']),
    autores: _textos(i['authors']),
    editorial: _texto(i['publisher']),
    fecha: _texto(i['publishedDate']),
    isbn13: isbn13,
    issn: issn,
    paginas: (i['pageCount'] as num?)?.toInt() ?? 0,
    idioma: _texto(i['language']),
    temas: _textos(i['categories']),
    descripcion: _texto(i['description']).replaceAll(RegExp(r'<[^>]+>'), ''),
    portada: peq,
    portadaGrande: grande.isNotEmpty ? grande : (peq.isEmpty ? '' : peq.replaceFirst('zoom=1', 'zoom=0')),
    enlaces: {
      BaseLibros.googleBooks: _https(
        _texto(i['canonicalVolumeLink']).isNotEmpty ? _texto(i['canonicalVolumeLink']) : _texto(i['infoLink']),
      ),
    },
  );
}

String _frase(String s) => s.contains(' ') ? '"${s.replaceAll('"', '')}"' : s;

Future<List<Libro>> _googleBooks(
  String clave, {
  String isbn13 = '',
  String issn = '',
  String titulo = '',
  String autor = '',
  String libre = '',
}) async {
  final q = isbn13.isNotEmpty
      ? 'isbn:$isbn13'
      : issn.isNotEmpty
      ? 'issn:${issn.replaceAll('-', '')}'
      : [
          if (titulo.isNotEmpty) 'intitle:${_frase(titulo)}',
          if (autor.isNotEmpty) 'inauthor:${_frase(autor)}',
          if (libre.isNotEmpty) libre,
        ].join(' ');
  final j = await _json(
    Uri.https('www.googleapis.com', '/books/v1/volumes', {
      'q': q,
      'maxResults': '25',
      'printType': issn.isNotEmpty ? 'magazines' : 'all',
      if (clave.trim().isNotEmpty) 'key': clave.trim(),
    }),
    BaseLibros.googleBooks,
  );
  return [
    for (final v in (j?['items'] as List? ?? const []).whereType<Map>())
      if (_texto((v['volumeInfo'] as Map?)?['title']).isNotEmpty) _gbDeVolumen(v),
  ];
}

// --- la búsqueda en cadena -------------------------------------------------------------------------------

/// Qué se busca: un código (ISBN o ISSN) o título y autor.
class ConsultaLibro {
  const ConsultaLibro({this.codigo, this.titulo = '', this.autor = ''});
  final CodigoLibro? codigo;
  final String titulo, autor;
  bool get vacia => codigo == null && titulo.trim().isEmpty && autor.trim().isEmpty;
}

class BusquedaLibros {
  BusquedaLibros(this.libros, {this.consultadas = const {}, this.problema = '', this.limiteGoogle = false});
  final List<Libro> libros;

  /// Bases ya consultadas (las demás se pueden probar con «Buscar en más bases»).
  final Set<BaseLibros> consultadas;
  final String problema;

  /// Google Books no ha dejado buscar sin clave (o con la que hay): se puede poner una.
  final bool limiteGoogle;

  bool get quedanBases => consultadas.length < BaseLibros.values.length;
}

Future<List<Libro>> _preguntar(BaseLibros b, ConsultaLibro c, String claveGoogle, {bool suelta = false}) {
  final isbn = c.codigo is CodigoIsbn ? (c.codigo as CodigoIsbn).isbn13 : '';
  final issn = c.codigo is CodigoIssn ? (c.codigo as CodigoIssn).issn : '';
  final titulo = c.titulo.trim(), autor = c.autor.trim();
  switch (b) {
    case BaseLibros.openLibrary:
      // Open Library no busca por ISSN: con una revista, por su título si se dio.
      if (issn.isNotEmpty && titulo.isEmpty) return Future.value([]);
      if (suelta) return _openLibrary(libre: [titulo, autor].where((s) => s.isNotEmpty).join(' '));
      return _openLibrary(isbn13: isbn, titulo: isbn.isEmpty ? titulo : '', autor: isbn.isEmpty ? autor : '');
    case BaseLibros.googleBooks:
      if (suelta) return _googleBooks(claveGoogle, libre: [titulo, autor].where((s) => s.isNotEmpty).join(' '));
      return _googleBooks(
        claveGoogle,
        isbn13: isbn,
        issn: issn,
        titulo: isbn.isEmpty && issn.isEmpty ? titulo : '',
        autor: isbn.isEmpty && issn.isEmpty ? autor : '',
      );
  }
}

/// Junta [nuevos] a [lista] sin repetir: el que ya estaba se completa con los datos del nuevo.
void _juntar(List<Libro> lista, List<Libro> nuevos) {
  for (final n in nuevos) {
    final i = lista.indexWhere((l) => l.clave == n.clave);
    if (i >= 0) {
      lista[i].completarCon(n);
    } else {
      lista.add(n);
    }
  }
}

/// Busca el libro en las bases, en orden. Con [todas] = false se para en la primera que da algo (y, con un código,
/// solo si el libro ya está completo: si le falta algo, sigue con la siguiente para completarlo). Con [anterior], se
/// pregunta solo a las bases que faltan y se junta con lo que ya había («Buscar en más bases»).
Future<BusquedaLibros> buscarLibros(
  ConsultaLibro c, {
  String claveGoogle = '',
  bool todas = false,
  BusquedaLibros? anterior,
}) async {
  final lista = [...?anterior?.libros];
  final consultadas = {...?anterior?.consultadas};
  var limite = false;
  final problemas = <String>[];
  for (final b in BaseLibros.values) {
    if (consultadas.contains(b)) continue;
    // Sin más que buscar: con código, el libro completo; sin código, ya hay una lista donde elegir.
    if (!todas && anterior == null && lista.isNotEmpty && (c.codigo == null || lista.first.completo)) break;
    try {
      var r = await _preguntar(b, c, claveGoogle);
      // Título y autor juntos no dan nada (uno mal leído o mal escrito): se prueba con todo el texto suelto.
      if (r.isEmpty && c.codigo == null && c.titulo.trim().isNotEmpty && c.autor.trim().isNotEmpty) {
        r = await _preguntar(b, c, claveGoogle, suelta: true);
      }
      consultadas.add(b);
      _juntar(lista, r);
    } on LimiteGoogleBooks {
      consultadas.add(b);
      limite = true;
    } on SocketException {
      problemas.add(sinConexionLibros);
    } on HandshakeException {
      problemas.add(sinConexionLibros);
    } catch (e) {
      problemas.add(e is String ? e : '$e');
    }
  }
  return BusquedaLibros(
    lista,
    consultadas: consultadas,
    problema: lista.isEmpty && problemas.isNotEmpty ? problemas.toSet().join(' ') : '',
    limiteGoogle: limite,
  );
}

/// Completa un libro elegido de la lista preguntando por su ISBN a las bases que aún no lo han dado (hasta que
/// esté completo o, con [todas], a todas). Devuelve el mismo libro, completado.
Future<Libro> completarLibro(Libro l, {String claveGoogle = '', bool todas = false}) async {
  if (l.isbn13.isEmpty) return l;
  for (final b in BaseLibros.values) {
    if (l.enlaces.containsKey(b)) continue;
    if (!todas && l.completo) break;
    try {
      final r = await _preguntar(b, ConsultaLibro(codigo: CodigoIsbn(l.isbn13)), claveGoogle);
      for (final o in r) {
        l.completarCon(o);
      }
    } catch (_) {
      // Sin esa base, con lo que haya.
    }
  }
  return l;
}

/// Mención de las bases (sus condiciones piden decir de dónde salen los datos).
String get creditoLibros => tr('Datos de Open Library (openlibrary.org) y Google Books.');
