// TotalTeca 2026 – raya de la derecha del título de una columna: arrastrar cambia el ancho y el doble
// clic lo ajusta a lo escrito, como en Windows.
//
// Se hace con los eventos del ratón directamente (sin reconocedores de gestos): con estos, un temblor de
// uno o dos píxeles al hacer doble clic contaba como arrastre y el doble clic se perdía, y al arrastrar la
// columna no seguía al ratón (se perdía lo movido hasta empezar el arrastre).
//
// Cada separación tiene dos zonas: la derecha de su columna (con la raya) y el principio de la columna
// siguiente (sin raya), para que el clic acierte aunque caiga un poco a un lado de la raya. El doble clic se
// reconoce aunque cada clic caiga en una zona distinta (pedido por el usuario el 18/12/2026: a veces fallaba).
import 'dart:io' show Platform;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

class BordeColumna extends StatefulWidget {
  const BordeColumna({
    super.key,
    required this.ancho,
    required this.alCambiar,
    this.alSoltar,
    this.alAjustar,
    this.conRaya = true,
  });

  /// Ancho de la zona de la derecha de la columna (con la raya) y de la del principio de la siguiente.
  /// Con el dedo (Android), zonas más anchas para poder cogerla.
  static double get zonaDerecha => Platform.isAndroid ? 18 : 10;
  static double get zonaIzquierda => Platform.isAndroid ? 12 : 7;

  /// false = la zona del principio de la columna siguiente (la raya ya la pinta la otra).
  final bool conRaya;

  /// Ancho actual de la columna.
  final double ancho;

  /// Ancho nuevo mientras se arrastra (quien lo recibe lo limita).
  final void Function(double) alCambiar;

  /// Al soltar tras arrastrar (para guardar).
  final VoidCallback? alSoltar;

  /// Doble clic: el ancho justo.
  final VoidCallback? alAjustar;

  @override
  State<BordeColumna> createState() => _BordeColumnaState();
}

class _BordeColumnaState extends State<BordeColumna> {
  /// Dónde y con qué ancho empezó la pulsación; null = no se está pulsando.
  double? _x0, _ancho0;
  bool _movido = false;

  /// Hora y sitio del último clic sin arrastrar en cualquier raya (para reconocer el doble clic aunque cada
  /// clic caiga en una de las dos zonas de la misma separación).
  static Duration? _ultimo;
  static Offset? _sitio;

  static const _dobleClic = Duration(milliseconds: 500);

  void _bajar(PointerDownEvent ev) {
    if (ev.buttons != kPrimaryButton) return;
    final u = _ultimo;
    if (u != null && ev.timeStamp - u <= _dobleClic && (ev.position - _sitio!).distance <= 10) {
      _ultimo = null;
      _x0 = null;
      widget.alAjustar?.call();
      return;
    }
    _x0 = ev.position.dx;
    _ancho0 = widget.ancho;
    _movido = false;
    _ultimo = ev.timeStamp;
    _sitio = ev.position;
  }

  void _mover(PointerMoveEvent ev) {
    final x0 = _x0;
    if (x0 == null) return;
    final dx = ev.position.dx - x0;
    // Hasta pasar de 5 píxeles no se considera arrastre (para que el doble clic no mueva la raya).
    if (!_movido && dx.abs() < 5) return;
    _movido = true;
    _ultimo = null;
    widget.alCambiar(_ancho0! + dx);
  }

  void _subir() {
    if (_x0 != null && _movido) widget.alSoltar?.call();
    _x0 = null;
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: SystemMouseCursors.resizeColumn,
    // Se queda la pulsación en cuanto empieza: así, dentro de una ventana que se mueve arrastrando desde
    // cualquier hueco, arrastrar la raya no mueve también la ventana (n265, punto 7).
    child: RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: {
        EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
          EagerGestureRecognizer.new,
          (_) {},
        ),
      },
      child: _raya(context),
    ),
  );

  Widget _raya(BuildContext context) => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: _bajar,
    onPointerMove: _mover,
    onPointerUp: (_) => _subir(),
    onPointerCancel: (_) => _subir(),
    child: widget.conRaya
        ? Align(
            alignment: Alignment.centerRight,
            child: Container(
              width: 1,
              margin: const EdgeInsets.only(right: 1, top: 4, bottom: 4),
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          )
        : const SizedBox.expand(),
  );
}
