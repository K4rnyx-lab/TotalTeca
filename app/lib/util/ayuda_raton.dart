// TotalTeca 2026 – recuadro de información al pasar el ratón, colocado como en Windows:
// justo debajo y a la derecha de la punta del cursor (no centrado bajo la fila, como hace Tooltip).
import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart' show HardwareKeyboard, KeyDownEvent, KeyEvent;
import 'package:material_ui/material_ui.dart';

class AyudaRaton extends StatefulWidget {
  const AyudaRaton({
    super.key,
    this.mensaje = '',
    this.mensajeDe,
    required this.child,
    this.espera = const Duration(milliseconds: 700),
  });
  final String mensaje;

  /// En vez de [mensaje]: lo calcula solo cuando va a salir (para textos que cuestan, como los del árbol,
  /// que si no se calculaban para cada fila en cada redibujo).
  final String Function()? mensajeDe;
  final Widget child;
  final Duration espera;

  @override
  State<AyudaRaton> createState() => _AyudaRatonState();
}

class _AyudaRatonState extends State<AyudaRaton> {
  // Distancias de Windows: el recuadro sale unos 20 px por debajo de la punta del cursor
  // (lo que mide el cursor normal) y alineado con ella; se quita a los 10 s o al mover fuera.
  static const _bajoCursor = 20.0;
  static const _duracion = Duration(seconds: 10);

  Timer? _espera, _fin;
  OverlayEntry? _entrada;
  Offset _pos = Offset.zero;
  String _texto = '';
  String _calcular() => widget.mensajeDe?.call() ?? widget.mensaje;

  /// Como en Windows, cualquier tecla (Esc incluida) quita el recuadro; la tecla sigue haciendo lo suyo.
  bool _tecla(KeyEvent ev) {
    if (ev is KeyDownEvent) _quitar();
    return false;
  }

  void _mover(PointerHoverEvent e) {
    _pos = e.position;
    if (_entrada != null) return; // como en Windows: ya visible, no se mueve con el ratón
    _espera?.cancel();
    _espera = Timer(widget.espera, _mostrar);
  }

  void _mostrar() {
    if (!mounted) return;
    _texto = _calcular();
    if (_texto.isEmpty) return;
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    final caja = overlay.context.findRenderObject() as RenderBox?;
    if (caja == null) return;
    final local = caja.globalToLocal(_pos);
    _entrada = OverlayEntry(
      builder: (ctx) {
        final tema = Theme.of(ctx);
        return CustomSingleChildLayout(
          delegate: _Colocar(local),
          child: IgnorePointer(
            child: Material(
              elevation: 4,
              color: tema.colorScheme.inverseSurface,
              borderRadius: BorderRadius.circular(4),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  child: Text(
                    _texto,
                    style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onInverseSurface),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
    overlay.insert(_entrada!);
    HardwareKeyboard.instance.addHandler(_tecla);
    _fin = Timer(_duracion, _quitar);
  }

  void _quitar() {
    _espera?.cancel();
    _fin?.cancel();
    if (_entrada != null) HardwareKeyboard.instance.removeHandler(_tecla);
    _entrada?.remove();
    _entrada = null;
  }

  @override
  void didUpdateWidget(AyudaRaton old) {
    super.didUpdateWidget(old);
    if (_entrada == null) return;
    final nuevo = _calcular();
    if (nuevo != _texto) {
      _texto = nuevo;
      _entrada?.markNeedsBuild();
    }
  }

  @override
  void dispose() {
    _quitar();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (_) => _quitar(),
    onPointerSignal: (_) => _quitar(),
    child: MouseRegion(onHover: _mover, onExit: (_) => _quitar(), child: widget.child),
  );
}

class _Colocar extends SingleChildLayoutDelegate {
  _Colocar(this.cursor);
  final Offset cursor;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints c) => c.loosen();

  @override
  Offset getPositionForChild(Size size, Size hijo) {
    var x = cursor.dx;
    var y = cursor.dy + _AyudaRatonState._bajoCursor;
    if (x + hijo.width > size.width - 4) x = size.width - 4 - hijo.width;
    // Si no cabe debajo, encima del cursor (como Windows al llegar al borde de la pantalla).
    if (y + hijo.height > size.height - 4) y = cursor.dy - hijo.height - 4;
    return Offset(x.clamp(4, size.width), y.clamp(4, size.height));
  }

  @override
  bool shouldRelayout(_Colocar old) => old.cursor != cursor;
}
