// TotalTeca 2026 – pantalla de inicio (con o sin catálogo abierto).
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:flutter/rendering.dart';

import '../estado.dart';
import '../util/formato.dart';
import '../util/ayuda_raton.dart';
import 'acciones.dart';
import 'colecciones.dart';
import 'logo.dart';
import 'panel_unidades.dart';
import 'emoji.dart';

class Inicio extends StatelessWidget {
  const Inicio({
    super.key,
    required this.estado,
    required this.nuevo,
    required this.abrir,
    required this.importar,
    required this.abrirReciente,
    this.abrirColeccion,
    this.abrirColeccionReciente,
  });
  final EstadoApp estado;
  final VoidCallback? nuevo, abrir, importar, abrirColeccion;
  final void Function(String ruta)? abrirReciente, abrirColeccionReciente;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final recientes = estado.ajustes.recientes;
    Widget grande(IconData i, String titulo, String texto, VoidCallback? f) => SizedBox(
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: f,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            // Icono al lado del texto: la tarjeta es más baja y cabe todo Inicio sin desplazar.
            child: Row(
              children: [
                Icono(i, size: 30, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(titulo, style: t.titleMedium),
                      const SizedBox(height: 2),
                      Text(texto, style: t.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    // El desplazamiento ocupa toda la ventana (la barra sale en el borde derecho y solo si hace
    // falta) y el contenido va centrado dentro.
    return LayoutBuilder(
      builder: (context, ventana) {
        // Todos los apartados con el mismo ancho (hasta 1300 px), con los bordes en línea.
        final ancho = (ventana.maxWidth - 48).clamp(0.0, 1300.0);
        final alta = ventana.maxHeight >= 850;
        final media = !alta && ventana.maxHeight >= 600;
        final tarjetas = [
          grande(Icons.note_add_outlined, 'Nuevo catálogo', 'Empieza un catálogo vacío y añade tus unidades.', nuevo),
          grande(Icons.folder_open_outlined, 'Abrir catálogo', 'Abre un catálogo de TotalTeca (.tteca).', abrir),
          grande(
            Icons.download_outlined,
            'Importar de CD Bank',
            'Trae tu catálogo .cba con sus grupos, unidades y archivos.',
            importar,
          ),
          grande(
            Icons.collections_bookmark_outlined,
            'Abrir colección',
            'Abre de una vez varios catálogos guardados juntos (.ttcol).',
            abrirColeccion,
          ),
        ];
        // 4 por fila; en ventanas estrechas, 2 (o 1). Las de una fila, todas igual de altas.
        final porFila = ancho >= 860 ? 4 : (ancho >= 420 ? 2 : 1);
        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: (ventana.maxWidth - 48).clamp(0, double.infinity),
              minHeight: (ventana.maxHeight - 48).clamp(0, double.infinity),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Logo y nombre más grandes si la ventana es alta (pantalla completa en un monitor grande).
                  LogoTotalTeca(tamano: alta ? 112 : (media ? 84 : 64)),
                  SizedBox(height: alta ? 12 : 8),
                  Text('TotalTeca 2026', style: alta ? t.displaySmall : (media ? t.headlineMedium : t.headlineSmall)),
                  Text(
                    'Catalogador Y Gestor Multimedia',
                    style: alta ? t.titleLarge : (media ? t.titleMedium : t.titleSmall),
                  ),
                  SizedBox(height: alta ? 28 : (media ? 20 : 16)),
                  SizedBox(
                    width: ancho,
                    child: Column(
                      children: [
                        for (var k = 0; k < tarjetas.length; k += porFila)
                          IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (var m = k; m < k + porFila && m < tarjetas.length; m++) ...[
                                  if (m > k) const SizedBox(width: 8),
                                  Expanded(child: tarjetas[m]),
                                ],
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Recientes y unidades conectadas: uno al lado del otro si cabe (así se ve todo sin
                  // desplazar); si no, uno debajo del otro.
                  LayoutBuilder(
                    builder: (context, caja) {
                      // Las listas son tan altas como quepa en la ventana sin barra general (lo demás de
                      // Inicio ocupa unos 410 px), entre 120 y 280 px.
                      final altoLista = (ventana.maxHeight - 410 - (alta ? 90 : (media ? 30 : 0))).clamp(
                        120.0,
                        altoListaInicio,
                      );
                      final hayColecciones = estado.ajustes.coleccionesRecientes.isNotEmpty;
                      // Sin nada reciente el cuadro sigue en su sitio (vacío, con una explicación) para que
                      // las unidades conectadas no cambien de tamaño ni de posición (pedido por el usuario).
                      final vacio = recientes.isEmpty && !hayColecciones && estado.sesiones.isEmpty;
                      final Widget recientesW = _CuadroRecientes(
                        pestanas: [
                          if (estado.sesiones.isNotEmpty)
                            ('Abiertos (${estado.sesiones.length})', _filasAbiertos(context), null),
                          if (recientes.isNotEmpty || vacio)
                            (
                              'Catálogos recientes',
                              vacio ? [_sinRecientes(context)] : _filasRecientes(context),
                              vacio ? null : _menuRecientes(context),
                            ),
                          if (hayColecciones) ('Colecciones recientes', _filasColecciones(context), null),
                        ],
                        alto: altoLista,
                      );
                      final panel = Card(
                        clipBehavior: Clip.antiAlias,
                        child: PanelUnidades(estado: estado, altoMaximo: altoLista),
                      );
                      if (ancho >= 1000) {
                        return SizedBox(
                          width: ancho,
                          child: FilaMismoAlto(izquierda: recientesW, derecha: panel, separacion: 8),
                        );
                      }
                      return SizedBox(
                        width: ancho,
                        child: Column(children: [recientesW, const SizedBox(height: 16), panel]),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  Text('Creado por KnX, junto con Claude (Anthropic).', style: t.bodySmall),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Filas de la pestaña «Abiertos»: cada catálogo abierto, con Continuar y cerrar.
  List<Widget> _filasAbiertos(BuildContext context) => [
    for (final ses in estado.sesiones)
      ListTile(
        dense: true,
        visualDensity: VisualDensity.compact,
        leading: const Icono(Icons.library_books_outlined, size: 26),
        title: Text(ses.catalogo!.nombre, style: Theme.of(context).textTheme.titleSmall),
        subtitle: Text(
          '${ses.catalogo!.cambiosSinGuardar ? 'Cambios sin guardar · ' : ''}${ses.catalogo!.ruta}',
          overflow: TextOverflow.ellipsis,
        ),
        onTap: () => _continuar(ses),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FilledButton.icon(
              icon: const Icono(Icons.arrow_forward, size: 18),
              onPressed: () => _continuar(ses),
              label: const Text('Continuar'),
            ),
            IconButton(
              tooltip: 'Cerrar catálogo',
              icon: const Icono(Icons.close, size: 18),
              onPressed: estado.tarea != null ? null : () => _cerrar(context, ses),
            ),
          ],
        ),
      ),
  ];

  void _cerrar(BuildContext context, SesionCatalogo ses) {
    estado.activar(ses);
    cerrarCatalogo(context, estado);
  }

  void _continuar(SesionCatalogo s) {
    estado.activar(s);
    estado.verCatalogo();
  }

  /// «Colecciones recientes»: cada una abre de una vez todos sus catálogos.
  List<Widget> _filasColecciones(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return [
      for (final r in estado.ajustes.coleccionesRecientes)
        Builder(
          builder: (context) {
            final existe = File(r).existsSync();
            var n = 0;
            if (existe) {
              try {
                n = leerColeccion(r).length;
              } catch (_) {}
            }
            return AyudaRaton(
              mensaje: r,
              child: ListTile(
                dense: true,
                visualDensity: VisualDensity.compact,
                leading: Icono(
                  existe ? Icons.collections_bookmark_outlined : Icons.link_off,
                  color: existe ? null : cs.error,
                ),
                title: Text(nombreColeccion(r)),
                subtitle: Text(
                  existe
                      ? '$n ${n == 1 ? 'catálogo' : 'catálogos'} · ${p.dirname(r)}'
                      : '${p.dirname(r)} · no se encuentra (¿disco desconectado?)',
                  overflow: TextOverflow.ellipsis,
                  style: existe ? null : TextStyle(color: cs.error),
                ),
                onTap: abrirColeccionReciente == null ? null : () => abrirColeccionReciente!(r),
                trailing: IconButton(
                  tooltip: 'Quitar de la lista (el archivo no se borra)',
                  icon: const Icono(Icons.close, size: 18),
                  onPressed: () async {
                    final ok = await confirmar(
                      context,
                      'Quitar de la lista de colecciones',
                      '¿Quitar «${nombreColeccion(r)}» de la lista?\n\nEl archivo no se borra: puedes volver '
                          'a abrirla con «Abrir colección».',
                      si: 'Quitar',
                    );
                    if (ok) {
                      estado.ajustes.quitarColeccionReciente(r);
                      estado.avisar();
                    }
                  },
                ),
              ),
            );
          },
        ),
    ];
  }

  /// Lo que se ve en «Catálogos recientes» cuando todavía no hay ninguno.
  Widget _sinRecientes(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Icono(Icons.history, size: 28, color: cs.outline),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Aún no hay catálogos recientes. Crea uno con «Nuevo catálogo», abre uno que ya tengas o trae '
              'el tuyo con «Importar de CD Bank»: aquí aparecerán los últimos que uses.',
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }

  /// Menú «⋮» de los catálogos recientes (limpiar la lista).
  Widget _menuRecientes(BuildContext context) {
    final recientes = estado.ajustes.recientes;
    return MenuAnchor(
      menuChildren: [
        MenuItemButton(
          leadingIcon: const Icono(Icons.cleaning_services_outlined),
          onPressed: recientes.any((r) => !File(r).existsSync())
              ? () => quitarRecientesQueFaltan(context, estado)
              : null,
          child: const Text('Quitar los que ya no se encuentran'),
        ),
        MenuItemButton(
          leadingIcon: const Icono(Icons.delete_sweep_outlined),
          onPressed: () => vaciarRecientes(context, estado),
          child: const Text('Vaciar la lista…'),
        ),
      ],
      builder: (context, ctl, _) => IconButton(
        tooltip: 'Limpiar la lista de recientes',
        icon: const Icono(Icons.more_vert),
        onPressed: () => ctl.isOpen ? ctl.close() : ctl.open(),
      ),
    );
  }

  /// Filas de «Catálogos recientes».
  List<Widget> _filasRecientes(BuildContext context) {
    final recientes = estado.ajustes.recientes;
    return [
      for (final r in recientes)
        Builder(
          builder: (context) {
            final existe = File(r).existsSync();
            final cs = Theme.of(context).colorScheme;
            final esElAbierto = estado.sesionDe(r) != null;
            var info = '';
            if (existe) {
              try {
                final st = File(r).statSync();
                info = [
                  r,
                  'Tamaño: ${tamanoLegible(st.size)}',
                  'Guardado: ${fechaLegible(st.modified.millisecondsSinceEpoch ~/ 1000)}',
                ].join('\n');
              } catch (_) {}
            }
            return AyudaRaton(
              mensaje: info.isEmpty ? r : info,
              child: ListTile(
                dense: true,
                visualDensity: VisualDensity.compact,
                leading: Icono(existe ? Icons.history : Icons.link_off, color: existe ? null : cs.error),
                title: Text(esElAbierto ? '${p.basename(r)}  (abierto)' : p.basename(r)),
                subtitle: Text(
                  existe ? p.dirname(r) : '${p.dirname(r)} · no se encuentra (¿disco desconectado?)',
                  overflow: TextOverflow.ellipsis,
                  style: existe ? null : TextStyle(color: cs.error),
                ),
                onTap: esElAbierto
                    ? estado.verCatalogo
                    : abrirReciente == null
                    ? null
                    : () => abrirReciente!(r),
                trailing: IconButton(
                  tooltip: 'Quitar de la lista (el archivo no se borra)',
                  icon: const Icono(Icons.close, size: 18),
                  onPressed: () => quitarReciente(context, estado, r),
                ),
              ),
            );
          },
        ),
    ];
  }
}

/// Catálogos y colecciones recientes en un solo cuadro (con pestañas si hay de varias clases). La
/// lista es bajita si hay pocos y, a partir de unos cinco, se desplaza por dentro: así Inicio no
/// necesita barra general y siempre se ven las tarjetas, los recientes y las unidades conectadas.
class _CuadroRecientes extends StatefulWidget {
  const _CuadroRecientes({required this.pestanas, required this.alto});

  /// Cada pestaña: título, filas y menú «⋮» (si tiene).
  final List<(String, List<Widget>, Widget?)> pestanas;
  final double alto;

  @override
  State<_CuadroRecientes> createState() => _CuadroRecientesState();
}

class _CuadroRecientesState extends State<_CuadroRecientes> {
  /// Pestaña elegida por su nombre (sin «(N)»): no cambia al aparecer o desaparecer «Abiertos».
  String? _elegida;
  final _desplazar = ScrollController();

  @override
  void dispose() {
    _desplazar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final n = widget.pestanas.length;
    String clave(int k) => widget.pestanas[k].$1.split(' (').first;
    final i = [for (var k = 0; k < n; k++) clave(k)].indexOf(_elegida ?? '').clamp(0, n - 1);
    final (_, filas, menu) = widget.pestanas[i];
    Widget pestana(int k) {
      final si = k == i;
      return InkWell(
        onTap: si ? null : () => setState(() => _elegida = clave(k)),
        child: Container(
          height: 40,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: si ? cs.primary : Colors.transparent, width: 3)),
          ),
          child: Text(
            widget.pestanas[k].$1,
            style: t.titleSmall?.copyWith(color: si ? cs.primary : cs.onSurfaceVariant),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Título o pestañas dentro del cuadro, como «Unidades conectadas» (así los dos empiezan a la misma altura).
          Row(
            children: [
              const SizedBox(width: 48),
              if (n > 1)
                for (var k = 0; k < n; k++) Expanded(child: pestana(k))
              else
                Expanded(
                  child: SizedBox(
                    height: 40,
                    child: Center(child: Text(widget.pestanas.first.$1, style: t.titleSmall)),
                  ),
                ),
              menu ?? const SizedBox(width: 48),
            ],
          ),
          const Divider(height: 1),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: widget.alto),
            child: Scrollbar(
              controller: _desplazar,
              thumbVisibility: true,
              child: ListView(controller: _desplazar, shrinkWrap: true, padding: EdgeInsets.zero, children: filas),
            ),
          ),
        ],
      ),
    );
  }
}

/// Alto máximo de las listas de Inicio (unos cinco elementos); con más, se desplazan por dentro.
const altoListaInicio = 280.0;

/// Dos recuadros uno al lado del otro con el mismo alto: el del más alto de los dos.
class FilaMismoAlto extends MultiChildRenderObjectWidget {
  FilaMismoAlto({super.key, required Widget izquierda, required Widget derecha, this.separacion = 8})
    : super(children: [izquierda, derecha]);
  final double separacion;

  @override
  RenderObject createRenderObject(BuildContext context) => RenderFilaMismoAlto(separacion);

  @override
  void updateRenderObject(BuildContext context, RenderFilaMismoAlto renderObject) =>
      renderObject.separacion = separacion;
}

class _DatosFila extends ContainerBoxParentData<RenderBox> {}

class RenderFilaMismoAlto extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _DatosFila>, RenderBoxContainerDefaultsMixin<RenderBox, _DatosFila> {
  RenderFilaMismoAlto(this._separacion);
  double _separacion;
  set separacion(double v) {
    if (v != _separacion) {
      _separacion = v;
      markNeedsLayout();
    }
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _DatosFila) child.parentData = _DatosFila();
  }

  @override
  void performLayout() {
    final ancho = constraints.maxWidth;
    final cada = ((ancho - _separacion) / 2).clamp(0.0, double.infinity);
    // Primero cada uno con su alto natural; luego los dos con el del más alto.
    var alto = 0.0;
    for (var c = firstChild; c != null; c = childAfter(c)) {
      c.layout(BoxConstraints(maxWidth: cada, maxHeight: constraints.maxHeight), parentUsesSize: true);
      if (c.size.height > alto) alto = c.size.height;
    }
    alto = constraints.constrainHeight(alto);
    var x = 0.0;
    for (var c = firstChild; c != null; c = childAfter(c)) {
      // Alto mínimo (no fijo): así, si cambia el contenido de uno, se vuelve a medir la fila entera.
      c.layout(
        BoxConstraints(minWidth: cada, maxWidth: cada, minHeight: alto, maxHeight: constraints.maxHeight),
        parentUsesSize: true,
      );
      (c.parentData! as _DatosFila).offset = Offset(x, 0);
      x += cada + _separacion;
    }
    size = constraints.constrain(Size(ancho, alto));
  }

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
