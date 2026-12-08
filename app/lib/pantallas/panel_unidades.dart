// TotalTeca 2026 – panel «Unidades conectadas» (debajo del árbol y en Inicio): lo que hay
// conectado ahora, si ya está en el catálogo, y los botones Añadir, Actualizar y Expulsar.
import 'package:material_ui/material_ui.dart';

import '../estado.dart';
import '../nucleo/modelos.dart';
import '../util/conectadas.dart';
import '../util/ayuda_raton.dart';
import '../util/formato.dart';
import 'acciones.dart';
import 'iconos.dart';

/// Unidad elegida en el panel (con un clic o con el botón derecho), para que se vea cuál es.
final _elegida = ValueNotifier<String?>(null);

class PanelUnidades extends StatelessWidget {
  const PanelUnidades({super.key, required this.estado, this.altoMaximo = 220});
  final EstadoApp estado;
  final double altoMaximo;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([estado, estado.conectadas, _elegida]),
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        final lista = estado.conectadas.lista;
        final abierto = estado.ajustes.panelUnidades;
        return Material(
          color: cs.surfaceContainerLow,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                onTap: () => estado.cambiarPanelUnidades(!abierto),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                  child: Row(
                    children: [
                      Icon(abierto ? Icons.expand_more : Icons.chevron_right, size: 18),
                      const SizedBox(width: 4),
                      Icon(Icons.usb_outlined, size: 18, color: cs.primary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Unidades conectadas (${lista.length})',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Volver a mirar',
                        visualDensity: VisualDensity.compact,
                        iconSize: 18,
                        icon: const Icon(Icons.refresh),
                        onPressed: estado.conectadas.refrescar,
                      ),
                    ],
                  ),
                ),
              ),
              if (abierto)
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: altoMaximo),
                  child: lista.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.fromLTRB(16, 4, 16, 10),
                          child: Text('No hay ninguna unidad conectada.'),
                        )
                      : ListView(
                          shrinkWrap: true,
                          padding: const EdgeInsets.only(bottom: 6),
                          children: [for (final u in lista) _fila(context, u)],
                        ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _fila(BuildContext context, UnidadConectada u) {
    final cs = Theme.of(context).colorScheme;
    final v = u.volumen, l = u.lector;
    final soporte = v?.tipoSoporte ?? (l != null ? 1 : 0);
    final libre = estado.tarea == null;
    final hay = estado.catalogo != null;
    final ya = v == null || !hay ? const <({SesionCatalogo s, Unidad u})>[] : estado.unidadesConSerie(v.serie);

    final String nombre;
    final String detalle;
    if (u.sinDisco) {
      nombre = 'Lector de CD/DVD';
      detalle = 'Sin disco';
    } else if (u.enBlanco) {
      nombre = 'Disco en blanco';
      detalle = [
        if (l!.tipoDisco.isNotEmpty) l.tipoDisco,
        if (l.capacidadEnBlanco > 0) 'unos ${tamanoLegible(l.capacidadEnBlanco)}',
      ].join(' · ');
    } else {
      nombre = v == null || v.etiqueta.isEmpty || v.etiqueta == '/' ? 'Sin etiqueta' : v.etiqueta;
      final tipo = l != null && l.pistasAudio > 0 && !l.conDatos
          ? 'Audio CD · ${cuenta(l.pistasAudio, 'pista', 'pistas')} · ${duracionLegible(l.duracionAudio)}'
          : [
              nombreSoporte(soporte),
              if (l != null && l.tipoDisco.isNotEmpty) l.tipoDisco,
              if (v != null && v.capacidad > 0) tamanoLegible(v.capacidad),
            ].join(' · ');
      final estadoCatalogo = !hay
          ? ''
          : ya.isEmpty
          ? 'No está en el catálogo'
          : 'En el catálogo: ${estado.nombreConCatalogo(ya.first)}${ya.length > 1 ? ' y ${ya.length - 1} más' : ''}';
      detalle = [tipo, if (u.enLaNube) 'En la nube', if (estadoCatalogo.isNotEmpty) estadoCatalogo].join(' · ');
    }

    final icono = u.sinDisco || u.enBlanco ? Icons.album_outlined : iconoSoporte(soporte);
    final color = u.sinDisco ? cs.outline : colorSoporte(context, soporte) ?? cs.primary;
    final quitar = !u.esLector;

    // Lo mismo sirve para los botones de la fila y para su menú del botón derecho.
    final acciones = <(IconData, String, VoidCallback?)>[
      if (u.legible && hay && ya.isEmpty)
        (
          Icons.add_to_drive_outlined,
          'Añadir al catálogo…',
          libre ? () => anadirUnidad(context, estado, u.raiz) : null,
        ),
      if (u.legible && ya.isNotEmpty)
        (
          Icons.sync,
          'Actualizar «${ya.first.u.nombre}»…',
          libre
              ? () {
                  estado.activar(ya.first.s);
                  estado.verCatalogo();
                  estado.irA(ya.first.u.id, null);
                  actualizarUnidad(context, estado, unidad: ya.first.u);
                }
              : null,
        ),
      if (u.legible && ya.isNotEmpty)
        (
          Icons.visibility_outlined,
          'Ver en el catálogo',
          () {
            estado.activar(ya.first.s);
            estado.verCatalogo();
            estado.desplegarHasta(estado.rutaUnidad(ya.first.u.id));
            estado.irA(ya.first.u.id, null);
          },
        ),
      if (u.expulsable)
        (
          Icons.eject_outlined,
          quitar ? 'Quitar con seguridad' : 'Expulsar',
          () => expulsarUnidad(context, estado, u.raiz),
        ),
    ];
    final menu = <(IconData, String, VoidCallback?)>[
      ...acciones,
      if (u.legible && hay && ya.isNotEmpty)
        (
          Icons.add_to_drive_outlined,
          'Añadirla otra vez como unidad nueva…',
          libre ? () => anadirUnidad(context, estado, u.raiz) : null,
        ),
      if (!u.sinDisco && !u.enBlanco)
        (Icons.folder_open_outlined, 'Abrir en el Explorador', () => abrirConElSistema(u.raiz)),
    ];

    Future<void> mostrarMenu(Offset pos) async {
      _elegida.value = u.raiz;
      final caja = Overlay.of(context).context.findRenderObject() as RenderBox;
      final f = await showMenu<VoidCallback>(
        context: context,
        position: RelativeRect.fromRect(pos & const Size(1, 1), Offset.zero & caja.size),
        items: [
          for (final (i, t, f) in menu)
            PopupMenuItem<VoidCallback>(
              value: f,
              enabled: f != null,
              child: Row(children: [Icon(i, size: 20), const SizedBox(width: 12), Text(t)]),
            ),
        ],
      );
      f?.call();
    }

    final ayuda = [
      '${u.letra}  $nombre',
      if (detalle.isNotEmpty) detalle,
      if (v != null && v.sistemaArchivos.isNotEmpty) 'Sistema de archivos: ${v.sistemaArchivos}',
      if (v != null && v.serie.isNotEmpty) 'Número de serie: ${v.serie}',
      if (v != null && v.capacidad > 0) 'Libre: ${tamanoLegible(v.libre)} de ${tamanoLegible(v.capacidad)}',
      if (u.expulsable) (quitar ? 'Se puede quitar con seguridad' : 'Se puede expulsar'),
      'Botón derecho: más opciones',
    ].join('\n');
    return AyudaRaton(
      mensaje: ayuda,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onSecondaryTapDown: (d) => mostrarMenu(d.globalPosition),
        onLongPressStart: (d) => mostrarMenu(d.globalPosition),
        onTapDown: (_) => _elegida.value = u.raiz,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
          decoration: _elegida.value == u.raiz
              ? BoxDecoration(
                  color: cs.secondaryContainer,
                  borderRadius: BorderRadius.circular(6),
                  border: Border(left: BorderSide(color: cs.secondary, width: 4)),
                )
              : null,
          padding: const EdgeInsets.fromLTRB(6, 2, 0, 2),
          child: Row(
            children: [
              Icon(icono, size: 20, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${u.letra}  $nombre', maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(
                      detalle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              for (final (i, t, f) in acciones)
                IconButton(
                  tooltip: t.replaceAll('…', ''),
                  visualDensity: VisualDensity.compact,
                  icon: Icon(i, size: 20),
                  onPressed: f,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
