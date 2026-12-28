// TotalTeca 2026 – cambiar el orden de las columnas, como en el Explorador de Windows (pedido por el usuario el
// 28/12/2026, en todas las listas con columnas): se arrastra el título de una columna con el ratón y se suelta
// delante o detrás de otra; una raya de color dice dónde quedará. Con el dedo (deslizar desplaza la lista), se
// mantiene pulsado el título y, cuando se levanta, se lleva a su sitio; si se suelta sin moverlo, sale el menú de
// columnas ([MoverColumna.alMenu], pedido por el usuario tras la APK 39). El menú de los títulos también tiene
// «Cambiar el orden de las columnas…».
import 'package:material_ui/material_ui.dart';

import '../idioma/idioma.dart';
import '../util/tactil.dart';
import 'dialogo_movible.dart';
import 'emoji.dart';

class _Arrastre {
  const _Arrastre(this.grupo, this.id);
  final Object grupo;
  final String id;
}

/// Lista de [ids] con [movida] puesta delante ([antes]) o detrás de [junto].
List<String> moverEnLista(List<String> ids, String movida, String junto, {required bool antes}) {
  if (movida == junto || !ids.contains(movida) || !ids.contains(junto)) return ids;
  final r = [...ids]..remove(movida);
  final i = r.indexOf(junto);
  r.insert(antes ? i : i + 1, movida);
  return r;
}

/// [defecto] en el orden guardado [guardado]; las que no están en él (columnas nuevas) van al final.
List<String> ordenSegun(List<String> defecto, List<String>? guardado) {
  if (guardado == null || guardado.isEmpty) return defecto;
  return [
    for (final id in guardado.toSet())
      if (defecto.contains(id)) id,
    for (final id in defecto)
      if (!guardado.contains(id)) id,
  ];
}

/// Título de columna que se puede arrastrar para cambiarla de sitio. [grupo] separa unas listas de otras (no se
/// puede soltar el título de una lista en otra).
class MoverColumna extends StatefulWidget {
  const MoverColumna({
    super.key,
    required this.grupo,
    required this.id,
    required this.titulo,
    required this.ancho,
    required this.alMover,
    required this.child,
    this.alMenu,
    this.fija = false,
  });

  /// Columna que no se mueve («Nombre», siempre la primera): el título se queda como está.
  final bool fija;
  final Object grupo;
  final String id, titulo;
  final double ancho;
  final void Function(String movida, String junto, bool antes) alMover;
  final Widget child;

  /// En táctil: menú de columnas, si se mantiene pulsado el título y se suelta sin moverlo.
  final void Function(Offset global)? alMenu;

  /// Lo que hay que mantener pulsado el título en táctil para cogerlo (menos que la pulsación larga de Flutter,
  /// para que el arrastre gane al menú de la cabecera).
  static const esperaTactil = Duration(milliseconds: 300);

  @override
  State<MoverColumna> createState() => _MoverColumnaState();
}

class _MoverColumnaState extends State<MoverColumna> {
  bool? _antes; // null = no se está soltando nada aquí
  Offset? _inicio; // dónde se puso el dedo
  double _lejos = 0; // lo más que se ha alejado de ahí

  void _mirar(Offset global) {
    final caja = context.findRenderObject() as RenderBox?;
    if (caja == null || !caja.attached) return;
    final antes = caja.globalToLocal(global).dx < caja.size.width / 2;
    if (antes != _antes) setState(() => _antes = antes);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final destino = DragTarget<_Arrastre>(
      onWillAcceptWithDetails: (d) => d.data.grupo == widget.grupo && d.data.id != widget.id,
      onMove: (d) {
        _mirar(d.offset);
        // Delante de la columna fija no se puede poner nada: la raya sale siempre detrás.
        if (widget.fija) _antes = false;
      },
      onLeave: (_) => setState(() => _antes = null),
      onAcceptWithDetails: (d) {
        final antes = _antes ?? true;
        setState(() => _antes = null);
        widget.alMover(d.data.id, widget.id, antes);
      },
      builder: (context, candidatas, _) => Stack(
        children: [
          Positioned.fill(child: widget.child),
          if (candidatas.isNotEmpty && _antes != null)
            Positioned(
              top: 2,
              bottom: 2,
              left: _antes! ? 0 : null,
              right: _antes! ? null : 0,
              width: 3,
              child: ColoredBox(color: cs.primary),
            ),
        ],
      ),
    );
    if (widget.fija) return destino;
    final feedback = Material(
      elevation: 4,
      color: cs.secondaryContainer,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        width: widget.ancho.clamp(60, 260).toDouble(),
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.centerLeft,
        child: Text(
          widget.titulo,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontWeight: FontWeight.w600, color: cs.onSecondaryContainer),
        ),
      ),
    );
    final data = _Arrastre(widget.grupo, widget.id);
    final mientras = Opacity(opacity: 0.4, child: widget.child);
    if (esTactil(context)) {
      // Con el dedo, deslizar desplaza la lista: hay que mantener pulsado el título para cogerlo.
      return Listener(
        onPointerDown: (d) {
          _inicio = d.position;
          _lejos = 0;
        },
        onPointerMove: (d) {
          if (_inicio != null) {
            final l = (d.position - _inicio!).distance;
            if (l > _lejos) _lejos = l;
          }
        },
        child: LongPressDraggable<_Arrastre>(
          data: data,
          axis: Axis.horizontal,
          delay: MoverColumna.esperaTactil,
          dragAnchorStrategy: pointerDragAnchorStrategy,
          feedback: feedback,
          childWhenDragging: mientras,
          onDragEnd: (d) {
            final inicio = _inicio;
            if (!d.wasAccepted && _lejos < 18 && inicio != null) widget.alMenu?.call(inicio);
          },
          child: destino,
        ),
      );
    }
    return Draggable<_Arrastre>(
      data: data,
      axis: Axis.horizontal,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: feedback,
      childWhenDragging: mientras,
      child: destino,
    );
  }
}

