// TotalTeca 2026 – cuadro «Propiedades» (botón derecho o Alt+Intro) del catálogo,
// de un grupo, de una unidad o de una carpeta o archivo.
import 'dart:io';

import 'package:totalteca/pantallas/dialogo_movible.dart';
import 'package:material_ui/material_ui.dart';
import '../util/tactil.dart';
import '../util/unidades_android.dart' show rutaLegible;
import 'package:path/path.dart' as p;

import '../estado.dart';
import '../nucleo/catalogo.dart';
import '../nucleo/modelos.dart';
import '../util/formato.dart';
import '../util/musicbrainz.dart';
import 'anadir_objeto.dart' show imagenDeNotas;
import 'caratula.dart';
import 'exportar_disco.dart';
import 'desplazar_arrastrando.dart';
import 'iconos.dart';
import 'marcas.dart';
import 'prestamos.dart' show textoPrestamo;
import 'texto_separado.dart';
import 'emoji.dart';
import '../idioma/idioma.dart';

/// Qué es cada elemento del árbol, en palabras (también para la cabecera).
String clase(Nodo n, SesionCatalogo e) => switch (n) {
  NodoRaiz() => tr('Catálogo'),
  NodoGrupo() => tr('Grupo'),
  NodoSinGrupo() => tr('Unidades sin grupo'),
  NodoUnidad(:final id) => claseUnidad(e.unidad(id)?.soporteMostrado ?? 0),
  NodoCarpeta() => tr('Carpeta'),
};

/// «Unidad · Disco duro», o solo «Unidad» si no se sabe el soporte.
String claseUnidad(int soporte) =>
    soporte == 0 ? tr('Unidad') : tr('Unidad · {soporte}', {'soporte': nombreSoporte(soporte)});

/// Fecha que no existe: lo creado por TotalTeca siempre la tiene, así que viene de CD Bank.
String get _sinFecha => tr('Sin fecha (importado de CD Bank)');

/// La unidad añadida al catálogo más recientemente (null si ninguna tiene fecha).
Unidad? _masReciente(List<Unidad> us) {
  Unidad? r;
  for (final u in us) {
    if (u.catalogada.isNotEmpty && (r == null || u.catalogada.compareTo(r.catalogada) > 0)) r = u;
  }
  return r;
}

String _bytes(int n) => n < 1000 ? tamanoLegible(n) : tr('{n} ({n2} bytes)', {'n': tamanoLegible(n), 'n2': miles(n)});

/// «Catálogo › Discos › Externos» (grupos que contienen a [grupo], incluido).
String _rutaGrupos(EstadoApp e, int? grupo) {
  final partes = <String>[];
  int? g = grupo;
  while (g != null) {
    final x = e.grupo(g);
    if (x == null) break;
    partes.insert(0, x.nombre);
    g = x.padre;
  }
  return [e.catalogo?.nombre ?? tr('Catálogo'), ...partes].join(' › ');
}

