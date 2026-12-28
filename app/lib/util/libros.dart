// TotalTeca 2026 – datos de libros y publicaciones (pedido por el usuario el 24/12/2026): por ISBN (ISBN-10,
// ISBN-13 o el código de barras EAN 978/979 de la contracubierta), por ISSN (revistas: código de barras 977) o por
// título y autor. Bases, en este orden: Open Library (gratis y sin registro) y Google Books (sin clave tiene un
// límite diario compartido; con clave, gratis, no). Búsqueda en cadena: en cuanto una base da el libro completo, se
// para; «Buscar en más bases» pregunta a las que faltan. Solo consulta: no cambia el catálogo.
import 'dart:convert';
import 'dart:math' as math;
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

/// Depósito Legal de un libro o una revista editados en España («M 24507-1993»): se busca en la BNE.
class CodigoDepositoLegal extends CodigoLibro {
  const CodigoDepositoLegal(this.deposito);
  final String deposito;
  @override
  bool operator ==(Object other) => other is CodigoDepositoLegal && other.deposito == deposito;
  @override
  int get hashCode => deposito.hashCode;
  @override
  String toString() => 'D.L. $deposito';
}

/// Reconoce un código escrito o leído del código de barras: ISBN-10, ISBN-13 (con guiones o espacios), EAN de
/// revista (977), ISSN o Depósito Legal (escrito: «M-24507-1993», «D.L. B 1234-85»). null si no es ninguno válido.
CodigoLibro? codigoLibro(String s) {
  final dl = RegExp(r'[A-Za-z]').hasMatch(s.replaceAll(RegExp(r'[Xx]\s*$'), ''))
      ? (depositoLegalEnTexto(s).isNotEmpty ? depositoLegalEnTexto(s) : normalizarDepositoLegal(s))
      : '';
  if (dl.isNotEmpty) return CodigoDepositoLegal(dl);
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
  // El Depósito Legal, el último: solo sirve si no hay ISBN ni ISSN.
  final dl = depositoLegalEnTexto(t);
  if (dl.isNotEmpty && vistos.isEmpty) vistos.add(CodigoDepositoLegal(dl));
  return vistos.toList();
}

// --- el libro --------------------------------------------------------------------------------------------

