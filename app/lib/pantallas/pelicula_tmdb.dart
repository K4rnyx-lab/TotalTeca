// TotalTeca 2026 – «Datos de la película en TMDb…» (decidido por el usuario el 15-16/12/2026): botón derecho en
// un DVD o Blu-ray (catalogado o en el lector), en una carpeta con vídeos o en un archivo de vídeo. Se busca por
// título (sale del nombre o de la etiqueta del disco), se elige la película y se ven sus datos (póster, título,
// año, duración, géneros, dirección, reparto, sinopsis), con «Exportar» y «Guardar el póster…». Desde un archivo,
// una carpeta o un disco es solo consulta (el botón «Guardar en el catálogo» se quitó a petición del usuario, n257);
// buscada a mano, con fotos o desde la Consulta rápida, la película en físico (DVD, Blu-ray, VHS…) se puede añadir
// con «Añadir al catálogo…» (pedido por el usuario el 26/12/2026).
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter/services.dart';
import 'package:totalteca/pantallas/dialogo_movible.dart';
import 'package:material_ui/material_ui.dart';
import '../util/elegir_archivo.dart';
import 'package:path/path.dart' as p;

import '../estado.dart';
import '../nucleo/modelos.dart';
import '../util/ayuda_raton.dart';
import '../util/formato.dart';
import '../util/tabla_informe.dart';
import '../util/tmdb.dart';
import '../util/foto_disco.dart' show parecidoConCaratulas;
import '../util/tactil.dart';
import '../util/libros.dart' show buscarPorDepositoLegal, normalizarDepositoLegal;
import 'foto_disco.dart' show reconocerConFotos, MedioFoto, ResultadoFotoDisco;
import 'buscar_con_fotos.dart' show abrirConFoto;
import 'otro_tipo.dart';
import '../util/codigo_producto.dart'
    show avisoProductoNoEsta, buscarProductoPorCodigo, discogsRechazaClave, productoSinComprobar;
import 'acciones.dart' show anadirDiscoACatalogo, hayCatalogoParaAnadir, mostrarError;
import 'caratula.dart' show descargarImagen, imagenPngTemporal;
import 'emoji.dart';
import 'exportar_disco.dart';
import 'anadir_objeto.dart' show ObjetoFisico, anadirObjetoAlCatalogo, formatosPelicula, notasDeFicha;
import 'iconos.dart' show soportePelicula;
import 'texto_separado.dart';
import '../idioma/idioma.dart';
import 'boton_buscar.dart';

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
  ResultadoFotoDisco? foto,
}) async {
  if (claveTmdb(e).isEmpty) {
    final ok = await pedirClaveTmdb(context, e, motivo: tr('Este TotalTeca no lleva clave de TMDb.'));
    if (!ok || !context.mounted) return;
  }
  // Unidad: su nombre en el catálogo (al añadir un disco se propone su etiqueta, y si ya se cambió, mejor ese).
  final nombre = entrada?.nombre ?? unidad?.nombre ?? etiqueta;
  // Etiqueta del disco (en el lector, o el nombre de la unidad si sigue siendo la etiqueta en mayúsculas).
  final deEtiqueta = raiz != null || (unidad != null && nombre == nombre.toUpperCase());
  final usar = consultaDeNombre(nombre, esArchivo: entrada != null && !entrada.esCarpeta, deEtiqueta: deEtiqueta);
  await mostrarDialogo<void>(
    context: context,
    builder: (_) => DialogoPeliculaTmdb(
      estado: e,
      titulo: usar.titulo,
      anio: usar.anio,
      foto: foto,
      // Lo que ya está en el catálogo (archivo, carpeta, disco catalogado) no se añade aquí; el disco del lector
      // se lee y se añade con «Añadir el disco al catálogo…».
      anadible: entrada == null && unidad == null && raiz == null,
      raizDisco: raiz,
    ),
  );
}

