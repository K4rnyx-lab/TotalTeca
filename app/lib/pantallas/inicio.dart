// TotalTeca 2026 – pantalla de inicio (con o sin catálogo abierto).
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../estado.dart';
import '../nucleo/catalogo.dart';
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
    final abierto = estado.catalogo;
    Widget grande(IconData i, String titulo, String texto, VoidCallback? f) => SizedBox(
      width: 230,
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
      builder: (context, ventana) => SingleChildScrollView(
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
                const LogoTotalTeca(tamano: 64),
                const SizedBox(height: 8),
                Text('TotalTeca 2026', style: t.headlineSmall),
                Text('Catalogador Y Gestor Multimedia', style: t.titleSmall),
                const SizedBox(height: 16),
                // Una tarjeta por cada catálogo ses.catalogo!.
                for (final ses in estado.sesiones) ...[
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 714),
                    child: Card(
                      color: Theme.of(context).colorScheme.secondaryContainer,
                      child: ListTile(
                        dense: true,
                        visualDensity: VisualDensity.compact,
                        selected: identical(ses, estado.sesion) && estado.sesiones.length > 1,
                        leading: const Icono(Icons.library_books_outlined, size: 26),
                        title: Text('Continuar con «${ses.catalogo!.nombre}»', style: t.titleMedium),
                        subtitle: Text(
                          '${ses.catalogo!.cambiosSinGuardar ? 'Cambios sin guardar · ' : ''}${ses.catalogo!.ruta}',
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () => _continuar(ses),
                        trailing: Wrap(
                          spacing: 4,
                          children: [
                            FilledButton.icon(
                              icon: const Icono(Icons.arrow_forward),
                              onPressed: () => _continuar(ses),
                              label: const Text('Continuar'),
                            ),
                            OutlinedButton(
                              onPressed: estado.tarea != null
                                  ? null
                                  : () {
                                      estado.activar(ses);
                                      cerrarCatalogo(context, estado);
                                    },
                              child: const Text('Cerrar catálogo'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
                if (estado.sesiones.isNotEmpty) const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  alignment: WrapAlignment.center,
                  children: [
                    grande(
                      Icons.note_add_outlined,
                      'Nuevo catálogo',
                      'Empieza un catálogo vacío y añade tus unidades.',
                      nuevo,
                    ),
                    grande(
                      Icons.folder_open_outlined,
                      'Abrir catálogo',
                      'Abre un catálogo de TotalTeca (.tteca).',
                      abrir,
                    ),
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
                  ],
                ),
                const SizedBox(height: 16),
                // Recientes y unidades conectadas: uno al lado del otro si cabe (así se ve todo sin
                // desplazar); si no, uno debajo del otro.
                LayoutBuilder(
                  builder: (context, caja) {
                    final hayColecciones = estado.ajustes.coleccionesRecientes.isNotEmpty;
                    final recientesW = recientes.isEmpty && !hayColecciones
                        ? null
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (recientes.isNotEmpty) _recientes(context, abierto),
                              if (recientes.isNotEmpty && hayColecciones) const SizedBox(height: 12),
                              if (hayColecciones) _colecciones(context),
                            ],
                          );
                    final panel = Card(
                      clipBehavior: Clip.antiAlias,
                      child: PanelUnidades(estado: estado, altoMaximo: 300),
                    );
                    if (caja.maxWidth >= 1100 && recientesW != null) {
                      return ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1300),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: recientesW),
                            const SizedBox(width: 16),
                            Expanded(child: panel),
                          ],
                        ),
                      );
                    }
                    return ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 714),
                      child: Column(children: [?recientesW, if (recientesW != null) const SizedBox(height: 16), panel]),
                    );
                  },
                ),
                const SizedBox(height: 12),
                Text('Creado por KnX, junto con Claude (Anthropic).', style: t.bodySmall),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _continuar(SesionCatalogo s) {
    estado.activar(s);
    estado.verCatalogo();
  }

  /// «Colecciones recientes»: cada una abre de una vez todos sus catálogos.
  Widget _colecciones(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Colecciones recientes', style: t.titleSmall),
        const SizedBox(height: 6),
        Card(
          child: Column(
            children: [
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
            ],
          ),
        ),
      ],
    );
  }

  Widget _recientes(BuildContext context, Catalogo? abierto) {
    final t = Theme.of(context).textTheme;
    final recientes = estado.ajustes.recientes;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            const SizedBox(width: 48),
            Expanded(
              child: Center(child: Text('Catálogos recientes', style: t.titleSmall)),
            ),
            MenuAnchor(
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
            ),
          ],
        ),
        const SizedBox(height: 6),
        Card(
          child: Column(
            children: [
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
            ],
          ),
        ),
      ],
    );
  }
}