/// Las bases que se consultan, en su orden.
enum BaseLibros {
  openLibrary('Open Library'),
  bne('Biblioteca Nacional de España'),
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
    // Una base con otro libro bajo el mismo ISBN no completa nada: Open Library tiene el 978-84-87333-31-6 de «La
    // gaita de boto aragonesa» puesto en «Aragón en la monarquía de Felipe II» y su subtítulo acababa en la ficha
    // (portable n276).
    if (!titulosParecidos(titulo, o.titulo)) return;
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
      ..set(HttpHeaders.userAgentHeader, 'TotalTeca/2.0.0 (catalogador)')
      ..set(HttpHeaders.acceptHeader, uri.host == 'catalogo.bne.es' ? 'application/xml' : 'application/json');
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
    temas: _textos(d['subjects']).take(8).toList(),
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
    if (l != null && l.titulo.isNotEmpty && l.portada.isNotEmpty) return [l];
    // /api/books no tiene todas las ediciones ni siempre su portada; el buscador sí (con la edición de ese ISBN).
    final b = await _olBuscarIsbn(isbn13);
    if (l == null || l.titulo.isEmpty) return b == null ? [] : [b];
    if (b != null) l.completarCon(b);
    return [l];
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

/// La edición de un ISBN en el buscador de Open Library (con los datos de su obra si a la edición le faltan).
Future<Libro?> _olBuscarIsbn(String isbn13) async {
  final j = await _json(
    Uri.https('openlibrary.org', '/search.json', {
      'isbn': isbn13,
      'limit': '1',
      'fields':
          'key,title,subtitle,author_name,first_publish_year,cover_i,subject,editions,editions.key,editions.title,'
          'editions.publisher,editions.publish_date,editions.isbn,editions.cover_i,editions.language',
    }),
    BaseLibros.openLibrary,
  );
  final docs = (j?['docs'] as List? ?? const []).whereType<Map>().toList();
  if (docs.isEmpty) return null;
  final obra = docs.first;
  final eds = ((obra['editions'] as Map?)?['docs'] as List? ?? const []).whereType<Map>().toList();
  final ed = eds.isEmpty ? const {} : eds.first;
  final cover = ((ed['cover_i'] ?? obra['cover_i']) as num?)?.toInt();
  final idioma = _textos(ed['language']);
  final fecha = _textos(ed['publish_date']);
  final clave = _texto(ed['key']).isNotEmpty ? _texto(ed['key']) : _texto(obra['key']);
  return Libro(
    titulo: _texto(ed['title']).isNotEmpty ? _texto(ed['title']) : _texto(obra['title']),
    subtitulo: _texto(obra['subtitle']),
    autores: _textos(obra['author_name']),
    editorial: _textos(ed['publisher']).take(1).join(),
    fecha: fecha.isNotEmpty ? fecha.first : (obra['first_publish_year'] == null ? '' : '${obra['first_publish_year']}'),
    isbn13: isbn13,
    idioma: idioma.length == 1 ? idioma.first : '',
    temas: _textos(obra['subject']).take(8).toList(),
    portada: cover == null ? '' : 'https://covers.openlibrary.org/b/id/$cover-M.jpg',
    portadaGrande: cover == null ? '' : 'https://covers.openlibrary.org/b/id/$cover-L.jpg',
    enlaces: {BaseLibros.openLibrary: 'https://openlibrary.org$clave'},
  );
}

// Biblioteca Nacional de España (catálogo por SRU, fichas MARC 21 en XML) -------------------------------

String _desXml(String s) => s
    .replaceAllMapped(RegExp(r'&#(x?)([0-9a-fA-F]+);'), (m) {
      final n = int.tryParse(m[2]!, radix: m[1]!.isEmpty ? 10 : 16);
      return n == null ? m[0]! : String.fromCharCode(n);
    })
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&apos;', "'")
    .replaceAll('&amp;', '&');

/// Los subcampos de cada campo de una ficha MARC: etiqueta → lista de (código → textos).
List<(String, Map<String, List<String>>)> _campos(String ficha) => [
  for (final m in RegExp(r'<datafield[^>]*tag="(\d{3})"[^>]*>(.*?)</datafield>', dotAll: true).allMatches(ficha))
    (
      m[1]!,
      () {
        final sub = <String, List<String>>{};
        for (final x in RegExp(r'<subfield code="(.)">(.*?)</subfield>', dotAll: true).allMatches(m[2]!)) {
          sub.putIfAbsent(x[1]!, () => []).add(_desXml(x[2]!).trim());
        }
        return sub;
      }(),
    ),
];

/// Quita la puntuación ISBD del final («La sombra del viento /», «Booket,», «[2016].»).
String _sinPuntuacion(String s) => s.replaceAll(RegExp(r'[\s/:;,=.]+$'), '').replaceAll(RegExp(r'^\[|\]$'), '').trim();

/// «Ruiz Zafón, Carlos» → «Carlos Ruiz Zafón».
String _nombreNatural(String s) {
  final t = _sinPuntuacion(s);
  final i = t.indexOf(', ');
  return i < 0 ? t : '${t.substring(i + 2)} ${t.substring(0, i)}';
}

Libro? _bneDeFicha(String ficha) {
  final campos = _campos(ficha);
  String primero(String tag, String code) {
    for (final (t, sub) in campos) {
      if (t == tag && (sub[code]?.isNotEmpty ?? false)) return sub[code]!.first;
    }
    return '';
  }

  final titulo = _sinPuntuacion(primero('245', 'a'));
  if (titulo.isEmpty) return null;
  var isbn = '';
  for (final (t, sub) in campos) {
    if (t != '020') continue;
    for (final a in sub['a'] ?? const <String>[]) {
      final c = codigoLibro(a.split(' ').first);
      if (c is CodigoIsbn) {
        isbn = c.isbn13;
        break;
      }
    }
    if (isbn.isNotEmpty) break;
  }
  final autores = [
    for (final (t, sub) in campos)
      if ((t == '100' || t == '700' || t == '110') && (sub['a']?.isNotEmpty ?? false)) _nombreNatural(sub['a']!.first),
  ];
  final editorial = _sinPuntuacion(primero('264', 'b').isNotEmpty ? primero('264', 'b') : primero('260', 'b'));
  var fecha = _sinPuntuacion(primero('264', 'c').isNotEmpty ? primero('264', 'c') : primero('260', 'c'));
  final ocho = RegExp(r'<controlfield tag="008">(.*?)</controlfield>').firstMatch(ficha)?[1] ?? '';
  if (fecha.isEmpty && ocho.length >= 11) fecha = ocho.substring(7, 11).replaceAll(RegExp(r'\D'), '');
  final idioma = ocho.length >= 38 ? ocho.substring(35, 38).trim() : '';
  final paginas = int.tryParse(RegExp(r'(\d+)\s*p').firstMatch(primero('300', 'a'))?[1] ?? '') ?? 0;
  final id = RegExp(r'<controlfield tag="001">(.*?)</controlfield>').firstMatch(ficha)?[1] ?? '';
  return Libro(
    titulo: titulo,
    subtitulo: _sinPuntuacion(primero('245', 'b')),
    autores: autores.toSet().toList(),
    editorial: editorial,
    fecha: fecha,
    isbn13: isbn,
    issn: issnConGuion(primero('022', 'a').replaceAll(RegExp(r'[^0-9Xx]'), '')),
    paginas: paginas,
    idioma: RegExp(r'^[a-z]{3}$').hasMatch(idioma) ? idioma : '',
    temas: <String>{
      for (final (t, sub) in campos)
        if (t == '650' && (sub['a']?.isNotEmpty ?? false)) _sinPuntuacion(sub['a']!.first),
    }.take(8).toList(),
    enlaces: {
      if (id.isNotEmpty)
        BaseLibros.bne: 'https://catalogo.bne.es/discovery/fulldisplay?docid=alma$id&context=L&vid=34BNE_INST:BNE',
    },
  );
}

Future<List<Libro>> _bne({
  String deposito = '',
  String isbn13 = '',
  String issn = '',
  String titulo = '',
  String autor = '',
  String libre = '',
}) async {
  String palabras(String indice, String texto) => [
    for (final w in normalizarTitulo(texto).split(' '))
      if (w.length > 1) '$indice=$w',
  ].join(' AND ');
  final consulta = deposito.isNotEmpty
      ? 'alma.all_for_ui="$deposito"'
      : isbn13.isNotEmpty
      ? 'alma.isbn=$isbn13'
      : issn.isNotEmpty
      ? 'alma.issn=$issn'
      : libre.isNotEmpty
      ? palabras('alma.all_for_ui', libre)
      : [palabras('alma.title', titulo), palabras('alma.creator', autor)].where((s) => s.isNotEmpty).join(' AND ');
  if (consulta.isEmpty) return [];
  final libros = <Libro>[];
  for (final ficha in await _fichasBne(consulta)) {
    final l = _bneDeFicha(ficha);
    if (l != null) libros.add(l);
  }
  // Primero las ediciones en el idioma del programa (la BNE trae también traducciones al catalán, polaco…).
  final propio = enIngles ? 'eng' : 'spa';
  final ordenados = [...libros.where((l) => l.idioma == propio), ...libros.where((l) => l.idioma != propio)];
  return ordenados;
}

/// Las fichas MARC (XML) que da el catálogo de la BNE para una consulta CQL.
Future<List<String>> _fichasBne(String consulta) async {
  final r = await peticionLibros(
    Uri.https('catalogo.bne.es', '/view/sru/34BNE_INST', {
      'version': '1.2',
      'operation': 'searchRetrieve',
      'recordSchema': 'marcxml',
      'maximumRecords': '25',
      'query': consulta,
    }),
  );
  if (r.codigo != 200) {
    throw tr('{base} no respondió bien (código {codigo}). Vuelve a intentarlo dentro de un rato.', {
      'base': BaseLibros.bne.nombre,
      'codigo': r.codigo,
    });
  }
  return [for (final m in RegExp(r'<recordData>(.*?)</recordData>', dotAll: true).allMatches(r.cuerpo)) m[1]!];
}

// Discos por Depósito Legal (BNE) -------------------------------------------------------------------------

/// Siglas de provincia del Depósito Legal (las de antes y las de ahora).
const _provinciasDL = {
  'A', 'AB', 'AL', 'AS', 'AV', 'B', 'BA', 'BI', 'BU', 'C', 'CA', 'CC', 'CE', 'CO', 'CR', 'CS', 'CU', 'GC', 'GE', //
  'GI', 'GR', 'GU', 'H', 'HU', 'J', 'L', 'LE', 'LO', 'LR', 'LU', 'M', 'MA', 'ML', 'MU', 'NA', 'O', 'OR', 'OU', 'P', //
  'PM', 'PO', 'S', 'SA', 'SE', 'SG', 'SO', 'SS', 'T', 'TE', 'TF', 'TO', 'V', 'VA', 'VI', 'Z', 'ZA', 'IB',
};

final _reDL = RegExp(r'\b([A-Z]{1,2})\s*[.\-‐–/ ]\s*(\d{1,3}(?:[.,]\d{3})?|\d{1,6})\s*[.\-‐–/ ]\s*((?:19|20)?\d{2})\b');
final _reMarcaDL = RegExp(
  // «D.L.» también como lo lee mal el lector de texto: «0.L.», «D.I.», «D,1.»…
  r'\b[d0o][.,]?\s*[li1|][.,]?(?=\s*[:.,]?\s*[A-Z0-9|]{1,2}\s*[.\-‐–/ ]\s*\d)|dep[oó0]s[il1]to\s*[li1]egal|dep\.\s*leg(?:al)?\.?',
  caseSensitive: false,
);

/// Pone un Depósito Legal como lo escribe la BNE: «M-24.507-93» → «M 24507-1993». '' si no lo parece.
String normalizarDepositoLegal(String texto) {
  final m = _reDL.firstMatch(texto.toUpperCase().trim());
  if (m == null || !_provinciasDL.contains(m[1])) return '';
  final n = m[2]!.replaceAll(RegExp(r'[.,]'), '');
  if (n.isEmpty || int.parse(n) == 0) return '';
  var a = m[3]!;
  if (a.length == 2) {
    final yy = int.parse(a), hoy = DateTime.now().year % 100;
    a = '${yy <= hoy ? 20 : 19}$a';
  }
  return '${m[1]} ${int.parse(n)}-$a';
}

/// Busca un Depósito Legal en un texto: solo si va detrás de «D.L.», «Dep. Legal» o «Depósito legal» (así no se
/// confunde con un número de catálogo). '' si no hay.
String depositoLegalEnTexto(String texto) {
  final conMarca = _depositoConMarca(texto);
  if (conMarca.isNotEmpty) return conMarca;
  // Sin la marca (el lector de Windows a veces no lee «D.L.»; portable n276): solo la forma completa, con guiones y
  // año de cuatro cifras («B-20278-2005», «M-24.507-1993»), que no se confunde con un número de catálogo.
  for (final m in _reDLCompleto.allMatches(texto.toUpperCase())) {
    final dl = normalizarDepositoLegal(m[0]!);
    if (dl.isNotEmpty) return dl;
  }
  return '';
}

final _reDLCompleto = RegExp(r'(?<![A-Z0-9])[A-Z]{1,2}\s?[-‐–]\s?\d{1,3}(?:\.?\d{3})\s?[-‐–]\s?(?:19|20)\d{2}(?!\d)');

String _depositoConMarca(String texto) {
  for (final m in _reMarcaDL.allMatches(texto)) {
    final resto = texto.substring(m.end).replaceFirst(RegExp(r'^\s*[:.,]?\s*'), '');
    for (final intento in [resto.toUpperCase(), _letraProvincia(resto.toUpperCase())]) {
      final r = _reDL.matchAsPrefix(intento);
      if (r != null) {
        final dl = normalizarDepositoLegal(r[0]!);
        if (dl.isNotEmpty) return dl;
      }
    }
  }
  return '';
}

/// Las siglas de la provincia leídas como cifras por el lector de texto («D.L. 8-20278-2005» con la B como 8;
/// portable n276, lector de Windows): solo detrás de la marca «D.L.», así que no se confunde con otra cosa.
String _letraProvincia(String s) {
  const parecidas = {'8': 'B', '5': 'S', '2': 'Z', '0': 'O', '6': 'G', '1': 'L', '|': 'L'};
  final m = RegExp(r'^([0-9A-Z|]{1,2})(?=\s*[.\-‐–/ ]\s*\d)').firstMatch(s);
  if (m == null) return s;
  final siglas = m[1]!.split('').map((c) => parecidas[c] ?? c).join();
  return siglas + s.substring(m.end);
}

/// Un disco (o casete, o vinilo) en el catálogo de la BNE.
class FichaBne {
  FichaBne({
    this.titulo = '',
    this.artista = '',
    this.sello = '',
    this.catalogo = '',
    this.anio = '',
    this.formato = '',
    this.depositoLegal = '',
    this.codigoBarras = '',
    this.interpretes = const [],
    this.contenido = '',
    this.tipo = '',
    this.sistema = '',
  });
  final String titulo, artista, sello, catalogo, anio, formato, depositoLegal, codigoBarras, contenido;

