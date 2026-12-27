// TotalTeca 2026 – «Reconocer el disco con fotos»: se hacen (en Android) o se eligen fotos del disco (la parte
// trasera y la portada), TotalTeca lee el código de barras y el texto, propone el código, el número de catálogo,
// el artista y el título (se pueden cambiar o elegir de las líneas leídas) y vuelve a «Buscar disco en MusicBrainz»
// para buscarlo. Las fotos marcadas como portada sirven luego para poner primero la edición cuya carátula se parece.
// La misma ventana sirve para libros (ISBN o ISSN, título y autor) y películas (título), pedido por el usuario el
// 24/12/2026. Desde «Buscar con fotos…» (sin medio) reconoce sola qué es y se puede cambiar con los botones de arriba
// (decidido por el usuario el 24/12/2026, tras la foto de una partitura en la ventana de libros).
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../idioma/idioma.dart';
import '../util/ayuda_raton.dart';
import '../util/codigo_barras.dart';
import '../util/codigo_producto.dart';
import '../util/formato.dart';
import '../util/foto_disco.dart';
import '../util/juegos.dart' show esEditoraJuego, esLineaTecnicaJuego, limpiarTituloJuego, plataformaDeTexto;
import '../util/libros.dart' show codigoLibro, codigosEnTexto, CodigoDepositoLegal, CodigoIsbn, CodigoIssn;
import '../util/tactil.dart';
import 'acciones.dart' show confirmar;
import 'dialogo_movible.dart';
import 'emoji.dart';

export '../util/foto_disco.dart' show MedioFoto;

/// Lo que se ha sacado de las fotos para buscar el disco.
class ResultadoFotoDisco {
  const ResultadoFotoDisco({
    this.codigo = '',
    this.catalogo = '',
    this.depositoLegal = '',
    this.artista = '',
    this.album = '',
    this.pistas = 0,
    this.portadas = const [],
    this.medio = MedioFoto.disco,
  });

  /// Qué es: dice qué ventana lo busca (MusicBrainz, TMDb o libros).
  final MedioFoto medio;
  final String codigo, catalogo, depositoLegal, artista, album;

  /// Canciones leídas en la parte trasera (para poner primero las ediciones con ese número de pistas).
  final int pistas;

  /// Fotos de la portada (rutas), para compararlas con las carátulas.
  final List<String> portadas;
}

enum _Estado { leyendo, lista }

class _Foto {
  _Foto(this.ruta);
  final String ruta;
  _Estado estado = _Estado.leyendo;
  String codigo = '';
  TextoFoto? texto;
  String problema = '';
  bool portada = false;
}

/// Abre la ventana de las fotos (en el móvil, a pantalla completa). null = cancelada.
Future<ResultadoFotoDisco?> reconocerDiscoConFotos(BuildContext context) => reconocerConFotos(context);

/// Lo mismo para un libro o una película: en [ResultadoFotoDisco], [codigo] es el ISBN o ISSN, [album] el título y
/// [artista] el autor.
///
/// Con [medio] null («Buscar con fotos…») TotalTeca deduce qué es por las fotos. Con [cambiar], los botones de
/// arriba dejan elegir otro tipo: el resultado lo dice en [ResultadoFotoDisco.medio].
Future<ResultadoFotoDisco?> reconocerConFotos(
  BuildContext context, {
  MedioFoto? medio = MedioFoto.disco,
  bool cambiar = true,
}) => mostrarDialogo<ResultadoFotoDisco>(
  context: context,
  builder: (_) => DialogoFotoDisco(medio: medio, cambiar: cambiar),
);

class DialogoFotoDisco extends StatefulWidget {
  const DialogoFotoDisco({super.key, this.medio = MedioFoto.disco, this.cambiar = true});

  /// null = lo deduce TotalTeca por las fotos.
  final MedioFoto? medio;

  /// Si se ofrecen los botones para elegir el tipo (disco, película, libro).
  final bool cambiar;

  @override
  State<DialogoFotoDisco> createState() => _DialogoFotoDiscoState();
}

class _DialogoFotoDiscoState extends State<DialogoFotoDisco> {
  /// En un libro: el código de barras leído no es un ISBN ni un ISSN (es de un producto: partituras, cuadernos…).
  String _codigoNoLibro = '';

  /// Lo que se busca ahora; [_aMano]: lo eligió el usuario (ya no cambia solo); [_adivinado]: lo que dicen las fotos.
  late MedioFoto _medio = widget.medio ?? MedioFoto.disco;
  bool _aMano = false;
  MedioAdivinado _adivinado = (medio: null, producto: false);

  /// Lo que dicen las bases (BNE, UPCitemdb, Discogs) de cada código de producto (null = ninguna lo tiene; sin la
  /// clave, aún se está mirando: [_mirando]). Ver [_mirarCodigo].
  final Map<String, ProductoCodigo?> _productos = {};
  final Set<String> _mirando = {};

  /// El código de producto leído (ni ISBN ni ISSN) y lo que dicen de él las bases.
  String _codigoProducto = '';
  ProductoCodigo? get _producto => _productos[_codigoProducto];
  final List<_Foto> _fotos = [];
  final _codigo = TextEditingController(),
      _catalogo = TextEditingController(),
      _deposito = TextEditingController(),
      _artista = TextEditingController(),
      _album = TextEditingController();

