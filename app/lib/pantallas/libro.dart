// TotalTeca 2026 – «Buscar un libro…» (pedido por el usuario el 24/12/2026): libros y publicaciones por ISBN o
// ISSN (escrito o leído de una foto del código de barras), por título y autor, o con «Desde una foto…». Se elige el
// libro y se ven sus datos (portada, título, autor, editorial, año, ISBN, páginas, sinopsis), con «Exportar» y
// «Guardar la portada…». Se pregunta a Open Library y, si hace falta, a Google Books; «Buscar en más bases»
// pregunta a las que faltan. Solo consulta: no cambia el catálogo.
import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../estado.dart';
import '../idioma/idioma.dart';
import '../nucleo/modelos.dart';
import '../util/ayuda_raton.dart';
import '../util/elegir_archivo.dart';
import '../util/formato.dart';
import '../util/foto_disco.dart' show parecidoConCaratulas;
import '../util/libros.dart';
import '../util/tabla_informe.dart';
import '../util/tactil.dart';
import 'acciones.dart' show mostrarError;
import 'caratula.dart' show descargarImagen, imagenPngTemporal;
import 'dialogo_movible.dart';
import 'emoji.dart';
import 'exportar_disco.dart';
import 'buscar_con_fotos.dart' show abrirConFoto;
import 'anadir_objeto.dart';
import 'iconos.dart' show soporteLibro;
import 'otro_tipo.dart';
import 'foto_disco.dart';
import 'texto_separado.dart';
import 'boton_buscar.dart';

/// Extensiones de libros electrónicos y cómics (para ofrecer «Buscar el libro…» en sus archivos y carpetas).
const extensionesLibro = {'epub', 'mobi', 'azw', 'azw3', 'kf8', 'kfx', 'fb2', 'djvu', 'lit', 'pdb', 'cbz', 'cbr'};

bool esExtensionLibro(String ext) => extensionesLibro.contains(ext.toLowerCase().replaceFirst('.', ''));

/// Clave de Google Books con la que se pregunta: la que puso el usuario o, si no, la del programa ('' = sin clave).
String claveGoogleBooks(EstadoApp e) =>
    e.ajustes.googleBooksClave.trim().isNotEmpty ? e.ajustes.googleBooksClave.trim() : googleBooksClaveCompilada;