  /// Requisitos del sistema y notas (campos 538, 753, 500 y 245 b): en los juegos dicen la consola («PlayStation 2»).
  final String sistema;

  /// Tipo de la ficha MARC (posición 6 de la cabecera): i/j = grabación sonora, g = vídeo, m = programa o juego,
  /// a = texto (libro o revista).
  final String tipo;
  bool get esSonido => tipo == 'i' || tipo == 'j';
  bool get esVideo => tipo == 'g';
  bool get esJuego => tipo == 'm';
  final List<String> interpretes;

  String get enlace => Uri.https('catalogo.bne.es', '/discovery/search', {
    'query': 'any,contains,"$depositoLegal"',
    'vid': '34BNE_INST:BNE',
  }).toString();

  /// Los datos para la ficha y los informes, en orden y sin los vacíos.
  List<(String, String)> get datos => [
    (tr('Título'), titulo),
    if (artista.isNotEmpty) (esSonido ? tr('Artista') : (esVideo ? tr('Dirección') : tr('Autor')), artista),
    if (interpretes.isNotEmpty) (tr('Intérpretes'), interpretes.join(', ')),
    if (sello.isNotEmpty) (esSonido ? tr('Sello') : tr('Editorial'), sello),
    if (catalogo.isNotEmpty) (tr('Número de catálogo'), catalogo),
    if (anio.isNotEmpty) (tr('Año'), anio),
    if (formato.isNotEmpty) (tr('Formato'), formato),
    if (depositoLegal.isNotEmpty) (tr('Depósito legal'), depositoLegal),
    if (codigoBarras.isNotEmpty) (tr('Código de barras'), codigoBarras),
    if (contenido.isNotEmpty) (tr('Contenido'), contenido),
    (tr('Datos de'), BaseLibros.bne.nombre),
  ];
}

FichaBne? _discoDeFicha(String ficha) {
  final campos = _campos(ficha);
  final cabecera = RegExp(r'<leader>(.*?)</leader>').firstMatch(ficha)?[1] ?? '';
  List<String> todos(String tag, String code) => [
    for (final (t, sub) in campos)
      if (t == tag) ...?sub[code],
  ];
  String primero(String tag, String code) => todos(tag, code).firstOrNull ?? '';
  final titulo = _sinPuntuacion(primero('245', 'a'));
  if (titulo.isEmpty) return null;
  var artista = primero('100', 'a').isNotEmpty
      ? _nombreNatural(primero('100', 'a'))
      : _sinPuntuacion(primero('110', 'a'));
  // «BMG Ariola: 74321 24254 2» o «82876 701512» + sello aparte.
  var sello = '', catalogo = '';
  final n028 = primero('028', 'a');
  final dos = n028.indexOf(':');
  if (dos > 0) {
    sello = n028.substring(0, dos).trim();
    catalogo = n028.substring(dos + 1).trim();
  } else {
    catalogo = n028.trim();
    sello = primero('028', 'b');
  }
  final publicado = [...todos('264', 'b'), ...todos('260', 'b')].map(_sinPuntuacion).where((x) => x.isNotEmpty);
  if (sello.isEmpty && publicado.isNotEmpty) sello = publicado.first;
  sello = sello.replaceFirst(RegExp(r',?\s*\[?(1[89]|20)\d{2}\]?$'), '').trim();
  sello = sello.replaceFirst(
    RegExp(r'^(editado y distribuido por|editado por|distribuido por)\s+', caseSensitive: false),
    '',
  );
  final fecha = primero('264', 'c').isNotEmpty ? primero('264', 'c') : primero('260', 'c');
  var anio = RegExp(r'(1[89]|20)\d{2}').firstMatch(fecha)?[0] ?? '';
  final dl = normalizarDepositoLegal(primero('017', 'a'));
  if (anio.isEmpty && dl.length > 4) anio = dl.substring(dl.length - 4);
  final interpretes = [
    for (final (t, sub) in campos)
      if (t == '700' && (sub['a']?.isNotEmpty ?? false)) _nombreNatural(sub['a']!.first),
  ];
  if (artista.isEmpty && interpretes.isNotEmpty) artista = interpretes.first;
  final codigo = todos(
    '024',
    'a',
  ).map((x) => x.replaceAll(RegExp(r'\D'), '')).firstWhere((x) => x.length == 12 || x.length == 13, orElse: () => '');
  return FichaBne(
    titulo: titulo,
    artista: artista,
    sello: sello,
    catalogo: catalogo,
    anio: anio,
    formato: _sinPuntuacion(primero('300', 'a')),
    depositoLegal: dl,
    codigoBarras: codigo,
    interpretes: interpretes.where((x) => x != artista).take(8).toList(),
    contenido: _sinPuntuacion(primero('505', 'a')),
    tipo: cabecera.length > 6 ? cabecera[6] : '',
    sistema: [...todos('538', 'a'), ...todos('753', 'a'), ...todos('245', 'b'), ...todos('500', 'a')].join(' · '),
  );
}

/// Busca en la BNE por palabras del título (y, si se da, de [libre]: cualquier campo), con los de [tipos] primero
/// (letras de [FichaBne.tipo]; «m» = programas y juegos). Para los juegos, que la BNE guarda con su Depósito Legal.
Future<List<FichaBne>> buscarEnBnePorTitulo(String titulo, {String tipos = '', bool soloTipos = false}) async {
  final ws = [
    for (final w in normalizarTitulo(titulo).split(' '))
      if (w.length > 1) 'alma.title=$w',
  ];
  if (ws.isEmpty) return [];
  final l = [for (final f in await _fichasBne(ws.join(' AND '))) ?_discoDeFicha(f)];
  if (tipos.isEmpty) return l;
  final de = l.where((x) => tipos.contains(x.tipo)).toList();
  return soloTipos ? de : [...de, ...l.where((x) => !tipos.contains(x.tipo))];
}

/// Busca en el catálogo de la BNE lo que tiene ese Depósito Legal (normalizado con [normalizarDepositoLegal]):
/// discos, películas, juegos, libros… Puede haber más de uno (el mismo número en otro soporte, una reedición o una
/// colección). Con [tipos] (letras de [FichaBne.tipo]), primero los de esos tipos.
Future<List<FichaBne>> buscarPorDepositoLegal(String depositoLegal, {String tipos = ''}) async {
  final dl = normalizarDepositoLegal(depositoLegal);
  if (dl.isEmpty) return [];
  final fichas = await _fichasBne('alma.all_for_ui="$dl"');
  final l = [
    for (final f in fichas)
      if (_discoDeFicha(f) case final d? when d.depositoLegal == dl) d,
  ];
  if (tipos.isEmpty) return l;
  return [...l.where((x) => tipos.contains(x.tipo)), ...l.where((x) => !tipos.contains(x.tipo))];
}

/// La ficha de lo que la BNE tiene con ese código de barras (null si no lo tiene). Su [FichaBne.tipo] (letra 6 de la
/// cabecera MARC: «j» música, «i» sonido, «g» vídeo, «a» texto, «c»/«d» partituras, «m» programas y juegos…) dice qué
/// es un código de producto (ni ISBN ni ISSN): un DVD con solo su código de barras se buscaba como disco (A55 con la
/// APK 18). Un EAN-13 que empieza por 0 se busca también como UPC-A.
Future<FichaBne?> fichaPorCodigoBarras(String codigo) async {
  final c = codigo.replaceAll(RegExp(r'\D'), '');
  if (c.length != 12 && c.length != 13) return null;
  final variantes = {c, if (c.length == 13 && c.startsWith('0')) c.substring(1), if (c.length == 12) '0$c'};
  final consulta = variantes.map((v) => 'alma.all_for_ui="$v"').join(' OR ');
  String sinCeros(String x) => x.replaceFirst(RegExp(r'^0+'), '');
  for (final f in await _fichasBne(consulta)) {
    final d = _discoDeFicha(f);
    if (d != null && d.tipo.isNotEmpty && sinCeros(d.codigoBarras) == sinCeros(c)) return d;
  }
  return null;
}

/// El tipo de [fichaPorCodigoBarras] ('' si la BNE no lo tiene).
Future<String> tipoPorCodigoBarras(String codigo) async => (await fichaPorCodigoBarras(codigo))?.tipo ?? '';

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
  // Con el Depósito Legal solo sabe la BNE (luego se completa por el ISBN que dé).
  if (c.codigo case CodigoDepositoLegal(:final deposito)) {
    return b == BaseLibros.bne ? _bne(deposito: deposito) : Future.value([]);
  }
  final titulo = c.titulo.trim(), autor = c.autor.trim();
  switch (b) {
    case BaseLibros.openLibrary:
      // Open Library no busca por ISSN: con una revista, por su título si se dio.
      if (issn.isNotEmpty && titulo.isEmpty) return Future.value([]);
      if (suelta) return _openLibrary(libre: [titulo, autor].where((s) => s.isNotEmpty).join(' '));
      return _openLibrary(isbn13: isbn, titulo: isbn.isEmpty ? titulo : '', autor: isbn.isEmpty ? autor : '');
    case BaseLibros.bne:
      if (suelta) return _bne(libre: [titulo, autor].where((s) => s.isNotEmpty).join(' '));
      return _bne(
        isbn13: isbn,
        issn: issn,
        titulo: isbn.isEmpty && issn.isEmpty ? titulo : '',
        autor: isbn.isEmpty && issn.isEmpty ? autor : '',
      );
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
/// true si [a] y [b] pueden ser el mismo libro: uno contiene al otro o comparten al menos la mitad de sus palabras
/// de 4 letras o más (los dos vacíos o uno vacío cuentan como parecidos).
bool titulosParecidos(String a, String b) {
  final na = normalizarTitulo(a), nb = normalizarTitulo(b);
  if (na.isEmpty || nb.isEmpty || na.contains(nb) || nb.contains(na)) return true;
  Set<String> palabras(String s) => {
    for (final w in s.split(' '))
      if (w.length >= 4) w,
  };
  final pa = palabras(na), pb = palabras(nb);
  if (pa.isEmpty || pb.isEmpty) return false;
  return pa.intersection(pb).length * 2 >= math.min(pa.length, pb.length);
}

/// Un ISBN de España (978-84, 979-84 o el ISBN-10 que empieza por 84): la Biblioteca Nacional lo tiene casi seguro.
bool esIsbnEspanol(String isbn13) => isbn13.startsWith('97884') || isbn13.startsWith('97984');

void _juntar(List<Libro> lista, List<Libro> nuevos) {
  for (final n in nuevos) {
    final i = lista.indexWhere((l) => l.clave == n.clave && titulosParecidos(l.titulo, n.titulo));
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
    // Con un ISBN de España se pregunta siempre a la BNE: Open Library a veces tiene otro libro con ese ISBN.
    final faltaBne = b == BaseLibros.bne && c.codigo is CodigoIsbn && esIsbnEspanol((c.codigo as CodigoIsbn).isbn13);
    if (!todas && anterior == null && lista.isNotEmpty && (c.codigo == null || lista.first.completo) && !faltaBne) {
      break;
    }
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
      problemas.add(motivoLegible(e, base: b.nombre));
    }
  }
  // Con un código y bases que no dicen el mismo libro: primero el que dan más bases y, si empatan, el de la BNE
  // con un ISBN de España (Open Library daba primero el libro equivocado: portable n276).
  if (c.codigo != null && lista.length > 1) {
    int votos(Libro l) =>
        lista.where((o) => titulosParecidos(o.titulo, l.titulo)).fold(0, (n, o) => n + o.enlaces.length);
    bool bneEsp(Libro l) =>
        l.enlaces.containsKey(BaseLibros.bne) &&
        c.codigo is CodigoIsbn &&
        esIsbnEspanol((c.codigo as CodigoIsbn).isbn13);
    final orden = [...lista];
    lista.sort((x, y) {
      final v = votos(y).compareTo(votos(x));
      if (v != 0) return v;
      final e = (bneEsp(y) ? 1 : 0).compareTo(bneEsp(x) ? 1 : 0);
      return e != 0 ? e : orden.indexOf(x).compareTo(orden.indexOf(y));
    });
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
String get creditoLibros =>
    tr('Datos de Open Library (openlibrary.org), la Biblioteca Nacional de España y Google Books.');