Future<void> mostrarPropiedadesNodo(BuildContext context, EstadoApp e, Nodo n) async {
  final c = e.catalogo;
  if (c == null) return;
  switch (n) {
    case NodoCarpeta(:final carpeta):
      return mostrarPropiedadesEntrada(context, e, carpeta);
    case NodoRaiz():
      final s = c.estadisticas();
      final f = File(c.ruta);
      return _dialogo(context, Icons.library_books_outlined, c.nombre, tr('Catálogo'), [
        (tr('Archivo'), lugarVisible(c.ruta)),
        (tr('Cambios'), c.cambiosSinGuardar ? tr('Hay cambios sin guardar') : tr('Todo guardado')),
        if (f.existsSync()) (tr('Tamaño del archivo'), _bytes(f.lengthSync())),
        (
          tr('Creado'),
          s.creado.isEmpty ? tr('Sin fecha (catálogo anterior a esta versión o importado)') : fechaIsoLegible(s.creado),
        ),
        (
          tr('Último guardado'),
          f.existsSync()
              ? fechaLegible(f.lastModifiedSync().millisecondsSinceEpoch ~/ 1000)
              : tr('Aún no se ha guardado'),
        ),
        (tr('Grupos'), miles(s.grupos)),
        (tr('Unidades'), miles(s.unidades)),
        (tr('Carpetas'), miles(s.carpetas)),
        (tr('Archivos'), miles(s.archivos)),
        (tr('Tamaño catalogado'), _bytes(s.bytes)),
      ]);
    case NodoSinGrupo():
      final us = e.unidadesSinGrupo();
      return _dialogo(
        context,
        Icons.inventory_2_outlined,
        tr('Sin grupo'),
        tr('Unidades que no están en ningún grupo'),
        [
          (tr('Unidades'), miles(us.length)),
          (tr('Archivos'), miles(us.fold<int>(0, (s, u) => s + u.archivos))),
          (tr('Tamaño usado'), _bytes(us.fold<int>(0, (s, u) => s + u.usado))),
        ],
      );
    case NodoGrupo(:final id):
      final g = e.grupo(id);
      if (g == null) return;
      final directas = e.unidadesDeGrupo(id);
      final todas = e.unidadesDeGrupo(id, conSubgrupos: true);
      final subgrupos = e.gruposHijos(id);
      return _dialogo(context, Icons.folder_special_outlined, g.nombre, tr('Grupo (para ordenar unidades)'), [
        (tr('Dentro de'), _rutaGrupos(e, g.padre)),
        if (subgrupos.isNotEmpty)
          (tr('Subgrupos'), '${subgrupos.length}: ${subgrupos.map((x) => x.nombre).join(', ')}'),
        (
          tr('Unidades'),
          todas.length == directas.length
              ? miles(directas.length)
              : tr('{length} en este grupo, {length2} contando los subgrupos', {
                  'length': miles(directas.length),
                  'length2': miles(todas.length),
                }),
        ),
        (tr('Carpetas'), miles(todas.fold<int>(0, (s, u) => s + u.carpetas))),
        (tr('Archivos'), miles(todas.fold<int>(0, (s, u) => s + u.archivos))),
        (tr('Tamaño usado'), _bytes(todas.fold<int>(0, (s, u) => s + u.usado))),
        (tr('Creado'), g.creado.isEmpty ? _sinFecha : fechaIsoLegible(g.creado)),
        (tr('Último cambio'), g.modificado.isEmpty ? _sinFecha : fechaIsoLegible(g.modificado)),
        if (_masReciente(todas) case final u?)
          (tr('Unidad añadida más reciente'), '${u.nombre} (${fechaIsoLegible(u.catalogada)})'),
        if (g.descripcion.isNotEmpty) (tr('Descripción'), g.descripcion),
      ]);
    case NodoUnidad(:final id):
      final u = e.unidad(id);
      if (u == null) return;
      final grupos = [
        for (final g in e.grupos)
          if (g.unidadesDirectas.contains(u.id)) _rutaGrupos(e, g.id),
      ];
      // En Android, «Sí (Tarjeta SD)» en lugar de la ruta interna «/storage/6132-6535» (A55, APK 15).
      final conectada = Catalogo.rutaConectadaAsync(u).then(
        (r) => r == null
            ? tr('No (no se encuentra su número de serie)')
            : Platform.isAndroid
            ? tr('Sí ({donde})', {'donde': rutaLegible(r)})
            : r,
      );
      String pct(int a) => u.capacidad > 0 ? ' (${conPorcentaje((a * 100 / u.capacidad).toStringAsFixed(0))})' : '';
      final pistas = _pistasCd(e, u);
      final album = pistas?.map((x) => x.multimedia).where((m) => m.album.isNotEmpty).firstOrNull;
      // Antes de «Archivo más reciente»: esa consulta ocupa el catálogo y la del préstamo fallaba sin decir nada
      // (no salía «Prestada» en Propiedades; A55, APK 14).
      final prestamo = e.tarea == null ? _prestamo(c, u.id) : null;
      // Juego, libro en papel o película (añadidos desde su ficha): sin archivos ni unidad que conectar; la carátula o portada
      // sale de la dirección guardada en las notas.
      final objeto = esSoporteObjeto(u.tipoSoporte);
      if (objeto) {
        final imagen = imagenDeNotas(u.descripcion);
        return _dialogo(
          context,
          u.icono,
          u.nombre,
          nombreSoporte(u.tipoSoporte),
          colorIcono: colorSoporte(context, u.tipoSoporte),
          portada: imagen.isEmpty ? null : imagen,
          [
            (tr('Grupo'), grupos.isEmpty ? tr('Sin grupo') : grupos.join('\n')),
            (tr('Añadido al catálogo'), u.catalogada.isEmpty ? _sinFecha : fechaIsoLegible(u.catalogada)),
            if (u.ubicacion.isNotEmpty) (tr('Ubicación física'), u.ubicacion),
            if (prestamo != null) (tr('Prestado'), textoPrestamo(prestamo)),
            if (u.codigo.isNotEmpty) (tr('Código'), u.codigo),
            if (u.codigoBarras.isNotEmpty) (tr('Código de barras'), u.codigoBarras),
            if (u.precio != null) (tr('Precio'), u.precioTexto),
            // Los datos de la ficha están en «Notas», abajo.
          ],
          extra: EditorMarcas(estado: e, unidad: u.id),
        );
      }
      return _dialogo(
        context,
        u.icono,
        u.nombre,
        u.discoVideo.isEmpty ? claseUnidad(u.soporteMostrado) : tr('Unidad · {clase}', {'clase': u.clase}),
        colorIcono: colorSoporte(context, u.soporteMostrado),
        caratula: album == null || album.idMusicBrainz.isEmpty
            ? null
            : (id: album.idMusicBrainz, nombre: nombreCaratula(album.artista, album.album, album.anio, u.nombre), e: e),
        exportar: pistas == null || pistas.isEmpty ? null : (disco: _discoDeUnidad(u, pistas, album), e: e),
        [
          if (album != null) ...[
            (tr('Álbum'), album.album),
            if (album.artista.isNotEmpty) (tr('Artista'), album.artista),
            if (album.anio.isNotEmpty) (tr('Año'), album.anio),
            if (album.genero.isNotEmpty) (tr('Género'), album.genero),
          ],
          if (pistas != null && pistas.isNotEmpty)
            (tr('Pistas'), '${pistas.length} · ${duracionLegible(pistas.fold<int>(0, (s, x) => s + x.duracion))}'),
          // Lista de pistas: «01 - Título», el artista si no es el del álbum, y la duración.
          if (pistas != null && pistas.isNotEmpty)
            (
              tr('Lista de pistas'),
              [
                for (final x in pistas)
                  '${x.nombre}'
                      '${x.multimedia.artista.isNotEmpty && x.multimedia.artista != album?.artista ? ' — ${x.multimedia.artista}' : ''}'
                      '${x.duracion > 0 ? '  (${duracionLegible(x.duracion)})' : ''}',
              ].join('\n'),
            ),
          (tr('Grupo'), grupos.isEmpty ? tr('Sin grupo') : grupos.join('\n')),
          if (u.etiqueta.isNotEmpty) (tr('Etiqueta del volumen'), u.etiqueta),
          if (u.serie.isNotEmpty) (tr('Número de serie'), u.serie),
          if (u.sistemaArchivos.isNotEmpty) (tr('Sistema de archivos'), u.sistemaArchivos),
          if (u.rutaOrigen.isNotEmpty) (tr('Carpeta leída'), u.rutaOrigen),
          if (u.soloCarpetas.isNotEmpty) (tr('Solo las carpetas'), u.soloCarpetas.join('\n')),
          (tr('Conectada ahora'), conectada),
          if (u.capacidad > 0) (tr('Capacidad'), _bytes(u.capacidad)),
          (tr('Usado'), '${_bytes(u.usado)}${pct(u.usado)}'),
          if (u.capacidad > 0) (tr('Libre'), '${_bytes(u.libre)}${pct(u.libre)}'),
          (
            tr('Contenido'),
            '${cuenta(u.carpetas, 'carpeta', 'carpetas')}, ${cuenta(u.archivos, 'archivo', 'archivos')}',
          ),
          (tr('Añadida al catálogo'), u.catalogada.isEmpty ? _sinFecha : fechaIsoLegible(u.catalogada)),
          (tr('Última actualización'), u.modificada.isEmpty ? _sinFecha : fechaIsoLegible(u.modificada)),
          if (e.tarea == null)
            (
              tr('Archivo más reciente'),
              c.archivoMasReciente(u.id).then((t) => t > 0 ? fechaLegible(t) : tr('Sin archivos con fecha')),
            ),
          if (u.ubicacion.isNotEmpty) (tr('Ubicación física'), u.ubicacion),
          if (prestamo != null) (tr('Prestada'), textoPrestamo(prestamo)),
          if (u.codigo.isNotEmpty) (tr('Código'), u.codigo),
          if (u.codigoBarras.isNotEmpty) (tr('Código de barras'), u.codigoBarras),
          if (u.precio != null) (tr('Precio'), u.precioTexto),
          // La descripción (también la de CD Bank) se ve y se cambia en «Notas», abajo.
        ],
        extra: EditorMarcas(estado: e, unidad: u.id),
      );
  }
}

