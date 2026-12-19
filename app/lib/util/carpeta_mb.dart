// TotalTeca 2026 – buscar en MusicBrainz el disco de una carpeta de archivos de audio («Artista - Álbum - Año»)
// y comparar sus pistas con los archivos (pedido por el usuario el 16/12/2026). Solo consulta: no cambia ni
// los archivos ni el catálogo.
import 'formato.dart';
import 'musicbrainz.dart';
import '../idioma/idioma.dart';

/// Extensiones de archivos de audio.
const extensionesAudio = {
  'mp3', 'flac', 'm4a', 'aac', 'ogg', 'oga', 'opus', 'wma', 'wav', 'ape', 'wv', 'aif', 'aiff', 'alac', 'mpc', //
  'mp2', 'ac3', 'dsf', 'dff', 'tta', 'm4b',
};

/// Extensiones de archivos de vídeo.
const extensionesVideo = {
  'mkv', 'mp4', 'm4v', 'avi', 'mov', 'wmv', 'mpg', 'mpeg', 'ts', 'm2ts', 'mts', 'vob', 'webm', 'flv', 'divx', //
  'ogv', '3gp', 'iso',
};

bool esExtensionAudio(String ext) => extensionesAudio.contains(ext.toLowerCase().replaceFirst('.', ''));
bool esExtensionVideo(String ext) => extensionesVideo.contains(ext.toLowerCase().replaceFirst('.', ''));

/// «CD1», «CD 2», «CD-3», «Disco 1», «Disc 2», «Disk 1», «DVD 2» (en cualquier sitio del nombre, entre
/// paréntesis o corchetes también): el número de disco de los álbumes guardados con una carpeta por disco.
final _marcaDisco = RegExp(
  r'[\(\[]?(?<![a-záéíóúñ])(?:cd|disco|disc|disk|dvd)\s*[-_.]?\s*(\d{1,2})(?!\d)[\)\]]?',
  caseSensitive: false,
);

/// Número de disco que dice el nombre de una carpeta («Álbum CD1», «CD 2», «Disco 1 - Álbum»…); null si no lo dice.
int? numeroDiscoDeCarpeta(String nombre) {
  final m = _marcaDisco.firstMatch(nombre);
  return m == null ? null : int.parse(m.group(1)!);
}

