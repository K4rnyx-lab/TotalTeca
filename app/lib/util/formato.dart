// TotalTeca 2026 – números, tamaños y fechas legibles (formato español).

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
  return '${v.toStringAsFixed(dec).replaceAll('.', ',')} ${unidades[i]}';
}

/// 2515553 → «2.515.553».
String miles(int n) {
  final s = n.abs().toString();
  final b = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return b.toString();
}

String _dos(int n) => n.toString().padLeft(2, '0');

/// Segundos desde 1970 → «31/12/2026 18:05» (hora local). 0 = sin fecha.
String fechaLegible(int segundos) {
  if (segundos <= 0) return '';
  final d = DateTime.fromMillisecondsSinceEpoch(segundos * 1000);
  return '${_dos(d.day)}/${_dos(d.month)}/${d.year} ${_dos(d.hour)}:${_dos(d.minute)}';
}

/// Fecha ISO 8601 del catálogo → «31/12/2026 18:05», o solo «31/12/2026» si no
/// tiene hora (CD Bank guarda solo el día).
String fechaIsoLegible(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  final l = d.isUtc ? d.toLocal() : d;
  final dia = '${_dos(l.day)}/${_dos(l.month)}/${l.year}';
  if (!iso.contains('T') && !iso.contains(' ') || (l.hour == 0 && l.minute == 0 && l.second == 0)) return dia;
  return '$dia ${_dos(l.hour)}:${_dos(l.minute)}';
}

/// «1 archivo», «2 archivos».
String cuenta(int n, String singular, String plural) => '${miles(n)} ${n == 1 ? singular : plural}';

/// «3:45», «1:02:07» (de milisegundos).
String duracionLegible(int ms) {
  final s = ms ~/ 1000;
  final h = s ~/ 3600, m = (s % 3600) ~/ 60, seg = s % 60;
  return h > 0 ? '$h:${_dos(m)}:${_dos(seg)}' : '$m:${_dos(seg)}';
}
