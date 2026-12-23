// TotalTeca 2026 – casilla de menú que no cierra el menú al marcarla o desmarcarla, para poder
// marcar varias seguidas (menús de columnas). El menú se cierra con Esc o con un clic fuera.
import 'package:material_ui/material_ui.dart';

class CasillaMenu<T> extends PopupMenuEntry<T> {
  const CasillaMenu({
    super.key,
    required this.marcada,
    required this.alCambiar,
    required this.child,
    this.enabled = true,
    this.height = kMinInteractiveDimension,
  });

  /// Estado al abrir el menú.
  final bool marcada;

  /// Se llama con el estado nuevo; devuelve false si el cambio no se admite (la casilla no cambia).
  final bool Function(bool marcada) alCambiar;
  final Widget child;
  final bool enabled;
  @override
  final double height;

  @override
  bool represents(T? value) => false;

  @override
  State<CasillaMenu<T>> createState() => _CasillaMenuState<T>();
}

class _CasillaMenuState<T> extends State<CasillaMenu<T>> {
  late bool _marcada = widget.marcada;

  void _cambiar() {
    if (widget.alCambiar(!_marcada)) setState(() => _marcada = !_marcada);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final estilo = (PopupMenuTheme.of(context).labelTextStyle?.resolve({}) ?? t.textTheme.labelLarge)!;
    return InkWell(
      onTap: widget.enabled ? _cambiar : null,
      child: Container(
        height: widget.height,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: AlignmentDirectional.centerStart,
        child: Row(
          children: [
            SizedBox(
              width: 24,
              child: _marcada ? Icon(Icons.done, size: 20, color: widget.enabled ? null : t.disabledColor) : null,
            ),
            const SizedBox(width: 12),
            Flexible(
              child: DefaultTextStyle(
                style: widget.enabled ? estilo : estilo.copyWith(color: t.disabledColor),
                overflow: TextOverflow.ellipsis,
                child: widget.child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Opción marcable de un menú que NO lo cierra al tocarla (pedido por el usuario el 23/12/2026 para el menú del
/// tema: se cambian varias opciones de una vez y se cierra a mano). [marcada] y [activa] se vuelven a mirar cada vez
/// que [escuchar] avisa, así que en un grupo de opciones excluyentes la marca pasa de una a otra al momento.
class OpcionMenu<T> extends PopupMenuEntry<T> {
  const OpcionMenu({
    super.key,
    required this.escuchar,
    required this.marcada,
    required this.alTocar,
    required this.child,
    this.activa,
  });

  final Listenable escuchar;
  final bool Function() marcada;
  final bool Function()? activa;
  final VoidCallback alTocar;
  final Widget child;

  @override
  double get height => kMinInteractiveDimension;

  @override
  bool represents(T? value) => false;

  @override
  State<OpcionMenu<T>> createState() => _OpcionMenuState<T>();
}

class _OpcionMenuState<T> extends State<OpcionMenu<T>> {
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.escuchar,
    builder: (context, _) {
      final t = Theme.of(context);
      final estilo = (PopupMenuTheme.of(context).labelTextStyle?.resolve({}) ?? t.textTheme.labelLarge)!;
      final activa = widget.activa?.call() ?? true;
      return InkWell(
        onTap: activa ? widget.alTocar : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: kMinInteractiveDimension),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 24,
                  child: widget.marcada() ? Icon(Icons.done, size: 20, color: activa ? null : t.disabledColor) : null,
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: DefaultTextStyle(
                    style: activa ? estilo : estilo.copyWith(color: t.disabledColor),
                    child: widget.child,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
