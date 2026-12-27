// TotalTeca 2026 – ventanas (diálogos) que se mueven arrastrando con el botón izquierdo desde cualquier parte
// (pedido por el usuario el 18/12/2026). Todas las ventanas se abren con [mostrarDialogo] en lugar de showDialog.
//
// Con el ratón, arrastrar desde cualquier sitio de la ventana la mueve, salvo donde arrastrar ya hace otra cosa
// (seleccionar texto, mover una barra o la raya de una columna, una carátula que desplaza…): eso gana porque
// está más dentro. Además, en el escritorio la franja de arriba (la del título) mueve siempre y muestra
// el cursor de mover; su esquina derecha queda libre por si allí hay un botón (p. ej. «X»). En Android y
// demás táctiles, el dedo mueve la ventana desde cualquier hueco, como el ratón.
// La ventana nunca sale de la del programa (regla del usuario: nada fuera de la pantalla).
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../util/tactil.dart';

/// Como showDialog, pero la ventana se puede mover arrastrándola. Con [encajar] (avisos y ventanas de solo texto
/// y opciones), si no cabe en el alto se reduce un poco entera antes de recurrir a la barra de desplazamiento
/// (regla del usuario, 20/12/2026: que estos avisos se vean completos siempre que se pueda).
Future<T?> mostrarDialogo<T>({required BuildContext context, required WidgetBuilder builder, bool encajar = false}) =>
    showDialog<T>(
      context: context,
      builder: (c) => DialogoMovible(child: encajar ? Encajar(child: builder(c)) : builder(c)),
    );

/// Ancho para el contenido de un aviso: [normal] o, con la pantalla apaisada y poco alta (móvil en horizontal),
/// más ancho, para que el texto ocupe menos líneas y quepa sin barra.
double anchoAviso(BuildContext context, double normal) {
  final t = MediaQuery.sizeOf(context);
  if (t.width <= t.height || t.height >= 600) return normal;
  return (t.width - 160).clamp(normal, 860.0);
}

/// Reduce su hijo (una ventana entera) con la misma escala, hasta [minima], si a tamaño normal no cabe en el alto
/// disponible. Si ni así cabe, lo deja a tamaño normal (con su barra). Usa las medidas «intrínsecas» del hijo, así
/// que solo sirve para ventanas sin listas largas (ListView, tablas…).
class Encajar extends SingleChildRenderObjectWidget {
  const Encajar({super.key, required Widget super.child, this.minima = 0.7});
  final double minima;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderEncajar(minima);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderEncajar).minima = minima;
}

class _RenderEncajar extends RenderProxyBox {
  _RenderEncajar(this.minima);
  double minima;
  double _escala = 1;

  /// La escala con que se dibujó la última vez (para las pruebas).
  double get escala => _escala;

  Matrix4 get _matriz => Matrix4.diagonal3Values(_escala, _escala, 1);