/// Pide la clave de TMDb (con la guía para conseguirla) y la guarda en los ajustes. true si se guardó una.
Future<bool> pedirClaveTmdb(BuildContext context, EstadoApp e, {String motivo = ''}) async {
  final ctl = TextEditingController(text: e.ajustes.tmdbToken);
  final r = await mostrarDialogo<String>(
    context: context,
    builder: (d) => AlertDialog(
      scrollable: true,
      icon: const Icono(Icons.key_outlined),
      title: Text(tr('Clave de TMDb')),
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
                  'Para buscar películas, TMDb (themoviedb.org) pide una clave. Es gratis para uso personal y se '
                  'consigue una sola vez:',
                ),
              ),
              const SizedBox(height: 6),
              Text(
                tr(
                  '1. Entra en themoviedb.org, pulsa «Únete a TMDB» y crea una cuenta (actívala con el correo que te '
                  'mandan).\n'
                  '2. Pulsa tu icono de perfil → Ajustes → API → Crear.\n'
                  '3. Contesta que es para uso personal (Yes), marca la casilla y acepta las condiciones.\n'
                  '4. Tipo: Desktop Application. Nombre: TotalTeca. Rellena el resto y envíalo.\n'
                  '5. En Ajustes → API copia el «API Read Access Token» (el largo, empieza por eyJ) y pégalo aquí.',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctl,
                autofocus: true,
                maxLines: 3,
                minLines: 1,
                decoration: InputDecoration(
                  labelText: tr('API Read Access Token'),
                  hintText: tr('eyJ…'),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                tr(
                  'Se guarda en los ajustes de TotalTeca de este ordenador. Si la dejas vacía, se usa la que lleva el '
                  'programa (si lleva).',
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
  final t = TablaInforme(
    titulo: f.pelicula.nombre,
    subtitulo: tr('Datos de TMDb · generado el {fecha} por TotalTeca 2026', {'fecha': fechaDia(hoy)}),
    encabezados: [tr('Dato'), tr('Valor')],
  );
  t.filas.add(FilaInforme([tr('Datos de la película'), ''], negrita: true, imagen: poster));
  for (final (k, v) in f.datos) {
    t.fila([k, v]);
  }
  t.fila([tr('Página en TMDb'), f.enlace]);
  if (f.sinopsis.isNotEmpty) {
    t.fila([tr('Sinopsis'), ''], negrita: true);
    t.fila(['', f.sinopsis]);
  }
  if (f.reparto.isNotEmpty) {
    t.fila([tr('Reparto'), tr('Personaje')], negrita: true);
    for (final a in f.reparto) {
      t.fila([a.nombre, a.personaje]);
    }
  }
  t.notas.add(avisoTmdb);
  return t;
}

class DialogoPeliculaTmdb extends StatefulWidget {
  const DialogoPeliculaTmdb({
    super.key,
    required this.estado,
    this.titulo = '',
    this.anio = '',
    this.foto,
    this.anadible = false,
    this.raizDisco,
  });
  final EstadoApp estado;
  final String titulo, anio;

  /// Abierta desde el disco que está en el lector: «Añadir el disco al catálogo…» lo lee y lo añade con el nombre de
  /// la película, sin pasar por la sesión rápida (pedido por el usuario el 26/12/2026).
  final String? raizDisco;

  /// Se ofrece «Añadir al catálogo…» (la película en físico, sin leerla en el lector).
  final bool anadible;

  /// Lo leído en las fotos («Buscar con fotos…»): se busca con ello al abrir.
  final ResultadoFotoDisco? foto;

  @override
  State<DialogoPeliculaTmdb> createState() => _DialogoPeliculaTmdbState();
}

class _DialogoPeliculaTmdbState extends State<DialogoPeliculaTmdb> {
  final _claveCabecera = GlobalKey();
  late final _titulo = TextEditingController(text: widget.titulo), _anio = TextEditingController(text: widget.anio);

  /// Código de barras del DVD o Blu-ray (TMDb solo busca por título: el título sale de la BNE, UPCitemdb o Discogs;
  /// pedido por el usuario el 24/12/2026). [_codigoMirado]: el último buscado; [_problemaCodigo]: no está en ninguna.
  final _codigo = TextEditingController();
  String _codigoMirado = '', _problemaCodigo = '', _tituloDelCodigo = '';

  /// Depósito Legal escrito (ediciones de España; pedido por el usuario en la portable n278: era la única ventana sin
  /// él). La Biblioteca Nacional da el título y el año de esa edición. [_depositoMirado]: el último buscado.
  final _deposito = TextEditingController();
  String _depositoMirado = '';
  bool _buscando = false;
  BusquedaTmdb? _busqueda;
  int? _elegida;
  PeliculaTmdb? _pelicula;
  FichaTmdb? _ficha;
  int _peticion = 0;

  /// Fotos de la carátula (de «Desde una foto…») y su parecido con el póster de cada película (por su id).
  List<String> _portadas = const [];
  Map<int, double> _parecidos = const {};
  bool _comparando = false;

  EstadoApp get e => widget.estado;

  @override
  void initState() {
    super.initState();
    final f = widget.foto;
    if (f != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _conFoto(f));
    } else if (widget.titulo.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _buscar());
    }
  }

  @override
  void dispose() {
    _codigo.dispose();
    _deposito.dispose();
    _titulo.dispose();
    _anio.dispose();
    super.dispose();
  }

  /// TMDb rechazó la clave: se pide otra y, si se da, se vuelve a intentar.
  Future<bool> _otraClave() async {
    final ok = await pedirClaveTmdb(
      context,
      e,
      motivo: tr('TMDb no acepta la clave que se está usando (puede haberse anulado). Pon otra para seguir.'),
    );
    return ok && mounted;
  }

  Future<void> _buscar() async {
    // Que se esconda el teclado al buscar (en el móvil tapaba los resultados; pedido por el usuario el 24/12/2026).
    FocusManager.instance.primaryFocus?.unfocus();
    // Un código de barras escrito en el título (12 o 13 cifras) pasa a su campo (A55 con la APK 21).
    final enTitulo = _titulo.text.replaceAll(RegExp(r'[\s-]'), '');
    if (RegExp(r'^\d{12,13}$').hasMatch(enTitulo) && _codigo.text.trim().isEmpty) {
      _codigo.text = enTitulo;
      _titulo.clear();
    }
    // Con un código de barras nuevo, primero su título (si el título está vacío o salió del código anterior).
    final codigo = _codigo.text.replaceAll(RegExp(r'\D'), '');
    if (codigo.isNotEmpty && codigo != _codigoMirado) {
      final n0 = ++_peticion;
      setState(() {
        _buscando = true;
        _problemaCodigo = '';
      });
      final p = await buscarProductoPorCodigo(codigo);
      if (!mounted || n0 != _peticion) return;
      setState(() {
        _buscando = false;
        _codigoMirado = codigo;
        if (p == null && !discogsRechazaClave && _titulo.text.trim().isNotEmpty && _titulo.text != _tituloDelCodigo) {
          // Ya hay título (escrito o de la BNE por el Depósito Legal): que no esté el código no es un problema.
          _problemaCodigo = '';
        } else if (p == null) {
          _problemaCodigo = discogsRechazaClave
              ? tr(
                  'Discogs no acepta la clave guardada (puede estar mal copiada). Revísala en el menú de opciones → '
                  '«Clave de Discogs».',
                )
              : productoSinComprobar(codigo)
              ? tr(
                  'No se ha podido mirar el código {x} (las bases no contestan o se ha pasado el límite del día). '
                  'Haz una foto de la portada o escribe el título.',
                  {'x': codigo},
                )
              : avisoProductoNoEsta(codigo);
        } else if (_titulo.text.trim().isEmpty || _titulo.text == _tituloDelCodigo) {
          _titulo.text = p.titulo;
          _tituloDelCodigo = p.titulo;
          if (p.anio.isNotEmpty) _anio.text = p.anio;
          _problemaCodigo = '';
        }
      });
    }
    // Con un Depósito Legal nuevo, el título y el año de esa edición en la Biblioteca Nacional.
    var dlEscrito = _deposito.text.trim();
    if (RegExp(r'^\d{12,13}$').hasMatch(dlEscrito.replaceAll(RegExp(r'[\s-]'), '')) && _codigo.text.trim().isEmpty) {
      // Un código de barras escrito en el Depósito Legal pasa a su campo (como en las fotos).
      _codigo.text = dlEscrito.replaceAll(RegExp(r'[\s-]'), '');
      _deposito.clear();
      dlEscrito = '';
      return _buscar();
    }
    final dl = normalizarDepositoLegal(dlEscrito);
    if (dlEscrito.isNotEmpty && dl.isEmpty) {
      setState(
        () => _problemaCodigo = tr(
          '«{x}» no parece un Depósito Legal. Se escribe con la provincia, el número y el año: «B 20278-2005».',
          {'x': dlEscrito},
        ),
      );
      return;
    }
    if (dl.isNotEmpty && dl != _depositoMirado) {
      final n0 = ++_peticion;
      setState(() {
        _buscando = true;
        _problemaCodigo = '';
      });
      var tituloBne = '', anioBne = '';
      try {
        final l = await buscarPorDepositoLegal(dl, tipos: 'g');
        final v = l.where((x) => x.esVideo).firstOrNull;
        if (v != null) (tituloBne, anioBne) = (v.titulo, v.anio);
      } catch (_) {}
      if (!mounted || n0 != _peticion) return;
      setState(() {
        _buscando = false;
        _depositoMirado = dl;
        _deposito.text = dl;
        if (tituloBne.isNotEmpty) {
          // El título de esa misma edición manda (como desde la foto).
          _titulo.text = tituloBne;
          _tituloDelCodigo = tituloBne;
          if (anioBne.isNotEmpty) _anio.text = anioBne;
          _problemaCodigo = '';
        } else if (_titulo.text.trim().isEmpty) {
          _problemaCodigo = tr(
            'El Depósito Legal {x} no está en la Biblioteca Nacional como película. Escribe el título.',
            {'x': dl},
          );
        }
      });
    }
    if (_titulo.text.trim().isEmpty) return;
    // Con un título ya escrito, que nadie tenga el código no es un problema: el aviso rojo seguía a la vista con el
    // título puesto y la película encontrada (portable n276).
    if (!discogsRechazaClave && _problemaCodigo.isNotEmpty && _titulo.text != _tituloDelCodigo) {
      setState(() => _problemaCodigo = '');
    }
    final n = ++_peticion;
    setState(() {
      _buscando = true;
      _busqueda = null;
      _elegida = null;
      _parecidos = const {};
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
    if (_portadas.isNotEmpty && r.peliculas.length > 1) await _compararPosteres(n);
  }

  /// «Desde una foto…»: lee el título de la carátula y busca; luego pone primero la película cuyo póster se parece
  /// más a la foto (pedido por el usuario el 24/12/2026).
  Future<void> _desdeFoto() async {
    final f = await reconocerConFotos(context, medio: MedioFoto.pelicula);
    if (f == null || !mounted) return;
    if (f.medio != MedioFoto.pelicula) return abrirConFoto(context, e, f);
    await _conFoto(f);
  }

  /// El código y el Depósito Legal leídos en las fotos (para [AvisoOtroTipo]).
  String _depositoFoto = '', _codigoFoto = '';

  Future<void> _conFoto(ResultadoFotoDisco f) async {
    setState(() {
      // Un código de producto (ni ISBN ni ISSN): al campo, y su título sale de las bases al buscar.
      if (esCodigoProducto(f.codigo)) _codigo.text = f.codigo;
      _depositoFoto = f.depositoLegal;
      _codigoFoto = f.codigo;
      if (f.depositoLegal.isNotEmpty) {
        _deposito.text = normalizarDepositoLegal(f.depositoLegal);
        // Ya se mira aquí abajo: que [_buscar] no lo repita.
        _depositoMirado = _deposito.text;
      }
      _titulo.text = f.album;
      _anio.clear();
      _portadas = f.portadas;
    });
    // Ediciones de España con Depósito Legal: la Biblioteca Nacional da el título y el año de esa edición
    // (pedido por el usuario el 24/12/2026). Si no se leyó título, se usa el suyo; si se leyó, solo si con
    // el leído no sale nada.
    var bneTitulo = '', bneAnio = '';
    if (f.depositoLegal.isNotEmpty) {
      setState(() => _buscando = true);
      try {
        final l = await buscarPorDepositoLegal(f.depositoLegal, tipos: 'g');
        if (l.isNotEmpty && l.first.esVideo) (bneTitulo, bneAnio) = (l.first.titulo, l.first.anio);
      } catch (_) {}
      if (!mounted) return;
      setState(() => _buscando = false);
    }
    // El título de la BNE es el de esa misma edición: manda sobre el leído en las fotos, que en la trasera puede ser
    // cualquier línea («Cuaderno de música…», A55 con la APK 23).
    if (bneTitulo.isNotEmpty) {
      setState(() {
        _titulo.text = bneTitulo;
        _anio.text = bneAnio;
      });
    }
    await _buscar();
    // Si con el título de la BNE no sale nada, se prueba con el leído.
    final leido = f.album.trim();
    if (!mounted || bneTitulo.isEmpty || leido.isEmpty || leido == bneTitulo) return;
    if (_busqueda?.peliculas.isEmpty ?? true) {
      setState(() {
        _titulo.text = leido;
        _anio.clear();
      });
      await _buscar();
    }
  }

  Future<void> _compararPosteres(int n) async {
    final b = _busqueda;
    if (b == null) return;
    setState(() => _comparando = true);
    final fotos = <Uint8List>[];
    for (final ruta in _portadas) {
      try {
        fotos.add(await File(ruta).readAsBytes());
      } catch (_) {}
    }
    final pelis = b.peliculas.take(20).where((x) => x.poster.isNotEmpty).toList();
    final par = fotos.isEmpty
        ? const <String, double>{}
        : await parecidoConCaratulas(fotos, {for (final x in pelis) '${x.id}': imagenTmdb(x.poster, tam: 'w185')});
    if (!mounted || n != _peticion) return;
    final orden = [for (var i = 0; i < b.peliculas.length; i++) (i, b.peliculas[i])];
    orden.sort((x, y) {
      final d = (par['${y.$2.id}'] ?? -1).compareTo(par['${x.$2.id}'] ?? -1);
      return d != 0 ? d : x.$1 - y.$1;
    });
    setState(() {
      _comparando = false;
      _parecidos = {for (final MapEntry(:key, :value) in par.entries) int.parse(key): value};
      _busqueda = BusquedaTmdb([for (final x in orden) x.$2], total: b.total, problema: b.problema);
      _elegida = b.peliculas.isEmpty ? null : 0;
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

  /// «Añadir al catálogo…»: la película como unidad de tipo «Película» en «Películas › Formato». Con «Añadir otra»,
  /// la ventana vuelve a la búsqueda vacía; si no, se cierra.
  Future<void> _anadir() async {
    final f = _ficha;
    if (f == null || !f.valida) return;
    final cifras = _codigo.text.replaceAll(RegExp(r'\D'), '');
    final o = ObjetoFisico(
      nombre: f.pelicula.nombre,
      soporte: soportePelicula,
      notas: notasDeFicha(
        [...f.datos, if (f.reparto.isNotEmpty) (tr('Reparto'), f.reparto.take(6).map((a) => a.nombre).join(', '))],
        enlaces: {'TMDb': f.enlace, if (f.imdb.isNotEmpty) 'IMDb': 'https://www.imdb.com/title/${f.imdb}/'},
        imagen: imagenTmdb(f.pelicula.poster, tam: 'w500'),
        etiquetaImagen: tr('Póster'),
        descripcion: f.sinopsis,
        etiquetaDescripcion: tr('Sinopsis'),
      ),
      codigoBarras: esCodigoProducto(cifras) ? cifras : '',
      grupo: [tr('Películas')],
      formatos: formatosPelicula,
    );
    final otra = await anadirObjetoAlCatalogo(context, e, o);
    if (!mounted || otra == null) return;
    if (!otra) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      ++_peticion;
      _pelicula = null;
      _ficha = null;
      _busqueda = null;
      _elegida = null;
      _buscando = false;
      _titulo.clear();
      _anio.clear();
      _codigo.clear();
      _codigoMirado = '';
      _deposito.clear();
      _depositoMirado = '';
      _problemaCodigo = '';
      _tituloDelCodigo = '';
      _depositoFoto = '';
      _codigoFoto = '';
      _portadas = const [];
      _parecidos = const {};
    });
  }

  Future<void> _guardarPoster() async {
    final f = _ficha;
    if (f == null || f.pelicula.poster.isEmpty) return;
    final carpeta = e.ajustes.carpetaInformes;
    final destino = await dondeGuardar(
      suggestedName: '${f.pelicula.nombre.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_')}.jpg',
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
      final datos = await e.enTarea(
        tr('Descargando el póster…'),
        () => descargarImagen(imagenTmdb(f.pelicula.poster, tam: 'original')),
      );
      await File(ruta).writeAsBytes(datos);
      await devolverAlOriginal(ruta);
      e.ajustes
        ..carpetaInformes = p.dirname(ruta)
        ..guardar();
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(tr('Póster guardado en «{ruta}».', {'ruta': lugarVisible(ruta)}))));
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
                      paso2 ? comillas(_pelicula!.nombre) : tr('Buscar película en TMDb'),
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
                    if (widget.raizDisco != null && hayCatalogoParaAnadir(e))
                      AyudaRaton(
                        mensaje: tr('Leer el disco y añadirlo a un catálogo con el nombre de la película'),
                        child: FilledButton.tonalIcon(
                          key: const ValueKey('anadir-disco-pelicula'),
                          onPressed: () {
                            final ctx = Navigator.of(context, rootNavigator: true).context;
                            final nombre = f.pelicula.nombre;
                            Navigator.pop(context);
                            anadirDiscoACatalogo(ctx, e, widget.raizDisco!, nombre: nombre);
                          },
                          icon: const Icono(Icons.add_to_drive_outlined),
                          label: Text(tr('Añadir el disco al catálogo…')),
                        ),
                      ),
                    if (widget.anadible)
                      AyudaRaton(
                        mensaje: tr('Añadir esta película (DVD, Blu-ray, VHS…) a un catálogo, con sus datos'),
                        child: FilledButton.tonalIcon(
                          key: const ValueKey('anadir-pelicula'),
                          onPressed: _anadir,
                          icon: const Icono(Icons.add),
                          label: Text(tr('Añadir al catálogo…')),
                        ),
                      ),
                    AyudaRaton(
                      mensaje: tr('Exportar los datos de la película (Word, Excel, texto…) o copiarlos todos'),
                      child: BotonExportarTabla(
                        estado: e,
                        titulo: tr('Exportar los datos de la película'),
                        nombreArchivo: f.pelicula.nombre,
                        tabla: (im) => tablaPelicula(f, poster: im),
                        imagen: f.pelicula.poster.isEmpty
                            ? null
                            : () => imagenPngTemporal(imagenTmdb(f.pelicula.poster, tam: 'w342')),
                        textoImagen: tr('Con el póster'),
                      ),
                    ),
                    if (f.pelicula.poster.isNotEmpty)
                      AyudaRaton(
                        mensaje: tr('Guardar el póster en su tamaño original (JPG)'),
                        child: TextButton.icon(
                          onPressed: _guardarPoster,
                          icon: const Icono(Icons.image_outlined),
                          label: Text(tr('Guardar el póster…')),
                        ),
                      ),
                  ],
                  if (paso2)
                    AyudaRaton(
                      mensaje: tr('Volver a los resultados de la búsqueda'),
                      child: TextButton.icon(
                        onPressed: _atras,
                        icon: const Icono(Icons.arrow_back),
                        label: Text(tr('Atrás')),
                      ),
                    ),
                  AyudaRaton(
                    mensaje: tr('Cerrar (Esc)'),
                    child: TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cerrar'))),
                  ),
                  if (!paso2)
                    AyudaRaton(
                      mensaje: tr('Ver los datos de la película elegida (o doble clic en ella)'),
                      child: FilledButton.icon(
                        onPressed: _elegida == null ? null : _siguiente,
                        icon: const Icono(Icons.arrow_forward),
                        label: Text(tr('Siguiente')),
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

  Widget _botonFoto(BuildContext context) => AyudaRaton(
    mensaje: tr('Hacer o elegir una foto de la carátula: TotalTeca lee el título y compara los pósteres'),
    child: OutlinedButton.icon(
      key: const ValueKey('tmdb-foto'),
      onPressed: _buscando ? null : _desdeFoto,
      icon: const Icono(Icons.photo_camera_outlined),
      label: Text(tr('Desde una foto…')),
    ),
  );

  Widget _paso1(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final b = _busqueda;
    final cabecera = <Widget>[
      Text(
        tr(
          'El título sale del nombre o de la etiqueta del disco: cámbialo si hace falta y pulsa Buscar. El año '
          'ayuda a encontrarla, pero no hace falta. Si no sabes el título, escribe el código de barras.',
        ),
      ),
      const SizedBox(height: 10),
      LayoutBuilder(
        builder: (context, lim) {
          // En el móvil en vertical el título iba apretado entre el año y el botón (se leía «chicos del coro»
          // cortado): si es estrecho, el título va solo en su fila y debajo el año y Buscar.
          final titulo = TextField(
            key: const ValueKey('tituloTmdb'),
            controller: _titulo,
            autofocus: !esTactil(context),
            decoration: InputDecoration(labelText: tr('Título'), isDense: true),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _buscar(),
          );
          final anio = SizedBox(
            width: 90,
            child: TextField(
              key: const ValueKey('anioTmdb'),
              controller: _anio,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
              decoration: InputDecoration(labelText: tr('Año'), isDense: true),
              onSubmitted: (_) => _buscar(),
            ),
          );
          final buscar = AyudaRaton(
            mensaje: tr('Buscar en TMDb las películas con este título (Intro)'),
            child: BotonBuscar(
              buscando: _buscando,
              onPressed: _titulo.text.trim().isEmpty && _codigo.text.trim().isEmpty && _deposito.text.trim().isEmpty
                  ? null
                  : _buscar,
            ),
          );
          if (lim.maxWidth < 480) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                titulo,
                const SizedBox(height: 6),
                Row(children: [anio, const Spacer(), buscar]),
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: titulo),
              const SizedBox(width: 8),
              anio,
              const SizedBox(width: 8),
              buscar,
            ],
          );
        },
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 230,
            child: TextField(
              key: const ValueKey('codigoTmdb'),
              controller: _codigo,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: tr('Código de barras (opcional)'),
                helperText: tr('Da el título si no lo sabes'),
                isDense: true,
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _buscar(),
            ),
          ),
          SizedBox(
            width: 230,
            child: TextField(
              key: const ValueKey('depositoTmdb'),
              controller: _deposito,
              decoration: InputDecoration(
                labelText: tr('Depósito legal (opcional)'),
                helperText: tr('Ediciones de España: da el título'),
                hintText: 'B 20278-2005',
                isDense: true,
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _buscar(),
            ),
          ),
          _botonFoto(context),
        ],
      ),
      if (_problemaCodigo.isNotEmpty && !_buscando)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            _problemaCodigo,
            key: const ValueKey('codigo-tmdb-no'),
            style: TextStyle(color: cs.error),
          ),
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
            Text(tr('Comparando tu foto de la carátula con los pósteres…'), style: t.bodySmall),
          ],
        )
      else if (b != null && b.problema.isNotEmpty)
        Text(b.problema, style: TextStyle(color: cs.error))
      else if (b != null)
        Text(
          b.total > b.peliculas.length
              ? tr(
                  'TMDb tiene {total} películas que coinciden; aquí van las {length} primeras. '
                  'Si no está la tuya, añade el año o afina el título.',
                  {'total': miles(b.total), 'length': b.peliculas.length},
                )
              : tr('{x}. Elige la tuya.', {
                  'x': cuenta(b.peliculas.length, 'película encontrada', 'películas encontradas'),
                }),
          style: t.bodySmall,
        ),
      // Es de otro tipo (un disco, un libro…): se dice y se lleva a su ventana (pedido por el usuario el 24/12/2026).
      if (!_buscando)
        AvisoOtroTipo(
          actual: MedioFoto.pelicula,
          estado: e,
          codigo: _codigo.text.trim().isNotEmpty ? _codigo.text.trim() : _codigoFoto,
          deposito: _deposito.text.trim().isNotEmpty ? _deposito.text.trim() : _depositoFoto,
          titulo: _titulo.text.trim(),
          sinResultados: b != null && b.peliculas.isEmpty && b.problema == sinResultadosTmdb,
        ),
      const SizedBox(height: 4),
    ];
    final filas = [for (var i = 0; i < (b?.peliculas.length ?? 0); i++) _fila(context, i, b!.peliculas[i])];
    return LayoutBuilder(
      builder: (context, cons) {
        // La cabecera (con los campos) va con la misma clave en las dos formas: al abrir el teclado en horizontal la
        // ventana se queda baja y pasa a la lista con todo junto; sin la clave el campo se rehacía, perdía el foco y el
        // teclado se escondía (P605 con la APK 17, 24/12/2026).
        final cab = KeyedSubtree(
          key: _claveCabecera,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: cabecera),
        );
        if (cons.maxHeight < 330) return ListView(children: [cab, ...filas]);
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
                    if (i == 0 && (_parecidos[x.id] ?? 0) >= 0.7)
                      Text(
                        tr('El póster que más se parece a tu foto ({x})', {
                          'x': conPorcentaje('${(_parecidos[x.id]! * 100).round()}'),
                        }),
                        style: TextStyle(color: cs.primary, fontWeight: FontWeight.w600),
                      ),
                    Text(x.nombre, style: const TextStyle(fontWeight: FontWeight.w600)),
                    if (x.tituloOriginal.isNotEmpty && x.tituloOriginal != x.titulo)
                      Text(tr('Título original: {tituloOriginal}', {'tituloOriginal': x.tituloOriginal})),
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
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [CircularProgressIndicator(), SizedBox(height: 10), Text(tr('Pidiendo los datos a TMDb…'))],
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
              label: Text(tr('Volver a intentarlo')),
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
                              TextSpan(
                                text: tr('Página en TMDb: '),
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
                Text(tr('Sinopsis'), style: t.titleSmall),
                Text(f.sinopsis),
              ],
              if (f.reparto.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(tr('Reparto'), style: t.titleSmall),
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
        Expanded(
          child: Text(
            tr('Datos e imágenes de TMDb (themoviedb.org). {avisoTmdb}', {'avisoTmdb': avisoTmdb}),
            style: t.bodySmall,
          ),
        ),
      ],
    );
  }
}

/// Logotipo oficial de TMDb («Alt short (blue)» de themoviedb.org/about/logos-attribution, como piden sus
/// condiciones), en assets/logos/tmdb.svg.
class LogoTmdb extends StatelessWidget {
  const LogoTmdb({super.key, this.alto = 16});
  final double alto;

  /// Proporción del logotipo oficial («Alt short (blue)», 273,42 × 35,52).
  static const proporcion = 273.42 / 35.52;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'TMDB',
    child: SvgPicture.asset(
      'assets/logos/tmdb.svg',
      height: alto,
      width: alto * proporcion,
      excludeFromSemantics: true,
    ),
  );
}
