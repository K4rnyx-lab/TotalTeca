// TotalTeca 2026 – iconos por tipo de soporte y de archivo.
import 'package:material_ui/material_ui.dart';

import '../nucleo/modelos.dart';
import '../idioma/idioma.dart';

const colorCarpeta = Color(0xFFD69E2E);

/// Tipos de soporte del catálogo (0 desconocido, 1 CD, 2 DVD, 3 extraíble, 4 disco duro,
/// 5 Audio CD, 6 CD mixto). El 7, Blu-ray, solo existe en pantalla: el núcleo lo anota
/// como DVD y aquí se distingue por su capacidad (ver [soporteVisible]).
const soporteBluRay = 7;

/// Juego (cartucho, disco o caja), libro o revista en papel y película (DVD, Blu-ray, VHS… sin leerla en el
/// lector), añadidos desde su ficha sin leer nada.
const soporteJuego = 8, soporteLibro = 9, soportePelicula = 10;

/// Unidad de un juego, un libro en papel o una película añadida desde su ficha: no se lee en ninguna unidad (no
/// se actualiza ni se compara).
bool esObjetoFisico(Unidad u) => esSoporteObjeto(u.tipoSoporte);
bool esSoporteObjeto(int t) => t == soporteJuego || t == soporteLibro || t == soportePelicula;

/// Los DVD de doble capa llegan a 8,5 GB: un disco óptico de más de 9 GB es un Blu-ray.
const _limiteDvd = 9000000000;

/// Tipo de soporte que se muestra: el del núcleo, salvo los Blu-ray, que el núcleo anota
/// como DVD; se reconocen por la capacidad o por el tipo de disco que dice el lector.
int soporteVisible(int tipo, int capacidad, {String tipoDisco = ''}) {
  if ((tipo == 1 || tipo == 2) && (tipoDisco.toUpperCase().startsWith('BD') || capacidad > _limiteDvd)) {
    return soporteBluRay;
  }
  return tipo;
}

extension SoporteUnidad on Unidad {
  /// Tipo de soporte para el icono, su color y su nombre (distingue los Blu-ray).
  int get soporteMostrado => soporteVisible(tipoSoporte, capacidad);
}

extension IconoUnidad on Unidad {
  /// Icono de la unidad en el árbol, la lista y Propiedades: una película si es un disco de vídeo
  /// (DVD-Vídeo, Blu-ray o Video CD); si no, el de su soporte. El color es siempre el del soporte.
  IconData get icono => discoVideo.isEmpty ? iconoSoporte(soporteMostrado) : Icons.local_movies_outlined;

  /// Nombre de lo que es: «DVD-Vídeo», «Blu-ray (película)», «Video CD» o el del soporte.
  String get clase => switch (discoVideo) {
    'dvd' => tr('DVD-Vídeo'),
    'bluray' => tr('Blu-ray (película)'),
    'vcd' => tr('Video CD'),
    _ => nombreSoporte(soporteMostrado),
  };
}

extension SoporteVolumen on Volumen {
  /// Tipo de soporte para el icono, su color y su nombre (distingue los Blu-ray).
  int get soporteMostrado => soporteVisible(tipoSoporte, capacidad);
}

String nombreSoporte(int t) => switch (t) {
  1 => 'CD',
  2 => 'DVD',
  3 => tr('Extraíble'),
  4 => tr('Disco duro'),
  5 => tr('Audio CD'),
  6 => tr('CD mixto'),
  soporteBluRay => 'Blu-ray',
  soporteJuego => tr('Juego'),
  soporteLibro => tr('Libro o revista'),
  soportePelicula => tr('Película'),
  _ => tr('Sin indicar'),
};

IconData iconoSoporte(int t) => switch (t) {
  1 => Icons.album_outlined, // CD: disco
  2 => Icons.album, // DVD: disco dorado
  soporteBluRay => Icons.adjust, // Blu-ray: el mismo disco en azul
  3 => Icons.usb, // pendrive o tarjeta
  4 => Icons.storage, // disco duro
  5 => Icons.library_music_outlined, // Audio CD: disco de música
  6 => Icons.perm_media_outlined, // CD mixto: datos y música
  soporteJuego => Icons.sports_esports_outlined, // juego
  soporteLibro => Icons.menu_book_outlined, // libro o revista
  soportePelicula => Icons.movie_outlined, // película
  _ => Icons.device_unknown_outlined, // sin indicar
};

