// TotalTeca 2026 – botón derecho en una carpeta con archivos de audio → «Buscar el disco en MusicBrainz…»
// (pedido por el usuario el 16/12/2026): la búsqueda sale del nombre de la carpeta («Artista - Álbum - Año»),
// se elige la edición y se ponen lado a lado sus pistas y los archivos de la carpeta. Solo consulta: no cambia
// ni los archivos ni el catálogo (escribir las etiquetas será del módulo de Etiquetado de la Multimedia Suite).
import 'libro.dart' show esExtensionLibro;
import '../util/juegos.dart' show esExtensionJuego;
import 'package:totalteca/pantallas/dialogo_movible.dart';
import 'package:material_ui/material_ui.dart';

import '../estado.dart';
import '../nucleo/catalogo.dart';
import '../nucleo/modelos.dart';
import '../util/ayuda_raton.dart';
import '../util/carpeta_mb.dart';
import '../util/formato.dart';
import '../util/musicbrainz.dart';
import '../util/tabla_informe.dart';
import 'caratula.dart' show caratulaPngTemporal;
import 'disco_musicbrainz.dart';
import 'emoji.dart';
import 'exportar_disco.dart';
import 'texto_separado.dart';
import '../idioma/idioma.dart';

/// Hasta cuántas carpetas se miran para saber si hay audio o vídeo (para el menú, que tiene que salir al momento).
const _limiteCarpetas = 200;

/// ¿Hay en [carpeta] (o en sus subcarpetas) archivos que cumplan [es]? Mira como mucho [_limiteCarpetas] carpetas.
bool _hayArchivos(Catalogo c, Entrada carpeta, bool Function(String ext) es) {
  final pendientes = [carpeta];
  var vistas = 0;
  while (pendientes.isNotEmpty && vistas < _limiteCarpetas) {
    final x = pendientes.removeAt(0);
    vistas++;
    for (final h in c.contenido(x.unidad, x.id)) {
      if (h.esCarpeta) {
        pendientes.add(h);
      } else if (es(h.extension)) {
        return true;
      }
    }
  }
  return false;
}

bool carpetaConAudio(Catalogo c, Entrada carpeta) => _hayArchivos(c, carpeta, esExtensionAudio);
bool carpetaConVideo(Catalogo c, Entrada carpeta) => _hayArchivos(c, carpeta, esExtensionVideo);
bool carpetaConLibros(Catalogo c, Entrada carpeta) => _hayArchivos(c, carpeta, esExtensionLibro);
bool carpetaConJuegos(Catalogo c, Entrada carpeta) => _hayArchivos(c, carpeta, esExtensionJuego);

/// Los archivos de audio de [carpeta] y de sus subcarpetas (con la ruta de la subcarpeta).
List<ArchivoAudio> archivosAudioDe(Catalogo c, Entrada carpeta) {
  final out = <ArchivoAudio>[];
  void recorrer(Entrada x, String sub, int nivel) {
    for (final h in c.contenido(x.unidad, x.id)) {
      if (h.esCarpeta) {
        if (nivel < 6) recorrer(h, sub.isEmpty ? h.nombre : '$sub/${h.nombre}', nivel + 1);
      } else if (esExtensionAudio(h.extension)) {
        out.add(ArchivoAudio(nombre: h.nombre, subcarpeta: sub, ms: h.duracion, titulo: h.multimedia.titulo));
      }
    }
  }

  recorrer(carpeta, '', 0);
  return out;
}