Future<void> mostrarPropiedadesEntrada(BuildContext context, EstadoApp e, Entrada x) async {
  final c = e.catalogo;
  if (c == null) return;
  final ruta = c.rutaDe(x.id);
  final u = e.unidad(x.unidad);
  final donde = x.padre == null ? '${u?.nombre ?? x.nombreUnidad}:\\' : c.rutaDe(x.padre!);
  // El contenido de una carpeta se calcula aparte (con millones de archivos tarda algo).
  final totales = x.esCarpeta && e.tarea == null ? c.totalesCarpeta(x.id) : null;
  return _dialogo(
    context,
    iconoEntrada(x),
    x.nombre,
    x.tipo,
    [
      (tr('Tipo'), x.esCarpeta ? tr('Carpeta') : '${x.tipo}${x.extension.isEmpty ? '' : ' (.${x.extension})'}'),
      (tr('Ubicación'), donde),
      (tr('Ruta completa'), ruta),
      (tr('Unidad'), u == null ? x.nombreUnidad : u.nombre),
      if (!x.esCarpeta) (tr('Tamaño'), _bytes(x.tamano)),
      if (x.fecha > 0) (x.esCarpeta ? tr('Fecha de la carpeta') : tr('Fecha del archivo'), fechaLegible(x.fecha)),
      if (x.duracion > 0) (tr('Duración'), duracionLegible(x.duracion)),
      if (x.nombresAlternativos.isNotEmpty)
        (tr('Nombres alternativos'), x.nombresAlternativos.split('; ').where((n) => n.isNotEmpty).join('\n')),
      if (x.comentario.isNotEmpty) (tr('Comentario'), x.comentario),
      ...datosMultimedia(x.multimedia),
      if (u != null)
        (tr('Unidad añadida al catálogo'), u.catalogada.isEmpty ? _sinFecha : fechaIsoLegible(u.catalogada)),
      if (u != null) (tr('Unidad actualizada'), u.modificada.isEmpty ? _sinFecha : fechaIsoLegible(u.modificada)),
    ],
    colorIcono: colorIcono(context, x),
    caratula: x.multimedia.idMusicBrainz.isEmpty
        ? null
        : (
            id: x.multimedia.idMusicBrainz,
            nombre: nombreCaratula(
              x.multimedia.artista,
              x.multimedia.album,
              x.multimedia.anio,
              p.basenameWithoutExtension(x.nombre),
            ),
            e: e,
          ),
    extra: Column(
      children: [
        if (totales != null)
          FutureBuilder(
            future: totales,
            builder: (context, s) {
              final t = s.data;
              final texto = s.hasError
                  ? tr('No se ha podido calcular')
                  : t == null
                  ? tr('Calculando…')
                  : '${cuenta(t.carpetas, 'carpeta', 'carpetas')}, ${cuenta(t.archivos, 'archivo', 'archivos')}\n'
                        '${_bytes(t.bytes)}'
                        '${t.reciente > 0 ? tr('\nArchivo más reciente: {reciente}', {'reciente': fechaLegible(t.reciente)}) : ''}';
              return _fila(context, tr('Contenido'), texto);
            },
          ),
        EditorMarcas(estado: e, entrada: x.id),
      ],
    ),
  );
}

