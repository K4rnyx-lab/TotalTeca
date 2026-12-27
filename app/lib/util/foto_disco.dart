// TotalTeca 2026 – reconocer un disco con fotos: hacer o elegir la foto, leer su texto (en Android con ML Kit, que va
// dentro de la APK; en Windows con el lector de texto del propio Windows), sacar de ese texto los datos que sirven
// para buscarlo en MusicBrainz (código de barras, número de catálogo, artista y título, canciones) y comparar la foto
// de la portada con las carátulas de las ediciones encontradas, para poner primero la que más se parece.
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;

import '../idioma/idioma.dart';
import 'libros.dart' show codigoLibro, codigosEnTexto, depositoLegalEnTexto, CodigoIsbn, CodigoIssn;
import 'red.dart';

const _canalFotos = MethodChannel('totalteca/fotos');
const _canalVentana = MethodChannel('totalteca/ventana');

// --- fotos ---------------------------------------------------------------------------------------------------

/// En Android, si hay cámara (y app de cámara). En Windows no se ofrece: las fotos se eligen del PC.
Future<bool> hayCamara() async {
  if (!Platform.isAndroid) return false;
  try {
    return await _canalFotos.invokeMethod<bool>('hayCamara') ?? false;
  } catch (_) {
    return false;
  }
}

/// Abre la cámara y devuelve la ruta de la foto (ya derecha y a 2000 px como mucho), o null si se cancela.
Future<String?> hacerFoto() async {
  try {
    final l = await _canalFotos.invokeListMethod<String>('camara');
    return l == null || l.isEmpty ? null : l.first;
  } on PlatformException catch (e) {
    if (e.code == 'sin_permiso') throw SinPermisoCamara(siempre: e.message == 'siempre');
    rethrow;
  }
}

/// En Android, si hay app de cámara que se pueda abrir normal (con todos sus modos: macro, zoom…).
Future<bool> hayCamaraCompleta() async {
  if (!Platform.isAndroid) return false;
  try {
    return await _canalFotos.invokeMethod<bool>('hayCamaraCompleta') ?? false;
  } catch (_) {
    return false;
  }
}

/// Abre la cámara del aparato con todos sus modos (macro, zoom…) y, al volver, la galería con las fotos más
/// recientes primero para elegir la que se acaba de hacer. Devuelve las rutas elegidas (vacía si se cancela).
Future<List<String>> camaraCompleta() async =>
    await _canalFotos.invokeListMethod<String>('camaraCompleta', {
      'aviso': tr('Haz la foto y vuelve a TotalTeca con Atrás para elegirla.'),
    }) ??
    const [];

/// No se ha dado el permiso de la cámara. Con [siempre], Android ya no lo vuelve a preguntar: solo se puede dar en
/// los ajustes de la app.
class SinPermisoCamara implements Exception {
  const SinPermisoCamara({this.siempre = false});
  final bool siempre;
}

/// Abre los ajustes de TotalTeca en Android (Permisos › Cámara).
Future<void> abrirAjustesDeLaApp() async {
  try {
    await _canalFotos.invokeMethod<bool>('ajustesApp');
  } catch (_) {}
}

/// Para las pruebas: sustituye al selector de imágenes.
Future<List<String>> Function()? elegirFotosPrueba;

/// Elige una o varias imágenes: en Android, de la galería, Mis archivos, Drive…; en Windows, del PC.
Future<List<String>> elegirFotos() async {
  final prueba = elegirFotosPrueba;
  if (prueba != null) return prueba();
  if (Platform.isAndroid) {
    return await _canalFotos.invokeListMethod<String>('galeria') ?? const [];
  }
  final l = await openFiles(
    acceptedTypeGroups: [
      XTypeGroup(label: tr('Imágenes'), extensions: const ['jpg', 'jpeg', 'png', 'bmp', 'gif', 'webp', 'tif', 'tiff']),
      XTypeGroup(label: tr('Todos los archivos (*.*)')),
    ],
  );
  return [for (final f in l) f.path];
}

/// Borra las fotos que se copiaron para leerlas (en Android; en Windows se leen donde están).
Future<void> limpiarFotos() async {
  if (!Platform.isAndroid) return;
  try {
    await _canalFotos.invokeMethod('limpiar');
  } catch (_) {}
}

// --- texto ---------------------------------------------------------------------------------------------------

