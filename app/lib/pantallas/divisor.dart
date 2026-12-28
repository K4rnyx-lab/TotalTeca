import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../estado.dart';
import '../util/ayuda_raton.dart';
import '../idioma/idioma.dart';
import '../util/tactil.dart';
import 'emoji.dart';

/// Ayuda que sale al pasar el ratón por un separador.
String get ayudaDivisor => tr('Arrastra para cambiar el tamaño');

/// Separador que se arrastra con la flecha de doble punta para cambiar el tamaño de dos
/// apartados: [horizontal] = entre columnas (↔); si no, entre filas (↕). El doble clic no hace nada
/// (pedido por el usuario, n257: la flecha de doble punta solo sirve para arrastrar).
class Divisor extends StatelessWidget {
  const Divisor({
    super.key,
    required this.horizontal,
    required this.alArrastrar,
    this.alEmpezar,
    this.alSoltar,
    this.grosor = 7,
  });
  final bool horizontal;

  /// Lo que se ha movido el ratón (a la derecha o hacia abajo, en positivo).
  final void Function(double) alArrastrar;
  final VoidCallback? alEmpezar;
  final VoidCallback? alSoltar;
  final double grosor;

  @override
  Widget build(BuildContext context) {
    return AyudaRaton(
      mensaje: ayudaDivisor,
      child: MouseRegion(
        cursor: horizontal ? SystemMouseCursors.resizeColumn : SystemMouseCursors.resizeRow,
        // Se queda la pulsación en cuanto empieza (así, dentro de una ventana que se mueve arrastrando desde
        // cualquier hueco, arrastrar el separador no mueve también la ventana; n265, punto 7) y sigue al
        // ratón con sus eventos directamente.
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: {
            EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
              EagerGestureRecognizer.new,
              (_) {},
            ),
          },
          child: _Arrastre(
            horizontal: horizontal,
            alEmpezar: alEmpezar,
            alArrastrar: alArrastrar,
            alSoltar: alSoltar,
            child: esTactil(context)
                ? _AsaTactil(horizontal: horizontal)
                : horizontal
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
      ),
    );
  }
}

/// Con el dedo (Android): el separador es más ancho y lleva en medio un asa con flechas (↔ o ↕), para
/// encontrarlo y cogerlo sin esfuerzo (pedido por el usuario el 21/12/2026).
class _AsaTactil extends StatelessWidget {
  const _AsaTactil({required this.horizontal});
  final bool horizontal;

  static const grosor = 18.0;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      width: horizontal ? grosor : null,
      height: horizontal ? null : grosor,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (horizontal) VerticalDivider(width: grosor) else Divider(height: grosor),
          Container(
            width: horizontal ? 16 : 40,
            height: horizontal ? 40 : 16,
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest,
              border: Border.all(color: cs.outlineVariant),
              borderRadius: BorderRadius.circular(8),
            ),
            child: RotatedBox(
              quarterTurns: horizontal ? 1 : 0,
              child: Icono(Icons.unfold_more, size: 14, color: cs.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

/// Sigue la pulsación con el botón izquierdo (o el dedo) sobre el separador.
class _Arrastre extends StatefulWidget {
  const _Arrastre({
    required this.horizontal,
    required this.alArrastrar,
    required this.child,
    this.alEmpezar,
    this.alSoltar,
  });
  final bool horizontal;
  final void Function(double) alArrastrar;
  final VoidCallback? alEmpezar, alSoltar;
  final Widget child;

  @override
  State<_Arrastre> createState() => _ArrastreState();
}

class _ArrastreState extends State<_Arrastre> {
  int? _puntero;
  bool _empezado = false;

  void _fin(PointerEvent ev) {
    if (ev.pointer != _puntero) return;
    _puntero = null;
    if (_empezado) widget.alSoltar?.call();
    _empezado = false;
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: (ev) {
      if (_puntero != null || (ev.kind == PointerDeviceKind.mouse && ev.buttons != kPrimaryButton)) return;
      _puntero = ev.pointer;
      _empezado = false;
    },
    onPointerMove: (ev) {
      if (ev.pointer != _puntero) return;
      final d = widget.horizontal ? ev.delta.dx : ev.delta.dy;
      if (d == 0) return;
      if (!_empezado) {
        _empezado = true;
        widget.alEmpezar?.call();
      }
      widget.alArrastrar(d);
    },
    onPointerUp: _fin,
    onPointerCancel: _fin,
    child: widget.child,
  );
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
    this.plegableEnMovil,
    this.abiertoEnMovil = false,
    this.plegar,
  });

  /// Al avisar, las opciones plegables del móvil se pliegan (p. ej. al empezar a buscar, para que se vean los
  /// resultados; pedido por el usuario tras la APK 38).
  final Listenable? plegar;

  /// En un móvil estrecho (vertical) no caben los dos lado a lado: [primero] (las opciones) va encima, plegable,
  /// con este título; [segundo] ocupa el resto. null = siempre lado a lado.
  final String? plegableEnMovil;

  /// Si las opciones empiezan desplegadas en el móvil.
  final bool abiertoEnMovil;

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
  late bool _abierto = widget.abiertoEnMovil;

  void _plegarYa() {
    if (_abierto && mounted) setState(() => _abierto = false);
  }

  @override
  void initState() {
    super.initState();
    widget.plegar?.addListener(_plegarYa);
  }

  @override
  void didUpdateWidget(DosPaneles old) {
    super.didUpdateWidget(old);
    if (!identical(old.plegar, widget.plegar)) {
      old.plegar?.removeListener(_plegarYa);
      widget.plegar?.addListener(_plegarYa);
    }
  }

  @override
  void dispose() {
    widget.plegar?.removeListener(_plegarYa);
    super.dispose();
  }

  Widget _plegable(BoxConstraints caja) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: cs.surfaceContainerHigh,
          child: InkWell(
            onTap: () => setState(() => _abierto = !_abierto),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  const Icono(Icons.tune, size: 20),
                  const SizedBox(width: 10),
                  Expanded(child: Text(widget.plegableEnMovil!, style: Theme.of(context).textTheme.titleSmall)),
                  Icono(_abierto ? Icons.expand_less : Icons.expand_more),
                ],
              ),
            ),
          ),
        ),
        if (_abierto) SizedBox(height: caja.maxHeight * 0.6, child: widget.primero),
        const Divider(),
        Expanded(child: widget.segundo),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    return LayoutBuilder(
      builder: (context, caja) {
        if (w.plegableEnMovil != null && formaPantalla(context) == Forma.movil && caja.maxWidth < 600) {
          return _plegable(caja);
        }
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
