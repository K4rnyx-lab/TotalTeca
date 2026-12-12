// TotalTeca 2026 – zona con desplazamiento vertical que también se mueve arrastrando desde un [AsaArrastre]
// (p. ej. la carátula). Dentro de una SelectionArea, arrastrar desde cualquier otro sitio selecciona el
// texto (y al llegar al borde sigue solo). La rueda y la barra de desplazamiento funcionan como siempre.
import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:material_ui/material_ui.dart';

import 'texto_separado.dart';

class DesplazableArrastrando extends StatefulWidget {
  const DesplazableArrastrando({super.key, required this.child});
  final Widget child;

  @override
  State<DesplazableArrastrando> createState() => _DesplazableArrastrandoState();
}

class _DesplazableArrastrandoState extends State<DesplazableArrastrando> {
  final _c = ScrollController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Ambito(
    controller: _c,
    // La zona con desplazamiento junta sola el texto copiado sin separarlo: dentro, cada trozo en su línea.
    child: SingleChildScrollView(
      controller: _c,
      child: TextoSeparado(child: widget.child),
    ),
  );
}

class _Ambito extends InheritedWidget {
  const _Ambito({required this.controller, required super.child});
  final ScrollController controller;
  @override
  bool updateShouldNotify(_Ambito old) => old.controller != controller;
}

/// Lo que hay dentro no se selecciona: arrastrarlo mueve el [DesplazableArrastrando] que lo contiene.
class AsaArrastre extends StatefulWidget {
  const AsaArrastre({super.key, required this.child});
  final Widget child;

  @override
  State<AsaArrastre> createState() => _AsaArrastreState();
}

class _AsaArrastreState extends State<AsaArrastre> {
  bool _arrastrando = false;

  void _mover(DragUpdateDetails d) {
    final c = context.getInheritedWidgetOfExactType<_Ambito>()?.controller;
    if (c == null || !c.hasClients) return;
    final p = c.position;
    c.jumpTo((p.pixels - d.delta.dy).clamp(p.minScrollExtent, p.maxScrollExtent));
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: _arrastrando ? SystemMouseCursors.grabbing : SystemMouseCursors.grab,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      // El contenido sigue al ratón desde que se pulsa (sin perder los primeros píxeles).
      dragStartBehavior: DragStartBehavior.down,
      // Gana al arrastre de la selección (está más dentro), así que aquí no se selecciona nada.
      onPanStart: (_) => setState(() => _arrastrando = true),
      onPanUpdate: _mover,
      onPanEnd: (_) => setState(() => _arrastrando = false),
      onPanCancel: () => setState(() => _arrastrando = false),
      child: SelectionContainer.disabled(child: widget.child),
    ),
  );
}
