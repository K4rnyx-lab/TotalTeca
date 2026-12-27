// TotalTeca 2026 – el texto de la ayuda (assets/ayuda/*.md), leído una sola vez para la ventana
// de ayuda y para el manual en PDF (tool/manual_pdf.dart). Solo Dart: sin Flutter.
//
// Se admite un Markdown sencillo: «# », «## » y «### » para títulos; párrafos; listas con «- » o
// «1. » (con sangría de 3 espacios para el segundo nivel); tablas con «|»; imágenes
// «![pie](capturas/x.png)»; **negrita** y enlaces a otros temas «[texto](#id)».
//
// Un solo texto para Windows (ratón y teclado) y Android (dedo): [paraSistema] lo prepara antes.
//   «::: pc» … «:::» y «::: tactil» … «:::»: líneas solo de uno de los dos.
//   «{{haz clic|toca}}»: en la misma línea, lo de antes de la barra en Windows y lo de después en Android
//   (una de las dos puede ir vacía: «{{ (o pulsa F2)|}}»).
//   «<!-- solo pc -->» o «<!-- solo tactil -->» en la primera línea: el tema entero es de uno de los dos.

/// Un tema de la ayuda: un archivo «NN-id.md».
class TemaAyuda {
  TemaAyuda({required this.id, required this.orden, required String texto}) : bloques = analizarAyuda(texto) {
    final t = bloques.whereType<Titulo>().where((b) => b.nivel == 1).firstOrNull;
    titulo = t == null ? id : t.trozos.map((x) => x.texto).join();
  }

  /// Nombre del archivo sin número ni extensión («buscar»); los enlaces usan «#buscar».
  final String id;
  final int orden;
  late final String titulo;
  final List<Bloque> bloques;

  /// Desde el nombre del archivo («10-buscar.md»), con el texto de Windows o, con [tactil], el de Android.
  static TemaAyuda desdeArchivo(String nombre, String texto, {bool tactil = false}) {
    final base = nombre.split('/').last.replaceAll('.md', '');
    final m = RegExp(r'^(\d+)-(.+)$').firstMatch(base);
    return TemaAyuda(
      id: m?.group(2) ?? base,
      orden: int.tryParse(m?.group(1) ?? '') ?? 999,
      texto: paraSistema(texto, tactil: tactil),
    );
  }

  /// Si el tema de [texto] sale en ese sistema («<!-- solo pc -->» / «<!-- solo tactil -->» en la primera línea).
  static bool esDelSistema(String texto, {required bool tactil}) {
    final primera = texto.trimLeft().split('\n').first.trim();
    if (primera == '<!-- solo pc -->') return !tactil;
    if (primera == '<!-- solo tactil -->') return tactil;
    return true;
  }

  /// Todo el texto del tema, para buscar.
  late final String textoPlano = bloques.map((b) => b.textoPlano).join('\n');
}

/// Un trozo de texto con su formato.
class Trozo {
  const Trozo(this.texto, {this.negrita = false, this.enlace});
  final String texto;
  final bool negrita;

  /// Id del tema al que lleva (sin «#»), o null.
  final String? enlace;
}

sealed class Bloque {
  const Bloque();
  String get textoPlano;
}

class Titulo extends Bloque {
  const Titulo(this.nivel, this.trozos);
  final int nivel;
  final List<Trozo> trozos;
  @override
  String get textoPlano => trozos.map((t) => t.texto).join();
}

class Parrafo extends Bloque {
  const Parrafo(this.trozos);
  final List<Trozo> trozos;
  @override
  String get textoPlano => trozos.map((t) => t.texto).join();
}

class ElementoLista {
  const ElementoLista(this.nivel, this.numero, this.trozos);
  final int nivel;

  /// Número en las listas numeradas; null en las de guiones.
  final int? numero;
  final List<Trozo> trozos;
}