/// [valor] es un texto o un `Future<String>` (lo que tarda, p. ej. buscar si la unidad está conectada).
/// Letra de los datos de Propiedades: un punto más pequeña que la normal y filas juntas, para que todo se vea
/// de un vistazo sin desplazarse (pedido por el usuario el 18/12/2026).
const double _letraDatos = 13;

Widget _fila(BuildContext context, String etiqueta, Object valor, {double anchoEtiqueta = 150}) {
  final cs = Theme.of(context).colorScheme;
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 1.5),
    child: DefaultTextStyle.merge(
      style: const TextStyle(fontSize: _letraDatos, height: 1.3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: anchoEtiqueta,
            child: Text(etiqueta, style: TextStyle(color: cs.onSurfaceVariant)),
          ),
          Expanded(
            child: valor is Future<String>
                ? FutureBuilder<String>(future: valor, builder: (_, f) => Text(f.data ?? tr('Comprobando…')))
                : Text('$valor'),
          ),
        ],
      ),
    ),
  );
}

Future<void> _dialogo(
  BuildContext context,
  IconData icono,
  String titulo,
  String subtitulo,
  List<(String, Object)> filas, {
  Color? colorIcono,
  Widget? extra,
  ({String id, String nombre, EstadoApp e})? caratula,
  ({DiscoMB disco, EstadoApp e})? exportar,
  String? portada,
}) => (formaPantalla(context) == Forma.movil ? _pantallaCompleta<void> : mostrarDialogo<void>)(
  context: context,
  builder: (d) {
    final cs = Theme.of(d).colorScheme;
    final t = Theme.of(d).textTheme;
    // Todo el texto de la ventana (título, nombres de los datos y valores) se selecciona de una vez, como en
    // una página web: arrastrando desde cualquier sitio, o Ctrl+A; Ctrl+C lo copia.
    final cabecera = Row(
      children: [
        Icono(icono, size: 30, color: colorIcono ?? cs.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titulo, style: t.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
              Text(subtitulo, style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
            ],
          ),
        ),
      ],
    );
    final contenido = ContenidoPropiedades(
      filas: filas,
      portada: caratula == null ? portada : DiscoMB.caratula(caratula.id),
      alGuardarCaratula: caratula == null
          ? null
          : () => guardarCaratula(context, caratula.e, caratula.id, caratula.nombre),
      extra: extra,
    );
    // Móvil: a pantalla completa (diseño aprobado el 20/12/2026), con los botones abajo.
    if (formaPantalla(d) == Forma.movil) {
      return SelectionArea(
        child: TextoSeparado(
          child: Dialog.fullscreen(
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Flecha «Atrás» arriba a la izquierda, como en las demás pantallas completas de Android.
                    Row(
                      children: [
                        SelectionContainer.disabled(
                          child: IconButton(
                            tooltip: tr('Atrás'),
                            icon: const Icono(Icons.arrow_back),
                            onPressed: () => Navigator.pop(d),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(child: cabecera),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Expanded(child: contenido),
                    const SizedBox(height: 8),
                    SelectionContainer.disabled(
                      child: Wrap(
                        alignment: WrapAlignment.end,
                        spacing: 8,
                        children: [
                          if (exportar != null) BotonExportarDisco(estado: exportar.e, discos: () => [exportar.disco]),
                          FilledButton(onPressed: () => Navigator.pop(d), child: Text(tr('Cerrar'))),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    return SelectionArea(
      // Al copiar, cada dato en su línea y su nombre separado del valor por un tabulador.
      child: TextoSeparado(
        child: AlertDialog(
          // Márgenes más justos que los de siempre: más sitio para los datos.
          titlePadding: const EdgeInsets.fromLTRB(22, 16, 22, 6),
          contentPadding: const EdgeInsets.fromLTRB(22, 0, 22, 4),
          actionsPadding: const EdgeInsets.fromLTRB(22, 4, 22, 14),
          title: cabecera,
          content: contenido,
          actions: [
            // CD de audio: exportar sus datos y pistas (con la carátula) o copiarlos.
            if (exportar != null)
              SelectionContainer.disabled(
                child: BotonExportarDisco(estado: exportar.e, discos: () => [exportar.disco]),
              ),
            SelectionContainer.disabled(
              child: FilledButton(autofocus: true, onPressed: () => Navigator.pop(d), child: Text(tr('Cerrar'))),
            ),
          ],
        ),
      ),
    );
  },
);

/// Como showDialog, sin hacerla movible (la ventana ocupa toda la pantalla).
/// Móvil en horizontal (poco alto): los datos van antes en dos columnas, para desplazar menos.
bool _movilApaisado(BuildContext context) {
  final t = MediaQuery.sizeOf(context);
  return formaPantalla(context) == Forma.movil && t.width > t.height;
}

Future<T?> _pantallaCompleta<T>({required BuildContext context, required WidgetBuilder builder}) =>
    showDialog<T>(context: context, builder: builder);

/// Datos de Propiedades. Con carátula (audio, vídeo, CD de audio): la carátula fija a la izquierda y los datos
/// a su derecha, en columnas, para que se vea todo sin desplazarse; una lista larga (las pistas) va en su propia
/// columna. Sin carátula, una sola columna. Si la ventana es muy pequeña, se puede desplazar (también arrastrando
/// desde un hueco; arrastrar sobre un texto lo selecciona).
class ContenidoPropiedades extends StatelessWidget {
  const ContenidoPropiedades({super.key, required this.filas, this.portada, this.alGuardarCaratula, this.extra});
  final List<(String, Object)> filas;
  final String? portada;

  /// Botón «Guardar carátula…» bajo la carátula (null = sin botón).
  final VoidCallback? alGuardarCaratula;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final portada = this.portada;
    if (portada == null) {
      // Con muchos datos y sitio a los lados, en dos columnas (cada una se copia entera).
      final ancho = MediaQuery.sizeOf(context).width - 96;
      final apaisado = _movilApaisado(context);
      final dos = apaisado ? filas.length > 6 && ancho >= 560 : filas.length > 12 && ancho >= 900;
      Widget columna(Iterable<(String, Object)> fs) => TextoSeparado(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [for (final (k, v) in fs) _fila(context, k, v, anchoEtiqueta: dos ? 140 : 150)],
        ),
      );
      final mitad = (filas.length / 2).ceil();
      return SizedBox(
        width: dos ? (apaisado ? ancho : ancho.clamp(900.0, 1040.0)) : 540,
        child: DesplazableArrastrando(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Divider(),
              const SizedBox(height: 4),
              if (dos)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: columna(filas.take(mitad))),
                    const SizedBox(width: 24),
                    Expanded(child: columna(filas.skip(mitad))),
                  ],
                )
              else
                for (final (k, v) in filas) _fila(context, k, v),
              ?extra,
            ],
          ),
        ),
      );
    }
    final anchoVentana = MediaQuery.sizeOf(context).width;
    return SizedBox(
      // En el móvil en vertical, lo que haya (antes, como mínimo 480: más que la pantalla).
      width: anchoVentana < 600 ? anchoVentana - 48 : (anchoVentana - 96).clamp(480.0, 1500.0),
      child: DesplazableArrastrando(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Divider(),
            LayoutBuilder(
              builder: (context, caja) {
                bool larga(Object v) => v is String && '\n'.allMatches(v).length >= 6;
                final largas = [
                  for (final f in filas)
                    if (larga(f.$2)) f,
                ];
                final cortas = [
                  for (final f in filas)
                    if (!larga(f.$2)) f,
                ];
                final anchoDatos = caja.maxWidth - _ladoPortada - 20;
                // Cada columna se copia entera, una detrás de otra (no mezcladas fila a fila).
                Widget columna(List<(String, Object)> fs) => TextoSeparado(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [for (final (k, v) in fs) _fila(context, k, v, anchoEtiqueta: 115)],
                  ),
                );
                List<List<(String, Object)>> enDos(List<(String, Object)> fs) {
                  final mitad = (fs.length / 2).ceil();
                  return [fs.take(mitad).toList(), fs.skip(mitad).toList()];
                }

                // Los datos en dos columnas cuando caben (con una lista larga, ésta en una tercera); si no, en una.
                final columnas = <List<(String, Object)>>[
                  if (anchoDatos >=
                      (_movilApaisado(context) ? (largas.isEmpty ? 520 : 780) : (largas.isEmpty ? 760 : 1000)))
                    ...enDos(cortas)
                  else
                    cortas,
                  ...largas.isEmpty ? const <List<(String, Object)>>[] : [largas],
                ];
                final lado = Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AsaArrastre(child: _Portada(portada)),
                    if (alGuardarCaratula != null) ...[
                      const SizedBox(height: 8),
                      SizedBox(
                        width: _ladoPortada,
                        child: SelectionContainer.disabled(
                          child: OutlinedButton.icon(
                            onPressed: alGuardarCaratula,
                            icon: const Icono(Icons.download_outlined, size: 18),
                            label: Text(tr('Guardar carátula…')),
                          ),
                        ),
                      ),
                    ],
                  ],
                );
                // Estrecho (móvil en vertical): la carátula arriba y los datos debajo, a todo el ancho; al lado se
                // partían palabra a palabra («Muestr / a CD / Bank…»: A55 con la APK 28).
                if (anchoDatos < 320) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Center(child: lado),
                      const SizedBox(height: 12),
                      columna([...cortas, ...largas]),
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AsaArrastre(child: _Portada(portada)),
                        if (alGuardarCaratula != null) ...[
                          const SizedBox(height: 8),
                          SizedBox(
                            width: _ladoPortada,
                            child: SelectionContainer.disabled(
                              child: OutlinedButton.icon(
                                onPressed: alGuardarCaratula,
                                icon: const Icono(Icons.download_outlined, size: 18),
                                label: Text(tr('Guardar carátula…')),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    for (final c in columnas) ...[const SizedBox(width: 20), Expanded(child: columna(c))],
                  ],
                );
              },
            ),
            ?extra,
          ],
        ),
      ),
    );
  }
}

