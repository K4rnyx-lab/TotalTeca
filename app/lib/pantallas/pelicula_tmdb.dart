// TotalTeca 2026 – «Datos de la película en TMDb…» (decidido por el usuario el 15-16/12/2026): botón derecho en
// un DVD o Blu-ray (catalogado o en el lector), en una carpeta con vídeos o en un archivo de vídeo. Se busca por
// título (sale del nombre o de la etiqueta del disco), se elige la película y se ven sus datos (póster, título,
// año, duración, géneros, dirección, reparto, sinopsis), con «Exportar», «Guardar el póster…» y, en las unidades,
// «Guardar en el catálogo» (nombre «Título (Año)» y los datos en sus notas).
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../estado.dart';
import '../nucleo/modelos.dart';
import '../util/ayuda_raton.dart';
import '../util/formato.dart';
import '../util/tabla_informe.dart';
import '../util/tmdb.dart';
import 'acciones.dart' show mostrarError;
import 'caratula.dart' show descargarImagen, imagenPngTemporal;
import 'emoji.dart';
import 'exportar_disco.dart';
import 'texto_separado.dart';

/// Clave con la que se pregunta a TMDb: la que puso el usuario o, si no, la del programa.
String claveTmdb(EstadoApp e) =>
    e.ajustes.tmdbToken.trim().isNotEmpty ? e.ajustes.tmdbToken.trim() : tmdbTokenCompilado;

/// Busca la película de un archivo o carpeta ([entrada]), de una unidad del catálogo ([unidad]) o de un disco en
/// el lector ([raiz], con su [etiqueta]).
Future<void> buscarPeliculaTmdb(
  BuildContext context,
  EstadoApp e, {
  Entrada? entrada,
  Unidad? unidad,
  String? raiz,
  String etiqueta = '',
}) async {
  if (claveTmdb(e).isEmpty) {
    final ok = await pedirClaveTmdb(context, e, motivo: 'Este TotalTeca no lleva clave de TMDb.');
    if (!ok || !context.mounted) return;
  }
  // Unidad: su nombre en el catálogo (al añadir un disco se propone su etiqueta, y si ya se cambió, mejor ese).
  final nombre = entrada?.nombre ?? unidad?.nombre ?? etiqueta;
  final usar = consultaDeNombre(nombre, esArchivo: entrada != null && !entrada.esCarpeta);
  await showDialog<void>(
    context: context,
    builder: (_) => DialogoPeliculaTmdb(estado: e, titulo: usar.titulo, anio: usar.anio, unidad: unidad),
  );
}