  /// Campos que el usuario ha cambiado a mano: ya no se rellenan solos.
  final Set<TextEditingController> _tocados = {};
  bool _camara = false, _camaraCompleta = false;
  String _aviso = '';
  int _pistas = 0;

  @override
  void initState() {
    super.initState();
    hayCamara().then((v) {
      if (mounted) setState(() => _camara = v);
    });
    hayCamaraCompleta().then((v) {
      if (mounted) setState(() => _camaraCompleta = v);
    });
  }

  @override
  void dispose() {
    for (final c in [_codigo, _catalogo, _deposito, _artista, _album]) {
      c.dispose();
    }
    limpiarFotos();
    super.dispose();
  }

  /// Cambia lo que se busca: los campos que no se han escrito a mano se vuelven a rellenar para ese tipo.
  void _ponerMedio(MedioFoto m) {
    if (m == _medio) return;
    _medio = m;
    for (final c in [_codigo, _catalogo, _deposito, _artista, _album]) {
      if (!_tocados.contains(c)) c.clear();
    }
  }

  void _elegirMedio(MedioFoto m) => setState(() {
    _aMano = true;
    _ponerMedio(m);
    _rellenar();
  });

  /// Los campos que tiene cada medio.
  List<TextEditingController> get _usados => switch (_medio) {
    MedioFoto.disco => [_codigo, _catalogo, _deposito, _artista, _album],
    MedioFoto.libro => [_codigo, _album, _artista],
    MedioFoto.pelicula => [_codigo, _album, _deposito],
    MedioFoto.juego => [_codigo, _album, _artista, _deposito],
  };

  bool get _leyendo => _fotos.any((f) => f.estado == _Estado.leyendo);

  bool get _puedeBuscar => !_leyendo && _usados.any((c) => c.text.trim().isNotEmpty);

  /// La cámara con todos sus modos (macro…) y luego la galería para elegir la foto hecha.
  Future<void> _camaraConModos() async {
    try {
      final r = await camaraCompleta();
      if (r.isNotEmpty) _anadir(r);
    } catch (e) {
      _avisar(tr('No se ha podido abrir la cámara ({x}).', {'x': e}));
    }
  }

  Future<void> _hacerFoto() async {
    try {
      final r = await hacerFoto();
      if (r != null) _anadir([r]);
    } on SinPermisoCamara catch (e) {
      if (!e.siempre) {
        _avisar(
          tr(
            'Sin permiso para usar la cámara. Puedes elegir una imagen o volver a tocar «Hacer una foto» y permitirlo.',
          ),
        );
      } else if (mounted &&
          await confirmar(
            context,
            tr('Permiso de la cámara'),
            tr(
              'Para hacer fotos, TotalTeca necesita el permiso de la cámara, y Android ya no vuelve a preguntarlo. '
              'Puedes darlo en los ajustes de TotalTeca: Permisos › Cámara › «Permitir solo mientras se usa la app».',
            ),
            si: tr('Abrir los ajustes'),
            no: tr('Cancelar'),
          )) {
        await abrirAjustesDeLaApp();
      }
    } catch (e) {
      _avisar(tr('No se ha podido abrir la cámara ({x}).', {'x': e}));
    }
  }

  Future<void> _elegir() async {
    try {
      _anadir(await elegirFotos());
    } catch (e) {
      _avisar(tr('No se han podido abrir las imágenes ({x}).', {'x': e}));
    }
  }

  void _avisar(String s) {
    if (mounted) setState(() => _aviso = s);
  }

  void _anadir(List<String> rutas) {
    if (rutas.isEmpty || !mounted) return;
    final nuevas = [for (final r in rutas) _Foto(r)];
    setState(() {
      _aviso = '';
      _fotos.addAll(nuevas);
    });
    for (final f in nuevas) {
      _leer(f);
    }
  }

  Future<void> _leer(_Foto f) async {
    try {
      final bytes = await File(f.ruta).readAsBytes();
      final res = await Future.wait<Object?>([
        leerCodigoBarrasDeArchivo(bytes),
        leerTextoFoto(f.ruta).catchError((Object e) {
          f.problema = e is ProblemaTexto ? e.mensaje : '$e';
          return null;
        }),
      ]);
      f.codigo = (res[0] as String?) ?? '';
      f.texto = res[1] as TextoFoto?;
    } catch (e) {
      f.problema = tr('No se ha podido leer la imagen ({x}).', {'x': e});
    }
    if (!mounted) return;
    setState(() {
      f.estado = _Estado.lista;
      // La primera foto sin código de barras se toma por la portada (se puede cambiar).
      // Una foto con ISBN, ISSN o Depósito Legal escritos es la página de créditos o la trasera, no la portada: si se
      // marcaba sola, su texto acababa en el título y el autor (página de créditos, portable n279).
      final sinCodigo = f.codigo.isEmpty || _medio == MedioFoto.pelicula;
      final conCodigoEscrito = codigosEnTexto(f.texto?.lineas.map((l) => l.texto).join('\n') ?? '').isNotEmpty;
      if (sinCodigo && !conCodigoEscrito && !_fotos.any((o) => o.portada) && f.problema.isEmpty) f.portada = true;
      _rellenar();
    });
  }

