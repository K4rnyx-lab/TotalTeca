// TotalTeca 2026 – tabla con columnas al estilo de Windows: clic en el título para ordenar (otra vez,
// al revés), arrastrar la separación para cambiar el ancho y doble clic en ella para ajustarlo al
// contenido. Los anchos se guardan en los ajustes con un prefijo propio de cada pantalla.
import '../util/tactil.dart';
import 'package:material_ui/material_ui.dart';

import '../estado.dart';
import '../util/formato.dart';
import '../util/ayuda_raton.dart';
import 'emoji.dart';
import 'borde_columna.dart';
import 'menu_columnas.dart';
import 'mover_columna.dart';
import '../idioma/idioma.dart';

class ColumnaTabla<T> {
  const ColumnaTabla(
    this.id,
    this.titulo, {
    required this.texto,
    this.ancho = 130,
    this.derecha = false,
    this.orden,
    this.celda,
    this.conIcono = false,
  });
  final String id, titulo;
  final double ancho;
  final bool derecha;

  /// Texto de la celda (también se usa para ajustar el ancho y, sin [orden], para ordenar).
  final String Function(T) texto;

  /// Valor por el que se ordena (números, fechas…).
  final Comparable<Object?> Function(T)? orden;

  /// Celda a medida (icono, etiquetas…); si no, el texto.
  final Widget Function(BuildContext, T)? celda;

  /// La celda lleva un icono delante (se suma al ajustar el ancho).
  final bool conIcono;
}

class Tabla<T> extends StatefulWidget {
  const Tabla({
    super.key,
    required this.estado,
    required this.prefijo,
    required this.columnas,
    required this.filas,
    this.elegida,
    this.alPulsar,
    this.alDobleClic,
    this.alBotonDerecho,
    this.ayuda,
    this.colorTexto,
    this.alto = 30,
    this.vacia,
    this.ordenInicial,
    this.alOrdenar,
  });
  final EstadoApp estado;
  final String prefijo;
  final List<ColumnaTabla<T>> columnas;
  final List<T> filas;
  final bool Function(T)? elegida;
  final void Function(T)? alPulsar, alDobleClic;
  final void Function(T, Offset)? alBotonDerecho;
  final String Function(T)? ayuda;
  final Color? Function(BuildContext, T)? colorTexto;
  final double alto;
  final String? vacia;
  final String? ordenInicial;

  /// Avisa del orden nuevo con las filas ya ordenadas (para moverse con el teclado).
  final void Function(List<T>)? alOrdenar;

  @override
  State<Tabla<T>> createState() => _TablaState<T>();
}

class _TablaState<T> extends State<Tabla<T>> {
  late String? _orden = widget.ordenInicial;
  bool _asc = true;
  final _scroll = ScrollController();
  final _lados = ScrollController();

  /// El último clic fue dentro de la tabla. Si no, la fila elegida se ve en gris (como en Windows).
  bool _activa = true;

  Map<String, double> get _anchos => widget.estado.ajustes.anchosColumnas;

  /// Columnas a la vista: la primera siempre; las demás, salvo las quitadas con el botón derecho en los títulos.
  Set<String> get _ocultas => {...?widget.estado.ajustes.columnasOcultas[widget.prefijo]};
  List<ColumnaTabla<T>> get _visibles {
    final o = _ocultas;
    return [
      for (final c in _enOrden)
        if (identical(c, widget.columnas.first) || !o.contains(c.id)) c,
    ];
  }

  /// Todas las columnas en el orden elegido arrastrando los títulos (pedido por el usuario el 28/12/2026).
  List<ColumnaTabla<T>> get _enOrden {
    final porId = {for (final c in widget.columnas) c.id: c};
    final ids = ordenSegun([
      for (final c in widget.columnas) c.id,
    ], widget.estado.ajustes.ordenColumnas[widget.prefijo]);
    // La primera («Nombre») se queda siempre la primera, como en las demás listas (pedido por el usuario, APK 40).
    final primera = widget.columnas.first;
    return [
      primera,
      for (final id in ids)
        if (id != primera.id) porId[id]!,
    ];
  }

  void _guardarOrden(List<String> ids) {
    final a = widget.estado.ajustes;
    setState(() => a.ordenColumnas[widget.prefijo] = ids);
    a.guardar();
  }

  void _mover(String movida, String junto, bool antes) {
    final primera = widget.columnas.first.id;
    if (movida == primera) return;
    _guardarOrden(
      moverEnLista([for (final c in _enOrden) c.id], movida, junto, antes: junto == primera ? false : antes),
    );
  }

  void _guardarOcultas(Set<String> o) {
    final a = widget.estado.ajustes;
    setState(() => o.isEmpty ? a.columnasOcultas.remove(widget.prefijo) : a.columnasOcultas[widget.prefijo] = [...o]);
    a.guardar();
  }