/// Una línea de texto de la foto con su recuadro (en píxeles de la foto).
class LineaTexto {
  const LineaTexto(this.texto, {this.x = 0, this.y = 0, this.ancho = 0, this.alto = 0, this.bloque = 0});
  final String texto;
  final double x, y, ancho, alto;
  final int bloque;

  factory LineaTexto.desdeMapa(Map m) => LineaTexto(
    '${m['texto'] ?? ''}'.trim(),
    x: (m['x'] as num? ?? 0).toDouble(),
    y: (m['y'] as num? ?? 0).toDouble(),
    ancho: (m['ancho'] as num? ?? 0).toDouble(),
    alto: (m['alto'] as num? ?? 0).toDouble(),
    bloque: (m['bloque'] as num? ?? 0).toInt(),
  );
}

/// El texto leído de una foto.
/// Línea que no puede ser título ni autor de un libro: etiquetas de los créditos («ISBN», «SBN:» mal leído, «D.L.»,
/// «Depósito legal», «Impreso en…») o casi solo cifras y signos («845/35331»). En la página de créditos el texto de
/// la foto suele traer solo eso, y antes «SBN:» acababa en el título (A55 con la APK 17, 24/12/2026).
bool esLineaDeCreditos(String linea) {
  final t = linea.trim();
  if (t.isEmpty) return true;
  // Direcciones, correos y teléfonos de la distribuidora: un código postal de 5 cifras, una @ o un «+34»
  // («Calvet 30 08021• BCN», P605 con la APK 22).
  if (RegExp(r'(^|\D)\d{5}(\D|$)|@|\+\d{2}\s?\d').hasMatch(t)) return true;
  if (RegExp(
    r'^[\W_]*(i?sbn|issn|d\.?\s*l\b|dep(\.|ó|o)sito|dep\.\s*legal|impreso|printed|copyright|©|ref\b|ref\.|re[ft]\.?\s*\d)',
    caseSensitive: false,
  ).hasMatch(t)) {
    return true;
  }
  // La colección con su número («COLECCIÓN BAL DE BERNERA, 4») y los créditos con su papel («Fotografías: …»,
  // «Ilustraciones: …», «Traducción: …»): salían como título y autor del libro (portable n276, lector de Windows).
  if (RegExp(
    r'^[\W_]*(colecci[óo]n\b.*(,|n[ºo°]\.?|\bvol\.?|\bn[uú]m\.?)\s*\d+\s*$|colecci[óo]n\s*:|serie\s*:|'
    r'(fotograf[íi]as?|ilustraci(ones|[óo]n)|traducci[óo]n|traducido por|pr[óo]logo|ep[íi]logo|edici[óo]n|'
    r'dise[ñn]o|maquetaci[óo]n|portada|cubierta|coordinaci[óo]n|textos?|imprime|edita|realizaci[óo]n|'
    r'fotocomposici[óo]n|cartograf[íi]a|dibujos|introducci[óo]n|notas|revisi[óo]n|correcci[óo]n|'
    r'photographs?|illustrations?|translated by|translation|foreword|cover( design)?)\s*:)',
    caseSensitive: false,
  ).hasMatch(t)) {
    return true;
  }
  // Nombre de empresa («media s.l.», cortado por el borde: «edia s.»; «… S.A.», «… Ltd.»): A55 con la APK 19.
  // La «l» se lee a veces como «I», «1» o «|» («edia s.I.»: A55 con la APK 20).
  if (RegExp(r'(\s[sS]\.\s?[lLaAIi1|]?\.?[uU]?\.?|\s(?:S\.?[LI1]\.?U?|S\.?A\.?|Ltd|Inc|GmbH)\.?)$').hasMatch(t)) {
    return true;
  }
  // Una sola palabra con un punto en medio («ameo.en», «www.x.es»): una dirección web o texto cortado, no un título
  // (A55 con la APK 21).
  if (RegExp(r'^\S*\p{L}\.\p{L}\S*$', unicode: true).hasMatch(t) &&
      !RegExp(r'^(\p{L}\.)+\p{L}?\.?$', unicode: true).hasMatch(t)) {
    return true;
  }
  // Trozo de la letra pequeña junto al código de barras, cortado por el borde de la foto («s0 personal.»,
  // «los términos», «len utilizarse»: A55 con la APK 26): empieza en minúscula o habla de condiciones de uso.
  if (RegExp(r'^[^\p{L}]*\p{Ll}', unicode: true).hasMatch(t) && !RegExp(r'^\p{Ll}\p{Lu}', unicode: true).hasMatch(t)) {
    return true;
  }
  // Final de una frase de la letra pequeña: hasta tres palabras y un punto («SO personal.», con «s0» leído en
  // mayúsculas: A55 con la APK 27). Un título no acaba en punto («Vol. 2», «Dr. No» y los «…» sí valen).
  if (RegExp(r'^\S+(\s+\S+){0,2}$').hasMatch(t) &&
      RegExp(r'\p{L}{3,}\.$', unicode: true).hasMatch(t) &&
      !t.endsWith('..')) {
    return true;
  }
  if (RegExp(
    r't[ée]rminos|condiciones|utilizarse|uso personal|reservad[oa]s|prohibid|autorizad|marcas registradas|trademark',
    caseSensitive: false,
  ).hasMatch(t)) {
    return true;
  }
  // Con cifras y sin ninguna palabra de 4 letras o más: una referencia («KeT. 080», leído también «KeT. O8O» con
  // los ceros como letra O: P605 con la APK 19), no un título.
  if (RegExp(r'\d').hasMatch(t) && !RegExp(r'\p{L}{4,}', unicode: true).hasMatch(t)) return true;
  final letras = RegExp(r'\p{L}', unicode: true).allMatches(t).length;
  return letras < 3 || letras * 2 < t.replaceAll(' ', '').length;
}

