// TotalTeca 2026 – ¿el nombre de una unidad o un grupo cumple lo escrito en Buscar?
//
// Las carpetas y los archivos los busca el núcleo con su índice (query.cpp → FTS5). Las unidades y los grupos están ya
// en la ventana (pocos), así que se miran aquí con las mismas reglas: sin mayúsculas ni tildes, cada palabra por el
// principio («wemb» encuentra «Wembley»), "frase exacta", una O otra y -palabra para excluir.

const _conTilde = 'áàäâãåāéèëêēíìïîīóòöôõøōúùüûūñçýÿ';
const _sinTilde = 'aaaaaaaeeeeeiiiiiooooooouuuuuncyy';

/// Minúsculas y sin tildes («Ñandú» → «nandu»), como el índice del núcleo.
String plegarTexto(String t) {
  final b = StringBuffer();
  for (final r in t.toLowerCase().runes) {
    final c = String.fromCharCode(r);
    final i = _conTilde.indexOf(c);
    b.write(i >= 0 ? _sinTilde[i] : c);
  }
  return b.toString();
}

/// Palabras de un texto ya plegado: letras y cifras seguidas (lo demás separa, como el índice del núcleo).
List<String> palabrasDe(String plegado) => [
  for (final m in RegExp(r'[\p{L}\p{N}]+', unicode: true).allMatches(plegado)) m.group(0)!,
];

class _Termino {
  _Termino(this.palabras, {required this.prefijo, required this.negado});
  final List<String> palabras;
  final bool prefijo, negado;

  /// Las palabras seguidas en el nombre; la última, por el principio si es una palabra suelta.
  bool en(List<String> nombre) {
    if (palabras.isEmpty) return false;
    for (var i = 0; i + palabras.length <= nombre.length; i++) {
      var ok = true;
      for (var k = 0; k < palabras.length && ok; k++) {
        final ultima = k == palabras.length - 1;
        ok = prefijo && ultima ? nombre[i + k].startsWith(palabras[k]) : nombre[i + k] == palabras[k];
      }
      if (ok) return true;
    }
    return false;
  }
}

/// Lo escrito tiene patrones de archivo de Windows («*.mp3», «queen*.flac», «*.mp?»): esos solo valen para archivos.
bool tienePatronesDeArchivo(String consulta) {
  for (final w in consulta.split(RegExp(r'\s+'))) {
    var p = w.startsWith('-') ? w.substring(1) : w;
    while (p.endsWith('*')) {
      p = p.substring(0, p.length - 1);
    }
    if (p.contains('*') || p.contains('?') || w.startsWith('*') || w.startsWith('-*')) return true;
    if (RegExp(r'^\*?\.\w*$').hasMatch(w)) return true;
  }
  return false;
}

/// ¿[nombre] cumple [consulta]? Sin ninguna palabra que incluir, no.
bool coincideConsulta(String consulta, String nombre) {
  final grupos = <List<_Termino>>[];
  final negados = <_Termino>[];
  var actual = <_Termino>[];
  var pendienteO = false;
  final q = consulta;
  var i = 0;
  void cerrar() {
    if (actual.isNotEmpty) grupos.add(actual);
    actual = [];
  }

  while (i < q.length) {
    final c = q[i];
    if (c.trim().isEmpty) {
      i++;
      continue;
    }
    var negado = false;
    if (c == '-' && i + 1 < q.length && q[i + 1].trim().isNotEmpty) {
      negado = true;
      i++;
    }
    if (i < q.length && q[i] == '"') {
      var fin = q.indexOf('"', i + 1);
      if (fin < 0) fin = q.length;
      final frase = q.substring(i + 1, fin);
      i = fin == q.length ? fin : fin + 1;
      if (frase.isEmpty) continue;
      final t = _Termino(palabrasDe(plegarTexto(frase)), prefijo: false, negado: negado);
      if (negado) {
        negados.add(t);
      } else {
        if (!pendienteO) cerrar();
        actual.add(t);
        pendienteO = false;
      }
      continue;
    }
    final ini = i;
    while (i < q.length && q[i].trim().isNotEmpty && q[i] != '"') {
      i++;
    }
    var w = q.substring(ini, i);
    if (!negado && const {'O', 'o', 'OR', 'or', '|'}.contains(w)) {
      pendienteO = actual.isNotEmpty;
      continue;
    }
    while (w.endsWith('*')) {
      w = w.substring(0, w.length - 1);
    }
    final palabras = palabrasDe(plegarTexto(w));
    if (palabras.isEmpty) continue;
    final t = _Termino(palabras, prefijo: true, negado: negado);
    if (negado) {
      negados.add(t);
    } else {
      if (!pendienteO) cerrar();
      actual.add(t);
      pendienteO = false;
    }
  }
  cerrar();
  if (grupos.isEmpty) return false;
  final n = palabrasDe(plegarTexto(nombre));
  for (final g in grupos) {
    if (!g.any((t) => t.en(n))) return false;
  }
  return !negados.any((t) => t.en(n));
}

/// Campo «Extensiones o nombres» de Buscar con el nombre de una unidad o un grupo (portable n283: «Amelie» escrito
/// ahí no encontraba la película añadida). Para los archivos lo mira el núcleo (mp3 = *.mp3); aquí, con el nombre:
/// una palabra suelta, por el principio de una palabra («amel» → «Amelie (2001)»); con * o ?, el nombre entero como
/// en Windows («ame*»); lo que es solo una extensión (*.mp3, .mp3, *.) no vale para unidades ni grupos.
bool coincideCampoNombres(String campo, String nombre) {
  final tokens = <String>[];
  var tok = StringBuffer();
  var comillas = false;
  for (final c in '$campo '.split('')) {
    if (c == '"') {
      comillas = !comillas;
    } else if (!comillas && (c == ',' || c == ';' || c.trim().isEmpty)) {
      if (tok.isNotEmpty) tokens.add(tok.toString());
      tok = StringBuffer();
    } else {
      tok.write(c);
    }
  }
  final n = plegarTexto(nombre);
  bool cumple(String p) {
    if (p.startsWith('.') || p.startsWith('*.') || p == '*') return false;
    if (p.contains('*') || p.contains('?')) return _glob(plegarTexto(p), n);
    return coincideConsulta(p, nombre);
  }

  var hayIncluir = false, alguno = false;
  for (final t in tokens) {
    if (t.startsWith('-') && t.length > 1) {
      if (cumple(t.substring(1))) return false;
    } else {
      hayIncluir = true;
      if (cumple(t)) alguno = true;
    }
  }
  return !hayIncluir || alguno;
}

/// * y ? sobre el texto entero, como glob_match del núcleo.
bool _glob(String p, String t) {
  final pa = p.runes.toList(), ta = t.runes.toList();
  var i = 0, j = 0, estrella = -1, marca = 0;
  const ast = 42, interr = 63;
  while (j < ta.length) {
    if (i < pa.length && (pa[i] == interr || pa[i] == ta[j])) {
      i++;
      j++;
    } else if (i < pa.length && pa[i] == ast) {
      estrella = i++;
      marca = j;
    } else if (estrella >= 0) {
      i = estrella + 1;
      j = ++marca;
    } else {
      return false;
    }
  }
  while (i < pa.length && pa[i] == ast) {
    i++;
  }
  return i == pa.length;
}