/// Color del icono de cada soporte: uno oscuro para el tema claro y otro claro para el
/// oscuro, suaves y legibles en los dos (null = el color principal del tema).
Color? colorSoporte(BuildContext context, int t) {
  final oscuro = Theme.of(context).brightness == Brightness.dark;
  Color c(int claro, int enOscuro) => Color(oscuro ? enOscuro : claro);
  return switch (t) {
    1 => c(0xFF0E7490, 0xFF67E8F9), // CD: cian
    2 => c(0xFF7E22CE, 0xFFD8B4FE), // DVD: morado
    soporteBluRay => c(0xFF1D4ED8, 0xFF93C5FD), // Blu-ray: azul
    3 => c(0xFF15803D, 0xFF86EFAC), // extraíble: verde
    4 => c(0xFF475569, 0xFFCBD5E1), // disco duro: gris pizarra
    5 => c(0xFFB45309, 0xFFFBBF24), // Audio CD: ámbar
    6 => c(0xFFBE185D, 0xFFF9A8D4), // CD mixto: rosa
    soporteJuego => c(0xFFB91C1C, 0xFFFCA5A5), // juego: rojo
    soporteLibro => c(0xFF92400E, 0xFFFCD34D), // libro o revista: marrón
    soportePelicula => c(0xFF4338CA, 0xFFA5B4FC), // película: añil
    _ => c(0xFF6B7280, 0xFF9CA3AF), // sin indicar: gris
  };
}

/// Categorías de la búsqueda (las de CD Bank, más juegos).
const categorias = <String, List<String>>{
  /*tr*/ 'Música': ['mp3', 'flac', 'ogg', 'opus', 'wav', 'wma', 'm4a', 'aac', 'ape', 'mpc', 'wv', 'aiff', 'dsf', 'mid'],
  /*tr*/ 'Imágenes': [
    'jpg',
    'jpeg',
    'png',
    'gif',
    'bmp',
    'tif',
    'tiff',
    'webp',
    'heic',
    'psd',
    'raw',
    'cr2',
    'nef',
    'svg',
  ],
  /*tr*/ 'Vídeo': ['avi', 'mkv', 'mp4', 'm4v', 'mov', 'wmv', 'mpg', 'mpeg', 'm2ts', 'ts', 'vob', 'webm', 'flv', '3gp'],
  /*tr*/ 'Comprimidos': ['zip', 'rar', '7z', 'gz', 'tar', 'bz2', 'xz', 'cab', 'iso', 'img'],
  /*tr*/ 'Documentos': ['pdf', 'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx', 'odt', 'ods', 'odp', 'rtf', 'epub', 'mobi'],
  /*tr*/ 'Textos': ['txt', 'nfo', 'diz', 'cue', 'log', 'md', 'csv', 'ini', 'xml', 'json', 'srt'],
  /*tr*/ 'Código fuente': ['c', 'cpp', 'h', 'hpp', 'cs', 'java', 'py', 'js', 'ts', 'dart', 'pas', 'bas', 'html', 'css'],
  /*tr*/ 'Ejecutables': ['exe', 'msi', 'bat', 'cmd', 'com', 'dll', 'apk', 'sh'],
  /*tr*/ 'Juegos y ROMs': [
    'nes',
    'sfc',
    'smc',
    'gb',
    'gbc',
    'gba',
    'n64',
    'z64',
    'v64',
    'nds',
    '3ds',
    'cia',
    'gen',
    'md',
    'smd',
    'sms',
    'gg',
    'pce',
    'a26',
    'lnx',
    'ngp',
    'ws',
    'cso',
    'chd',
    'gcm',
    'rvz',
    'wbfs',
    'xci',
    'nsp',
  ],
};

/// Aspecto de cada clase de archivo en las listas: icono y color del texto
/// (uno oscuro para el tema claro y otro claro para el oscuro, ambos legibles).
class TipoArchivo {
  const TipoArchivo(this.nombre, this.icono, this.claro, this.oscuro, this.extensiones);
  final String nombre;
  final IconData icono;
  final Color? claro, oscuro;
  final List<String> extensiones;
  Color? color(Brightness b) => b == Brightness.dark ? oscuro : claro;
}