/// [textos] sin las líneas de créditos ([esLineaDeCreditos]), para proponer el título y el autor de un libro.
/// Con [musica], los nombres de una sola palabra con cifras («U2», «UB40», «M83», «311») se conservan: pueden ser
/// el grupo; «KeT. 060» no (P605 con la APK 20: salía como artista del disco).
List<TextoFoto> sinLineasDeCreditos(List<TextoFoto> textos, {bool musica = false, bool pelicula = false}) => [
  for (final t in textos)
    TextoFoto(
      [
        for (final l in t.lineas)
          if ((!esLineaDeCreditos(l.texto) ||
                  (musica && RegExp(r'^[\p{Lu}\d][\p{L}\d]{1,5}$', unicode: true).hasMatch(l.texto.trim()))) &&
              !(pelicula && esLineaTecnicaPelicula(l.texto)))
            l,
      ],
      ancho: t.ancho,
      alto: t.alto,
    ),
];

/// Datos técnicos de la trasera de un DVD o Blu-ray («Duración: 92 min aprox. - DVD9 - Color», «Audio: …»,
/// «Formato pantalla 16:9», «Disco 1 - La película», «Extras: …»): no son el título (A55 con la APK 22).
bool esLineaTecnicaPelicula(String linea) {
  final t = linea.trim();
  if (_rePelicula.hasMatch(t.toUpperCase())) return true;
  // Trozos de una lista («Cuaderno de música: "Canto contracampo",»): acaban en coma o llevan comillas.
  if (RegExp(r'[,;]$|["“”«»]').hasMatch(t)) return true;
  // Sonido e idiomas, aunque el lector lea mal la etiqueta («Andio: V.O. Francés ESTÉREO», A55 con la APK 24).
  if (RegExp(
    r'PARA TODOS|EXPEDIENTE|\bN[º°]\s?EXP|\bPAL\b|\bNTSC\b|\bICAA\b|\bC\.?I\.?C\b|\bP[ÚU]BL\w*COS\b|EST[ÉE]REO|\bMONO\b|\b[257][.,]1\b|\bDTS\b|\bV\.\s?O\.?(\s|$)|\bSUBT[ÍI]T|\bDOLBY\b|\bSURROUND\b',
  ).hasMatch(t.toUpperCase())) {
    return true;
  }
  return RegExp(
    r'^[\W_]*(disco\b|disc\b|audio|formato|extras?\b|subt[íi]tulos|duraci[óo]n|color\b|idiomas?\b|contenido|imagen\b|'
    r'sonido|zona\b|ficha|premios|filmograf|making|tr[áa]iler|escenas|men[úu]s?\b|caracter[íi]sticas)',
    caseSensitive: false,
  ).hasMatch(t);
}

