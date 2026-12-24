// TotalTeca 2026 – números, tamaños y fechas legibles, según el idioma: en castellano «1.234,5» y
// «31/12/2026 18:05»; en inglés (Estados Unidos) «1,234.5» y «12/31/2026 6:05 PM».
import 'dart:io' show File, Platform;

import 'package:path/path.dart' as p;

import '../idioma/idioma.dart';

/// Número con [dec] decimales y la coma o el punto del idioma: 2,5 / 2.5.
String decimal(num v, int dec) {
  final s = v.toStringAsFixed(dec);
  return enIngles ? s : s.replaceAll('.', ',');
}

/// Porcentaje con el signo como en el idioma: «12,5 %» / «12.5%». En castellano, con espacio de no separación
/// para que el «%» no se quede solo en la línea siguiente (Propiedades en el móvil, 24/12/2026).
String conPorcentaje(String n) => enIngles ? '$n%' : '$n\u00A0%';

/// Día de una fecha: «31/12/2026» / «12/31/2026».
String fechaDia(DateTime d) =>
    enIngles ? '${_dos(d.month)}/${_dos(d.day)}/${d.year}' : '${_dos(d.day)}/${_dos(d.month)}/${d.year}';

/// Hora: «18:05» / «6:05 PM».
String horaLegible(DateTime d) {
  if (!enIngles) return '${_dos(d.hour)}:${_dos(d.minute)}';
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h:${_dos(d.minute)} ${d.hour < 12 ? 'AM' : 'PM'}';
}

/// Día y hora: «31/12/2026 18:05» / «12/31/2026 6:05 PM».
String fechaHora(DateTime d) => '${fechaDia(d)} ${horaLegible(d)}';

/// «1,09 TB» en vez de «1.094.680.942 KB». Unidades decimales (1 KB = 1000 bytes),
/// como las indica el fabricante y como los informes del núcleo.
String tamanoLegible(int bytes) {
  if (bytes < 1000) return '$bytes B';
  const unidades = ['KB', 'MB', 'GB', 'TB', 'PB'];
  var v = bytes / 1000;
  var i = 0;
  while (v >= 999.995 && i < unidades.length - 1) {
    v /= 1000;
    i++;
  }
  final dec = v >= 100 ? 0 : (v >= 10 ? 1 : 2);
  return '${decimal(v, dec)} ${unidades[i]}';
}

/// 2515553 → «2.515.553».
String miles(int n) {
  final s = n.abs().toString();
  final b = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(enIngles ? ',' : '.');
    b.write(s[i]);
  }
  return b.toString();
}

String _dos(int n) => n.toString().padLeft(2, '0');

/// Segundos desde 1970 → «31/12/2026 18:05» (hora local). 0 = sin fecha.
String fechaLegible(int segundos) {
  if (segundos <= 0) return '';
  return fechaHora(DateTime.fromMillisecondsSinceEpoch(segundos * 1000));
}

/// Fecha ISO 8601 del catálogo → «31/12/2026 18:05», o solo «31/12/2026» si no
/// tiene hora (CD Bank guarda solo el día).
String fechaIsoLegible(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  final l = d.isUtc ? d.toLocal() : d;
  final dia = fechaDia(l);
  if (!iso.contains('T') && !iso.contains(' ') || (l.hour == 0 && l.minute == 0 && l.second == 0)) return dia;
  return '$dia ${horaLegible(l)}';
}

/// «1 archivo», «2 archivos».
String cuenta(int n, String singular, String plural) => '${miles(n)} ${tr(n == 1 ? singular : plural)}';

/// «3:45», «1:02:07» (de milisegundos).
String duracionLegible(int ms) {
  final s = ms ~/ 1000;
  final h = s ~/ 3600, m = (s % 3600) ~/ 60, seg = s % 60;
  return h > 0 ? '$h:${_dos(m)}:${_dos(seg)}' : '$m:${_dos(seg)}';
}

/// «grandes éxitos (en directo)» → «Grandes Éxitos (En Directo)»: la primera letra de cada palabra en
/// mayúscula, aunque vaya detrás de un signo («(», «¿», comillas…); las demás no se tocan («AC/DC»).
String mayusculaCadaPalabra(String texto) {
  final b = StringBuffer();
  var inicio = true;
  for (final r in texto.runes) {
    final c = String.fromCharCode(r);
    if (c.trim().isEmpty) {
      inicio = true;
      b.write(c);
    } else if (inicio && c.toUpperCase() != c.toLowerCase()) {
      b.write(c.toUpperCase());
      inicio = false;
    } else {
      // Un signo al principio de la palabra («(», «¿», «"») no la termina; un número, sí («2nd»).
      if (inicio && RegExp(r'[0-9]').hasMatch(c)) inicio = false;
      b.write(c);
    }
  }
  return b.toString();
}