class Lista extends Bloque {
  const Lista(this.elementos);
  final List<ElementoLista> elementos;
  @override
  String get textoPlano => elementos.map((e) => e.trozos.map((t) => t.texto).join()).join('\n');
}

class Tabla extends Bloque {
  const Tabla(this.filas);

  /// La primera fila es la de los títulos.
  final List<List<List<Trozo>>> filas;
  @override
  String get textoPlano => filas.map((f) => f.map((c) => c.map((t) => t.texto).join()).join(' · ')).join('\n');
}

class Imagen extends Bloque {
  const Imagen(this.ruta, this.pie);

  /// Relativa a assets/ayuda («capturas/inicio.png»).
  final String ruta;
  final String pie;
  @override
  String get textoPlano => pie;
}

final _alternativa = RegExp(r'\{\{([^{}|]*)\|([^{}]*)\}\}');

/// El texto de la ayuda para Windows o, con [tactil], para Android (ver la cabecera del archivo).
String paraSistema(String texto, {required bool tactil}) {
  final salida = <String>[];
  String? bloque; // 'pc' o 'tactil' dentro de «::: …»
  for (final l in texto.replaceAll('\r\n', '\n').split('\n')) {
    final t = l.trim();
    if (t.startsWith('<!--') && t.endsWith('-->')) continue;
    if (t == ':::') {
      bloque = null;
      continue;
    }
    if (t == '::: pc' || t == '::: tactil') {
      bloque = t.substring(4);
      continue;
    }
    if (bloque != null && (bloque == 'tactil') != tactil) continue;
    salida.add(l.replaceAllMapped(_alternativa, (m) => tactil ? m.group(2)! : m.group(1)!));
  }
  return _renumerar(salida).join('\n');
}

/// Vuelve a numerar los pasos de cada lista numerada, porque al quitar los de otro sistema quedarían saltos
/// («1., 3., 4.»). Una lista sigue mientras no haya una línea vacía, un título o un párrafo sin sangría.
List<String> _renumerar(List<String> lineas) {
  int? siguiente;
  final paso = RegExp(r'^(\d+)\. ');
  return [
    for (final l in lineas)
      () {
        final m = paso.firstMatch(l);
        if (m != null) {
          final n = siguiente ?? int.parse(m.group(1)!);
          siguiente = n + 1;
          return '$n. ${l.substring(m.end)}';
        }
        if (l.trim().isEmpty || !(l.startsWith(' ') || l.startsWith('-') || l.startsWith('|'))) siguiente = null;
        return l;
      }(),
  ];
}

final _imagen = RegExp(r'^!\[([^\]]*)\]\(([^)]+)\)\s*$');
final _lista = RegExp(r'^( *)(-|\d+\.) (.*)$');

List<Bloque> analizarAyuda(String texto) {
  final bloques = <Bloque>[];
  final lineas = texto.replaceAll('\r\n', '\n').split('\n');
  var parrafo = <String>[];
  List<ElementoLista>? lista;
  List<List<List<Trozo>>>? tabla;

  void cerrar() {
    if (parrafo.isNotEmpty) bloques.add(Parrafo(analizarLinea(parrafo.join('\n'))));
    parrafo = [];
    if (lista != null) bloques.add(Lista(lista!));
    lista = null;
    if (tabla != null) bloques.add(Tabla(tabla!));
    tabla = null;
  }

  for (final l in lineas) {
    final t = l.trimRight();
    if (t.trim().isEmpty) {
      cerrar();
      continue;
    }
    final h = RegExp(r'^(#{1,3}) (.*)$').firstMatch(t);
    if (h != null) {
      cerrar();
      bloques.add(Titulo(h.group(1)!.length, analizarLinea(h.group(2)!)));
      continue;
    }
    final img = _imagen.firstMatch(t);
    if (img != null) {
      cerrar();
      bloques.add(Imagen(img.group(2)!, img.group(1)!));
      continue;
    }
    if (t.startsWith('|')) {
      if (tabla == null) cerrar();
      final celdas = t.substring(1, t.endsWith('|') ? t.length - 1 : t.length).split('|');
      // La línea «|---|---|» solo separa los títulos.
      if (celdas.every((c) => RegExp(r'^\s*:?-+:?\s*$').hasMatch(c))) continue;
      (tabla ??= []).add([for (final c in celdas) analizarLinea(c.trim())]);
      continue;
    }
    final li = _lista.firstMatch(t);
    if (li != null) {
      if (lista == null) cerrar();
      final nivel = li.group(1)!.length ~/ 2 > 0 ? 1 : 0;
      final marca = li.group(2)!;
      (lista ??= []).add(
        ElementoLista(nivel, marca == '-' ? null : int.parse(marca.replaceAll('.', '')), analizarLinea(li.group(3)!)),
      );
      continue;
    }
    if (lista != null && l.startsWith('  ')) {
      // Continuación del elemento anterior.
      final ult = lista!.removeLast();
      lista!.add(ElementoLista(ult.nivel, ult.numero, [...ult.trozos, Trozo(' ${t.trim()}')]));
      continue;
    }
    if (lista != null || tabla != null) cerrar();
    parrafo.add(t);
  }
  cerrar();
  return bloques;
}