/// Pistas de un CD de audio (en los CD mixtos, las de la carpeta «Pistas de audio»); null si no es un CD de audio.
/// Los datos de un CD de audio del catálogo como un disco de MusicBrainz, para «Exportar».
DiscoMB _discoDeUnidad(Unidad u, List<Entrada> pistas, Multimedia? album) => DiscoMB(
  idEdicion: album?.idMusicBrainz ?? '',
  titulo: album == null || album.album.isEmpty ? u.nombre : album.album,
  artista: album?.artista ?? '',
  anio: album?.anio ?? '',
  genero: album?.genero ?? '',
  codigoBarras: u.codigoBarras,
  pais: '',
  disco: 1,
  discos: 1,
  pistas: [
    for (final (i, x) in pistas.indexed)
      PistaMB(
        numero: int.tryParse(RegExp(r'^(\d+)').firstMatch(x.nombre)?.group(1) ?? '') ?? i + 1,
        titulo: x.multimedia.titulo.isNotEmpty
            ? x.multimedia.titulo
            : x.nombre.replaceFirst(RegExp(r'^\d+\s*-\s*'), ''),
        artista: x.multimedia.artista,
        ms: x.duracion,
      ),
  ],
);

List<Entrada>? _pistasCd(EstadoApp e, Unidad u) {
  if (u.tipoSoporte == 5) return e.contenido(u.id, null).where((x) => x.duracion > 0).toList();
  if (u.tipoSoporte != 6) return null;
  final carpeta = e.contenido(u.id, null).where((x) => x.esCarpeta && x.nombre == 'Pistas de audio').firstOrNull;
  return carpeta == null ? null : e.contenido(u.id, carpeta.id).where((x) => x.duracion > 0).toList();
}

