import 'package:material_ui/material_ui.dart';

/// Fila con un texto (o lo que sea) que ocupa el sitio libre y unos botones a la derecha.
/// Si no cabe todo en una línea, el texto queda arriba y los botones debajo, pasando a otra
/// línea los que no quepan: así nunca se sale nada de la ventana.
class BarraAdaptable extends StatelessWidget {
  const BarraAdaptable({
    super.key,
    required this.principal,
    required this.acciones,
    this.anchoMinimo = 640,
    this.ocultable = false,
  });
  final Widget principal;
  final List<Widget> acciones;

  /// Ancho a partir del cual va todo en una sola línea.
  final double anchoMinimo;

  /// El texto es solo una explicación: si no cabe en la misma línea que los botones, no se
  /// muestra (con la ventana pequeña se gana sitio para lo importante).
  final bool ocultable;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, caja) {
      // Con el texto más grande, hace falta más sitio.
      final escala = MediaQuery.textScalerOf(context).scale(1);
      if (acciones.isEmpty || caja.maxWidth >= anchoMinimo * escala) {
        return Row(
          children: [
            Expanded(child: principal),
            ...acciones,
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!ocultable) ...[principal, const SizedBox(height: 8)],
          Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 0,
            runSpacing: 8,
            children: acciones,
          ),
        ],
      );
    },
  );
}
