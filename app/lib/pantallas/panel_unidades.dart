// TotalTeca 2026 – panel «Unidades conectadas» (debajo del árbol y en Inicio): lo que hay
// conectado ahora, si ya está en el catálogo, y los botones Añadir, Actualizar y Expulsar.
import 'package:material_ui/material_ui.dart';

import '../estado.dart';
import '../nucleo/modelos.dart';
import '../util/conectadas.dart';
import '../util/formato.dart';
import 'acciones.dart';
import 'iconos.dart';

class PanelUnidades extends StatelessWidget {
  const PanelUnidades({super.key, required this.estado, this.altoMaximo = 220});
  final EstadoApp estado;
  final double altoMaximo;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([estado, estado.conectadas]),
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
    final ya = v == null || v.serie.isEmpty || !hay
        ? const <Unidad>[]
        : [
            for (final x in estado.unidades)
              if (x.serie == v.serie) x,
          ];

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
          : 'En el catálogo: «${ya.first.nombre}»${ya.length > 1 ? ' y ${ya.length - 1} más' : ''}';
      detalle = [tipo, if (u.enLaNube) 'En la nube', if (estadoCatalogo.isNotEmpty) estadoCatalogo].join(' · ');
    }

    final icono = u.sinDisco || u.enBlanco ? Icons.album_outlined : iconoSoporte(soporte);
    final color = u.sinDisco ? cs.outline : colorSoporte(context, soporte) ?? cs.primary;
    final quitar = !u.esLector && (soporte == 3 || soporte == 4);

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 2, 4, 2),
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
          if (u.legible && hay && ya.isEmpty)
            IconButton(
              tooltip: 'Añadir al catálogo',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.add_to_drive_outlined, size: 20),
              onPressed: libre ? () => anadirUnidad(context, estado, u.raiz) : null,
            ),
          if (u.legible && ya.isNotEmpty)
            IconButton(
              tooltip: 'Actualizar «${ya.first.nombre}»',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.sync, size: 20),
              onPressed: libre
                  ? () {
                      estado.verCatalogo();
                      estado.irA(ya.first.id, null);
                      actualizarUnidad(context, estado, unidad: ya.first);
                    }
                  : null,
            ),
          if (u.legible && ya.isNotEmpty)
            IconButton(
              tooltip: 'Ver en el catálogo',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.visibility_outlined, size: 20),
              onPressed: () {
                estado.verCatalogo();
                estado.desplegarHasta(estado.rutaUnidad(ya.first.id));
                estado.irA(ya.first.id, null);
              },
            ),
          if (!u.enLaNube)
            IconButton(
              tooltip: quitar ? 'Quitar con seguridad' : 'Expulsar',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.eject_outlined, size: 20),
              onPressed: () => expulsarUnidad(context, estado, u.raiz),
            ),
        ],
      ),
    );
  }
}