/// Pide la clave de TMDb (con la guía para conseguirla) y la guarda en los ajustes. true si se guardó una.
Future<bool> pedirClaveTmdb(BuildContext context, EstadoApp e, {String motivo = ''}) async {
  final ctl = TextEditingController(text: e.ajustes.tmdbToken);
  final r = await showDialog<String>(
    context: context,
    builder: (d) => AlertDialog(
      scrollable: true,
      icon: const Icono(Icons.key_outlined),
      title: const Text('Clave de TMDb'),
      content: SizedBox(
        width: 600,
        child: SelectionArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (motivo.isNotEmpty) ...[
                Text(motivo, style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
              ],
              const Text(
                'Para buscar películas, TMDb (themoviedb.org) pide una clave. Es gratis para uso personal y se '
                'consigue una sola vez:',
              ),
              const SizedBox(height: 6),
              const Text(
                '1. Entra en themoviedb.org, pulsa «Únete a TMDB» y crea una cuenta (actívala con el correo que te '
                'mandan).\n'
                '2. Pulsa tu icono de perfil → Ajustes → API → Crear.\n'
                '3. Contesta que es para uso personal (Yes), marca la casilla y acepta las condiciones.\n'
                '4. Tipo: Desktop Application. Nombre: TotalTeca. Rellena el resto y envíalo.\n'
                '5. En Ajustes → API copia el «API Read Access Token» (el largo, empieza por eyJ) y pégalo aquí.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctl,
                autofocus: true,
                maxLines: 3,
                minLines: 1,
                decoration: const InputDecoration(
                  labelText: 'API Read Access Token',
                  hintText: 'eyJ…',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Se guarda en los ajustes de TotalTeca de este ordenador. Si la dejas vacía, se usa la que lleva el '
                'programa (si lleva).',
                style: Theme.of(d).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(d, ctl.text.trim()), child: const Text('Guardar')),
      ],
    ),
  );
  // El campo sigue dibujándose mientras se cierra la ventana: el controlador no se libera aquí.
  if (r == null) return false;
  e.ajustes
    ..tmdbToken = r.replaceAll(RegExp(r'\s+'), '')
    ..guardar();
  return claveTmdb(e).isNotEmpty;
}

/// La ficha de la película como tabla de informe (con el póster debajo de los datos, si se da).
TablaInforme tablaPelicula(FichaTmdb f, {({String ruta, int ancho, int alto})? poster}) {
  final hoy = DateTime.now();
  String dos(int n) => n.toString().padLeft(2, '0');
  final t = TablaInforme(
    titulo: f.pelicula.nombre,
    subtitulo: 'Datos de TMDb · generado el ${dos(hoy.day)}/${dos(hoy.month)}/${hoy.year} por TotalTeca 2026',
    encabezados: const ['Dato', 'Valor'],
  );
  t.filas.add(FilaInforme(const ['Datos de la película', ''], negrita: true, imagen: poster));
  for (final (k, v) in f.datos) {
    t.fila([k, v]);
  }
  t.fila(['Página en TMDb', f.enlace]);
  if (f.sinopsis.isNotEmpty) {
    t.fila(['Sinopsis', ''], negrita: true);
    t.fila(['', f.sinopsis]);
  }
  if (f.reparto.isNotEmpty) {
    t.fila(['Reparto', 'Personaje'], negrita: true);
    for (final a in f.reparto) {
      t.fila([a.nombre, a.personaje]);
    }
  }
  t.notas.add(avisoTmdb);
  return t;
}

/// Lo que se escribe en las notas de la unidad al guardar la película en el catálogo.
String notasPelicula(FichaTmdb f) => [
  'Película (TMDb): ${f.pelicula.nombre}',
  for (final (k, v) in f.datos)
    if (k != 'Título' && k != 'Año' && k != 'Lema') '$k: $v',
  if (f.reparto.isNotEmpty) 'Reparto: ${f.reparto.take(5).map((a) => a.nombre).join(', ')}',
  f.enlace,
].join('\n');

class DialogoPeliculaTmdb extends StatefulWidget {
  const DialogoPeliculaTmdb({super.key, required this.estado, this.titulo = '', this.anio = '', this.unidad});
  final EstadoApp estado;
  final String titulo, anio;

  /// Unidad del catálogo (para «Guardar en el catálogo»).
  final Unidad? unidad;

  @override
  State<DialogoPeliculaTmdb> createState() => _DialogoPeliculaTmdbState();
}

class _DialogoPeliculaTmdbState extends State<DialogoPeliculaTmdb> {
  late final _titulo = TextEditingController(text: widget.titulo), _anio = TextEditingController(text: widget.anio);
  bool _buscando = false;
  BusquedaTmdb? _busqueda;
  int? _elegida;
  PeliculaTmdb? _pelicula;
  FichaTmdb? _ficha;
  bool _guardada = false;
  int _peticion = 0;

  EstadoApp get e => widget.estado;

  @override
  void initState() {
    super.initState();
    if (widget.titulo.trim().isNotEmpty) WidgetsBinding.instance.addPostFrameCallback((_) => _buscar());
  }

  @override
  void dispose() {
    _titulo.dispose();
    _anio.dispose();
    super.dispose();
  }

  /// TMDb rechazó la clave: se pide otra y, si se da, se vuelve a intentar.
  Future<bool> _otraClave() async {
    final ok = await pedirClaveTmdb(
      context,
      e,
      motivo: 'TMDb no acepta la clave que se está usando (puede haberse anulado). Pon otra para seguir.',
    );
    return ok && mounted;
  }

  Future<void> _buscar() async {
    if (_titulo.text.trim().isEmpty) return;
    final n = ++_peticion;
    setState(() {
      _buscando = true;
      _busqueda = null;
      _elegida = null;
    });
    var r = await buscarPeliculas(_titulo.text, _anio.text, claveTmdb(e));
    if (!mounted || n != _peticion) return;
    if (r.claveNoValida) {
      // Mientras se pide la clave, sin la barra de «buscando».
      setState(() {
        _buscando = false;
        _busqueda = r;
      });
      if (!await _otraClave()) return;
      setState(() => _buscando = true);
      r = await buscarPeliculas(_titulo.text, _anio.text, claveTmdb(e));
      if (!mounted || n != _peticion) return;
    }
    setState(() {
      _buscando = false;
      _busqueda = r;
      _elegida = r.peliculas.isEmpty ? null : 0;
    });
  }

  Future<void> _siguiente() async {
    final b = _busqueda, i = _elegida;
    if (b == null || i == null || i >= b.peliculas.length) return;
    final pel = b.peliculas[i];
    final n = ++_peticion;
    setState(() {
      _pelicula = pel;
      _ficha = null;
      _guardada = false;
    });
    var f = await pedirFicha(pel.id, claveTmdb(e));
    if (!mounted || n != _peticion) return;
    if (f.claveNoValida) {
      setState(() => _ficha = f);
      if (!await _otraClave()) return;
      setState(() => _ficha = null);
      f = await pedirFicha(pel.id, claveTmdb(e));
      if (!mounted || n != _peticion) return;
    }
    setState(() => _ficha = f);
  }

  void _atras() => setState(() {
    ++_peticion;
    _pelicula = null;
    _ficha = null;
  });

  Future<void> _guardarEnCatalogo() async {
    final f = _ficha, u = widget.unidad, c = e.catalogo;
    if (f == null || !f.valida || u == null || c == null) return;
    final notas = u.descripcion.trim().isEmpty ? notasPelicula(f) : '${u.descripcion.trim()}\n\n${notasPelicula(f)}';
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Guardar en el catálogo'),
        content: Text(
          'La unidad «${u.nombre}» pasa a llamarse «${f.pelicula.nombre}» y los datos de la película se añaden a '
          'sus notas (lo que ya tenía no se borra). Se puede deshacer con Ctrl+Z.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Guardar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await c.agrupar('Película «${f.pelicula.nombre}»', () {
        if (u.nombre != f.pelicula.nombre) c.renombrar('unidad', u.id, f.pelicula.nombre);
        c.ponerNotas(u.id, notas);
      });
      final ses = e.sesiones.where((s) => identical(s.catalogo, c)).firstOrNull;
      if (ses != null) e.recargarSesion(ses);
      setState(() => _guardada = true);
    } catch (err) {
      if (mounted) await mostrarError(context, err);
    }
  }

  Future<void> _guardarPoster() async {
    final f = _ficha;
    if (f == null || f.pelicula.poster.isEmpty) return;
    final carpeta = e.ajustes.carpetaInformes;
    final destino = await getSaveLocation(
      suggestedName: '${f.pelicula.nombre.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_')}.jpg',
      initialDirectory: carpeta != null && Directory(carpeta).existsSync() ? carpeta : null,
      acceptedTypeGroups: const [
        XTypeGroup(label: 'Imagen JPG', extensions: ['jpg', 'jpeg']),
        XTypeGroup(label: 'Todos los archivos (*.*)', extensions: ['*']),
      ],
    );
    if (destino == null || !mounted) return;
    var ruta = destino.path;
    if (!{'.jpg', '.jpeg'}.contains(p.extension(ruta).toLowerCase())) ruta += '.jpg';
    try {
      final datos = await e.enTarea(
        'Descargando el póster…',
        () => descargarImagen(imagenTmdb(f.pelicula.poster, tam: 'original')),
      );
      await File(ruta).writeAsBytes(datos);
      e.ajustes
        ..carpetaInformes = p.dirname(ruta)
        ..guardar();
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('Póster guardado en «$ruta».')));
    } catch (err) {
      if (mounted) await mostrarError(context, err is SocketException ? sinConexionTmdb : err);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final tam = MediaQuery.sizeOf(context);
    final paso2 = _pelicula != null;
    final f = _ficha;
    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: SizedBox(
        width: (tam.width - 40).clamp(0, 900).toDouble(),
        height: (tam.height - 40).clamp(0, 720).toDouble(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icono(Icons.local_movies_outlined),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      paso2 ? '«${_pelicula!.nombre}»' : 'Buscar película en TMDb',
                      style: t.titleLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(child: paso2 ? _paso2(context) : _paso1(context)),
              const SizedBox(height: 6),
              const _CreditoTmdb(),
              const SizedBox(height: 6),
              OverflowBar(
                alignment: MainAxisAlignment.end,
                overflowAlignment: OverflowBarAlignment.end,
                spacing: 8,
                children: [
                  if (paso2 && f != null && f.valida) ...[
                    AyudaRaton(
                      mensaje: 'Exportar los datos de la película (Word, Excel, texto…) o copiarlos todos',
                      child: BotonExportarTabla(
                        estado: e,
                        titulo: 'Exportar los datos de la película',
                        nombreArchivo: f.pelicula.nombre,
                        tabla: (im) => tablaPelicula(f, poster: im),
                        imagen: f.pelicula.poster.isEmpty
                            ? null
                            : () => imagenPngTemporal(imagenTmdb(f.pelicula.poster, tam: 'w342')),
                        textoImagen: 'Con el póster',
                      ),
                    ),
                    if (f.pelicula.poster.isNotEmpty)
                      AyudaRaton(
                        mensaje: 'Guardar el póster en su tamaño original (JPG)',
                        child: TextButton.icon(
                          onPressed: _guardarPoster,
                          icon: const Icono(Icons.image_outlined),
                          label: const Text('Guardar el póster…'),
                        ),
                      ),
                  ],
                  if (paso2)
                    AyudaRaton(
                      mensaje: 'Volver a los resultados de la búsqueda',
                      child: TextButton.icon(
                        onPressed: _atras,
                        icon: const Icono(Icons.arrow_back),
                        label: const Text('Atrás'),
                      ),
                    ),
                  AyudaRaton(
                    mensaje: 'Cerrar (Esc)',
                    child: TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar')),
                  ),
                  if (!paso2)
                    AyudaRaton(
                      mensaje: 'Ver los datos de la película elegida (o doble clic en ella)',
                      child: FilledButton.icon(
                        onPressed: _elegida == null ? null : _siguiente,
                        icon: const Icono(Icons.arrow_forward),
                        label: const Text('Siguiente'),
                      ),
                    )
                  else if (widget.unidad != null && e.catalogo != null)
                    AyudaRaton(
                      mensaje: 'Poner a la unidad el nombre «Título (Año)» y los datos de la película en sus notas',
                      child: FilledButton.icon(
                        onPressed: f != null && f.valida && !_guardada ? _guardarEnCatalogo : null,
                        icon: Icono(_guardada ? Icons.check : Icons.save_outlined),
                        label: Text(_guardada ? 'Guardada en el catálogo' : 'Guardar en el catálogo'),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _paso1(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final b = _busqueda;
    final cabecera = <Widget>[
      const Text(
        'El título sale del nombre o de la etiqueta del disco: cámbialo si hace falta y pulsa Buscar. El año '
        'ayuda a encontrarla, pero no hace falta.',
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: TextField(
              key: const ValueKey('tituloTmdb'),
              controller: _titulo,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Título', isDense: true),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _buscar(),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 90,
            child: TextField(
              key: const ValueKey('anioTmdb'),
              controller: _anio,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
              decoration: const InputDecoration(labelText: 'Año', isDense: true),
              onSubmitted: (_) => _buscar(),
            ),
          ),
          const SizedBox(width: 8),
          AyudaRaton(
            mensaje: 'Buscar en TMDb las películas con este título (Intro)',
            child: FilledButton.icon(
              onPressed: _buscando || _titulo.text.trim().isEmpty ? null : _buscar,
              icon: const Icono(Icons.search),
              label: const Text('Buscar'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      if (_buscando)
        const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: LinearProgressIndicator())
      else if (b != null && b.problema.isNotEmpty)
        Text(b.problema, style: TextStyle(color: cs.error))
      else if (b != null)
        Text(
          b.total > b.peliculas.length
              ? 'TMDb tiene ${miles(b.total)} películas que coinciden; aquí van las ${b.peliculas.length} primeras. '
                    'Si no está la tuya, añade el año o afina el título.'
              : '${cuenta(b.peliculas.length, 'película encontrada', 'películas encontradas')}. Elige la tuya.',
          style: t.bodySmall,
        ),
      const SizedBox(height: 4),
    ];
    final filas = [for (var i = 0; i < (b?.peliculas.length ?? 0); i++) _fila(context, i, b!.peliculas[i])];
    return LayoutBuilder(
      builder: (context, cons) {
        if (cons.maxHeight < 330) return ListView(children: [...cabecera, ...filas]);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...cabecera,
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: cs.outlineVariant),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: filas.isEmpty
                    ? const SizedBox()
                    : Scrollbar(
                        child: ListView(primary: true, padding: const EdgeInsets.only(right: 16), children: filas),
                      ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _fila(BuildContext context, int i, PeliculaTmdb x) {
    final cs = Theme.of(context).colorScheme;
    final elegida = i == _elegida;
    return Material(
      color: elegida ? cs.secondaryContainer : Colors.transparent,
      child: InkWell(
        onTap: () => setState(() => _elegida = i),
        onDoubleTap: () {
          setState(() => _elegida = i);
          _siguiente();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Poster(imagenTmdb(x.poster, tam: 'w92'), ancho: 46),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(x.nombre, style: const TextStyle(fontWeight: FontWeight.w600)),
                    if (x.tituloOriginal.isNotEmpty && x.tituloOriginal != x.titulo)
                      Text('Título original: ${x.tituloOriginal}'),
                    if (x.resumen.isNotEmpty)
                      Text(
                        x.resumen,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: cs.onSurfaceVariant),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _paso2(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final f = _ficha;
    if (f == null) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [CircularProgressIndicator(), SizedBox(height: 10), Text('Pidiendo los datos a TMDb…')],
        ),
      );
    }
    if (!f.valida) {
      return ListView(
        children: [
          Text(f.problema, style: TextStyle(color: cs.error)),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: _siguiente,
              icon: const Icono(Icons.refresh),
              label: const Text('Volver a intentarlo'),
            ),
          ),
        ],
      );
    }
    return SelectionArea(
      child: TextoSeparado(
        child: Scrollbar(
          child: ListaSeparada(
            primary: true,
            padding: const EdgeInsets.only(right: 16),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Poster(imagenTmdb(f.pelicula.poster, tam: 'w342'), ancho: 160),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final (k, v) in f.datos)
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: '$k: ',
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                                TextSpan(text: v),
                              ],
                            ),
                          ),
                        Text.rich(
                          TextSpan(
                            children: [
                              const TextSpan(
                                text: 'Página en TMDb: ',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                              TextSpan(text: f.enlace),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (f.sinopsis.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('Sinopsis', style: t.titleSmall),
                Text(f.sinopsis),
              ],
              if (f.reparto.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('Reparto', style: t.titleSmall),
                for (final a in f.reparto)
                  Row(
                    children: [
                      Expanded(child: Text(a.nombre)),
                      Expanded(
                        child: Text(a.personaje, style: TextStyle(color: cs.onSurfaceVariant)),
                      ),
                    ],
                  ),
              ],
              if (_guardada) ...[
                const SizedBox(height: 12),
                Text(
                  'Guardada: la unidad se llama ahora «${f.pelicula.nombre}» y sus notas llevan estos datos.',
                  style: TextStyle(color: cs.primary, fontWeight: FontWeight.w600),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Póster desde TMDb (sin conexión o sin póster, un icono de película).
class _Poster extends StatelessWidget {
  const _Poster(this.url, {required this.ancho});
  final String url;
  final double ancho;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final alto = ancho * 1.5;
    final vacio = Container(
      width: ancho,
      height: alto,
      decoration: BoxDecoration(color: cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(4)),
      child: Icono(Icons.local_movies_outlined, color: cs.onSurfaceVariant, size: ancho / 2),
    );
    if (url.isEmpty) return vacio;
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: Image.network(
        url,
        width: ancho,
        height: alto,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => vacio,
        loadingBuilder: (_, w, prog) => prog == null ? w : vacio,
      ),
    );
  }
}

/// Mención obligatoria de TMDb (sus condiciones de uso): su nombre y la frase de que no respalda el programa.
class _CreditoTmdb extends StatelessWidget {
  const _CreditoTmdb();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Row(
      children: [
        const LogoTmdb(),
        const SizedBox(width: 8),
        Expanded(child: Text('Datos e imágenes de TMDb (themoviedb.org). $avisoTmdb', style: t.bodySmall)),
      ],
    );
  }
}

/// Marca de TMDb («TMDB» en sus colores). Para la 1.1 se cambiará por el logotipo oficial de su página de logotipos
/// (themoviedb.org/about/logos-attribution), que piden sus condiciones.
class LogoTmdb extends StatelessWidget {
  const LogoTmdb({super.key, this.alto = 18});
  final double alto;

  @override
  Widget build(BuildContext context) => Container(
    height: alto,
    padding: const EdgeInsets.symmetric(horizontal: 6),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(alto / 2),
      gradient: const LinearGradient(colors: [Color(0xFF90CEA1), Color(0xFF3CBEC9), Color(0xFF00B3E5)]),
    ),
    child: Text(
      'TMDB',
      style: TextStyle(color: const Color(0xFF0D253F), fontWeight: FontWeight.w900, fontSize: alto * 0.62, height: 1),
    ),
  );
}
