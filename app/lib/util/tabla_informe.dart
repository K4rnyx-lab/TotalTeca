// TotalTeca 2026 – una tabla hecha por la ventana (p. ej. los datos de un disco de MusicBrainz) para sacarla
// como informe en los mismos formatos que los demás (tt_report_table en el núcleo) o copiarla como texto.

/// Una fila de [TablaInforme].
class FilaInforme {
  const FilaInforme(this.celdas, {this.negrita = false, this.imagen});
  final List<String> celdas;
  final bool negrita;

  /// Imagen PNG en una fila propia justo debajo de esta (Word, Writer, RTF y página web).
  final ({String ruta, int ancho, int alto})? imagen;
}

class TablaInforme {
  TablaInforme({required this.titulo, this.subtitulo = '', required this.encabezados, this.derecha = const []});
  final String titulo, subtitulo;
  final List<String> encabezados;

  /// Columnas alineadas a la derecha (índices).
  final List<int> derecha;
  final List<FilaInforme> filas = [];
  List<String> totales = const [];
  final List<String> notas = [];

  void fila(List<String> celdas, {bool negrita = false}) => filas.add(FilaInforme(celdas, negrita: negrita));

  static String _limpio(String t) => t.replaceAll(RegExp(r'[\t\r\n]+'), ' ');

  /// Lo que recibe tt_report_table: una línea por elemento, campos separados por tabulador.
  String get spec {
    final b = StringBuffer();
    void linea(String clave, Iterable<String> campos) => b.writeln([clave, ...campos.map(_limpio)].join('\t'));
    linea('T', [titulo]);
    if (subtitulo.isNotEmpty) linea('S', [subtitulo]);
    linea('H', encabezados);
    linea('A', [for (var i = 0; i < encabezados.length; i++) derecha.contains(i) ? '1' : '0']);
    for (final f in filas) {
      linea(f.negrita ? 'B' : 'R', f.celdas);
      final im = f.imagen;
      if (im != null) linea('I', ['${im.ancho}', '${im.alto}', im.ruta]);
    }
    if (totales.isNotEmpty) linea('X', totales);
    for (final n in notas) {
      linea('N', [n]);
    }
    return b.toString();
  }

  /// Como texto para copiar o pegar: cada fila en su línea y las celdas separadas por un tabulador (se pega
  /// bien en el Bloc de notas, Word o Excel); las celdas vacías del final no se ponen.
  String get texto {
    final b = StringBuffer()..writeln(titulo);
    if (subtitulo.isNotEmpty) b.writeln(subtitulo);
    String linea(List<String> c) {
      final l = [...c.map(_limpio)];
      while (l.isNotEmpty && l.last.isEmpty) {
        l.removeLast();
      }
      return l.join('\t');
    }

    for (final f in filas) {
      if (f.negrita) b.writeln();
      b.writeln(linea(f.celdas));
    }
    if (totales.isNotEmpty) b.writeln(linea(totales));
    if (notas.isNotEmpty) b.writeln();
    for (final n in notas) {
      b.writeln(n);
    }
    return b.toString();
  }
}