/// En una foto con código de barras (la trasera o un primer plano del código), solo las líneas de letras grandes:
/// las que miden al menos 1,6 veces lo que la línea mediana de esa foto. La letra pequeña de alrededor del código
/// (condiciones, dirección, «SO personal.» cortado por el borde: A55 con la APK 27, 26/12/2026) no es el título;
/// en un primer plano del código no queda ninguna. Si el lector no dio la altura de las líneas, se dejan todas.
TextoFoto soloLetrasGrandes(TextoFoto t) {
  final altos = [for (final l in t.lineas) l.alto]..sort();
  if (altos.isEmpty || altos.last <= 0) return t;
  final mediana = altos[altos.length ~/ 2];
  return TextoFoto(
    [
      for (final l in t.lineas)
        if (l.alto >= mediana * 1.6) l,
    ],
    ancho: t.ancho,
    alto: t.alto,
  );
}

class TextoFoto {
  const TextoFoto(this.lineas, {this.ancho = 0, this.alto = 0});
  final List<LineaTexto> lineas;
  final double ancho, alto;

  factory TextoFoto.desdeMapa(Map m) => TextoFoto(
    [
      for (final l in (m['lineas'] as List? ?? const []).whereType<Map>()) LineaTexto.desdeMapa(l),
    ].where((l) => l.texto.isNotEmpty).toList(),
    ancho: (m['ancho'] as num? ?? 0).toDouble(),
    alto: (m['alto'] as num? ?? 0).toDouble(),
  );
}

/// Por qué no se ha podido leer el texto (para decirlo en la ventana).
class ProblemaTexto implements Exception {
  const ProblemaTexto(this.mensaje);
  final String mensaje;
  @override
  String toString() => mensaje;
}

/// Para las pruebas: sustituye al lector de texto del sistema.
Future<TextoFoto?> Function(String ruta)? lectorTextoPrueba;

/// Lee el texto de la foto [ruta]. null = este sistema no tiene lector de texto (Linux, pruebas).
/// Lanza [ProblemaTexto] si el lector existe pero falla.
Future<TextoFoto?> leerTextoFoto(String ruta) async {
  final prueba = lectorTextoPrueba;
  if (prueba != null) return prueba(ruta);
  try {
    if (Platform.isAndroid) {
      final m = await _canalFotos.invokeMapMethod<Object?, Object?>('texto', {'ruta': ruta});
      return m == null ? const TextoFoto([]) : TextoFoto.desdeMapa(m);
    }
    if (Platform.isWindows) {
      final json = await _canalVentana.invokeMethod<String>('texto', ruta);
      return json == null ? const TextoFoto([]) : TextoFoto.desdeMapa(_jsonMapa(json));
    }
  } on PlatformException catch (e) {
    if ('${e.message}'.contains('sin_idioma')) {
      throw ProblemaTexto(
        tr(
          'Windows no tiene instalado el lector de texto de ningún idioma (Configuración › Hora e idioma › Idioma: '
          'añade «Reconocimiento óptico de caracteres»).',
        ),
      );
    }
    throw ProblemaTexto(tr('No se ha podido leer el texto de la foto ({x}).', {'x': e.message ?? e.code}));
  } on MissingPluginException {
    return null;
  }
  return null;
}

Map _jsonMapa(String json) => (jsonDecode(json) as Map?) ?? const {};

// --- lo que dice el texto ------------------------------------------------------------------------------------

/// Lo que se ha sacado del texto de las fotos para buscar el disco.
class DatosTextoDisco {
  DatosTextoDisco({
    this.codigo = '',
    this.catalogo = '',
    this.depositoLegal = '',
    this.artista = '',
    this.album = '',
    List<String>? pistas,
  }) : pistas = pistas ?? [];

  /// Código de barras escrito bajo las barras (por si no se han podido leer las barras).
  String codigo;

  /// Número de catálogo del sello («CDP 7 46208 2», «SRCS 9195»…).
  String catalogo;

  /// Depósito Legal de los discos editados en España («D.L. M-24507-1993» → «M 24507-1993»), que muchos discos
  /// antiguos llevan en lugar del código de barras.
  String depositoLegal;

  /// Las dos líneas con letras más grandes (en la portada, casi siempre artista y título).
  String artista, album;

  /// Títulos de canciones («1. Bohemian Rhapsody 5:55» → «Bohemian Rhapsody»).
  final List<String> pistas;
}