/// **negrita** y [texto](#id).
List<Trozo> analizarLinea(String s) {
  final trozos = <Trozo>[];
  final re = RegExp(r'\*\*(.+?)\*\*|\[([^\]]+)\]\(#([^)]+)\)');
  var i = 0;
  for (final m in re.allMatches(s)) {
    if (m.start > i) trozos.add(Trozo(s.substring(i, m.start)));
    if (m.group(1) != null) {
      trozos.add(Trozo(m.group(1)!, negrita: true));
    } else {
      trozos.add(Trozo(m.group(2)!, enlace: m.group(3)));
    }
    i = m.end;
  }
  if (i < s.length) trozos.add(Trozo(s.substring(i)));
  return trozos;
}

/// Sin tildes ni mayúsculas (la ñ se queda), para buscar en la ayuda.
String normalizarAyuda(String s) {
  const de = 'áàäâéèëêíìïîóòöôúùüûÁÀÄÂÉÈËÊÍÌÏÎÓÒÖÔÚÙÜÛ';
  const a = 'aaaaeeeeiiiioooouuuuAAAAEEEEIIIIOOOOUUUU';
  final b = StringBuffer();
  for (final r in s.runes) {
    final c = String.fromCharCode(r);
    final k = de.indexOf(c);
    b.write(k >= 0 ? a[k] : c);
  }
  return b.toString().toLowerCase();
}

/// Un resultado de buscar en la ayuda.
class ResultadoAyuda {
  const ResultadoAyuda(this.tema, this.fragmento, this.puntos);
  final TemaAyuda tema;
  final String fragmento;
  final int puntos;
}

/// Temas que contienen todas las palabras de [consulta], los de título más parecido primero.
List<ResultadoAyuda> buscarEnAyuda(List<TemaAyuda> temas, String consulta) {
  final palabras = normalizarAyuda(consulta).split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
  if (palabras.isEmpty) return const [];
  final out = <ResultadoAyuda>[];
  for (final t in temas) {
    final texto = normalizarAyuda(t.textoPlano);
    if (!palabras.every(texto.contains)) continue;
    final titulo = normalizarAyuda(t.titulo);
    var puntos = 0;
    for (final p in palabras) {
      if (titulo.contains(p)) puntos += 10;
      puntos += p.allMatches(texto).length;
    }
    // Fragmento: la línea donde aparece la primera palabra.
    final lineas = t.textoPlano.split('\n');
    final linea = lineas.firstWhere((l) => normalizarAyuda(l).contains(palabras.first), orElse: () => '');
    out.add(ResultadoAyuda(t, linea.length > 140 ? '${linea.substring(0, 140)}…' : linea, puntos));
  }
  out.sort((a, b) => b.puntos.compareTo(a.puntos));
  return out;
}