  @override
  void performLayout() {
    final c = constraints;
    final hijo = child!;
    _escala = 1;
    if (c.hasBoundedWidth && c.hasBoundedHeight) {
      // Con un pequeño margen: la medida intrínseca se queda a veces unos píxeles corta.
      bool cabe(double s) => (hijo.getMaxIntrinsicHeight(c.maxWidth / s) + 28) * s <= c.maxHeight;
      if (!cabe(1)) {
        for (var s = 0.95; s >= minima - 0.001; s -= 0.05) {
          if (cabe(s)) {
            _escala = s;
            break;
          }
        }
      }
    }
    final s = _escala;
    hijo.layout(
      BoxConstraints(
        minWidth: c.minWidth / s,
        maxWidth: c.maxWidth / s,
        minHeight: c.minHeight / s,
        maxHeight: c.maxHeight / s,
      ),
      parentUsesSize: true,
    );
    size = c.constrain(hijo.size * s);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_escala == 1) {
      layer = null;
      return super.paint(context, offset);
    }
    layer = context.pushTransform(
      needsCompositing,
      offset,
      _matriz,
      (ctx, o) => ctx.paintChild(child!, o),
      oldLayer: layer is TransformLayer ? layer as TransformLayer : null,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => result.addWithPaintTransform(
    transform: _matriz,
    position: position,
    hitTest: (r, p) => child!.hitTest(r, position: p),
  );

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) => transform.multiply(_matriz);
}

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

  /// La ventana sin la franja de mover (para mirar qué hay debajo de la franja).
  final _claveVentana = GlobalKey();

  /// Lo movido desde su sitio de siempre (el centro).
  Offset _desplazamiento = Offset.zero;

  /// Dónde está la ventana sin mover, dentro de esta zona (null = aún no se sabe).
  Rect? _ventana;

  /// Tamaño de la zona la última vez: si cambia (girar el aparato, la barra del sistema que se esconde al
  /// arrancar…), la ventana vuelve al centro, porque lo movido se midió con el tamaño de antes.
  Size? _zona;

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
    final otraZona = _zona != null && _zona != zona.size;
    _zona = zona.size;
    if (r != _ventana || otraZona) {
      setState(() {
        _ventana = r;
        _desplazamiento = otraZona ? Offset.zero : _limitar(_desplazamiento, zona.size);
      });
    }
  }

  /// Que la ventana no se salga de la del programa.
  Offset _limitar(Offset d, Size zona) {
    final v = _ventana;
    if (v == null) return d;
    // Si no cabe, en su sitio de siempre (el centro).
    double entre(double x, double min, double max) => min > max ? 0 : x.clamp(min, max);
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
    final tactil = esTactil(context);
    return Stack(
      key: _clave,
      children: [
        Positioned.fill(
          child: Transform.translate(
            key: _claveVentana,
            offset: _desplazamiento,
            // Solo cuenta lo que cae dentro de la ventana (deferToChild): fuera, el clic cierra como siempre.
            child: RawGestureDetector(
              key: const ValueKey('mover-desde-cualquier-sitio'),
              behavior: HitTestBehavior.deferToChild,
              gestures: {
                _PanFueraDeBotones: GestureRecognizerFactoryWithHandlers<_PanFueraDeBotones>(
                  // En táctil también con el dedo (pedido por el usuario, 23/12/2026): las listas y barras de
                  // dentro siguen ganando sus arrastres, porque piden menos recorrido que este para empezar.
                  () => _PanFueraDeBotones(
                    _claveVentana,
                    supportedDevices: tactil
                        ? {PointerDeviceKind.mouse, PointerDeviceKind.touch, PointerDeviceKind.stylus}
                        : {PointerDeviceKind.mouse},
                  ),
                  (g) => g
                    ..dragStartBehavior = DragStartBehavior.down
                    ..onUpdate = _mover,
                ),
              },
              child: widget.child,
            ),
          ),
        ),
        // En táctil, sin franja: tapaba los botones de la cabecera (la flecha y la X de la Ayuda no respondían) y
        // las ventanas a pantalla completa no se mueven.
        if (v != null && v.width > DialogoMovible.libreDerecha + 40 && !tactil)
          Positioned(
            left: v.left + _desplazamiento.dx,
            top: v.top + _desplazamiento.dy,
            width: v.width - DialogoMovible.libreDerecha,
            height: DialogoMovible.altoFranja,
            // Donde la ventana tiene un botón o un campo, la franja no está: ahí sale su cursor y el clic le llega
            // siempre (portable n276: la flecha de la Ayuda y «Ver el tutorial» costaba pulsarlos, con el cursor
            // de mover encima y un temblor del ratón que se tomaba por arrastre).
            child: _SinTaparBotones(
              ventana: _claveVentana,
              child: MouseRegion(
                cursor: SystemMouseCursors.move,
                child: GestureDetector(
                  key: const ValueKey('mover-ventana'),
                  // Translúcida: los botones que haya debajo (la flecha de la Ayuda…) siguen recibiendo el clic.
                  behavior: HitTestBehavior.translucent,
                  onPanUpdate: _mover,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// La franja de mover no recibe el ratón donde, debajo, la ventana tiene algo con su propio cursor (botones,
/// campos de texto, enlaces…).
class _SinTaparBotones extends SingleChildRenderObjectWidget {
  const _SinTaparBotones({required this.ventana, super.child});
  final GlobalKey ventana;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSinTaparBotones(ventana);

  @override
  void updateRenderObject(BuildContext context, _RenderSinTaparBotones r) => r.ventana = ventana;
}

class _RenderSinTaparBotones extends RenderProxyBox {
  _RenderSinTaparBotones(this.ventana);
  GlobalKey ventana;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position)) return false;
    if (hayBotonDebajo(ventana, localToGlobal(position))) return false;
    return super.hitTest(result, position: position);
  }
}

/// Si en [global] la ventana [ventana] tiene algo que se pulsa (botón, campo de texto, enlace, casilla…).
bool hayBotonDebajo(GlobalKey ventana, Offset global) {
  final zona = ventana.currentContext?.findRenderObject();
  if (zona is! RenderBox || !zona.attached) return false;
  final r = BoxHitTestResult();
  zona.hitTest(r, position: zona.globalToLocal(global));
  for (final e in r.path) {
    final t = e.target;
    // Los botones de Flutter en Windows ya no ponen la mano: se reconocen por su descripción de accesibilidad.
    if (t is RenderSemanticsAnnotations) {
      final q = t.properties;
      if (q.enabled != false && (q.button == true || q.textField == true || q.link == true || q.toggled != null)) {
        return true;
      }
    }
    if (t is RenderMouseRegion && t.cursor != MouseCursor.defer && t.cursor != SystemMouseCursors.basic) return true;
  }
  return false;
}

/// Mover la ventana arrastrando, pero no desde un botón: un clic con un pequeño temblor del ratón se tomaba por
/// arrastre y el botón no se pulsaba (portable n276).
class _PanFueraDeBotones extends PanGestureRecognizer {
  _PanFueraDeBotones(this.ventana, {super.supportedDevices});
  final GlobalKey ventana;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      super.isPointerAllowed(event) && !hayBotonDebajo(ventana, event.position);
}