final _reDuracion = RegExp(r'\(?\b\d{1,2}[:.]\d{2}\b\)?\s*$');
final _rePista = RegExp(r'^\s*(?:[A-D]?\d{1,2}|[A-D])\s*[.)\-–:]?\s+(.{2,}?)\s*(?:\(?\d{1,2}[:.’\x27]\d{2}\)?)?\s*$');
final _reLegal = RegExp(
  r'©|℗|\(c\)|\(p\)|all rights|reserved|unauthori|made in|manufactured|printed|distribu|www\.|http|\.com\b|'
  r'derechos|reservados|fabricado|hecho en|impreso|copyright|licen[cs]',
  caseSensitive: false,
);
final _reCatalogo = RegExp(r'\b([A-Z]{1,6}[ .\-]?\d[\d .\-]{2,14}\d)\b');

/// Saca de las líneas leídas lo que sirve para buscar el disco. Las de letras más grandes y que no parecen
/// canciones ni textos legales se proponen como artista y título (se pueden cambiar en la ventana).
DatosTextoDisco analizarTexto(List<TextoFoto> fotos) {
  final d = DatosTextoDisco();
  final grandes = <(double, String)>[];
  for (final f in fotos) {
    final altoFoto = f.alto > 0 ? f.alto : 1000.0;
    for (final l in f.lineas) {
      final t = l.texto.trim();
      if (t.isEmpty) continue;
      if (d.depositoLegal.isEmpty) {
        final dl = depositoLegalEnTexto(t);
        if (dl.isNotEmpty) {
          d.depositoLegal = dl;
          continue;
        }
      }
      // Código de barras escrito con cifras (12 o 13, a veces con espacios: «5 099750 442227»).
      final cifras = t.replaceAll(RegExp(r'[\s\-]'), '');
      if (d.codigo.isEmpty && RegExp(r'^\d{12,13}$').hasMatch(cifras) && _digitoControlBien(cifras)) {
        d.codigo = cifras;
        continue;
      }
      if (_reLegal.hasMatch(t)) {
        // El número de catálogo suele ir en estas líneas o junto al sello.
        if (d.catalogo.isEmpty) d.catalogo = _catalogoDe(t);
        continue;
      }
      final p = _rePista.firstMatch(t);
      if (p != null && (_reDuracion.hasMatch(t) || RegExp(r'^\s*\d{1,2}[.)]').hasMatch(t))) {
        final titulo = p.group(1)!.replaceAll(_reDuracion, '').trim();
        if (titulo.length >= 2 && !RegExp(r'^\d+$').hasMatch(titulo)) d.pistas.add(titulo);
        continue;
      }
      if (d.catalogo.isEmpty) {
        final c = _catalogoDe(t);
        if (c.isNotEmpty && c.length >= t.replaceAll(' ', '').length - 4) {
          d.catalogo = c;
          continue;
        }
      }
      if (t.length < 2 || RegExp(r'^[\d\W]+$').hasMatch(t)) continue;
      grandes.add((l.alto / altoFoto, t));
    }
  }
  // «D.L.» en una línea y el número en la siguiente.
  if (d.depositoLegal.isEmpty) {
    for (final f in fotos) {
      final dl = depositoLegalEnTexto(f.lineas.map((l) => l.texto).join(' '));
      if (dl.isNotEmpty) {
        d.depositoLegal = dl;
        break;
      }
    }
  }
  // Las cifras escritas bajo el código de barras, leídas en trozos («8», «436027», «571421»): se juntan las líneas
  // seguidas que son solo cifras (A55 con la APK 21: el código de un DVD no se leyó de la foto).
  if (d.codigo.isEmpty) {
    for (final f in fotos) {
      final trozos = [for (final l in f.lineas) l.texto.replaceAll(RegExp(r'[\s\-]'), '')];
      for (var i = 0; i < trozos.length && d.codigo.isEmpty; i++) {
        var junto = '';
        for (var j = i; j < trozos.length && RegExp(r'^\d{1,13}$').hasMatch(trozos[j]); j++) {
          junto += trozos[j];
          if (junto.length > 13) break;
          if (junto.length >= 12 && _digitoControlBien(junto)) {
            d.codigo = junto;
            break;
          }
        }
      }
      if (d.codigo.isNotEmpty) break;
    }
  }
  grandes.sort((a, b) => b.$1.compareTo(a.$1));
  final vistos = <String>{};
  final mejores = [
    for (final g in grandes)
      if (vistos.add(g.$2.toLowerCase())) g.$2,
  ];
  if (mejores.isNotEmpty) d.artista = _limpiar(mejores[0]);
  if (mejores.length > 1) d.album = _limpiar(mejores[1]);
  return d;
}