final _tiposArchivoPorIdioma = PorIdioma<List<TipoArchivo>>(
  () => <TipoArchivo>[
    TipoArchivo(tr('Word'), Icons.description, Color(0xFF1D4ED8), Color(0xFF93C5FD), [
      'doc',
      'docx',
      'docm',
      'dot',
      'dotx',
      'odt',
      'rtf',
      'wpd',
    ]),
    TipoArchivo('PDF', Icons.picture_as_pdf, Color(0xFFB91C1C), Color(0xFFFCA5A5), ['pdf', 'xps']),
    TipoArchivo(tr('Hoja de cálculo'), Icons.table_chart, Color(0xFF15803D), Color(0xFF86EFAC), [
      'xls',
      'xlsx',
      'xlsm',
      'ods',
      'csv',
    ]),
    TipoArchivo(tr('Presentación'), Icons.slideshow, Color(0xFFC2410C), Color(0xFFFDBA74), [
      'ppt',
      'pptx',
      'pps',
      'ppsx',
      'odp',
    ]),
    TipoArchivo(tr('Libro electrónico'), Icons.menu_book, Color(0xFF92400E), Color(0xFFFCD34D), [
      'epub',
      'mobi',
      'azw',
      'azw3',
      'fb2',
      'djvu',
      'cbr',
      'cbz',
    ]),
    TipoArchivo(tr('Audio'), Icons.audio_file, Color(0xFF7E22CE), Color(0xFFD8B4FE), [
      'mp3',
      'flac',
      'ogg',
      'opus',
      'wav',
      'wma',
      'm4a',
      'aac',
      'ape',
      'mpc',
      'wv',
      'aiff',
      'aif',
      'dsf',
      'dff',
      'mid',
      'midi',
      'ac3',
      'dts',
      'mka',
    ]),
    // Las pistas de un CD de audio («Pista 01»…) se catalogan con la extensión cda.
    TipoArchivo(tr('Pista de CD de audio'), Icons.music_note, Color(0xFF7E22CE), Color(0xFFD8B4FE), ['cda']),
    TipoArchivo(tr('Lista de reproducción'), Icons.queue_music, Color(0xFF7E22CE), Color(0xFFD8B4FE), [
      'm3u',
      'm3u8',
      'pls',
      'cue',
    ]),
    TipoArchivo(tr('Vídeo'), Icons.movie, Color(0xFFBE185D), Color(0xFFF9A8D4), [
      'avi',
      'mkv',
      'mp4',
      'm4v',
      'mov',
      'wmv',
      'mpg',
      'mpeg',
      'm2ts',
      'mts',
      'ts',
      'vob',
      'webm',
      'flv',
      '3gp',
      'divx',
      'ogv',
      'rm',
      'rmvb',
    ]),
    TipoArchivo(tr('Subtítulos'), Icons.subtitles, Color(0xFF0E7490), Color(0xFF67E8F9), [
      'srt',
      'ass',
      'ssa',
      'sub',
      'idx',
      'vtt',
    ]),
    TipoArchivo(tr('Imagen'), Icons.image, Color(0xFF0F766E), Color(0xFF5EEAD4), [
      'jpg',
      'jpeg',
      'png',
      'gif',
      'bmp',
      'tif',
      'tiff',
      'webp',
      'heic',
      'psd',
      'raw',
      'cr2',
      'nef',
      'arw',
      'dng',
      'svg',
      'ico',
    ]),
    TipoArchivo(tr('Imagen de disco'), Icons.album, Color(0xFF475569), Color(0xFFCBD5E1), [
      'iso',
      'img',
      'bin',
      'nrg',
      'mdf',
      'mds',
      'ccd',
      'vhd',
      'vhdx',
    ]),
    TipoArchivo(tr('Comprimido'), Icons.folder_zip, Color(0xFFA16207), Color(0xFFFDE047), [
      'zip',
      'rar',
      '7z',
      'gz',
      'tar',
      'bz2',
      'xz',
      'cab',
      'tgz',
      'zst',
    ]),
    TipoArchivo(tr('Juego o ROM'), Icons.sports_esports, Color(0xFF4D7C0F), Color(0xFFBEF264), [
      'nes',
      'sfc',
      'smc',
      'gb',
      'gbc',
      'gba',
      'n64',
      'z64',
      'v64',
      'nds',
      '3ds',
      'cia',
      'gen',
      'smd',
      'sms',
      'gg',
      'pce',
      'a26',
      'lnx',
      'ngp',
      'ws',
      'cso',
      'chd',
      'gcm',
      'rvz',
      'wbfs',
      'xci',
      'nsp',
    ]),
    TipoArchivo(tr('Programa'), Icons.terminal, Color(0xFF9F1239), Color(0xFFFDA4AF), [
      'exe',
      'msi',
      'bat',
      'cmd',
      'com',
      'dll',
      'apk',
      'sh',
      'ps1',
      'jar',
    ]),
    TipoArchivo(tr('Código fuente'), Icons.code, Color(0xFF4338CA), Color(0xFFA5B4FC), [
      'c',
      'cpp',
      'h',
      'hpp',
      'cs',
      'java',
      'py',
      'js',
      'ts',
      'dart',
      'pas',
      'bas',
      'html',
      'htm',
      'css',
      'php',
      'go',
      'rs',
      'kt',
      'swift',
    ]),
    TipoArchivo(tr('Fuente'), Icons.font_download, Color(0xFF6D28D9), Color(0xFFC4B5FD), [
      'ttf',
      'otf',
      'fon',
      'woff',
      'woff2',
    ]),
    TipoArchivo(tr('Texto'), Icons.article, Color(0xFF4B5563), Color(0xFFD1D5DB), [
      'txt',
      'nfo',
      'diz',
      'log',
      'md',
      'ini',
      'cfg',
      'xml',
      'json',
      'yaml',
      'yml',
      'sfv',
      'md5',
      'sha1',
    ]),
  ],
);

