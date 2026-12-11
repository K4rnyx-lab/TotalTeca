import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../estado.dart';
import '../util/ayuda_raton.dart';

/// Ayuda que sale al pasar el ratón por un separador.
const ayudaDivisor = 'Arrastra para cambiar el tamaño · Doble clic: tamaño de serie';

/// Separador que se arrastra con la flecha de doble punta para cambiar el tamaño de dos
/// apartados: [horizontal] = entre columnas (↔); si no, entre filas (↕). Doble clic: tamaño de serie.
class Divisor extends StatelessWidget {
  const Divisor({
    super.key,
    required this.horizontal,
    required this.alArrastrar,
    this.alEmpezar,
    this.alSoltar,
    this.alRestaurar,
    this.grosor = 7,
  });
  final bool horizontal;

  /// Lo que se ha movido el ratón (a la derecha o hacia abajo, en positivo).
  final void Function(double) alArrastrar;
  final VoidCallback? alEmpezar;
  final VoidCallback? alSoltar;
  final VoidCallback? alRestaurar;
  final double grosor;

  @override
  Widget build(BuildContext context) {
    return AyudaRaton(
      mensaje: ayudaDivisor,
      child: MouseRegion(
        cursor: horizontal ? SystemMouseCursors.resizeColumn : SystemMouseCursors.resizeRow,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onDoubleTap: alRestaurar,
          onHorizontalDragStart: horizontal ? (_) => alEmpezar?.call() : null,
          onHorizontalDragUpdate: horizontal ? (d) => alArrastrar(d.delta.dx) : null,
          onHorizontalDragEnd: horizontal ? (_) => alSoltar?.call() : null,
          onVerticalDragStart: horizontal ? null : (_) => alEmpezar?.call(),
          onVerticalDragUpdate: horizontal ? null : (d) => alArrastrar(d.delta.dy),
          onVerticalDragEnd: horizontal ? null : (_) => alSoltar?.call(),
          child: horizontal
              ? SizedBox(
                  width: grosor,
                  child: VerticalDivider(width: grosor),
                )
              : SizedBox(
                  height: grosor,
                  child: Divider(height: grosor),
                ),
        ),
      ),
    );
  }
}

/// Dos apartados con un [Divisor] entre ellos. Uno tiene tamaño propio (el primero o, con
/// [fijoElSegundo], el segundo) y el otro ocupa el resto. El tamaño elegido se guarda en los
/// ajustes con [clave] y vale para los siguientes arranques; doble clic en el separador lo
/// devuelve a [tamano]. Ninguno de los dos baja de su mínimo (si la ventana no da para tanto,
/// se reparten lo que haya): lo que no quepa dentro se desplaza con su barra.
class DosPaneles extends StatefulWidget {
  const DosPaneles({
    super.key,
    required this.ajustes,
    required this.clave,
    required this.primero,
    required this.segundo,
    required this.tamano,
    this.horizontal = true,
    this.fijoElSegundo = false,
    this.minimo = 150,
    this.minimoResto = 200,
  });

  /// Sin ajustes (pruebas), el tamaño elegido no se guarda.
  final Ajustes? ajustes;
  final String clave;
  final Widget primero, segundo;

  /// Tamaño de serie del apartado fijo.
  final double tamano;
  final bool horizontal, fijoElSegundo;

  /// Mínimo del apartado fijo y del otro.
  final double minimo, minimoResto;

  @override
  State<DosPaneles> createState() => _DosPanelesState();
}

class _DosPanelesState extends State<DosPaneles> {
  static const _grosor = 7.0;
  double? _arrastrando;

  @override
  Widget build(BuildContext context) {
    final w = widget;
    return LayoutBuilder(
      builder: (context, caja) {
        final total = (w.horizontal ? caja.maxWidth : caja.maxHeight) - _grosor;
        final t = limitarPanel(_arrastrando ?? w.ajustes?.paneles[w.clave] ?? w.tamano, total, w.minimo, w.minimoResto);
        Widget fijo(Widget c) => SizedBox(width: w.horizontal ? t : null, height: w.horizontal ? null : t, child: c);
        final divisor = Divisor(
          horizontal: w.horizontal,
          alEmpezar: () => _arrastrando = t,
          alArrastrar: (d) => setState(() {
            final nuevo = (_arrastrando ?? t) + (w.fijoElSegundo ? -d : d);
            _arrastrando = limitarPanel(nuevo, total, w.minimo, w.minimoResto);
          }),
          alSoltar: () {
            final v = _arrastrando;
            if (v == null) return;
            w.ajustes?.paneles[w.clave] = v;
            w.ajustes?.guardar();
            setState(() => _arrastrando = null);
          },
          alRestaurar: () {
            w.ajustes?.paneles.remove(w.clave);
            w.ajustes?.guardar();
            setState(() => _arrastrando = null);
          },
        );
        return Flex(
          direction: w.horizontal ? Axis.horizontal : Axis.vertical,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: w.fijoElSegundo
              ? [Expanded(child: w.primero), divisor, fijo(w.segundo)]
              : [fijo(w.primero), divisor, Expanded(child: w.segundo)],
        );
      },
    );
  }
}

/// [t] dentro de lo posible: no menos de [minimo] ni tanto que el resto baje de [minimoResto].
/// Si [total] no da para los dos mínimos, se reparte en proporción.
double limitarPanel(double t, double total, double minimo, double minimoResto) {
  if (total <= 0) return 0;
  if (minimo + minimoResto > total) return total * minimo / (minimo + minimoResto);
  return t.clamp(minimo, math.max(minimo, total - minimoResto));
}