  /// Rellena los campos que no se han tocado con lo leído en todas las fotos.
  void _rellenar() {
    final listas = _fotos.where((f) => f.estado == _Estado.lista).toList();
    // Para artista y título cuentan primero las portadas (sus letras grandes son el título).
    final textos = [
      for (final f in listas.where((f) => f.portada)) ?f.texto,
      for (final f in listas.where((f) => !f.portada)) ?f.texto,
    ];
    _adivinado = listas.isEmpty
        ? (medio: null, producto: false)
        : adivinarMedio([for (final f in listas) f.codigo], textos);
    // Un código de producto (ni ISBN ni ISSN): se busca qué es y su título en la BNE, UPCitemdb y Discogs. Sin más
    // pistas, su tipo decide (un DVD con solo su código de barras se buscaba como disco y TMDb, que solo busca por
    // título, buscaba «edia s.»: A55 con la APK 18 y 19, 24/12/2026).
    // Si el código de barras no se pudo leer de la foto, sirven sus cifras escritas debajo (leídas como texto).
    final escrito = analizarTexto(textos).codigo;
    _codigoProducto = [
      ...listas.map((f) => f.codigo),
      escrito,
    ].firstWhere((c) => c.isNotEmpty && codigoLibro(c) == null, orElse: () => '');
    if (_codigoProducto.isNotEmpty && !_productos.containsKey(_codigoProducto)) _mirarCodigo(_codigoProducto);
    final producto = _producto;
    if (_adivinado.producto && producto?.medio != null) _adivinado = (medio: producto!.medio, producto: false);
    // «Buscar con fotos…»: pasa solo al tipo que dicen las fotos, mientras no se haya elegido otro a mano.
    final adivinado = _adivinado.medio;
    if (widget.medio == null && !_aMano && adivinado != null) _ponerMedio(adivinado);
    final d = analizarTexto(textos);
    // Para el título, el artista y el autor: de las fotos con código de barras (que no sean la portada), solo las
    // letras grandes ([soloLetrasGrandes]); el código, el D.L. y el número de catálogo se leen de todo.
    final textosTitulo = [
      for (final f in listas.where((f) => f.portada)) ?f.texto,
      for (final f in listas.where((f) => !f.portada))
        if (f.texto case final t?) f.codigo.isEmpty ? t : soloLetrasGrandes(t),
    ];
    void poner(TextEditingController c, String v) {
      if (!_tocados.contains(c) && v.isNotEmpty) c.text = v;
    }

    switch (_medio) {
      case MedioFoto.disco:
        final codigo = listas.map((f) => f.codigo).firstWhere((c) => c.isNotEmpty, orElse: () => d.codigo);
        poner(_codigo, codigo);
        poner(_catalogo, d.catalogo);
        poner(_deposito, d.depositoLegal);
        // Lo que dicen las bases del código manda; si no, lo leído en las fotos.
        final p = producto?.medio == MedioFoto.disco ? producto : null;
        // Artista y álbum sin referencias («KeT. 060»), empresas ni créditos (P605 con la APK 20).
        final dm = analizarTexto(sinLineasDeCreditos(textosTitulo, musica: true));
        poner(_artista, p != null && p.artista.isNotEmpty ? p.artista : dm.artista);
        poner(_album, p?.titulo ?? dm.album);
        _pistas = d.pistas.length;
      case MedioFoto.libro:
        // El ISBN o ISSN: del código de barras o, si no, escrito en la contracubierta o en los créditos.
        final leido = listas
            .map((f) => codigoLibro(f.codigo))
            .nonNulls
            .followedBy(codigosEnTexto([for (final t in textos) t.lineas.map((l) => l.texto).join('\n')].join('\n')));
        // Si el código de barras se lee pero no es de libro (no empieza por 978, 979 ni 977), se dice: antes el campo
        // quedaba vacío sin explicación y parecía que no se había leído (P605 con la APK 17, 24/12/2026).
        _codigoNoLibro = leido.isEmpty
            ? listas.map((f) => f.codigo).firstWhere((c) => c.isNotEmpty && codigoLibro(c) == null, orElse: () => '')
            : '';
        poner(_codigo, switch (leido.firstOrNull) {
          CodigoIsbn(:final isbn13) => isbn13,
          CodigoIssn(:final issn) => issn,
          CodigoDepositoLegal(:final deposito) => deposito,
          null => '',
        });
        // En la portada de un libro las letras más grandes son casi siempre el título; las siguientes, el autor.
        // Sin las líneas de créditos («SBN:», «D.L.: …», números sueltos), que no son ni lo uno ni lo otro.
        // Con un ISBN, ISSN o Depósito Legal leído, el título y el autor los da la base: lo leído en la contracubierta
        // o en los créditos acababa en el sitio que no era (pedido por el usuario en la portable n278). Solo una foto
        // marcada como «Portada» los propone.
        final soloPortada = leido.isNotEmpty;
        final textosLibro = soloPortada ? [for (final f in listas.where((f) => f.portada)) ?f.texto] : textosTitulo;
        final dl = analizarTexto(sinLineasDeCreditos(textosLibro));
        poner(_album, dl.artista);
        poner(_artista, dl.album);
      case MedioFoto.pelicula:
        // Sin «Ref. 080», números sueltos ni créditos: no son el título (P605 con la APK 18, 24/12/2026).
        // El título que dan las bases por el código de barras manda (TMDb solo busca por título).
        final p = producto != null && producto.medio != MedioFoto.disco && producto.medio != MedioFoto.libro
            ? producto
            : null;
        poner(_codigo, _codigoProducto);
        // En la foto del código de barras (la trasera) las palabras de menos de 4 letras son siglas de la dirección
        // o del sello («BCN»: A55 con la APK 21), no el título.
        final paraTitulo = [
          for (final f in listas.where((f) => f.portada))
            if (f.texto case final t?) f.codigo.isEmpty ? t : _sinPalabrasCortas(t),
          for (final f in listas.where((f) => !f.portada))
            if (f.texto case final t?) f.codigo.isEmpty ? t : _sinPalabrasCortas(soloLetrasGrandes(t)),
        ];
        poner(_album, p?.titulo ?? analizarTexto(sinLineasDeCreditos(paraTitulo, pelicula: true)).artista);
        poner(_deposito, d.depositoLegal);
      case MedioFoto.juego:
        // Título: el que dan las bases por el código de barras o, si no, las letras más grandes de la carátula, sin
        // la consola, el PEGI ni las líneas técnicas. Consola: la que se nombre en cualquier foto («PlayStation 2»).
        final p = producto?.medio == MedioFoto.juego ? producto : null;
        poner(_codigo, _codigoProducto);
        final todo = [for (final t in textos) t.lineas.map((l) => l.texto).join('\n')].join('\n');
        poner(_artista, plataformaDeTexto(todo)?.nombre ?? '');
        final paraTitulo = [
          for (final f in [...listas.where((f) => f.portada), ...listas.where((f) => !f.portada)])
            if (f.texto case final t?)
              _sinLineasDeJuego(f.codigo.isEmpty ? t : _sinPalabrasCortas(f.portada ? t : soloLetrasGrandes(t))),
        ];
        poner(
          _album,
          p != null
              ? limpiarTituloJuego(p.titulo)
              : analizarTexto(sinLineasDeCreditos(paraTitulo, pelicula: true)).artista,
        );
        poner(_deposito, d.depositoLegal);
    }
  }