String _limpiar(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

String _catalogoDe(String t) {
  for (final m in _reCatalogo.allMatches(t)) {
    final c = m.group(1)!.trim();
    final soloCifras = c.replaceAll(RegExp(r'\D'), '');
    // Ni años («1975»), ni duraciones, ni el código de barras.
    if (soloCifras.length < 3 || soloCifras.length >= 12) continue;
    if (RegExp(r'^(19|20)\d{2}$').hasMatch(c)) continue;
    return c;
  }
  return '';
}

/// Comprueba la cifra de control de un EAN-13 o UPC-A: así no se toma por código de barras cualquier número largo.
bool _digitoControlBien(String c) {
  final n = c.length == 12 ? '0$c' : c;
  if (n.length != 13) return false;
  var suma = 0;
  for (var i = 0; i < 12; i++) {
    suma += int.parse(n[i]) * (i.isEven ? 1 : 3);
  }
  return (10 - suma % 10) % 10 == int.parse(n[12]);
}

/// Consulta de MusicBrainz por número de catálogo.
String consultaCatalogo(String catalogo) {
  final c = catalogo.replaceAll('"', ' ').trim();
  return 'catno:"$c"';
}

// --- parecido de la portada ----------------------------------------------------------------------------------

/// Huella de una imagen para compararla con otras: 64 bits de forma (diferencia de brillo entre vecinos) y una
/// miniatura de color de 8×8.
class HuellaImagen {
  const HuellaImagen(this.forma, this.color);
  final List<int> forma; // 0/1 × 64
  final Uint8List color; // 8×8×3

  /// Parecido de 0 (nada) a 1 (igual).
  double parecido(HuellaImagen o) {
    var iguales = 0;
    for (var i = 0; i < 64; i++) {
      if (forma[i] == o.forma[i]) iguales++;
    }
    var dif = 0.0;
    for (var i = 0; i < color.length; i++) {
      dif += (color[i] - o.color[i]).abs();
    }
    final colorParecido = 1 - dif / (color.length * 255);
    return 0.5 * (iguales / 64) + 0.5 * colorParecido;
  }
}

HuellaImagen _huella(img.Image im) {
  final g = img.copyResize(img.grayscale(im.clone()), width: 9, height: 8, interpolation: img.Interpolation.average);
  final forma = <int>[];
  for (var y = 0; y < 8; y++) {
    for (var x = 0; x < 8; x++) {
      forma.add(g.getPixel(x, y).r > g.getPixel(x + 1, y).r ? 1 : 0);
    }
  }
  final c = img.copyResize(im, width: 8, height: 8, interpolation: img.Interpolation.average);
  final color = Uint8List(8 * 8 * 3);
  var k = 0;
  for (final p in c) {
    color[k++] = p.r.toInt();
    color[k++] = p.g.toInt();
    color[k++] = p.b.toInt();
  }
  return HuellaImagen(forma, color);
}

/// Huellas de la foto de una portada: la portada no suele llenar la foto, así que se prueban recortes cuadrados
/// del centro de varios tamaños (en [parecidoPortada] se queda el que más se parezca).
List<HuellaImagen> huellasFoto(Uint8List bytes) {
  var im = img.decodeImage(bytes);
  if (im == null) return const [];
  im = img.bakeOrientation(im);
  if (math.max(im.width, im.height) > 800) {
    im = im.width >= im.height ? img.copyResize(im, width: 800) : img.copyResize(im, height: 800);
  }
  final lado = math.min(im.width, im.height);
  final r = <HuellaImagen>[];
  for (final parte in [1.0, 0.85, 0.7, 0.55]) {
    final l = (lado * parte).round();
    final x = (im.width - l) ~/ 2, y = (im.height - l) ~/ 2;
    r.add(_huella(img.copyCrop(im, x: x, y: y, width: l, height: l)));
  }
  // Y la foto entera tal cual (si la portada ocupa toda la foto aunque no sea cuadrada).
  r.add(_huella(im));
  return r;
}

/// Huella de una carátula (ya cuadrada) descargada de Cover Art Archive.
HuellaImagen? huellaCaratula(Uint8List bytes) {
  final im = img.decodeImage(bytes);
  return im == null ? null : _huella(im);
}

/// El mayor parecido entre las huellas de la foto y la de la carátula.
double parecidoPortada(List<HuellaImagen> foto, HuellaImagen caratula) {
  var mejor = 0.0;
  for (final h in foto) {
    mejor = math.max(mejor, h.parecido(caratula));
  }
  return mejor;
}

/// Para las pruebas: sustituye la descarga de las carátulas.
Future<Uint8List?> Function(String url)? descargaCaratulaPrueba;

/// Parecido (0-1) de la foto de la portada con la carátula de cada edición de [ids] (las que no tienen carátula
/// en Cover Art Archive no salen). Se descargan de 4 en 4.
Future<Map<String, double>> parecidoConCaratulas(
  List<Uint8List> fotos,
  Map<String, String> caratulas, // id de la edición → dirección de la carátula
) async {
  final huellas = <HuellaImagen>[];
  for (final f in fotos) {
    huellas.addAll(await Isolate.run(() => huellasFoto(f)));
  }
  if (huellas.isEmpty) return const {};
  final r = <String, double>{};
  final ids = caratulas.keys.toList();
  for (var i = 0; i < ids.length; i += 4) {
    await Future.wait([
      for (final id in ids.skip(i).take(4))
        () async {
          final b = await _descargar(caratulas[id]!);
          if (b == null) return;
          final h = await Isolate.run(() => huellaCaratula(b));
          if (h != null) r[id] = parecidoPortada(huellas, h);
        }(),
    ]);
  }
  return r;
}

Future<Uint8List?> _descargar(String url) async {
  final prueba = descargaCaratulaPrueba;
  if (prueba != null) return prueba(url);
  try {
    final cliente = await clienteHttp(espera: const Duration(seconds: 10));
    try {
      final peticion = await cliente.getUrl(Uri.parse(url));
      final respuesta = await peticion.close().timeout(const Duration(seconds: 20));
      if (respuesta.statusCode != 200) return null;
      final b = BytesBuilder(copy: false);
      await for (final trozo in respuesta.timeout(const Duration(seconds: 20))) {
        b.add(trozo);
      }
      return b.takeBytes();
    } finally {
      cliente.close(force: true);
    }
  } catch (_) {
    return null;
  }
}

// --- qué es lo de la foto ------------------------------------------------------------------------------------

/// Qué se quiere reconocer con las fotos.
enum MedioFoto {
  disco,
  libro,
  pelicula,
  juego;

  /// Orden de los botones de arriba de la ventana de fotos.
  static const ordenBotones = [disco, pelicula, libro, juego];
}

/// Lo que se deduce de las fotos: el tipo ([medio], null = no se sabe) y si el código de barras es de un producto
/// (ni ISBN ni ISSN) sin más pistas en el texto, que se prueba como disco (los CD y DVD llevan códigos así).
typedef MedioAdivinado = ({MedioFoto? medio, bool producto});

final _rePelicula = RegExp(
  r'\bDVD(?:[-\s]?(?:5|9|10|18|VIDEO|V[ÍI]DEO))?\b(?![-\s]?ROM)|BLU[\s-]?RAY|\bBD[-\s]?(?:25|50)\b|MIN\.?\s*APROX|'
  r'\bZONA\s*[0-9]\b|\bIDIOMAS\b|VERSI[ÓO]N ORIGINAL|\bTR[ÁA]ILERS?\b|\bESCENAS\b|\bMAYORES DE\s*\d|\bCALIFICAD|'
  r'PANTALLA ANCHA|\b2[.,]35:1\b|\b1[.,]85:1\b|\bLETTERBOX|\bFEATURETTE|\bUHD\b|4K ULTRA|\bVHS\b|NO RECOMENDADA|TODOS LOS P[ÚU]BLICOS|\bAPTA\b|\bREGI[ÓO]N\s*[0-9]|'
  r'FORMATO (?:DE )?PANTALLA|PANOR[ÁA]MICA|\b16:9\b|SUBT[ÍI]TULOS|DOLBY DIGITAL|DTS[-\s]?HD|DIRIGIDA POR|\bDIRECTOR\b|'
  r'\bREPARTO\b|\bSUBTITLES\b|WIDESCREEN|RUNNING TIME|\bRATED\b|DIRECTED BY|\bSTARRING\b|\bPAL\b|\bNTSC\b',
);
final _reDisco = RegExp(
  r'COMPACT\s*DIS[CK]|DIGITAL AUDIO|℗|\(P\)\s*(?:19|20)\d\d|\bCD\b(?![-\s]?ROM)|\bLP\b|\bVINILO\b|\bVINYL\b|\bRPM\b|'
  r'\bST[EÉ]REO\b|\bCARA [AB12]\b|\bSIDE [AB12]\b|\bSINGLE\b|\bMAXI\b|\bCASETE\b|\bCASSETTE\b',
);
final _reLibro = RegExp(
  r'\bISBN\b|\bISSN\b|\bEDITORIAL\b|PRIMERA EDICI[ÓO]N|\bIMPRESO EN\b|\bPRINTED IN\b|\bTRADUCCI[ÓO]N\b|'
  r'\bNOVELA\b|\bP[ÁA]GINAS\b|\bCOLECCI[ÓO]N\b|\bREVISTA\b|\bN[ºo°]\s?\d',
);

/// Qué es lo que la BNE tiene con un código de barras, por la letra de tipo de su ficha ([tipoPorCodigoBarras]):
/// música y sonido = disco; vídeo = película; texto y partituras = libro; lo demás (juegos…), no se sabe.
MedioFoto? medioDeTipoBne(String tipo) => switch (tipo) {
  'i' || 'j' => MedioFoto.disco,
  'g' => MedioFoto.pelicula,
  'a' || 't' || 'c' || 'd' => MedioFoto.libro,
  'm' => MedioFoto.juego,
  _ => null,
};

/// Palabras de las cajas, cartuchos y discos de juegos: consolas, PEGI, «videojuego», «cartucho»…
final _reJuego = RegExp(
  r'PLAYSTATION|\bPS[1-5]\b|\bPSP\b|\bPS VITA\b|NINTENDO|\bWII\b|GAME ?BOY|GAMECUBE|\bSWITCH\b|\bN64\b|'
  r'\bXBOX\b|\bSEGA\b|MEGA ?DRIVE|DREAMCAST|\bSATURN\b|GAME GEAR|\bPEGI\b|\bESRB\b|VIDEOJUEGO|VIDEO ?GAME|'
  r'CARTUCHO|CARTRIDGE|\bJUGADORES\b|\bPLAYERS?\b|\bONLINE\b|MEMORY CARD|TARJETA DE MEMORIA|DUALSHOCK|'
  r'\bMANDO\b|CONTROLLER|\bPC DVD-ROM\b|\bPC CD-ROM\b|\bWINDOWS\b|\bSTEAM\b',
);

/// Deduce qué hay en las fotos por sus códigos de barras ([codigos]) y su texto ([textos]), sin red y al momento:
/// ISBN (978/979) o ISSN (977), en las barras o escritos = libro o revista; palabras de película (DVD, Blu-ray,
/// «No recomendada…», 16:9…) o de disco (Compact Disc, ℗, CD, LP, canciones con su duración) = lo que más pese;
/// otro código de barras sin más pistas = producto, que se prueba como disco.
MedioAdivinado adivinarMedio(List<String> codigos, List<TextoFoto> textos) {
  final todo = [for (final t in textos) t.lineas.map((l) => l.texto).join('\n')].join('\n');
  if (codigos.any((c) => codigoLibro(c) is CodigoIsbn || codigoLibro(c) is CodigoIssn) ||
      codigosEnTexto(todo).any((c) => c is CodigoIsbn || c is CodigoIssn)) {
    return (medio: MedioFoto.libro, producto: false);
  }
  final mayus = todo.toUpperCase();
  int puntos(RegExp re) => re.allMatches(mayus).length;
  final pelicula = puntos(_rePelicula) * 2;
  final pistas = analizarTexto(textos).pistas.length;
  final disco = puntos(_reDisco) * 2 + (pistas >= 3 ? 3 : 0);
  final libro = puntos(_reLibro);
  final juego = puntos(_reJuego) * 2;
  final mayor = [pelicula, disco, libro, juego].reduce(math.max);
  final hayCodigo = codigos.any((c) => c.isNotEmpty);
  if (mayor == 0) return (medio: hayCodigo ? MedioFoto.disco : null, producto: hayCodigo);
  if (juego == mayor && juego > disco && juego > pelicula) return (medio: MedioFoto.juego, producto: false);
  if (disco == mayor) return (medio: MedioFoto.disco, producto: false);
  if (pelicula == mayor) return (medio: MedioFoto.pelicula, producto: false);
  return (medio: MedioFoto.libro, producto: false);
}