/// Lo que se propone buscar a partir del nombre de un archivo o carpeta: su ISBN si lo lleva; si no, «Autor -
/// Título» (como lo nombra Calibre) o todo como título.
({String codigo, String titulo, String autor}) consultaLibroDeNombre(String nombre, {bool esArchivo = false}) {
  var t = nombre.trim();
  if (esArchivo) {
    final i = t.lastIndexOf('.');
    if (i > 0 && t.length - i <= 5) t = t.substring(0, i);
  }
  for (final m in RegExp(r'[\dXx][\d\-Xx ]{8,16}[\dXx]').allMatches(t)) {
    final c = codigoLibro(m.group(0)!);
    if (c is CodigoIsbn) return (codigo: c.isbn13, titulo: '', autor: '');
  }
  t = t
      .replaceAll(RegExp(r'[_]+'), ' ')
      .replaceAll(RegExp(r'\[[^\]]*\]|\((?:19|20)\d\d\)'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  final partes = t.split(RegExp(r'\s+[-–—]\s+'));
  if (partes.length >= 2) return (codigo: '', titulo: partes.sublist(1).join(' - '), autor: partes.first);
  return (codigo: '', titulo: t, autor: '');
}

/// Abre «Buscar un libro»: vacío, o con lo que sale del nombre de un archivo o carpeta ([entrada]).
/// Con [foto] (de «Buscar con fotos…»), busca con lo leído en las fotos.
Future<void> buscarLibro(BuildContext context, EstadoApp e, {Entrada? entrada, ResultadoFotoDisco? foto}) async {
  final c = entrada == null
      ? (codigo: '', titulo: '', autor: '')
      : consultaLibroDeNombre(entrada.nombre, esArchivo: !entrada.esCarpeta);
  await mostrarDialogo<void>(
    context: context,
    builder: (_) => DialogoLibro(
      estado: e,
      codigo: c.codigo,
      titulo: c.titulo,
      autor: c.autor,
      foto: foto,
      // Un libro o revista en papel (no un libro electrónico ya catalogado): se puede añadir al catálogo.
      anadible: entrada == null,
    ),
  );
}

/// Pide la clave de Google Books (con la guía para conseguirla) y la guarda en los ajustes. true si se guardó.
Future<bool> pedirClaveGoogleBooks(BuildContext context, EstadoApp e, {String motivo = ''}) async {
  final ctl = TextEditingController(text: e.ajustes.googleBooksClave);
  final r = await mostrarDialogo<String>(
    context: context,
    builder: (d) => AlertDialog(
      scrollable: true,
      icon: const Icono(Icons.key_outlined),
      title: Text(tr('Clave de Google Books')),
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
              Text(
                tr(
                  'Sin clave, Google Books admite pocas búsquedas al día. Con una clave (gratis) no hay ese límite. '
                  'Se consigue una sola vez:',
                ),
              ),
              const SizedBox(height: 6),
              Text(
                tr(
                  '1. Entra en console.cloud.google.com con tu cuenta de Google y crea un proyecto (por ejemplo, '
                  '«TotalTeca»).\n'
                  '2. En «APIs y servicios» → «Biblioteca», busca «Books API» y pulsa «Habilitar».\n'
                  '3. En «APIs y servicios» → «Credenciales», pulsa «Crear credenciales» → «Clave de API».\n'
                  '4. Copia la clave (empieza por AIza) y pégala aquí.',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctl,
                autofocus: !esTactil(d),
                decoration: InputDecoration(
                  labelText: tr('Clave de API'),
                  hintText: tr('AIza…'),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                tr(
                  'Se guarda en los ajustes de TotalTeca de este aparato. Si la dejas vacía, se usa la que lleva el '
                  'programa (si lleva) o se busca sin clave.',
                ),
                style: Theme.of(d).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('Cancelar'))),
        FilledButton(onPressed: () => Navigator.pop(d, ctl.text.trim()), child: Text(tr('Guardar'))),
      ],
    ),
  );
  if (r == null) return false;
  e.ajustes
    ..googleBooksClave = r.replaceAll(RegExp(r'\s+'), '')
    ..guardar();
  return true;
}

/// La ficha del libro como tabla de informe (con la portada debajo de los datos, si se da).
TablaInforme tablaLibro(Libro l, {({String ruta, int ancho, int alto})? portada}) {
  final t = TablaInforme(
    titulo: l.nombre,
    subtitulo: tr('Datos del libro · generado el {fecha} por TotalTeca 2026', {'fecha': fechaDia(DateTime.now())}),
    encabezados: [tr('Dato'), tr('Valor')],
  );
  t.filas.add(FilaInforme([tr('Datos del libro'), ''], negrita: true, imagen: portada));
  for (final (k, v) in l.datos) {
    t.fila([k, v]);
  }
  for (final MapEntry(:key, :value) in l.enlaces.entries) {
    if (value.isEmpty) continue;
    t.fila([
      tr('Página en {base}', {'base': key.nombre}),
      value,
    ]);
  }
  if (l.descripcion.isNotEmpty) {
    t.fila([tr('Sinopsis'), ''], negrita: true);
    t.fila(['', l.descripcion]);
  }
  t.notas.add(creditoLibros);
  return t;
}

class DialogoLibro extends StatefulWidget {
  const DialogoLibro({
    super.key,
    required this.estado,
    this.codigo = '',
    this.titulo = '',
    this.autor = '',
    this.foto,
    this.anadible = false,
  });
  final EstadoApp estado;
  final String codigo, titulo, autor;

  /// Se abrió para algo en papel (Consulta rápida, fotos, a mano), no desde un libro electrónico del catálogo: la
  /// ficha ofrece «Añadir al catálogo…».
  final bool anadible;

  /// Lo leído en las fotos («Buscar con fotos…»): se busca con ello al abrir.
  final ResultadoFotoDisco? foto;

  @override
  State<DialogoLibro> createState() => _DialogoLibroState();
}

class _DialogoLibroState extends State<DialogoLibro> {
  final _claveCabecera = GlobalKey();
  late final _codigo = TextEditingController(text: widget.codigo),
      _titulo = TextEditingController(text: widget.titulo),
      _autor = TextEditingController(text: widget.autor);
  bool _buscando = false, _completando = false, _comparando = false;
  BusquedaLibros? _busqueda;
  ConsultaLibro? _consulta;
  int? _elegido;
  Libro? _libro;
  int _peticion = 0;

  /// Lo que falta de completar la ficha: «Añadir al catálogo…» se ve ya y, si se pulsa antes, espera a que acabe
  /// (antes el botón no salía mientras tanto y con un juego nuevo parecía que no estaba: portable n276).
  Future<Object?>? _completado;

  /// Fotos de la portada (de «Desde una foto…») y su parecido con la portada de cada resultado (por su clave).
  List<String> _portadas = const [];
  Map<String, double> _parecidos = const {};

  EstadoApp get e => widget.estado;

  @override
  void initState() {
    super.initState();
    final f = widget.foto;
    if (f != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _conFoto(f));
    } else if (!_consultaActual().vacia) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _buscar());
    }
  }

  @override
  void dispose() {
    _codigo.dispose();
    _titulo.dispose();
    _autor.dispose();
    super.dispose();
  }

  /// Lo escrito en los campos (el código, si es un ISBN o ISSN válido).
  ConsultaLibro _consultaActual() =>
      ConsultaLibro(codigo: codigoLibro(_codigo.text), titulo: _titulo.text.trim(), autor: _autor.text.trim());

  /// El código escrito no es un ISBN ni un ISSN válido.
  bool get _codigoMal => _codigo.text.trim().isNotEmpty && codigoLibro(_codigo.text) == null;

  bool get _puedeBuscar => !_buscando && !_consultaActual().vacia;

  Future<void> _buscar({bool mas = false}) async {
    // Que se esconda el teclado al buscar (en el móvil tapaba los resultados; pedido por el usuario el 24/12/2026).
    FocusManager.instance.primaryFocus?.unfocus();
    final c = mas ? (_consulta ?? _consultaActual()) : _consultaActual();
    if (c.vacia) return;
    final n = ++_peticion;
    final anterior = mas ? _busqueda : null;
    setState(() {
      _buscando = true;
      _consulta = c;
      if (!mas) {
        _busqueda = null;
        _elegido = null;
        _parecidos = const {};
      }
    });
    final r = await buscarLibros(c, claveGoogle: claveGoogleBooks(e), anterior: anterior);
    if (!mounted || n != _peticion) return;
    setState(() {
      _buscando = false;
      _busqueda = r;
      _elegido = r.libros.isEmpty ? null : (_elegido ?? 0);
    });
    if (_portadas.isNotEmpty && r.libros.length > 1) await _compararPortadas(n);
    // Por código, un solo libro: directamente sus datos.
    if (!mas && c.codigo != null && r.libros.length == 1 && mounted && n == _peticion) await _siguiente();
  }

  Future<void> _compararPortadas(int n) async {
    final b = _busqueda;
    if (b == null) return;
    setState(() => _comparando = true);
    final fotos = <Uint8List>[];
    for (final ruta in _portadas) {
      try {
        fotos.add(await File(ruta).readAsBytes());
      } catch (_) {}
    }
    final libros = b.libros.take(25).where((l) => l.portada.isNotEmpty).toList();
    final par = fotos.isEmpty
        ? const <String, double>{}
        : await parecidoConCaratulas(fotos, {for (final l in libros) l.clave: l.portada});
    if (!mounted || n != _peticion) return;
    final orden = [for (var i = 0; i < b.libros.length; i++) (i, b.libros[i])];
    orden.sort((x, y) {
      final d = (par[y.$2.clave] ?? -1).compareTo(par[x.$2.clave] ?? -1);
      return d != 0 ? d : x.$1 - y.$1;
    });
    setState(() {
      _comparando = false;
      _parecidos = par;
      _busqueda = BusquedaLibros(
        [for (final x in orden) x.$2],
        consultadas: b.consultadas,
        problema: b.problema,
        limiteGoogle: b.limiteGoogle,
      );
      _elegido = b.libros.isEmpty ? null : 0;
    });
  }

  Future<void> _desdeFoto() async {
    final f = await reconocerConFotos(context, medio: MedioFoto.libro);
    if (f == null || !mounted) return;
    // Si en la ventana de las fotos se eligió otro tipo (disco o película), se busca en su ventana.
    if (f.medio != MedioFoto.libro) return abrirConFoto(context, e, f);
    await _conFoto(f);
  }

  Future<void> _conFoto(ResultadoFotoDisco f) async {
    setState(() {
      _codigo.text = f.codigo;
      _titulo.text = f.album;
      _autor.text = f.artista;
      _portadas = f.portadas;
      _libro = null;
    });
    await _buscar();
    // Ni por código ni por título y autor: se prueba con cada dato suelto, para dar siempre una lista donde elegir.
    final b = _busqueda;
    if (!mounted || b == null || b.libros.isNotEmpty || b.problema.isNotEmpty) return;
    for (final (t, a) in [(f.album, ''), (f.artista, ''), ('', f.artista)]) {
      if (t.isEmpty && a.isEmpty) continue;
      _codigo.clear();
      _titulo.text = t;
      _autor.text = a;
      await _buscar();
      if (!mounted || (_busqueda?.libros.isNotEmpty ?? true)) return;
    }
  }

  Future<void> _siguiente({bool todas = false}) async {
    final b = _busqueda, i = _elegido;
    if (b == null || i == null || i >= b.libros.length) return;
    final l = b.libros[i];
    final n = ++_peticion;
    setState(() {
      _libro = l;
      _completando = true;
    });
    final f = _completado = completarLibro(l, claveGoogle: claveGoogleBooks(e), todas: todas);
    await f;
    if (!mounted || n != _peticion) return;
    setState(() => _completando = false);
  }

  void _atras() => setState(() {
    ++_peticion;
    _libro = null;
    _completando = false;
  });

  /// «Añadir al catálogo…»: el libro (o la revista, si solo tiene ISSN) como unidad de tipo «Libro o revista» en
  /// «Libros» o «Revistas». Con «Añadir otro», la ventana vuelve a la búsqueda vacía; si no, se cierra.
  Future<void> _anadir() async {
    if (_completando) {
      try {
        await _completado;
      } catch (_) {}
      if (!mounted) return;
    }
    final l = _libro;
    if (l == null) return;
    final revista = l.isbn13.isEmpty && l.issn.isNotEmpty;
    final cifras = _codigo.text.replaceAll(RegExp(r'[^0-9]'), '');
    final o = ObjetoFisico(
      nombre: l.nombre,
      soporte: soporteLibro,
      notas: notasDeFicha(
        l.datos,
        enlaces: {for (final x in l.enlaces.entries) x.key.nombre: x.value},
        imagen: l.portadaGrande.isNotEmpty ? l.portadaGrande : l.portada,
        etiquetaImagen: tr('Portada'),
        descripcion: l.descripcion,
        etiquetaDescripcion: tr('Sinopsis'),
      ),
      // El ISBN-13 es el número del código de barras (EAN 978/979); una revista, el EAN 977 si se buscó con él.
      codigoBarras: l.isbn13.isNotEmpty
          ? l.isbn13
          : (RegExp(r'^977[0-9]{10}').hasMatch(cifras) ? cifras.substring(0, 13) : ''),
      grupo: [revista ? tr('Revistas') : tr('Libros')],
    );
    final otro = await anadirObjetoAlCatalogo(context, e, o);
    if (!mounted || otro == null) return;
    if (!otro) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      ++_peticion;
      _libro = null;
      _completando = false;
      _busqueda = null;
      _consulta = null;
      _elegido = null;
      _portadas = const [];
      _parecidos = const {};
      _codigo.clear();
      _titulo.clear();
      _autor.clear();
    });
  }

  Future<void> _ponerClave() async {
    final ok = await pedirClaveGoogleBooks(
      context,
      e,
      motivo: tr('Google Books no admite más búsquedas sin clave por ahora.'),
    );
    if (ok && mounted) {
      // Se vuelve a preguntar a Google Books con la clave.
      final b = _busqueda;
      if (b != null) {
        _busqueda = BusquedaLibros(
          b.libros,
          consultadas: {...b.consultadas}..remove(BaseLibros.googleBooks),
          problema: b.problema,
        );
      }
      await _buscar(mas: true);
    }
  }

  Future<void> _guardarPortada() async {
    final l = _libro;
    if (l == null || (l.portadaGrande.isEmpty && l.portada.isEmpty)) return;
    final carpeta = e.ajustes.carpetaInformes;
    final destino = await dondeGuardar(
      suggestedName: '${l.nombre.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_')}.jpg',
      initialDirectory: carpeta != null && Directory(carpeta).existsSync() ? carpeta : null,
      acceptedTypeGroups: [
        XTypeGroup(label: tr('Imagen JPG'), extensions: ['jpg', 'jpeg']),
        XTypeGroup(label: tr('Todos los archivos (*.*)'), extensions: ['*']),
      ],
    );
    if (destino == null || !mounted) return;
    var ruta = destino.path;
    if (!{'.jpg', '.jpeg'}.contains(p.extension(ruta).toLowerCase())) ruta += '.jpg';
    try {
      final datos = await e.enTarea(tr('Descargando la portada…'), () async {
        try {
          return await descargarImagen(l.portadaGrande.isNotEmpty ? l.portadaGrande : l.portada);
        } catch (_) {
          // La grande no siempre está: la pequeña.
          return descargarImagen(l.portada);
        }
      });
      await File(ruta).writeAsBytes(datos);
      await devolverAlOriginal(ruta);
      e.ajustes
        ..carpetaInformes = p.dirname(ruta)
        ..guardar();
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(tr('Portada guardada en «{ruta}».', {'ruta': lugarVisible(ruta)}))));
    } catch (err) {
      if (mounted) await mostrarError(context, err is SocketException ? sinConexionLibros : err);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final tam = MediaQuery.sizeOf(context);
    final movil = tam.shortestSide < 600 && esTactil(context);
    final l = _libro;
    final paso2 = l != null;
    final b = _busqueda;
    final cuerpo = Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (movil)
                IconButton(
                  tooltip: paso2 ? tr('Volver a los resultados de la búsqueda') : tr('Cerrar'),
                  onPressed: paso2 ? _atras : () => Navigator.pop(context),
                  icon: const Icono(Icons.arrow_back),
                ),
              const Icono(Icons.menu_book_outlined),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  paso2 ? comillas(l.titulo) : tr('Buscar un libro o una publicación'),
                  style: t.titleLarge,
                  maxLines: movil ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(child: paso2 ? _paso2(context, l) : _paso1(context)),
          const SizedBox(height: 6),
          Text(creditoLibros, style: t.bodySmall),
          const SizedBox(height: 6),
          OverflowBar(
            alignment: MainAxisAlignment.end,
            overflowAlignment: OverflowBarAlignment.end,
            spacing: 8,
            overflowSpacing: 4,
            children: [
              if (paso2 && widget.anadible)
                AyudaRaton(
                  mensaje: tr('Añadir este libro o revista en papel a un catálogo, con sus datos'),
                  child: FilledButton.tonalIcon(
                    key: const ValueKey('anadir-libro'),
                    onPressed: _anadir,
                    icon: const Icono(Icons.add),
                    label: Text(tr('Añadir al catálogo…')),
                  ),
                ),
              if (paso2 && !_completando) ...[
                AyudaRaton(
                  mensaje: tr('Exportar los datos del libro (Word, Excel, texto…) o copiarlos todos'),
                  child: BotonExportarTabla(
                    estado: e,
                    titulo: tr('Exportar los datos del libro'),
                    nombreArchivo: l.nombre,
                    tabla: (im) => tablaLibro(l, portada: im),
                    imagen: l.portada.isEmpty
                        ? null
                        : () => imagenPngTemporal(l.portadaGrande.isNotEmpty ? l.portadaGrande : l.portada),
                    textoImagen: tr('Con la portada'),
                  ),
                ),
                if (l.portada.isNotEmpty)
                  AyudaRaton(
                    mensaje: tr('Guardar la portada en el mayor tamaño que haya (JPG)'),
                    child: TextButton.icon(
                      onPressed: _guardarPortada,
                      icon: const Icono(Icons.image_outlined),
                      label: Text(tr('Guardar la portada…')),
                    ),
                  ),
                if (l.isbn13.isNotEmpty && l.enlaces.length < BaseLibros.values.length)
                  AyudaRaton(
                    mensaje: tr('Preguntar por este libro a las bases que aún no lo han dado, por si tienen más datos'),
                    child: TextButton.icon(
                      key: const ValueKey('mas-bases-ficha'),
                      onPressed: () => _siguiente(todas: true),
                      icon: const Icono(Icons.travel_explore),
                      label: Text(tr('Buscar en más bases')),
                    ),
                  ),
              ],
              if (paso2 && !movil)
                AyudaRaton(
                  mensaje: tr('Volver a los resultados de la búsqueda'),
                  child: TextButton.icon(
                    onPressed: _atras,
                    icon: const Icono(Icons.arrow_back),
                    label: Text(tr('Atrás')),
                  ),
                ),
              if (!paso2 && b != null && b.quedanBases && !_buscando)
                AyudaRaton(
                  mensaje: tr('Preguntar también a las bases que aún no se han consultado ({x})', {
                    'x': [
                      for (final x in BaseLibros.values)
                        if (!b.consultadas.contains(x)) x.nombre,
                    ].join(', '),
                  }),
                  child: TextButton.icon(
                    key: const ValueKey('mas-bases'),
                    onPressed: () => _buscar(mas: true),
                    icon: const Icono(Icons.travel_explore),
                    label: Text(tr('Buscar en más bases')),
                  ),
                ),
              if (!movil)
                AyudaRaton(
                  mensaje: tr('Cerrar (Esc)'),
                  child: TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cerrar'))),
                ),
              if (!paso2)
                AyudaRaton(
                  mensaje: esTactil(context)
                      ? tr('Ver los datos del libro elegido')
                      : tr('Ver los datos del libro elegido (o doble clic en él)'),
                  child: FilledButton.icon(
                    key: const ValueKey('siguiente-libro'),
                    onPressed: _elegido == null ? null : _siguiente,
                    icon: const Icono(Icons.arrow_forward),
                    label: Text(tr('Siguiente')),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
    if (movil) return Dialog.fullscreen(child: SafeArea(child: cuerpo));
    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: SizedBox(
        width: (tam.width - 40).clamp(0, 900).toDouble(),
        height: (tam.height - 40).clamp(0, 720).toDouble(),
        child: cuerpo,
      ),
    );
  }

  Widget _campos(BuildContext context) {
    Widget campo(TextEditingController c, String etiqueta, Key key, {String? error, String? ayuda}) => TextField(
      key: key,
      controller: c,
      decoration: InputDecoration(labelText: etiqueta, isDense: true, errorText: error, helperText: ayuda),
      onChanged: (_) => setState(() {}),
      onSubmitted: (_) => _buscar(),
    );
    final codigo = campo(
      _codigo,
      tr('ISBN, ISSN o depósito legal'),
      const ValueKey('libro-codigo'),
      error: _codigoMal ? tr('No es un ISBN, un ISSN ni un depósito legal válido') : null,
    );
    final titulo = campo(_titulo, tr('Título'), const ValueKey('libro-titulo'));
    final autor = campo(_autor, tr('Autor'), const ValueKey('libro-autor'));
    final botones = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        AyudaRaton(
          mensaje: tr('Buscar con estos datos (primero el ISBN o ISSN, si lo hay) (Intro)'),
          child: BotonBuscar(
            key: const ValueKey('buscar-libro'),
            buscando: _buscando,
            onPressed: _puedeBuscar ? _buscar : null,
          ),
        ),
        AyudaRaton(
          mensaje: tr('Hacer o elegir fotos del libro: TotalTeca lee el ISBN, el título y el autor'),
          child: OutlinedButton.icon(
            key: const ValueKey('libro-foto'),
            onPressed: _buscando ? null : _desdeFoto,
            icon: const Icono(Icons.photo_camera_outlined),
            label: Text(tr('Desde una foto…')),
          ),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, cons) {
        if (cons.maxWidth < 620) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              codigo,
              const SizedBox(height: 6),
              titulo,
              const SizedBox(height: 6),
              autor,
              const SizedBox(height: 10),
              botones,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 190, child: codigo),
                const SizedBox(width: 8),
                Expanded(flex: 3, child: titulo),
                const SizedBox(width: 8),
                Expanded(flex: 2, child: autor),
              ],
            ),
            const SizedBox(height: 10),
            botones,
          ],
        );
      },
    );
  }

  Widget _paso1(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final b = _busqueda;
    final cabecera = <Widget>[
      Text(
        tr(
          'Escribe el ISBN (está en la contracubierta, junto al código de barras, o en la página de créditos) o el '
          'ISSN de una revista; o el título y el autor. También puedes hacer una foto.',
        ),
      ),
      const SizedBox(height: 10),
      _campos(context),
      // Es de otro tipo (un disco, una película…): se dice y se lleva a su ventana (pedido por el usuario el
      // 24/12/2026). El código se mira mientras se escribe.
      if (!_buscando)
        AvisoOtroTipo(
          actual: MedioFoto.libro,
          estado: e,
          codigo: _codigo.text.trim(),
          titulo: _titulo.text.trim(),
          artista: _autor.text.trim(),
          sinResultados: b != null && b.libros.isEmpty && b.problema.isEmpty,
        ),
      const SizedBox(height: 8),
      if (_buscando)
        const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: LinearProgressIndicator())
      else if (_comparando)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const LinearProgressIndicator(),
            const SizedBox(height: 4),
            Text(tr('Comparando tu foto de la portada con las de los resultados…'), style: t.bodySmall),
          ],
        )
      else if (b != null && b.problema.isNotEmpty)
        Text(b.problema, style: TextStyle(color: cs.error))
      else if (b != null) ...[
        Text(
          b.libros.isEmpty
              ? tr('No se ha encontrado nada con estos datos en {x}. Prueba con menos palabras o solo con el título.', {
                  'x': [
                    for (final x in BaseLibros.values)
                      if (b.consultadas.contains(x)) x.nombre,
                  ].join(tr(' ni ')),
                })
              : tr('{x}. Elige el tuyo.', {'x': cuenta(b.libros.length, 'resultado', 'resultados')}),
          style: t.bodySmall,
        ),
        if (b.limiteGoogle)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Text(tr('Google Books no ha dejado buscar sin clave por ahora.'), style: t.bodySmall),
                TextButton(onPressed: _ponerClave, child: Text(tr('Poner una clave de Google Books…'))),
              ],
            ),
          ),
      ],
      const SizedBox(height: 4),
    ];
    final filas = [for (var i = 0; i < (b?.libros.length ?? 0); i++) _fila(context, i, b!.libros[i])];
    return LayoutBuilder(
      builder: (context, cons) {
        // La cabecera (con los campos) va con la misma clave en las dos formas: al abrir el teclado en horizontal la
        // ventana se queda baja y pasa a la lista con todo junto; sin la clave el campo se rehacía, perdía el foco y el
        // teclado se escondía (P605 con la APK 17, 24/12/2026).
        final cab = KeyedSubtree(
          key: _claveCabecera,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: cabecera),
        );
        if (cons.maxHeight < 380) return ListView(children: [cab, ...filas]);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            cab,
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

  Widget _fila(BuildContext context, int i, Libro x) {
    final cs = Theme.of(context).colorScheme;
    final elegido = i == _elegido;
    final parecido = _parecidos[x.clave];
    return Material(
      color: elegido ? cs.secondaryContainer : Colors.transparent,
      child: InkWell(
        onTap: () {
          setState(() => _elegido = i);
          if (esTactil(context)) _siguiente();
        },
        onDoubleTap: esTactil(context)
            ? null
            : () {
                setState(() => _elegido = i);
                _siguiente();
              },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PortadaLibro(x.portada, ancho: 46),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (i == 0 && parecido != null && parecido >= 0.7)
                      Text(
                        tr('La portada que más se parece a tu foto ({x})', {
                          'x': conPorcentaje('${(parecido * 100).round()}'),
                        }),
                        style: TextStyle(color: cs.primary, fontWeight: FontWeight.w600),
                      ),
                    Text(
                      x.subtitulo.isEmpty ? x.titulo : '${x.titulo}: ${x.subtitulo}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    if (x.autores.isNotEmpty) Text(x.autor),
                    Text(
                      [
                        if (x.editorial.isNotEmpty) x.editorial,
                        if (x.anio.isNotEmpty) x.anio,
                        if (x.isbn13.isNotEmpty) 'ISBN ${x.isbn13}',
                        if (x.issn.isNotEmpty) 'ISSN ${x.issn}',
                        [
                          for (final b in BaseLibros.values)
                            if (x.enlaces.containsKey(b)) b.nombre,
                        ].join(', '),
                      ].join(' · '),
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

  Widget _paso2(BuildContext context, Libro l) {
    final t = Theme.of(context).textTheme;
    final estrecho = MediaQuery.sizeOf(context).width < 560;
    final datos = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (k, v) in l.datos)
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
        for (final MapEntry(:key, :value) in l.enlaces.entries)
          if (value.isNotEmpty)
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: tr('Página en {base}: ', {'base': key.nombre}),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  TextSpan(text: value),
                ],
              ),
            ),
        if (_completando)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                const SizedBox(width: 8),
                Flexible(child: Text(tr('Buscando más datos en otras bases…'), style: t.bodySmall)),
              ],
            ),
          ),
      ],
    );
    final portada = PortadaLibro(l.portadaGrande.isNotEmpty ? l.portadaGrande : l.portada, ancho: 160);
    return SelectionArea(
      child: TextoSeparado(
        child: Scrollbar(
          child: ListaSeparada(
            primary: true,
            padding: const EdgeInsets.only(right: 16),
            children: [
              if (estrecho) ...[
                Center(child: portada),
                const SizedBox(height: 10),
                datos,
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    portada,
                    const SizedBox(width: 14),
                    Expanded(child: datos),
                  ],
                ),
              if (l.descripcion.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(tr('Sinopsis'), style: t.titleSmall),
                Text(l.descripcion),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Portada desde Internet (sin conexión o sin portada, un icono de libro).
class PortadaLibro extends StatelessWidget {
  const PortadaLibro(this.url, {super.key, required this.ancho});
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
      child: Icono(Icons.menu_book_outlined, color: cs.onSurfaceVariant, size: ancho / 2),
    );
    if (url.isEmpty) return vacio;
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: Image.network(
        url,
        width: ancho,
        height: alto,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => vacio,
        loadingBuilder: (_, w, prog) => prog == null ? w : vacio,
      ),
    );
  }
}