/// Lado de la carátula en Propiedades (siempre el mismo: no se mueve ni cambia de tamaño al cargarse).
const _ladoPortada = 200.0;

/// Carátula del disco desde Cover Art Archive (no se guarda en el catálogo). Mientras se carga, o si no hay
/// conexión, se ve un recuadro con una nota musical del mismo tamaño.
class _Portada extends StatelessWidget {
  const _Portada(this.url);
  final String url;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hueco = Container(
      color: cs.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Icono(Icons.album_outlined, size: 72, color: cs.outline),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox.square(
        dimension: _ladoPortada,
        child: Image.network(
          url,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => hueco,
          loadingBuilder: (_, hijo, progreso) => progreso == null ? hijo : hueco,
        ),
      ),
    );
  }
}

/// Líneas «Dato: valor» de audio y vídeo (recuadro al pasar el ratón y Propiedades).
List<String> lineasMultimedia(Multimedia m) => [for (final (k, v) in datosMultimedia(m)) '$k: $v'];

List<(String, String)> datosMultimedia(Multimedia m) => [
  if (m.titulo.isNotEmpty) (tr('Título'), m.titulo),
  if (m.artista.isNotEmpty) (tr('Artista'), m.artista),
  if (m.album.isNotEmpty) (tr('Álbum'), m.album),
  if (m.anio.isNotEmpty) (tr('Año'), m.anio),
  if (m.genero.isNotEmpty) (tr('Género'), m.genero),
  if (m.resolucion.isNotEmpty) (tr('Resolución'), m.resolucion),
  if (m.codecVideo.isNotEmpty) (tr('Vídeo'), m.codecVideo),
  if (m.codecAudio.isNotEmpty)
    (tr('Audio'), [m.codecAudio, m.canalesLegible, m.frecuenciaLegible].where((t) => t.isNotEmpty).join(' · ')),
  if (m.bitrate > 0) (tr('Bitrate'), m.bitrateLegible),
];

/// El préstamo sin devolver de la unidad (null si no está prestada o no se puede saber ahora).
Prestamo? _prestamo(Catalogo c, int unidad) {
  try {
    return c.prestamoActivo(unidad);
  } catch (_) {
    return null;
  }
}
