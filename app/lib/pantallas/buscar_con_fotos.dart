// TotalTeca 2026 – «Buscar con fotos…»: una sola entrada para discos, películas, libros, revistas y juegos. TotalTeca
// reconoce qué es por las fotos (código de barras y texto) y lo busca en su ventana: MusicBrainz (el disco va a la
// sesión rápida), TMDb o las bases de libros. Decidido por el usuario el 24/12/2026.
import 'package:material_ui/material_ui.dart';

import '../estado.dart';
import 'foto_disco.dart';
import 'juego.dart' show buscarJuego;
import 'libro.dart' show buscarLibro;
import 'pelicula_tmdb.dart' show buscarPeliculaTmdb;
import 'rapida.dart' show buscarDiscoMusicBrainzRapido;

/// Abre la ventana de las fotos sin tipo y, con lo leído, la búsqueda que corresponde.
Future<void> buscarConFotos(BuildContext context, EstadoApp e) async {
  final f = await reconocerConFotos(context, medio: null);
  if (f == null || !context.mounted) return;
  await abrirConFoto(context, e, f);
}

/// Busca lo leído en las fotos en la ventana de su tipo.
Future<void> abrirConFoto(BuildContext context, EstadoApp e, ResultadoFotoDisco f) => switch (f.medio) {
  MedioFoto.libro => buscarLibro(context, e, foto: f),
  MedioFoto.pelicula => buscarPeliculaTmdb(context, e, foto: f),
  MedioFoto.disco => buscarDiscoMusicBrainzRapido(context, e, foto: f),
  MedioFoto.juego => buscarJuego(context, e, foto: f),
};