/// Orden «natural» por nombre (pedido por el usuario el 14/12/2026, para todo lo que se ordena por nombre):
/// sin distinguir mayúsculas y con los números por su valor: «2» antes que «10», y «1» igual que «01»
/// (si solo se diferencian en eso, se desempata por el texto tal cual, para que el orden sea fijo).
/// Es el mismo orden que el del núcleo (COLLATE TTNATURAL).
int compararNombres(String a, String b) {
  final x = a.toLowerCase(), y = b.toLowerCase();
  var i = 0, j = 0;
  bool cifra(int c) => c >= 0x30 && c <= 0x39;
  while (i < x.length && j < y.length) {
    final ca = x.codeUnitAt(i), cb = y.codeUnitAt(j);
    if (cifra(ca) && cifra(cb)) {
      var ia = i, jb = j;
      while (ia < x.length && x.codeUnitAt(ia) == 0x30) {
        ia++;
      }
      while (jb < y.length && y.codeUnitAt(jb) == 0x30) {
        jb++;
      }
      var ea = ia, eb = jb;
      while (ea < x.length && cifra(x.codeUnitAt(ea))) {
        ea++;
      }
      while (eb < y.length && cifra(y.codeUnitAt(eb))) {
        eb++;
      }
      if (ea - ia != eb - jb) return ea - ia < eb - jb ? -1 : 1;
      final r = x.substring(ia, ea).compareTo(y.substring(jb, eb));
      if (r != 0) return r;
      i = ea;
      j = eb;
      continue;
    }
    if (ca != cb) return ca < cb ? -1 : 1;
    i++;
    j++;
  }
  if (i < x.length) return 1;
  if (j < y.length) return -1;
  return a.compareTo(b);
}

/// La ruta de un archivo tal como se enseña. En Android, los archivos abiertos con el selector del sistema son
/// copias en la carpeta privada del programa (files/abiertos/…; antes cache/abiertos/…), que no dicen nada al
/// usuario: se enseña solo su nombre (al guardar, van a su sitio original).
String rutaVisible(String ruta) {
  if (Platform.isAndroid && ruta.contains('/abiertos/')) return p.basename(ruta);
  return ruta;
}

/// La carpeta de un archivo tal como se enseña. En Android, para las copias de [rutaVisible], de dónde vino el
/// original (lo que dice el «.uri» que deja el selector junto a la copia): «Google Drive», «Dropbox»…
String carpetaVisible(String ruta) {
  if (!(Platform.isAndroid && ruta.contains('/abiertos/'))) return p.dirname(ruta);
  try {
    final uri = File(p.join(p.dirname(ruta), '.uri')).readAsStringSync();
    return nombreDeOrigen(uri);
  } catch (_) {
    return tr('En este aparato');
  }
}

/// Dónde está un archivo, para decirlo en un aviso: la ruta entera; en Android, para las copias de [rutaVisible],
/// «Google Drive (Nombre.tteca)».
String lugarVisible(String ruta) {
  if (!(Platform.isAndroid && ruta.contains('/abiertos/'))) return ruta;
  return '${carpetaVisible(ruta)} (${p.basename(ruta)})';
}

/// Nombre de la nube de un documento de Android, o null si está en el propio aparato.
String? nubeDeOrigen(String uri) {
  final n = nombreDeOrigen(uri);
  return const {'Google Drive', 'OneDrive', 'Dropbox', 'MEGA', 'Box', 'pCloud', 'Nextcloud'}.contains(n) ? n : null;
}

/// Nombre del sitio de un documento de Android (content://autoridad/…).
String nombreDeOrigen(String uri) {
  final autoridad = Uri.tryParse(uri)?.authority ?? '';
  final ruta = Uri.decodeComponent(Uri.tryParse(uri)?.path ?? '');
  if (autoridad.contains('google.android.apps.docs')) return 'Google Drive';
  if (autoridad.contains('skydrive') || autoridad.contains('onedrive')) return 'OneDrive';
  if (autoridad.contains('dropbox')) return 'Dropbox';
  if (autoridad.contains('mega')) return 'MEGA';
  if (autoridad.contains('box.android')) return 'Box';
  if (autoridad.contains('pcloud')) return 'pCloud';
  if (autoridad.contains('nextcloud') || autoridad.contains('owncloud')) return 'Nextcloud';
  if (autoridad.contains('downloads')) return tr('Descargas');
  if (autoridad == 'com.android.externalstorage.documents') {
    // …/document/primary:Download/Telegram/x.tteca o …/document/1234-ABCD:Carpeta/x.tteca (microSD).
    final doc = ruta.split('/document/').last;
    final i = doc.indexOf(':');
    if (i < 0) return tr('En este aparato');
    final carpeta = p.dirname(doc.substring(i + 1));
    final donde = doc.startsWith('primary') ? tr('Memoria interna') : tr('Tarjeta o disco externo');
    return carpeta == '.' ? donde : '$donde › $carpeta';
  }
  return autoridad.isEmpty ? tr('En este aparato') : autoridad;
}