  void _menuColumnas(Offset pos) => menuColumnas(
    context,
    pos,
    columnas: [for (final c in _enOrden) (c.id, c.titulo)],
    ocultas: _ocultas,
    alCambiar: (id, v) => _guardarOcultas(v ? (_ocultas..remove(id)) : (_ocultas..add(id))),
    alAjustarTodas: () {
      for (final c in _visibles) {
        _ajustar(c);
      }
    },
    alAnchosIniciales: () {
      setState(() => _anchos.removeWhere((k, _) => k.startsWith('${widget.prefijo}.')));
      widget.estado.ajustes.guardar();
    },
    alMostrarTodas: () => _guardarOcultas({}),
    alCambiarOrden: () async {
      final r = await ordenarColumnas(
        context,
        columnas: [for (final c in _enOrden.skip(1)) (c.id, c.titulo)],
        inicial: [for (final c in widget.columnas.skip(1)) c.id],
      );
      if (r != null && mounted) _guardarOrden([widget.columnas.first.id, ...r]);
    },
  );
  double _ancho(ColumnaTabla<T> c) => _anchos['${widget.prefijo}.${c.id}'] ?? c.ancho;

  @override
  void didUpdateWidget(Tabla<T> old) {
    super.didUpdateWidget(old);
    // Filas nuevas con un orden elegido: se avisa del orden en que se ven.
    if (!identical(old.filas, widget.filas) && _orden != null && widget.alOrdenar != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.alOrdenar!(ordenadas);
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    _lados.dispose();
    super.dispose();
  }

  List<T> get ordenadas {
    final f = [...widget.filas];
    final c = widget.columnas.where((x) => x.id == _orden).firstOrNull;
    if (c == null) return f;
    // Por texto, en orden natural («2» antes que «10»); las columnas con [orden] propio, por su clave.
    final clave = c.orden;
    f.sort((a, b) {
      final r = clave == null ? compararNombres(c.texto(a), c.texto(b)) : clave(a).compareTo(clave(b));
      return _asc ? r : -r;
    });
    return f;
  }

  void _ordenar(ColumnaTabla<T> c) {
    setState(() {
      if (_orden == c.id) {
        _asc = !_asc;
      } else {
        _orden = c.id;
        _asc = true;
      }
    });
    widget.alOrdenar?.call(ordenadas);
  }

  void _ajustar(ColumnaTabla<T> c) {
    final estilo = DefaultTextStyle.of(context).style;
    final escala = MediaQuery.textScalerOf(context);
    double medir(String t, {FontWeight? peso}) => (TextPainter(
      text: TextSpan(
        text: t,
        style: estilo.copyWith(fontWeight: peso),
      ),
      textDirection: TextDirection.ltr,
      textScaler: escala,
      maxLines: 1,
    )..layout()).width;
    // Lo más largo entre el título (con sitio para la flecha del orden) y lo escrito en las filas.
    final textos = [for (final x in widget.filas) c.texto(x)];
    var w = medir(c.titulo, peso: FontWeight.w600) + 18;
    for (final t in textos) {
      if (t.isEmpty) continue;
      final m = medir(t) + (c.conIcono ? 28 : 0) + (c.celda != null && !c.conIcono ? 16 : 0);
      if (m > w) w = m;
    }
    setState(() => _anchos['${widget.prefijo}.${c.id}'] = (w + 14).clamp(40, 1200).toDouble());
    widget.estado.ajustes.guardar();
  }

  Widget _borde(ColumnaTabla<T> c, {bool conRaya = true}) => BordeColumna(
    conRaya: conRaya,
    ancho: _ancho(c),
    alCambiar: (w) => setState(() => _anchos['${widget.prefijo}.${c.id}'] = w.clamp(40, 1200)),
    alSoltar: widget.estado.ajustes.guardar,
    alAjustar: () => _ajustar(c),
  );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final filas = ordenadas;
    final columnas = _visibles;
    final anchoTotal = columnas.fold<double>(16, (s, c) => s + _ancho(c));
    final tabla = Column(
      children: [
        GestureDetector(
          key: const ValueKey('titulos-tabla'),
          onSecondaryTapDown: (d) => _menuColumnas(d.globalPosition),
          onLongPressStart: esTactil(context) ? (d) => _menuColumnas(d.globalPosition) : null,
          child: Material(
            color: cs.surfaceContainer,
            child: SizedBox(
              height: 30,
              child: Row(
                children: [
                  const SizedBox(width: 8),
                  for (final (i, c) in columnas.indexed)
                    SizedBox(
                      width: _ancho(c),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: MoverColumna(
                              grupo: widget.prefijo,
                              id: c.id,
                              titulo: c.titulo,
                              ancho: _ancho(c),
                              alMover: _mover,
                              alMenu: _menuColumnas,
                              fija: i == 0,
                              child: InkWell(
                                onTap: () => _ordenar(c),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 6),
                                  child: Row(
                                    mainAxisAlignment: c.derecha ? MainAxisAlignment.end : MainAxisAlignment.start,
                                    children: [
                                      Flexible(
                                        child: Text(
                                          c.titulo,
                                          // Una línea con «…», como el Explorador: si no, con la letra grande se partía
                                          // a media palabra («Extensi / ón»).
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontWeight: FontWeight.w600),
                                        ),
                                      ),
                                      if (_orden == c.id)
                                        Icono(_asc ? Icons.arrow_drop_up : Icons.arrow_drop_down, size: 18),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(right: 0, top: 0, bottom: 0, width: BordeColumna.zonaDerecha, child: _borde(c)),
                          // El principio de esta columna también sirve para la raya de la anterior.
                          if (i > 0)
                            Positioned(
                              left: 0,
                              top: 0,
                              bottom: 0,
                              width: BordeColumna.zonaIzquierda,
                              child: _borde(columnas[i - 1], conRaya: false),
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(width: 8),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: filas.isEmpty
              ? const SizedBox() // el mensaje lo pone [_conLados] en la parte que se ve
              // La barra vertical la pone [_conLados], siempre visible (n265): aquí ninguna.
              : ListView.builder(
                  controller: _scroll,
                  itemExtent: widget.alto,
                  itemCount: filas.length,
                  itemBuilder: (context, i) {
                    final x = filas[i];
                    final elegida = widget.elegida?.call(x) ?? false;
                    final color = widget.colorTexto?.call(context, x);
                    Widget fila = Material(
                      color: !elegida
                          ? Colors.transparent
                          : _activa
                          ? cs.secondaryContainer
                          : cs.surfaceContainerHighest,
                      child: InkWell(
                        onTap: widget.alPulsar == null ? null : () => widget.alPulsar!(x),
                        onDoubleTap: widget.alDobleClic == null ? null : () => widget.alDobleClic!(x),
                        onSecondaryTapDown: widget.alBotonDerecho == null
                            ? null
                            : (d) => widget.alBotonDerecho!(x, d.globalPosition),
                        onLongPress: widget.alBotonDerecho == null
                            ? null
                            : pulsacionLarga(context, (d) => widget.alBotonDerecho!(x, d.globalPosition)),
                        child: Row(
                          children: [
                            const SizedBox(width: 8),
                            for (final c in columnas)
                              SizedBox(
                                width: _ancho(c),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 6),
                                  child: c.celda != null
                                      ? c.celda!(context, x)
                                      : Text(
                                          c.texto(x),
                                          maxLines: 1,
                                          softWrap: false,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: c.derecha ? TextAlign.right : TextAlign.left,
                                          style: color == null ? null : TextStyle(color: color),
                                        ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                    final ayuda = widget.ayuda?.call(x);
                    if (ayuda != null && ayuda.isNotEmpty) fila = AyudaRaton(mensaje: ayuda, child: fila);
                    return fila;
                  },
                ),
        ),
      ],
    );
    return TapRegion(
      onTapInside: (_) => _activa ? null : setState(() => _activa = true),
      onTapOutside: (_) => _activa ? setState(() => _activa = false) : null,
      child: _conLados(tabla, anchoTotal, hayFilas: filas.isNotEmpty),
    );
  }

  /// Barra vertical siempre visible (pedido por el usuario en la n265: la rueda no basta) y, si las columnas no
  /// caben, barra a los lados abajo. La vertical va fuera de lo que se desplaza a los lados, así sigue a la vista
  /// a la derecha aunque la tabla sea más ancha que la ventana.
  Widget _conLados(Widget tabla, double anchoTotal, {required bool hayFilas}) {
    return LayoutBuilder(
      builder: (context, caja) {
        final sinBarras = ScrollConfiguration.of(context).copyWith(scrollbars: false);
        Widget dentro = ScrollConfiguration(behavior: sinBarras, child: tabla);
        if (anchoTotal > caja.maxWidth + 0.5) {
          dentro = Scrollbar(
            controller: _lados,
            thumbVisibility: true,
            notificationPredicate: (n) => n.depth == 0 && n.metrics.axis == Axis.horizontal,
            child: ScrollConfiguration(
              behavior: sinBarras,
              child: SingleChildScrollView(
                controller: _lados,
                scrollDirection: Axis.horizontal,
                child: SizedBox(width: anchoTotal, child: tabla),
              ),
            ),
          );
        }
        // Sin filas, el mensaje va centrado en lo que se ve y no en todo el ancho de las columnas: en el móvil
        // quedaba fuera de la pantalla («Todo está ya igual.» al importar préstamos; A55, APK 14).
        if (!hayFilas) {
          return Stack(
            children: [
              Positioned.fill(child: dentro),
              Positioned.fill(
                top: 30,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(widget.vacia ?? tr('No hay nada.'), textAlign: TextAlign.center),
                  ),
                ),
              ),
            ],
          );
        }
        return Scrollbar(
          controller: _scroll,
          thumbVisibility: true,
          notificationPredicate: (n) => n.metrics.axis == Axis.vertical,
          child: dentro,
        );
      },
    );
  }
}
