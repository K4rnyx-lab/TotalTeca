// TotalTeca 2026 – ventanas (diálogos) que se mueven arrastrando con el botón izquierdo desde cualquier parte
// (pedido por el usuario el 18/12/2026). Todas las ventanas se abren con [mostrarDialogo] en lugar de showDialog.
//
// Con el ratón, arrastrar desde cualquier sitio de la ventana la mueve, salvo donde arrastrar ya hace otra cosa
// (seleccionar texto, mover una barra o la raya de una columna, una carátula que desplaza…): eso gana porque
// está más dentro. Además, la franja de arriba (la del título) mueve siempre, también con el dedo, y muestra
// el cursor de mover; su esquina derecha queda libre por si allí hay un botón (p. ej. «X»).
// La ventana nunca sale de la del programa (regla del usuario: nada fuera de la pantalla).
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Como showDialog, pero la ventana se puede mover arrastrándola.
Future<T?> mostrarDialogo<T>({required BuildContext context, required WidgetBuilder builder}) => showDialog<T>(
  context: context,
  builder: (c) => DialogoMovible(child: builder(c)),
);

class DialogoMovible extends StatefulWidget {
  const DialogoMovible({super.key, required this.child});
  final Widget child;

  /// Alto de la franja de arriba que mueve la ventana y hueco libre a la derecha de esa franja.
  static const double altoFranja = 44, libreDerecha = 64;

  @override
  State<DialogoMovible> createState() => _DialogoMovibleState();
}

class _DialogoMovibleState extends State<DialogoMovible> {
  final _clave = GlobalKey();

  /// Lo movido desde su sitio de siempre (el centro).
  Offset _desplazamiento = Offset.zero;

  /// Dónde está la ventana sin mover, dentro de esta zona (null = aún no se sabe).
  Rect? _ventana;

  /// La primera superficie con sombra o forma (el Material de la ventana) bajo [r].
  static RenderBox? _superficie(RenderObject r) {
    RenderBox? hallada;
    void mirar(RenderObject o) {
      if (hallada != null) return;
      if ((o is RenderPhysicalShape || o is RenderPhysicalModel) && o is RenderBox && o.hasSize) {
        hallada = o;
        return;
      }
      o.visitChildren(mirar);
    }

    r.visitChildren(mirar);
    return hallada;
  }

  void _medir(Duration _) {
    if (!mounted) return;
    final zona = _clave.currentContext?.findRenderObject();
    if (zona is! RenderBox || !zona.hasSize) return;
    final s = _superficie(zona);
    if (s == null) return;
    // Sin lo movido: el sitio de siempre.
    final arriba = s.localToGlobal(Offset.zero, ancestor: zona) - _desplazamiento;
    final r = arriba & s.size;
    if (r != _ventana) {
      setState(() {
        _ventana = r;
        _desplazamiento = _limitar(_desplazamiento, zona.size);
      });
    }
  }

  /// Que la ventana no se salga de la del programa.
  Offset _limitar(Offset d, Size zona) {
    final v = _ventana;
    if (v == null) return d;
    double entre(double x, double min, double max) => min > max ? (min + max) / 2 : x.clamp(min, max);
    return Offset(entre(d.dx, -v.left, zona.width - v.right), entre(d.dy, -v.top, zona.height - v.bottom));
  }

  void _mover(DragUpdateDetails d) {
    final zona = _clave.currentContext?.size;
    if (zona == null) return;
    setState(() => _desplazamiento = _limitar(_desplazamiento + d.delta, zona));
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback(_medir);
    final v = _ventana;
    return Stack(
      key: _clave,
      children: [
        Positioned.fill(
          child: Transform.translate(
            offset: _desplazamiento,
            // Solo cuenta lo que cae dentro de la ventana (deferToChild): fuera, el clic cierra como siempre.
            child: RawGestureDetector(
              key: const ValueKey('mover-desde-cualquier-sitio'),
              behavior: HitTestBehavior.deferToChild,
              gestures: {
                PanGestureRecognizer: GestureRecognizerFactoryWithHandlers<PanGestureRecognizer>(
                  () => PanGestureRecognizer(supportedDevices: {PointerDeviceKind.mouse}),
                  (g) => g
                    ..dragStartBehavior = DragStartBehavior.down
                    ..onUpdate = _mover,
                ),
              },
              child: widget.child,
            ),
          ),
        ),
        if (v != null && v.width > DialogoMovible.libreDerecha + 40)
          Positioned(
            left: v.left + _desplazamiento.dx,
            top: v.top + _desplazamiento.dy,
            width: v.width - DialogoMovible.libreDerecha,
            height: DialogoMovible.altoFranja,
            child: MouseRegion(
              cursor: SystemMouseCursors.move,
              child: GestureDetector(
                key: const ValueKey('mover-ventana'),
                behavior: HitTestBehavior.opaque,
                onPanUpdate: _mover,
              ),
            ),
          ),
      ],
    );
  }
}
