// TotalTeca 2026 – al copiar un texto seleccionado (Ctrl+C), separa sus trozos como se ven en pantalla.
//
// Flutter junta el texto de cada pieza seleccionada sin nada entre medias («ÁlbumThe Wall»). Dentro de
// [TextoSeparado], dos trozos en la misma línea (un nombre y su valor, las celdas de una fila) se separan
// con un tabulador, y los de líneas distintas con un salto de línea, así se pegan bien en el Bloc de notas,
// Word o Excel. Una columna entera envuelta en otro [TextoSeparado] cuenta como un solo trozo: así las
// columnas que están lado a lado se copian una detrás de otra y no mezcladas fila a fila.
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

class TextoSeparado extends StatefulWidget {
  const TextoSeparado({super.key, required this.child});
  final Widget child;
  @override
  State<TextoSeparado> createState() => _TextoSeparadoState();
}

class _TextoSeparadoState extends State<TextoSeparado> {
  final _delegado = _DelegadoSeparado();

  @override
  void dispose() {
    _delegado.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SelectionContainer(delegate: _delegado, child: widget.child);
}

/// Caja de un trozo en la pantalla (todas sus líneas juntas).
Rect? _caja(Selectable s) {
  final cajas = s.boundingBoxes;
  if (cajas.isEmpty) return null;
  var r = cajas.first;
  for (final c in cajas.skip(1)) {
    r = r.expandToInclude(c);
  }
  return MatrixUtils.transformRect(s.getTransformTo(null), r);
}

/// Separador entre dos trozos: tabulador si están en la misma línea, salto de línea si no.
String separadorEntre(Rect? antes, Rect? despues) {
  if (antes == null || despues == null) return '\n';
  // Misma línea: empiezan a la misma altura y no son dos bloques altos (dos columnas enteras).
  // Una viñeta o un número junto a un párrafo largo de varias líneas sigue en la misma línea.
  final misma = (antes.top - despues.top).abs() < 6 && (antes.height < 60 || despues.height < 60);
  return misma ? '\t' : '\n';
}

class _DelegadoSeparado extends StaticSelectionContainerDelegate {
  @override
  SelectedContent? getSelectedContent() {
    final b = StringBuffer();
    Rect? anterior;
    var hay = false;
    for (final s in selectables) {
      final c = s.getSelectedContent();
      if (c == null || c.plainText.isEmpty) continue;
      final caja = _caja(s);
      if (hay) b.write(separadorEntre(anterior, caja));
      b.write(c.plainText);
      anterior = caja;
      hay = true;
    }
    return hay ? SelectedContent(plainText: b.toString()) : null;
  }
}

/// Lista con desplazamiento cuyo texto se copia separado. Una ListView junta sola el texto de sus filas
/// al copiar (su zona de desplazamiento tiene su propia selección), así que [TextoSeparado] por fuera no
/// sirve: aquí va por dentro de la zona de desplazamiento. Mismo uso que `ListView(children: …)`.
class ListaSeparada extends StatelessWidget {
  const ListaSeparada({super.key, this.primary, this.padding, required this.children});
  final bool? primary;
  final EdgeInsetsGeometry? padding;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    primary: primary,
    padding: padding,
    child: TextoSeparado(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    ),
  );
}
