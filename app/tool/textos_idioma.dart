// TotalTeca 2026 – busca en lib/ los textos de tr('…') (y de cuenta(n, '…', '…')) y dice cuáles no tienen
// traducción en lib/idioma/en.dart. Uso: dart run tool/textos_idioma.dart  (lista los que faltan)
import 'dart:io';

/// Un texto encontrado: su clave (el castellano) y dónde está.
class TextoTr {
  TextoTr(this.clave, this.archivo, this.linea, {this.error});
  final String clave, archivo;
  final int linea;

  /// Si no se puede usar como clave (p. ej. lleva $ dentro).
  final String? error;
}

final _inicio = RegExp(r'(?<![\w.])(tr|cuenta)\(|/\*tr\*/');

/// Todos los textos de tr(…) y cuenta(…) de los .dart de [carpeta].
List<TextoTr> textosDelPrograma([String carpeta = 'lib']) {
  final r = <TextoTr>[];
  for (final f in Directory(carpeta).listSync(recursive: true).whereType<File>()) {
    if (!f.path.endsWith('.dart') || f.path.endsWith('idioma${Platform.pathSeparator}en.dart')) continue;
    final s = f.readAsStringSync();
    for (final m in _inicio.allMatches(s)) {
      if (m.group(1) != null && _enComentario(s, m.start)) continue;
      var i = m.end;
      final linea = '\n'.allMatches(s.substring(0, m.start)).length + 1;
      if (m.group(1) == null) {
        // /*tr*/ 'texto': texto que se traduce más tarde (en un const, un enum o un valor por defecto).
        final (texto, _, error) = _literales(s, i);
        if (texto != null) r.add(TextoTr(texto, f.path, linea, error: error));
        continue;
      }
      if (m.group(1) == 'cuenta') {
        // cuenta(n, 'singular', 'plural'): se saltan el primer argumento y se leen los dos textos.
        i = _saltarArgumento(s, i);
        for (var k = 0; k < 2 && i < s.length && s[i] == ','; k++) {
          final (texto, fin, error) = _literales(s, i + 1);
          if (texto != null) r.add(TextoTr(texto, f.path, linea, error: error));
          i = fin;
        }
        continue;
      }
      final (texto, _, error) = _literales(s, i);
      if (texto != null || error != null) r.add(TextoTr(texto ?? '', f.path, linea, error: error));
    }
  }
  return r;
}

bool _enComentario(String s, int pos) {
  final ini = s.lastIndexOf('\n', pos) + 1;
  final antes = s.substring(ini, pos);
  return antes.trimLeft().startsWith('//');
}

int _saltarArgumento(String s, int i) {
  var nivel = 0;
  for (; i < s.length; i++) {
    final c = s[i];
    if (c == '(' || c == '[' || c == '{') nivel++;
    if (c == ')' || c == ']' || c == '}') {
      if (nivel == 0) return i;
      nivel--;
    }
    if (c == ',' && nivel == 0) return i;
  }
  return i;
}

/// Lee uno o varios literales seguidos ('a' 'b' → «ab») desde [i]. Devuelve el texto (null si no empieza por
/// un literal), dónde acaba y un error si alguno lleva $.
(String?, int, String?) _literales(String s, int i) {
  final b = StringBuffer();
  var hay = false;
  String? error;
  while (true) {
    while (i < s.length && (s[i].trim().isEmpty)) {
      i++;
    }
    if (i + 1 < s.length && s[i] == '/' && s[i + 1] == '/') {
      i = s.indexOf('\n', i);
      continue;
    }
    var raw = false;
    if (i < s.length && s[i] == 'r' && i + 1 < s.length && (s[i + 1] == "'" || s[i + 1] == '"')) {
      raw = true;
      i++;
    }
    if (i >= s.length || (s[i] != "'" && s[i] != '"')) break;
    final q = s[i];
    final triple = s.startsWith(q * 3, i);
    final cierre = triple ? q * 3 : q;
    i += cierre.length;
    while (i < s.length && !s.startsWith(cierre, i)) {
      final c = s[i];
      if (c == r'\' && !raw) {
        final n = s[i + 1];
        b.write(switch (n) {
          'n' => '\n',
          't' => '\t',
          'u' => () {
            if (s[i + 2] == '{') {
              final fin = s.indexOf('}', i);
              final cp = int.parse(s.substring(i + 3, fin), radix: 16);
              i = fin - 1;
              return String.fromCharCode(cp);
            }
            final cp = int.parse(s.substring(i + 2, i + 6), radix: 16);
            i += 4;
            return String.fromCharCode(cp);
          }(),
          _ => n,
        });
        i += 2;
        continue;
      }
      if (c == r'$' && !raw) error = 'lleva \$ dentro: usa {hueco}';
      b.write(c);
      i++;
    }
    i += cierre.length;
    hay = true;
  }
  return (hay ? b.toString() : null, i, error);
}

/// Huecos {nombre} de un texto.
Set<String> huecos(String t) => {for (final m in RegExp(r'\{(\w+)\}').allMatches(t)) m.group(1)!};

void main() async {
  // Se lee la tabla del archivo (sin importarla, para no depender de Flutter).
  final tabla = File('lib/idioma/en.dart').readAsStringSync();
  final claves = <String>{};
  for (final t in textosDelPrograma()) {
    if (t.error != null) {
      stdout.writeln('${t.archivo}:${t.linea}: ${t.error}');
      continue;
    }
    if (claves.add(t.clave) && !tabla.contains(_comoLiteral(t.clave))) {
      stdout.writeln('${t.archivo}:${t.linea}\t${_comoLiteral(t.clave)}');
    }
  }
}

String _comoLiteral(String t) =>
    "'${t.replaceAll(r'\', r'\\').replaceAll("'", r"\'").replaceAll('\n', r'\n').replaceAll(r'$', r'\$')}'";
