// TotalTeca 2026 – «Añadir disco, película, libro o juego…» en el menú del catálogo y de cada grupo (pedido por el
// usuario el 26/12/2026: antes solo salía «Añadir disco desde MusicBrainz…»). Una sola opción, para que el menú no
// crezca, que pregunta qué se añade y abre su búsqueda; al añadir, la ventana trae elegidos ese catálogo y ese grupo.
import 'package:material_ui/material_ui.dart';

import '../estado.dart';
import '../idioma/idioma.dart';
import 'anadir_objeto.dart' show destinoPedido;
import 'dialogo_movible.dart';
import 'disco_musicbrainz.dart' show anadirDiscoMusicBrainz;
import 'emoji.dart';
import 'iconos.dart';
import 'juego.dart' show buscarJuego;
import 'libro.dart' show buscarLibro;
import 'pelicula_tmdb.dart' show buscarPeliculaTmdb;

enum TipoArticulo { disco, pelicula, libro, juego }

/// Pregunta qué se añade (en [grupo], o sin grupo propuesto si es null) y abre su búsqueda.
Future<void> anadirArticulo(BuildContext context, EstadoApp e, {int? grupo}) async {
  final c = e.catalogo;
  if (c == null) return;
  final tipo = await mostrarDialogo<TipoArticulo>(
    context: context,
    encajar: true,
    builder: (d) {
      Widget opcion(TipoArticulo t, int soporte, String titulo, String texto) => ListTile(
        key: ValueKey('articulo-${t.name}'),
        leading: Icono(iconoSoporte(soporte), color: colorSoporte(d, soporte)),
        title: Text(titulo),
        subtitle: Text(texto),
        onTap: () => Navigator.pop(d, t),
      );
      return AlertDialog(
        scrollable: true,
        title: Text(tr('¿Qué quieres añadir?')),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              opcion(
                TipoArticulo.disco,
                5,
                tr('Disco de música'),
                tr('CD o vinilo, con sus datos y canciones de MusicBrainz'),
              ),
              opcion(
                TipoArticulo.pelicula,
                soportePelicula,
                tr('Película'),
                tr('DVD, Blu-ray, 4K o VHS, con sus datos de TMDb'),
              ),
              opcion(
                TipoArticulo.libro,
                soporteLibro,
                tr('Libro o revista en papel'),
                tr('Por su ISBN o ISSN, o por título y autor'),
              ),
              opcion(TipoArticulo.juego, soporteJuego, tr('Juego'), tr('Cartucho, disco o caja, por título y consola')),
              const SizedBox(height: 4),
              Text(
                tr('En cada búsqueda también puedes usar fotos (código de barras, portada…).'),
                style: Theme.of(d).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('Cancelar')))],
      );
    },
  );
  if (tipo == null || !context.mounted) return;
  if (tipo == TipoArticulo.disco) {
    await anadirDiscoMusicBrainz(context, e, catalogo: c, grupo: grupo);
    return;
  }
  destinoPedido = (c: c, grupo: grupo);
  try {
    switch (tipo) {
      case TipoArticulo.pelicula:
        await buscarPeliculaTmdb(context, e);
      case TipoArticulo.libro:
        await buscarLibro(context, e);
      case TipoArticulo.juego:
        await buscarJuego(context, e);
      case TipoArticulo.disco:
        break;
    }
  } finally {
    destinoPedido = null;
  }
}