/// La carpeta [carpeta] con lo que hace falta para buscar su disco. Si es la de un solo disco de un álbum
/// guardado con una carpeta por disco («Álbum CD2» o «CD 2» dentro de «Artista - Álbum - Año»), el artista y
/// el álbum salen de la carpeta de fuera, y se marca solo ese disco.
CarpetaMB carpetaParaBuscar(Catalogo c, Entrada carpeta, List<ArchivoAudio> archivos) {
  final disco = numeroDiscoDeCarpeta(carpeta.nombre);
  var busqueda = carpeta.nombre;
  if (disco != null && carpeta.padre != null && datosDeNombreCarpeta(carpeta.nombre).artista.isEmpty) {
    try {
      final padre = c.entrada(carpeta.padre!);
      if (padre.esCarpeta && datosDeNombreCarpeta(padre.nombre).album.isNotEmpty) busqueda = padre.nombre;
    } catch (_) {}
  }
  return CarpetaMB(nombre: carpeta.nombre, archivos: archivos, busqueda: busqueda, disco: disco);
}

/// Botón derecho en una carpeta → «Buscar el disco en MusicBrainz…».
Future<void> buscarDiscoDeCarpeta(BuildContext context, EstadoApp estado, Entrada carpeta) async {
  final c = estado.catalogo;
  if (c == null) return;
  final archivos = archivosAudioDe(c, carpeta);
  await mostrarDialogo<void>(
    context: context,
    builder: (_) =>
        DialogoDiscoMusicBrainz(catalogo: c, estado: estado, carpeta: carpetaParaBuscar(c, carpeta, archivos)),
  );
}

String _signo(Coincidencia c) => switch (c) {
  Coincidencia.coincide => '✔',
  Coincidencia.distinto => '⚠',
  Coincidencia.falta => '✖',
  Coincidencia.sobra => '＋',
};

String _palabra(Coincidencia c) => switch (c) {
  Coincidencia.coincide => tr('Coincide'),
  Coincidencia.distinto => tr('Distinto'),
  Coincidencia.falta => tr('Falta'),
  Coincidencia.sobra => tr('De más'),
};

String _numero(FilaComparacion f, bool varios) {
  final p = f.pista;
  if (p == null) return '';
  final n = p.numero.toString().padLeft(2, '0');
  return varios && f.disco != null ? '${f.disco!.disco}-$n' : n;
}

/// La comparación como tabla de informe.
TablaInforme tablaComparacion(
  CarpetaMB carpeta,
  List<DiscoMB> discos,
  List<FilaComparacion> filas, {
  ({String ruta, int ancho, int alto})? caratula,
}) {
  final hoy = DateTime.now();
  final varios = discos.length > 1;
  final t = TablaInforme(
    titulo: tr('Comparación de «{nombre}» con «{nombre2}»', {'nombre': carpeta.nombre, 'nombre2': discos.first.nombre}),
    subtitulo: tr('Datos de MusicBrainz · generado el {fecha} por TotalTeca 2026', {'fecha': fechaDia(hoy)}),
    encabezados: [
      tr('Resultado'),
      'Nº',
      tr('Pista en MusicBrainz'),
      tr('Duración'),
      tr('Archivo'),
      tr('Duración'),
      tr('Diferencia'),
    ],
    derecha: const [3, 5],
  );
  t.filas.add(
    FilaInforme([tr('Resumen'), resumenComparacion(filas), '', '', '', '', ''], negrita: true, imagen: caratula),
  );
  for (final f in filas) {
    t.fila([
      '${_signo(f.estado)} ${_palabra(f.estado)}',
      _numero(f, varios),
      f.pista?.titulo ?? '',
      (f.pista?.ms ?? 0) > 0 ? duracionLegible(f.pista!.ms) : '',
      f.archivo?.ruta ?? '',
      (f.archivo?.ms ?? 0) > 0 ? duracionLegible(f.archivo!.ms) : '',
      f.aviso,
    ]);
  }
  if (!carpeta.archivos.any((a) => a.ms > 0)) t.notas.add(avisoSinDuraciones);
  if (discos.first.idEdicion.isNotEmpty) {
    t.notas.add(
      tr('Edición en MusicBrainz: {url}', {'url': 'https://musicbrainz.org/release/${discos.first.idEdicion}'}),
    );
  }
  return t;
}

