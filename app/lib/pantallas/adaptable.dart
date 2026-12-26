import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';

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

/// Si el sitio que le dan es más bajo que [minimo] (móvil en horizontal, texto grande), [child] se dibuja con ese
/// alto dentro de una zona con desplazamiento, en lugar de salirse por abajo. Con sitio de sobra, no cambia nada.
class AltoMinimo extends StatefulWidget {
  const AltoMinimo({super.key, required this.minimo, required this.child});
  final double minimo;
  final Widget child;

  @override
  State<AltoMinimo> createState() => _AltoMinimoState();
}

class _AltoMinimoState extends State<AltoMinimo> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      if (!c.hasBoundedHeight || c.maxHeight >= widget.minimo) return widget.child;
      return Scrollbar(
        controller: _scroll,
        thumbVisibility: true,
        child: SingleChildScrollView(
          controller: _scroll,
          child: SizedBox(height: widget.minimo, child: widget.child),
        ),
      );
    },
  );
}

/// No deja que su hijo encoja: recuerda el mayor alto que ha tenido y no baja de él (p. ej. una lista de unidades
/// conectadas en una ventana: al sacar una unidad la ventana no encoge ni se vuelve a centrar a saltos).
class AltoQueNoBaja extends SingleChildRenderObjectWidget {
  const AltoQueNoBaja({super.key, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderAltoQueNoBaja();
}

class _RenderAltoQueNoBaja extends RenderProxyBox {
  double _maximo = 0;

  @override
  void performLayout() {
    final hijo = child;
    if (hijo == null) {
      size = constraints.smallest;
      return;
    }
    hijo.layout(constraints.loosen().copyWith(minWidth: constraints.minWidth), parentUsesSize: true);
    final alto = hijo.size.height > _maximo ? hijo.size.height : _maximo;
    _maximo = alto;
    size = constraints.constrain(Size(hijo.size.width, alto));
  }
}