/// Artista, álbum y año sacados del nombre de una carpeta: «Artista - Álbum - Año», «Artista - Álbum (Año)»,
/// «Artista - Álbum [Año]», «Año - Artista - Álbum» o solo «Álbum». Lo que falta queda vacío. La marca del
/// disco («CD1», «Disco 2»…) no cuenta.
({String artista, String album, String anio}) datosDeNombreCarpeta(String nombre) {
  var t = nombre.replaceAll('_', ' ').replaceAll(_marcaDisco, ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  // Lo que quede suelto al quitar la marca («Álbum - », « - Álbum»).
  t = t.replaceAll(RegExp(r'^[-–—\s]+|[-–—\s]+$'), '').trim();
  var anio = '';
  // Año entre paréntesis o corchetes al final (o en medio, como «Álbum (1999) [FLAC]»).
  final par = RegExp(r'\s*[\(\[]((?:19|20)\d\d)[\)\]]').firstMatch(t);
  if (par != null) {
    anio = par.group(1)!;
    t = (t.substring(0, par.start) + t.substring(par.end)).trim();
  }
  // Lo que va entre corchetes o paréntesis y no es el año («[FLAC]», «(Remastered)»…) no sirve para buscar.
  t = t.replaceAll(RegExp(r'\s*\[[^\]]*\]'), '').trim();
  // Lo que quede suelto al quitar el año del principio o del final («(1975) - Queen - …»).
  t = t.replaceAll(RegExp(r'^[-–—:\s]+|[-–—:\s]+$'), '').trim();
  final partes = t.split(RegExp(r'\s+[-–—]\s+')).map((x) => x.trim()).where((x) => x.isNotEmpty).toList();
  bool esAnio(String x) => RegExp(r'^(19|20)\d\d$').hasMatch(x);
  if (partes.length > 1 && esAnio(partes.last)) {
    if (anio.isEmpty) anio = partes.last;
    partes.removeLast();
  } else if (partes.length > 2 && esAnio(partes.first)) {
    if (anio.isEmpty) anio = partes.first;
    partes.removeAt(0);
  }
  if (partes.isEmpty) return (artista: '', album: '', anio: anio);
  if (partes.length == 1) return (artista: '', album: partes.single, anio: anio);
  return (artista: partes.first, album: partes.sublist(1).join(' - '), anio: anio);
}

/// Un archivo de audio de la carpeta.
class ArchivoAudio {
  const ArchivoAudio({required this.nombre, this.subcarpeta = '', this.ms = 0, this.titulo = ''});

  /// Nombre del archivo (con extensión).
  final String nombre;

  /// Subcarpeta dentro de la carpeta buscada («CD2»…; '' si está en ella).
  final String subcarpeta;

  /// Duración (0 = no se leyó al añadir la unidad).
  final int ms;

  /// Título de la etiqueta del archivo ('' si no se leyó).
  final String titulo;

  String get sinExtension {
    final i = nombre.lastIndexOf('.');
    return i > 0 ? nombre.substring(0, i) : nombre;
  }

  /// Número de pista sacado del nombre: «01 - Título», «1-01 Título» (disco 1, pista 1), «Artista - 03 - Título»…
  ({int? disco, int? pista}) get numero => numeroDeNombre(sinExtension);

  /// Lo que se compara con el título de la pista: el de la etiqueta o, si no hay, el nombre sin el número.
  String get tituloParaComparar => titulo.isNotEmpty ? titulo : quitarNumero(sinExtension);

  String get ruta => subcarpeta.isEmpty ? nombre : '$subcarpeta/$nombre';
}

/// Número de disco y de pista al principio del nombre (o tras «Artista - »).
({int? disco, int? pista}) numeroDeNombre(String nombre) {
  final t = nombre.trim();
  final dp = RegExp(r'^(\d)[-.](\d{1,3})\b').firstMatch(t);
  if (dp != null) return (disco: int.parse(dp.group(1)!), pista: int.parse(dp.group(2)!));
  final p = RegExp(r'^(\d{1,3})(?!\d)').firstMatch(t);
  if (p != null) return (disco: null, pista: int.parse(p.group(1)!));
  final medio = RegExp(r'\s[-–]\s(\d{1,3})\s*[-–.]\s').firstMatch(t);
  if (medio != null) return (disco: null, pista: int.parse(medio.group(1)!));
  return (disco: null, pista: null);
}

/// El nombre sin el número de pista del principio ni el «Artista - » de delante del número.
String quitarNumero(String nombre) {
  var t = nombre.trim();
  final medio = RegExp(r'^.*?\s[-–]\s\d{1,3}\s*[-–.]\s+').firstMatch(t);
  if (medio != null) return t.substring(medio.end).trim();
  t = t.replaceFirst(RegExp(r'^(\d[-.])?\d{1,3}(?!\d)\s*[-–.)_]*\s*'), '');
  return t.trim();
}

/// Cómo ha salido cada fila de la comparación.
enum Coincidencia { coincide, distinto, falta, sobra }

class FilaComparacion {
  const FilaComparacion({required this.estado, this.pista, this.disco, this.archivo, this.aviso = ''});
  final Coincidencia estado;
  final PistaMB? pista;

  /// Disco de la edición al que pertenece la pista (para los álbumes de varios discos).
  final DiscoMB? disco;
  final ArchivoAudio? archivo;

  /// Qué es distinto («nombre distinto», «dura 12 s más»…).
  final String aviso;
}

/// Texto sin acentos, en minúsculas y solo con letras y números (para comparar nombres).
String _normal(String t) {
  const de = 'áàäâãåéèëêíìïîóòöôõúùüûñçýÿ';
  const a = 'aaaaaaeeeeiiiiooooouuuuncyy';
  final b = StringBuffer();
  for (final r in t.toLowerCase().runes) {
    var c = String.fromCharCode(r);
    final i = de.indexOf(c);
    if (i >= 0) c = a[i];
    if (RegExp(r'[a-z0-9]').hasMatch(c)) b.write(c);
  }
  return b.toString();
}

/// Parecido entre dos títulos (0 a 1): por pares de letras (coeficiente de Dice); si uno contiene al otro, 1.
double parecido(String a, String b) {
  final x = _normal(a), y = _normal(b);
  if (x.isEmpty || y.isEmpty) return 0;
  if (x == y || (x.length >= 4 && y.contains(x)) || (y.length >= 4 && x.contains(y))) return 1;
  List<String> pares(String s) => [for (var i = 0; i < s.length - 1; i++) s.substring(i, i + 2)];
  final px = pares(x), py = [...pares(y)];
  if (px.isEmpty || py.isEmpty) return 0;
  var comunes = 0;
  for (final q in px) {
    final i = py.indexOf(q);
    if (i >= 0) {
      comunes++;
      py.removeAt(i);
    }
  }
  return 2 * comunes / (px.length + pares(y).length);
}

/// Margen de duración para dar una pista por buena.
const margenDuracionMs = 3000;

/// Compara las pistas de [discos] con [archivos]: primero por número de pista (y de disco, si los nombres lo
/// llevan o están en subcarpetas «CD1», «CD2»…); lo que queda, por orden. Una fila por pista (y los archivos de
/// más al final).
List<FilaComparacion> compararConArchivos(List<DiscoMB> discos, List<ArchivoAudio> archivos) {
  final ordenados = [...archivos]..sort((a, b) => compararNombres(a.ruta, b.ruta));
  final subcarpetas = {for (final a in ordenados) a.subcarpeta}.toList()..sort(compararNombres);
  int? discoDe(ArchivoAudio a) {
    final n = a.numero.disco;
    if (n != null) return n;
    if (discos.length > 1 && subcarpetas.length > 1) {
      final primera = a.subcarpeta.split('/').first;
      final marca = numeroDiscoDeCarpeta(primera);
      if (marca != null) return marca;
      final m = RegExp(r'(\d+)\s*$').firstMatch(primera);
      if (m != null) return int.parse(m.group(1)!);
      return subcarpetas.indexOf(a.subcarpeta) + 1;
    }
    return null;
  }

  final libres = [...ordenados];
  final pares = <(DiscoMB, PistaMB, ArchivoAudio?)>[];
  final sinPar = <(DiscoMB, PistaMB)>[];
  // 1) Por número.
  for (final d in discos) {
    for (final p in d.pistas) {
      final candidatos = libres.where((a) {
        if (a.numero.pista != p.numero) return false;
        final da = discoDe(a);
        return discos.length == 1 ? (da == null || da == 1 || da == d.disco) : (da == null || da == d.disco);
      }).toList();
      // Con varios discos y archivos sin número de disco, solo si no hay duda.
      if (candidatos.length == 1 || (candidatos.length > 1 && discos.length == 1)) {
        final a = candidatos.first;
        libres.remove(a);
        pares.add((d, p, a));
      } else {
        pares.add((d, p, null));
        sinPar.add((d, p));
      }
    }
  }
  // 2) Lo que queda, por orden (solo archivos sin número de pista, para no emparejar el 05 con la pista 3).
  final sinNumero = libres.where((a) => a.numero.pista == null).toList();
  for (var i = 0; i < pares.length && sinNumero.isNotEmpty; i++) {
    if (pares[i].$3 != null) continue;
    final a = sinNumero.removeAt(0);
    libres.remove(a);
    pares[i] = (pares[i].$1, pares[i].$2, a);
  }
  final filas = <FilaComparacion>[];
  for (final (d, p, a) in pares) {
    if (a == null) {
      filas.add(FilaComparacion(estado: Coincidencia.falta, pista: p, disco: d, aviso: tr('no hay archivo')));
      continue;
    }
    final avisos = <String>[];
    if (parecido(p.titulo, a.tituloParaComparar) < 0.6) avisos.add(tr('nombre distinto'));
    if (p.ms > 0 && a.ms > 0 && (p.ms - a.ms).abs() > margenDuracionMs) {
      final dif = ((a.ms - p.ms).abs() / 1000).round();
      avisos.add(a.ms > p.ms ? tr('dura {dif} s más', {'dif': dif}) : tr('dura {dif} s menos', {'dif': dif}));
    }
    filas.add(
      FilaComparacion(
        estado: avisos.isEmpty ? Coincidencia.coincide : Coincidencia.distinto,
        pista: p,
        disco: d,
        archivo: a,
        aviso: avisos.join(', '),
      ),
    );
  }
  for (final a in libres) {
    filas.add(FilaComparacion(estado: Coincidencia.sobra, archivo: a, aviso: tr('no está en el disco')));
  }
  return filas;
}

/// «15 de 17 pistas coinciden · 1 distinta · 1 sin archivo · 2 archivos de más».
String resumenComparacion(List<FilaComparacion> filas) {
  int n(Coincidencia c) => filas.where((f) => f.estado == c).length;
  final pistas = filas.where((f) => f.pista != null).length;
  return [
    n(Coincidencia.coincide) == 1
        ? tr('{x} de {x2} coincide', {'x': n(Coincidencia.coincide), 'x2': cuenta(pistas, 'pista', 'pistas')})
        : tr('{x} de {x2} coinciden', {'x': n(Coincidencia.coincide), 'x2': cuenta(pistas, 'pista', 'pistas')}),
    if (n(Coincidencia.distinto) > 0) cuenta(n(Coincidencia.distinto), 'distinta', 'distintas'),
    if (n(Coincidencia.falta) > 0) cuenta(n(Coincidencia.falta), 'sin archivo', 'sin archivo'),
    if (n(Coincidencia.sobra) > 0) cuenta(n(Coincidencia.sobra), 'archivo de más', 'archivos de más'),
  ].join(' · ');
}