List<TipoArchivo> get tiposArchivo => _tiposArchivoPorIdioma.valor;

final _tipoCarpetaPorIdioma = PorIdioma<TipoArchivo>(
  () => TipoArchivo(tr('Carpeta'), Icons.folder, colorCarpeta, colorCarpeta, []),
);

TipoArchivo get tipoCarpeta => _tipoCarpetaPorIdioma.valor;
final _tipoOtroPorIdioma = PorIdioma<TipoArchivo>(
  () => TipoArchivo(tr('Otro'), Icons.insert_drive_file_outlined, null, null, []),
);
TipoArchivo get tipoOtro => _tipoOtroPorIdioma.valor;

final _porExtension = {
  for (final t in tiposArchivo.reversed)
    for (final x in t.extensiones) x: t,
};

TipoArchivo tipoDe(Entrada e) {
  if (e.esCarpeta) return tipoCarpeta;
  final t = _porExtension[e.extension.toLowerCase()];
  if (t != null) return t;
  // Pistas de CD de audio renombradas con los datos de MusicBrainz en catálogos de antes del arreglo
  // («01 - Título», que perdían la extensión cda): sin extensión y con duración.
  if (e.extension.isEmpty && e.duracion > 0) return _porExtension['cda']!;
  return tipoOtro;
}

/// Tipo de un archivo por su nombre (para lo que no es una [Entrada], como las copias de Duplicados).
TipoArchivo tipoPorNombre(String nombre, {bool carpeta = false}) {
  if (carpeta) return tipoCarpeta;
  final k = nombre.lastIndexOf('.');
  return k <= 0 ? tipoOtro : _porExtension[nombre.substring(k + 1).toLowerCase()] ?? tipoOtro;
}

IconData iconoEntrada(Entrada e) => tipoDe(e).icono;

/// Color del icono de una entrada (las carpetas, en su ámbar de siempre).
Color? colorIcono(BuildContext context, Entrada e) => tipoDe(e).color(Theme.of(context).brightness);

/// Color del texto de la fila: el del tipo de archivo; las carpetas, con el normal.
Color? colorTexto(BuildContext context, Entrada e) =>
    e.esCarpeta ? null : tipoDe(e).color(Theme.of(context).brightness);
