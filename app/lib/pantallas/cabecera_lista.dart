import 'package:material_ui/material_ui.dart';

/// Cabecera (campos, avisos, botones) y debajo la lista de resultados, en las ventanas de búsqueda (juegos, libros,
/// películas y discos).
///
/// La cabecera nunca se sale de su sitio. Antes la lista era un `Expanded` debajo de una cabecera de alto libre, y si
/// la cabecera crecía (huellas de la ROM, «¿No es un juego?», el aviso de las claves) se montaba encima del pie de la
/// ventana en el móvil en vertical (APK 36 en el A55, 27/12/2026). Ahora:
/// - sin resultados, o con poco alto, todo va en una sola lista que se desplaza;
/// - con resultados, la cabecera ocupa como mucho el 60 % del alto (y se desplaza dentro si no cabe) y la lista el resto.
///
/// [cab] debe llevar siempre la misma GlobalKey: pasa de una forma a la otra sin rehacer los campos (si no, el teclado
/// se esconde al escribir).
Widget cabeceraYLista({
  required BuildContext context,
  required BoxConstraints cons,
  required Widget cab,
  required List<Widget> filas,
  double altoMinimo = 380,
  EdgeInsets relleno = const EdgeInsets.only(right: 16),
}) {
  if (filas.isEmpty || cons.maxHeight < altoMinimo) return ListView(children: [cab, ...filas]);
  final cs = Theme.of(context).colorScheme;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ConstrainedBox(
        constraints: BoxConstraints(maxHeight: cons.maxHeight * 0.6),
        child: SingleChildScrollView(child: cab),
      ),
      Expanded(
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: cs.outlineVariant),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Scrollbar(
            child: ListView(primary: true, padding: relleno, children: filas),
          ),
        ),
      ),
    ],
  );
}