  /// Sin las líneas que nombran la consola o la edad («PlayStation 2», «PEGI 12», «Nintendo DS™»…).
  static TextoFoto _sinLineasDeJuego(TextoFoto t) => TextoFoto(
    [
      for (final l in t.lineas)
        if (!esLineaTecnicaJuego(l.texto) && !esEditoraJuego(l.texto)) l,
    ],
    ancho: t.ancho,
    alto: t.alto,
  );

  static TextoFoto _sinPalabrasCortas(TextoFoto t) => TextoFoto(
    [
      for (final l in t.lineas)
        if (RegExp(r'\p{L}', unicode: true).allMatches(l.texto).length >= 4) l,
    ],
    ancho: t.ancho,
    alto: t.alto,
  );

  Future<void> _mirarCodigo(String codigo) async {
    if (!_mirando.add(codigo)) return;
    ProductoCodigo? p;
    try {
      p = await buscarProductoPorCodigo(codigo);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _mirando.remove(codigo);
      _productos[codigo] = p;
      _rellenar();
    });
  }

  void _quitar(_Foto f) => setState(() {
    _fotos.remove(f);
    _rellenar();
  });

  void _buscar() {
    // Que se esconda el teclado al buscar (en el móvil tapaba los resultados; pedido por el usuario el 24/12/2026).
    FocusManager.instance.primaryFocus?.unfocus();
    if (!_puedeBuscar) return;
    // Un código de barras escrito en el campo del Depósito Legal (12 o 13 cifras) se toma como código (A55 con la
    // APK 20: no había campo para el código en películas y el usuario lo puso ahí).
    // Lo mismo en el título de una película o un libro (pegado en el campo que no era).
    for (final c in [_deposito, if (_medio != MedioFoto.disco) _album]) {
      final cifras = c.text.replaceAll(RegExp(r'[\s-]'), '');
      if (RegExp(r'^\d{12,13}$').hasMatch(cifras) && _codigo.text.trim().isEmpty) {
        _codigo.text = cifras;
        c.clear();
      }
    }
    Navigator.pop(
      context,
      ResultadoFotoDisco(
        codigo: _codigo.text.trim(),
        catalogo: _catalogo.text.trim(),
        depositoLegal: _deposito.text.trim(),
        artista: _artista.text.trim(),
        album: _album.text.trim(),
        pistas: _pistas,
        medio: _medio,
        portadas: [
          for (final f in _fotos)
            if (f.portada) f.ruta,
        ],
      ),
    );
  }

  /// Todas las líneas leídas (sin repetir), para elegirlas como artista, título o número de catálogo.
  List<String> get _lineas {
    final vistas = <String>{};
    return [
      for (final f in _fotos)
        for (final l in f.texto?.lineas ?? const <LineaTexto>[])
          if (l.texto.trim().length > 1 &&
              !(_medio != MedioFoto.disco && esLineaDeCreditos(l.texto)) &&
              // Ni «Audio: V.O. Francés 5.1», «DVD9 - Color», «PAL. Zona 2…» ni «Para todos los públicos»: no son el
              // título (portable n276); en juegos tampoco la consola, el PEGI ni la editora.
              !(_medio == MedioFoto.pelicula && esLineaTecnicaPelicula(l.texto)) &&
              !(_medio == MedioFoto.juego && (esLineaTecnicaJuego(l.texto) || esEditoraJuego(l.texto))) &&
              vistas.add(l.texto.trim()))
            l.texto.trim(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final tam = MediaQuery.sizeOf(context);
    final movil = tam.shortestSide < 600 && esTactil(context);
    final cuerpo = Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (movil)
                IconButton(
                  tooltip: tr('Volver sin buscar'),
                  onPressed: () => Navigator.pop(context),
                  icon: const Icono(Icons.arrow_back),
                ),
              const Icono(Icons.photo_camera_outlined),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  switch (_medio) {
                    _ when widget.medio == null && _fotos.isEmpty && !_aMano => tr('Buscar con fotos'),
                    MedioFoto.disco => tr('Reconocer el disco con fotos'),
                    MedioFoto.libro => tr('Reconocer el libro con fotos'),
                    MedioFoto.pelicula => tr('Reconocer la película con fotos'),
                    MedioFoto.juego => tr('Reconocer el juego con fotos'),
                  },
                  style: t.titleLarge,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(child: _contenido(context)),
          const SizedBox(height: 10),
          OverflowBar(
            alignment: MainAxisAlignment.end,
            overflowAlignment: OverflowBarAlignment.end,
            spacing: 8,
            children: [
              TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancelar'))),
              AyudaRaton(
                mensaje: switch (_medio) {
                  MedioFoto.disco => tr(
                    'Buscar en MusicBrainz con estos datos (primero el código de barras, si lo hay)',
                  ),
                  MedioFoto.libro => tr('Buscar el libro con estos datos (primero el ISBN, si lo hay)'),
                  MedioFoto.pelicula => tr(
                    'Buscar la película en TMDb con estos datos (el código de barras da el título)',
                  ),
                  MedioFoto.juego => tr('Buscar el juego con estos datos (el código de barras da el título)'),
                },
                child: FilledButton.icon(
                  key: const ValueKey('buscar-foto'),
                  onPressed: _puedeBuscar ? _buscar : null,
                  icon: const Icono(Icons.search),
                  label: Text(tr('Buscar')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    if (movil) {
      return Dialog.fullscreen(child: SafeArea(child: cuerpo));
    }
    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: SizedBox(
        width: (tam.width - 40).clamp(0, 760).toDouble(),
        height: (tam.height - 40).clamp(0, 700).toDouble(),
        child: cuerpo,
      ),
    );
  }

  Widget _contenido(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final lineas = _lineas;
    return ListView(
      children: [
        if (widget.cambiar) ...[_selectorMedio(context), const SizedBox(height: 8)],
        Text(switch (_medio) {
          _ when widget.medio == null && _fotos.isEmpty && !_aMano => tr(
            'Haz o elige fotos de un disco, una película, un libro, una revista o un juego: la parte de atrás (con el '
            'código de barras) y la portada. TotalTeca reconoce qué es, propone los datos y lo busca donde corresponde '
            '(MusicBrainz, TMDb, las bases de libros o las de juegos). Si se equivoca, toca arriba el tipo correcto.',
          ),
          MedioFoto.disco => tr(
            'Haz o elige fotos del disco: la parte de atrás (con el código de barras y las canciones) y la portada. '
            'TotalTeca lee el código de barras y el texto, propone los datos y los busca en MusicBrainz. Puedes '
            'cambiarlos antes de buscar.',
          ),
          MedioFoto.libro => tr(
            'Haz o elige fotos del libro o de la revista: la contracubierta (con el código de barras o el ISBN), la '
            'página de créditos y la portada. TotalTeca lee el código y el texto, propone los datos y los busca. '
            'Puedes cambiarlos antes de buscar.',
          ),
          MedioFoto.juego => tr(
            'Haz o elige fotos del juego: la carátula, la parte de atrás de la caja (con el código de barras) o el '
            'cartucho o el disco. TotalTeca lee el código, el título y la consola, y los busca en las bases de juegos. '
            'Puedes cambiarlos antes de buscar.',
          ),
          MedioFoto.pelicula => tr(
            'Haz o elige una foto de la carátula de la película (y, si quieres, del código de barras). TotalTeca lee el '
            'título, lo busca en TMDb y pone primero la película cuyo póster se parece más a tu foto. También puedes '
            'escribir abajo el código de barras o el título sin hacer ninguna foto.',
          ),
        }),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (_camara)
              FilledButton.tonalIcon(
                key: const ValueKey('hacer-foto'),
                onPressed: _hacerFoto,
                icon: const Icono(Icons.photo_camera_outlined),
                label: Text(tr('Hacer una foto')),
              ),
            if (_camaraCompleta)
              AyudaRaton(
                mensaje: tr(
                  'Abre la cámara del aparato con todos sus modos (macro para el código de barras y la letra pequeña, '
                  'zoom…). Haz la foto y vuelve a TotalTeca con Atrás: se abre la galería para tocar la foto hecha.',
                ),
                child: FilledButton.tonalIcon(
                  key: const ValueKey('camara-completa'),
                  onPressed: _camaraConModos,
                  icon: const Icono(Icons.camera_enhance_outlined),
                  label: Text(tr('Cámara con todos sus modos')),
                ),
              ),
            FilledButton.tonalIcon(
              key: const ValueKey('elegir-fotos'),
              onPressed: _elegir,
              icon: const Icono(Icons.photo_library_outlined),
              label: Text(Platform.isAndroid ? tr('Elegir de la galería…') : tr('Elegir imágenes…')),
            ),
          ],
        ),
        if (_aviso.isNotEmpty) ...[const SizedBox(height: 8), Text(_aviso, style: TextStyle(color: cs.error))],
        const SizedBox(height: 10),
        for (final f in _fotos) _filaFoto(context, f),
        // Los campos se ven desde el principio: se puede escribir el código de barras o el título sin hacer ninguna
        // foto (pedido por el usuario el 24/12/2026, A55 con la APK 20).
        if (_fotos.isNotEmpty || widget.medio != null || _aMano) ...[
          const SizedBox(height: 12),
          Text(tr('Datos para buscar'), style: t.titleSmall),
          const SizedBox(height: 6),
          _campos(context),
          ..._avisoProducto(context),
          if (_medio == MedioFoto.libro && _codigoNoLibro.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                tr(
                  'El código {x} no es de un libro (los ISBN empiezan por 978 o 979). Escribe el título y el autor o haz una '
                  'foto de la página de créditos, por si trae el ISBN.',
                  {'x': _codigoNoLibro},
                ),
                key: const ValueKey('codigo-no-libro'),
                style: t.bodySmall?.copyWith(color: cs.error),
              ),
            ),
          ..._otroTipo(context),
          if (_pistas > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                tr('{x} leídas en la parte de atrás: primero irán las ediciones con ese número de pistas.', {
                  'x': cuenta(_pistas, 'canción', 'canciones'),
                }),
                style: t.bodySmall,
              ),
            ),
          if (lineas.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(switch ((_medio, esTactil(context))) {
              (MedioFoto.disco, true) => tr(
                'Texto leído (toca una línea para usarla como artista, título o número de catálogo)',
              ),
              (MedioFoto.disco, false) => tr(
                'Texto leído (haz clic en una línea para usarla como artista, título o número de catálogo)',
              ),
              (MedioFoto.libro, true) => tr('Texto leído (toca una línea para usarla como título o autor)'),
              (MedioFoto.libro, false) => tr('Texto leído (haz clic en una línea para usarla como título o autor)'),
              (MedioFoto.pelicula, true) => tr('Texto leído (toca una línea para usarla como título)'),
              (MedioFoto.pelicula, false) => tr('Texto leído (haz clic en una línea para usarla como título)'),
              (MedioFoto.juego, true) => tr('Texto leído (toca una línea para usarla como título o consola)'),
              (MedioFoto.juego, false) => tr('Texto leído (haz clic en una línea para usarla como título o consola)'),
            }, style: t.titleSmall),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [for (final l in lineas) _lineaElegible(l)]),
          ],
        ],
      ],
    );
  }

  static String _nombreMedio(MedioFoto m) => switch (m) {
    MedioFoto.disco => tr('Disco'),
    MedioFoto.pelicula => tr('Película'),
    MedioFoto.libro => tr('Libro o revista'),
    MedioFoto.juego => tr('Juego'),
  };

  static IconData _iconoMedio(MedioFoto m) => switch (m) {
    MedioFoto.disco => Icons.album_outlined,
    MedioFoto.pelicula => Icons.local_movies_outlined,
    MedioFoto.libro => Icons.menu_book_outlined,
    MedioFoto.juego => Icons.sports_esports_outlined,
  };

  /// Los botones de arriba: qué se busca (marcado el que ha reconocido TotalTeca o el de esta ventana).
  Widget _selectorMedio(BuildContext context) {
    final estrecho = MediaQuery.sizeOf(context).width < 420;
    return Align(
      alignment: Alignment.centerLeft,
      child: SegmentedButton<MedioFoto>(
        showSelectedIcon: false,
        segments: [
          for (final m in MedioFoto.ordenBotones)
            ButtonSegment(
              value: m,
              // En el móvil en vertical no caben los cuatro con icono.
              icon: estrecho ? null : Icono(_iconoMedio(m)),
              label: Text(
                estrecho && m == MedioFoto.libro ? tr('Libro') : _nombreMedio(m),
                key: ValueKey('medio-${m.name}'),
              ),
            ),
        ],
        selected: {_medio},
        onSelectionChanged: (v) => _elegirMedio(v.first),
      ),
    );
  }

  /// Qué dicen las bases del código de barras de producto: de dónde sale el título o, en películas, que no lo tiene
  /// ninguna y que hace falta una foto de la portada (TMDb solo busca por título).
  List<Widget> _avisoProducto(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    if (_codigoProducto.isEmpty || _mirando.contains(_codigoProducto) || !_productos.containsKey(_codigoProducto)) {
      return const [];
    }
    final p = _producto;
    if (p != null) {
      return [
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            tr('Según {base}, el código de barras {x} es: «{t}».', {
              'base': p.base,
              'x': _codigoProducto,
              't': [p.artista, p.titulo].where((x) => x.isNotEmpty).join(' - '),
            }),
            key: const ValueKey('codigo-producto-encontrado'),
            style: t.bodySmall,
          ),
        ),
      ];
    }
    if (_medio != MedioFoto.pelicula) return const [];
    return [
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
          discogsRechazaClave
              ? tr(
                  'Discogs no acepta la clave guardada (puede estar mal copiada). Revísala en el menú de opciones → '
                  '«Clave de Discogs».',
                )
              : productoSinComprobar(_codigoProducto)
              ? tr(
                  'No se ha podido mirar el código {x} (las bases no contestan o se ha pasado el límite del día). '
                  'Haz una foto de la portada o escribe el título.',
                  {'x': _codigoProducto},
                )
              : avisoProductoNoEsta(_codigoProducto),
          key: const ValueKey('codigo-producto-no'),
          style: t.bodySmall?.copyWith(color: cs.error),
        ),
      ),
    ];
  }

  /// Lo que dicen las fotos cuando no es lo que se busca: en «Buscar con fotos…», qué ha reconocido; en la ventana
  /// de un tipo, «Parece…» con un botón para buscarlo como lo otro (y con un código de producto en la de libros,
  /// botones para probarlo como disco o película).
  List<Widget> _otroTipo(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final a = _adivinado;
    final listo = _fotos.isNotEmpty && !_leyendo;
    if (!listo) return const [];
    Widget boton(MedioFoto m) => TextButton.icon(
      key: ValueKey('buscar-como-${m.name}'),
      onPressed: () => _elegirMedio(m),
      icon: Icono(_iconoMedio(m), size: 18),
      label: Text(switch (m) {
        MedioFoto.disco => tr('Buscarlo como disco'),
        MedioFoto.pelicula => tr('Buscarlo como película'),
        MedioFoto.libro => tr('Buscarlo como libro o revista'),
        MedioFoto.juego => tr('Buscarlo como juego'),
      }),
    );
    if (widget.medio == null && !_aMano) {
      final texto = _mirando.isNotEmpty
          ? tr('Buscando el código de barras en las bases (Biblioteca Nacional, UPCitemdb…) para saber qué es…')
          : a.producto
          ? tr(
              'El código de barras no es de un libro ni de una revista y el texto no dice qué es: se busca como disco. '
              'Si es otra cosa, toca arriba su tipo.',
            )
          : a.medio == null
          ? tr('No se ha podido saber qué es: elige arriba el tipo o escribe los datos.')
          : tr('TotalTeca cree que es: {x}. Si no lo es, toca arriba el tipo correcto.', {'x': _nombreMedio(a.medio!)});
      return [
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(texto, key: const ValueKey('medio-reconocido'), style: t.bodySmall),
        ),
      ];
    }
    if (!widget.cambiar) return const [];
    if (_medio == MedioFoto.libro && _codigoNoLibro.isNotEmpty) {
      return [
        Wrap(spacing: 4, children: [boton(MedioFoto.disco), boton(MedioFoto.pelicula), boton(MedioFoto.juego)]),
      ];
    }
    final otro = a.medio;
    if (otro == null || otro == _medio || a.producto) return const [];
    return [
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          children: [
            Text(
              tr('Las fotos parecen de: {x}.', {'x': _nombreMedio(otro)}),
              key: const ValueKey('parece-otro'),
              style: t.bodySmall,
            ),
            boton(otro),
          ],
        ),
      ),
    ];
  }

  Widget _filaFoto(BuildContext context, _Foto f) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final lineas = f.texto?.lineas.length ?? 0;
    final estado = switch (f.estado) {
      _Estado.leyendo => tr('Leyendo el código de barras y el texto…'),
      _Estado.lista => [
        if (f.codigo.isNotEmpty) tr('Código de barras: {x}', {'x': f.codigo}),
        if (f.texto != null) lineas == 0 ? tr('Sin texto') : cuenta(lineas, 'línea de texto', 'líneas de texto'),
        if (f.codigo.isEmpty && f.texto == null && f.problema.isEmpty) tr('Sin código de barras'),
        if (f.problema.isNotEmpty) f.problema,
      ].join(' · '),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Image.file(
              File(f.ruta),
              width: 64,
              height: 64,
              fit: BoxFit.cover,
              cacheWidth: 128,
              errorBuilder: (_, _, _) => Container(width: 64, height: 64, color: cs.surfaceContainerHighest),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  f.ruta.split(RegExp(r'[\\/]')).last,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (f.estado == _Estado.leyendo)
                  const Padding(padding: EdgeInsets.symmetric(vertical: 4), child: LinearProgressIndicator()),
                Text(estado, style: t.bodySmall?.copyWith(color: f.problema.isNotEmpty ? cs.error : null)),
              ],
            ),
          ),
          const SizedBox(width: 6),
          AyudaRaton(
            mensaje: switch (_medio) {
              MedioFoto.disco => tr(
                'Es la portada: se compara con las carátulas para poner primero la edición que más se parece',
              ),
              MedioFoto.libro => tr(
                'Es la portada: se compara con las de los resultados para poner primero la que más se parece',
              ),
              MedioFoto.pelicula => tr(
                'Es la carátula: se compara con los pósteres para poner primero la película que más se parece',
              ),
              MedioFoto.juego => tr(
                'Es la carátula: se compara con las de los resultados para poner primero el juego que más se parece',
              ),
            },
            child: FilterChip(
              label: Text(tr('Portada')),
              selected: f.portada,
              showCheckmark: !esTactil(context),
              onSelected: f.estado == _Estado.leyendo
                  ? null
                  : (v) => setState(() {
                      f.portada = v;
                      _rellenar();
                    }),
            ),
          ),
          IconButton(tooltip: tr('Quitar esta foto'), onPressed: () => _quitar(f), icon: const Icono(Icons.close)),
        ],
      ),
    );
  }

  Widget _campos(BuildContext context) {
    Widget campo(TextEditingController c, String etiqueta, {Key? key, TextInputType? teclado}) => TextField(
      key: key,
      controller: c,
      keyboardType: teclado,
      decoration: InputDecoration(labelText: etiqueta, isDense: true),
      onChanged: (_) => setState(() => _tocados.add(c)),
      onSubmitted: (_) => _buscar(),
    );
    final campos = switch (_medio) {
      MedioFoto.disco => [
        campo(
          _codigo,
          tr('Código de barras (EAN o UPC)'),
          key: const ValueKey('foto-codigo'),
          teclado: TextInputType.number,
        ),
        campo(_catalogo, tr('Número de catálogo'), key: const ValueKey('foto-catalogo')),
        campo(_deposito, tr('Depósito legal (discos de España)'), key: const ValueKey('foto-deposito')),
        const SizedBox(),
        campo(_artista, tr('Artista'), key: const ValueKey('foto-artista')),
        campo(_album, tr('Álbum'), key: const ValueKey('foto-album')),
      ],
      MedioFoto.libro => [
        campo(_codigo, tr('ISBN, ISSN o depósito legal'), key: const ValueKey('foto-codigo')),
        const SizedBox(),
        campo(_album, tr('Título'), key: const ValueKey('foto-album')),
        campo(_artista, tr('Autor'), key: const ValueKey('foto-artista')),
      ],
      MedioFoto.pelicula => [
        campo(
          _codigo,
          tr('Código de barras (EAN o UPC)'),
          key: const ValueKey('foto-codigo'),
          teclado: TextInputType.number,
        ),
        const SizedBox(),
        campo(_album, tr('Título'), key: const ValueKey('foto-album')),
        campo(_deposito, tr('Depósito legal (ediciones de España)'), key: const ValueKey('foto-deposito')),
      ],
      MedioFoto.juego => [
        campo(
          _codigo,
          tr('Código de barras (EAN o UPC)'),
          key: const ValueKey('foto-codigo'),
          teclado: TextInputType.number,
        ),
        campo(_deposito, tr('Depósito legal (ediciones de España)'), key: const ValueKey('foto-deposito')),
        campo(_album, tr('Título'), key: const ValueKey('foto-album')),
        campo(_artista, tr('Consola u ordenador'), key: const ValueKey('foto-artista')),
      ],
    };
    return LayoutBuilder(
      builder: (context, cons) {
        if (cons.maxWidth < 520 || campos.length < 2) {
          return Column(
            children: [
              for (final c in campos)
                if (c is! SizedBox) Padding(padding: const EdgeInsets.only(bottom: 8), child: c),
            ],
          );
        }
        return Column(
          children: [
            for (var i = 0; i < campos.length; i += 2)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(child: campos[i]),
                    const SizedBox(width: 8),
                    Expanded(child: campos[i + 1]),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _lineaElegible(String l) {
    return PopupMenuButton<TextEditingController>(
      tooltip: '',
      onSelected: (c) => setState(() {
        c.text = l;
        _tocados.add(c);
      }),
      itemBuilder: (_) => switch (_medio) {
        MedioFoto.disco => [
          PopupMenuItem(value: _artista, child: Text(tr('Usar como artista'))),
          PopupMenuItem(value: _album, child: Text(tr('Usar como título del álbum'))),
          PopupMenuItem(value: _catalogo, child: Text(tr('Usar como número de catálogo'))),
          PopupMenuItem(value: _deposito, child: Text(tr('Usar como depósito legal'))),
        ],
        MedioFoto.libro => [
          PopupMenuItem(value: _album, child: Text(tr('Usar como título'))),
          PopupMenuItem(value: _artista, child: Text(tr('Usar como autor'))),
          PopupMenuItem(value: _codigo, child: Text(tr('Usar como ISBN o ISSN'))),
        ],
        MedioFoto.pelicula => [
          PopupMenuItem(value: _album, child: Text(tr('Usar como título'))),
          PopupMenuItem(value: _codigo, child: Text(tr('Usar como código de barras'))),
          PopupMenuItem(value: _deposito, child: Text(tr('Usar como depósito legal'))),
        ],
        MedioFoto.juego => [
          PopupMenuItem(value: _album, child: Text(tr('Usar como título'))),
          PopupMenuItem(value: _artista, child: Text(tr('Usar como consola'))),
          PopupMenuItem(value: _codigo, child: Text(tr('Usar como código de barras'))),
          PopupMenuItem(value: _deposito, child: Text(tr('Usar como depósito legal'))),
        ],
      },
      child: Chip(
        label: Text(l, maxLines: 1, overflow: TextOverflow.ellipsis),
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}