String get avisoSinDuraciones => tr(
  'Las duraciones de los archivos no se leyeron al añadir la unidad: se compara solo por número y nombre. '
  'Para tenerlas, actualiza la unidad con «Archivos de audio y vídeo» en «Duración y calidad» o «También '
  'etiquetas».',
);

/// Ventana con la comparación de las pistas de [discos] con los archivos de [carpeta].
Future<void> mostrarComparacionCarpeta(
  BuildContext context,
  EstadoApp? estado,
  CarpetaMB carpeta,
  List<DiscoMB> discos, {
  String caratula = '',
}) => mostrarDialogo<void>(
  context: context,
  builder: (_) => _DialogoComparacion(estado: estado, carpeta: carpeta, discos: discos),
);

class _DialogoComparacion extends StatelessWidget {
  const _DialogoComparacion({required this.estado, required this.carpeta, required this.discos});
  final EstadoApp? estado;
  final CarpetaMB carpeta;
  final List<DiscoMB> discos;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final tam = MediaQuery.sizeOf(context);
    final filas = compararConArchivos(discos, carpeta.archivos);
    final varios = discos.length > 1;
    final sinDuraciones = !carpeta.archivos.any((a) => a.ms > 0);
    Color? color(Coincidencia c) => switch (c) {
      Coincidencia.coincide => Colors.green.shade700,
      Coincidencia.distinto => Colors.orange.shade800,
      Coincidencia.falta => cs.error,
      Coincidencia.sobra => cs.primary,
    };
    const negrita = TextStyle(fontWeight: FontWeight.w600);
    Widget celda(String texto, double? ancho, {bool derecha = false, TextStyle? estilo, bool titulo = false}) {
      final w = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text(
          texto,
          style: estilo,
          textAlign: derecha ? TextAlign.right : TextAlign.left,
          // Los títulos, siempre en una línea (antes «Duración» se partía en «Duració / n»).
          maxLines: titulo ? 1 : null,
          softWrap: !titulo,
        ),
      );
      return ancho == null ? Expanded(child: w) : SizedBox(width: ancho, child: w);
    }

    // Columnas de ancho fijo: lo justo para lo más largo entre su título y lo escrito en ellas.
    final base = DefaultTextStyle.of(context).style;
    final escala = MediaQuery.textScalerOf(context);
    double medir(Iterable<String> textos, String titulo) {
      var w = 0.0;
      for (final (t, estilo) in [(titulo, base.merge(negrita)), for (final x in textos) (x, base)]) {
        final tp = TextPainter(
          text: TextSpan(text: t, style: estilo),
          textDirection: TextDirection.ltr,
          textScaler: escala,
          maxLines: 1,
        )..layout();
        if (tp.width > w) w = tp.width;
        tp.dispose();
      }
      return w.ceilToDouble() + 10;
    }

    final anchoNumero = medir(filas.map((f) => _numero(f, varios)), 'Nº');
    final anchoDuracionPista = medir(
      filas.map((f) => (f.pista?.ms ?? 0) > 0 ? duracionLegible(f.pista!.ms) : ''),
      tr('Duración'),
    );
    final anchoDuracionArchivo = medir(
      filas.map((f) => (f.archivo?.ms ?? 0) > 0 ? duracionLegible(f.archivo!.ms) : ''),
      tr('Duración'),
    );
    final anchoDiferencia = medir(filas.map((f) => f.aviso), tr('Diferencia'));

    final cabecera = Row(
      children: [
        celda('', 26),
        celda('Nº', anchoNumero, estilo: negrita, titulo: true),
        celda(tr('Pista en MusicBrainz'), null, estilo: negrita, titulo: true),
        celda(tr('Duración'), anchoDuracionPista, derecha: true, estilo: negrita, titulo: true),
        celda(tr('Archivo'), null, estilo: negrita, titulo: true),
        celda(tr('Duración'), anchoDuracionArchivo, derecha: true, estilo: negrita, titulo: true),
        celda(tr('Diferencia'), anchoDiferencia, estilo: negrita, titulo: true),
      ],
    );
    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: SizedBox(
        width: (tam.width - 40).clamp(0, 1100).toDouble(),
        height: (tam.height - 40).clamp(0, 760).toDouble(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icono(Icons.compare_arrows),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      tr('Comparar «{nombre}» con la carpeta', {'nombre': discos.first.nombre}),
                      style: t.titleLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(tr('Carpeta: {nombre}', {'nombre': carpeta.nombre}), maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 4),
              Text(resumenComparacion(filas), style: t.titleSmall),
              if (sinDuraciones) Text(avisoSinDuraciones, style: t.bodySmall?.copyWith(color: cs.error)),
              Text(
                tr(
                  '✔ coincide (nombre parecido y, si se sabe, duración con menos de 3 s de diferencia) · ⚠ algo distinto · '
                  '✖ falta el archivo de esa pista · ＋ archivo que no está en el disco',
                ),
                style: t.bodySmall,
              ),
              const SizedBox(height: 8),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, caja) {
                    final ancho = caja.maxWidth < 760 ? 760.0 : caja.maxWidth;
                    final tabla = SizedBox(
                      width: ancho,
                      child: Column(
                        children: [
                          cabecera,
                          const Divider(height: 6),
                          Expanded(
                            child: SelectionArea(
                              child: TextoSeparado(
                                child: Scrollbar(
                                  child: ListaSeparada(
                                    primary: true,
                                    padding: const EdgeInsets.only(right: 16),
                                    children: [
                                      for (final f in filas)
                                        Padding(
                                          padding: const EdgeInsets.symmetric(vertical: 3),
                                          child: Row(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              AyudaRaton(
                                                mensaje: _palabra(f.estado),
                                                child: celda(
                                                  _signo(f.estado),
                                                  26,
                                                  estilo: TextStyle(
                                                    color: color(f.estado),
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                              celda(_numero(f, varios), anchoNumero),
                                              celda(f.pista?.titulo ?? '—', null),
                                              celda(
                                                (f.pista?.ms ?? 0) > 0 ? duracionLegible(f.pista!.ms) : '',
                                                anchoDuracionPista,
                                                derecha: true,
                                              ),
                                              celda(f.archivo?.ruta ?? '—', null),
                                              celda(
                                                (f.archivo?.ms ?? 0) > 0 ? duracionLegible(f.archivo!.ms) : '',
                                                anchoDuracionArchivo,
                                                derecha: true,
                                              ),
                                              celda(
                                                f.aviso,
                                                anchoDiferencia,
                                                estilo: TextStyle(color: color(f.estado)),
                                              ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                    if (ancho <= caja.maxWidth) return tabla;
                    return Scrollbar(
                      child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: tabla),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Text(tr('Solo es una consulta: no se cambia nada, ni los archivos ni el catálogo.'), style: t.bodySmall),
              const SizedBox(height: 6),
              OverflowBar(
                alignment: MainAxisAlignment.end,
                overflowAlignment: OverflowBarAlignment.end,
                spacing: 8,
                children: [
                  if (estado != null)
                    AyudaRaton(
                      mensaje: tr('Exportar la comparación (Word, Excel, texto…) o copiarla toda'),
                      child: BotonExportarTabla(
                        estado: estado!,
                        titulo: tr('Exportar la comparación'),
                        nombreArchivo: tr('Comparación - {nombre}', {'nombre': carpeta.nombre}),
                        tabla: (im) => tablaComparacion(carpeta, discos, filas, caratula: im),
                        imagen: discos.first.idEdicion.isEmpty
                            ? null
                            : () => caratulaPngTemporal(discos.first.idEdicion),
                        textoImagen: tr('Con la carátula'),
                      ),
                    ),
                  AyudaRaton(
                    mensaje: tr('Volver a los datos del disco (Esc)'),
                    child: FilledButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cerrar'))),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