/// Ventana para cambiar el orden de las columnas subiéndolas o bajándolas (sobre todo para el dedo). Devuelve el
/// orden nuevo, o null si se cancela. Con [inicial], botón «Orden inicial».
Future<List<String>?> ordenarColumnas(
  BuildContext context, {
  required List<(String id, String titulo)> columnas,
  List<String>? inicial,
}) => mostrarDialogo<List<String>>(
  context: context,
  builder: (context) => _OrdenarColumnas(columnas: columnas, inicial: inicial),
);

class _OrdenarColumnas extends StatefulWidget {
  const _OrdenarColumnas({required this.columnas, this.inicial});
  final List<(String, String)> columnas;
  final List<String>? inicial;
  @override
  State<_OrdenarColumnas> createState() => _OrdenarColumnasState();
}

class _OrdenarColumnasState extends State<_OrdenarColumnas> {
  late var _lista = [...widget.columnas];

  /// Las del orden inicial en ese orden; las demás (si las hay), detrás.
  void _ponerInicial() {
    final ini = widget.inicial!;
    int pos(String id) => ini.contains(id) ? ini.indexOf(id) : ini.length;
    setState(() => _lista = [..._lista]..sort((a, b) => pos(a.$1).compareTo(pos(b.$1))));
  }

  void _mover(int i, int d) {
    final j = i + d;
    if (j < 0 || j >= _lista.length) return;
    setState(() {
      final c = _lista.removeAt(i);
      _lista.insert(j, c);
    });
  }

  @override
  Widget build(BuildContext context) {
    final alto = MediaQuery.sizeOf(context).height;
    return AlertDialog(
      title: Text(tr('Orden de las columnas')),
      content: SizedBox(
        width: 380,
        height: (_lista.length * 48.0 + 8).clamp(120.0, alto * 0.6),
        child: ReorderableListView(
          buildDefaultDragHandles: false,
          onReorderItem: (de, a) => setState(() {
            final c = _lista.removeAt(de);
            _lista.insert(a, c);
          }),
          children: [
            for (final (i, (id, titulo)) in _lista.indexed)
              ListTile(
                key: ValueKey(id),
                dense: true,
                leading: ReorderableDragStartListener(index: i, child: const Icono(Icons.drag_indicator)),
                title: Text(titulo, maxLines: 2, overflow: TextOverflow.ellipsis),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      key: ValueKey('subir-$id'),
                      tooltip: tr('Más arriba'),
                      icon: const Icono(Icons.arrow_upward),
                      onPressed: i == 0 ? null : () => _mover(i, -1),
                    ),
                    IconButton(
                      key: ValueKey('bajar-$id'),
                      tooltip: tr('Más abajo'),
                      icon: const Icono(Icons.arrow_downward),
                      onPressed: i == _lista.length - 1 ? null : () => _mover(i, 1),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      actions: [
        if (widget.inicial != null) TextButton(onPressed: _ponerInicial, child: Text(tr('Orden inicial'))),
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancelar'))),
        FilledButton(
          key: const ValueKey('ordenar-columnas-aceptar'),
          onPressed: () => Navigator.pop(context, [for (final c in _lista) c.$1]),
          child: Text(tr('Aceptar')),
        ),
      ],
    );
  }
}
