// TotalTeca 2026 – zona con desplazamiento vertical que también se mueve arrastrando con el ratón,
// como en los navegadores: arrastrar SOBRE un texto lo selecciona (y si se llega al borde, sigue
// solo); arrastrar desde un hueco (márgenes, entre filas, la carátula) mueve el contenido. La rueda
// y la barra de desplazamiento funcionan como siempre.
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

class DesplazableArrastrando extends StatefulWidget {
  const DesplazableArrastrando({super.key, required this.child, this.controller});
  final Widget child;
  final ScrollController? controller;

  @override
  State<DesplazableArrastrando> createState() => _DesplazableArrastrandoState();
}

/// Franja de la derecha donde está la barra de desplazamiento: ahí no se arrastra el contenido.
const _franjaBarra = 18.0;

class _DesplazableArrastrandoState extends State<DesplazableArrastrando> {
  ScrollController? _propio;
  ScrollController get _c => widget.controller ?? (_propio ??= ScrollController());
  int? _puntero;

  @override
  void dispose() {
    _propio?.dispose();
    super.dispose();
  }

  /// ¿Hay bajo el puntero algo que use el arrastre: texto seleccionable, un campo, un botón…?
  bool _ocupado(PointerDownEvent ev) {
    final r = HitTestResult();
    WidgetsBinding.instance.hitTestInView(r, ev.position, View.of(context).viewId);
    for (final h in r.path) {
      final t = h.target;
      if (t is RenderEditable) return true; // SelectableText y campos de texto
      if (t is RenderParagraph && t.registrar != null) return true; // texto dentro de una SelectionArea
      if (t is RenderMouseRegion && t.cursor == SystemMouseCursors.click) return true; // botones, enlaces, estrellas
    }
    return false;
  }

  void _abajo(PointerDownEvent ev) {
    if (ev.kind != PointerDeviceKind.mouse || ev.buttons != kPrimaryButton || !_c.hasClients) return;
    final caja = context.findRenderObject() as RenderBox;
    if (caja.globalToLocal(ev.position).dx > caja.size.width - _franjaBarra) return;
    if (_ocupado(ev)) return;
    setState(() => _puntero = ev.pointer);
  }

  void _mover(PointerMoveEvent ev) {
    if (ev.pointer != _puntero || !_c.hasClients) return;
    final p = _c.position;
    _c.jumpTo((p.pixels - ev.delta.dy).clamp(p.minScrollExtent, p.maxScrollExtent));
  }

  void _fin(PointerEvent ev) {
    if (ev.pointer == _puntero) setState(() => _puntero = null);
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: _abajo,
    onPointerMove: _mover,
    onPointerUp: _fin,
    onPointerCancel: _fin,
    child: MouseRegion(
      cursor: _puntero == null ? MouseCursor.defer : SystemMouseCursors.grabbing,
      child: SingleChildScrollView(controller: _c, child: widget.child),
    ),
  );
}
