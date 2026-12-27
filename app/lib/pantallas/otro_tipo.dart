// TotalTeca 2026 – Aviso «esto es de otro tipo» en las ventanas de búsqueda (MusicBrainz, TMDb, libros y juegos): si lo
// buscado es un libro en la de discos, un disco en la de libros, una película en la de discos…, se dice qué es y se
// lleva a su ventana con los datos (o a «Buscar con fotos…»). Pedido por el usuario el 24/12/2026: primero por el
// código, al momento (978/979 libro, 977 revista); a la vez que la búsqueda, la Biblioteca Nacional de España dice el
// tipo de un código de producto o de un Depósito Legal; y si no sale nada, botones para buscarlo como lo otro.
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../estado.dart';
import '../idioma/idioma.dart';
import '../util/foto_disco.dart';
import '../util/codigo_producto.dart';
import '../util/libros.dart';
import 'buscar_con_fotos.dart';
import 'emoji.dart';
import 'foto_disco.dart';

/// Para las pruebas: cuánto se espera antes de preguntar a la BNE tras cambiar el código.
Duration esperaOtroTipo = const Duration(milliseconds: 500);

/// El tipo de un código sin red: ISBN (libro) o ISSN (revista) = libro; null = no se sabe (producto u otra cosa).
MedioFoto? medioDeCodigo(String codigo) => switch (codigoLibro(codigo)) {
  CodigoIsbn() || CodigoIssn() => MedioFoto.libro,
  _ => null,
};

/// Si [codigo] es un código de barras de producto (12 o 13 cifras que no son ISBN ni ISSN).
bool esCodigoProducto(String codigo) {
  final c = codigo.replaceAll(RegExp(r'[\s-]'), '');
  return RegExp(r'^\d{12,13}$').hasMatch(c) && medioDeCodigo(c) == null;
}

String nombreMedio(MedioFoto m) => switch (m) {
  MedioFoto.disco => tr('un disco'),
  MedioFoto.pelicula => tr('una película'),
  MedioFoto.libro => tr('un libro o una revista'),
  MedioFoto.juego => tr('un juego'),
};

String _buscarloComo(MedioFoto m) => switch (m) {
  MedioFoto.disco => tr('Buscarlo como disco'),
  MedioFoto.pelicula => tr('Buscarlo como película'),
  MedioFoto.libro => tr('Buscarlo como libro o revista'),
  MedioFoto.juego => tr('Buscarlo como juego'),
};

IconData _icono(MedioFoto m) => switch (m) {
  MedioFoto.disco => Icons.album_outlined,
  MedioFoto.pelicula => Icons.movie_outlined,
  MedioFoto.libro => Icons.menu_book_outlined,
  MedioFoto.juego => Icons.sports_esports_outlined,
};

/// El aviso. [actual]: la ventana donde está; [codigo] y [deposito]: lo buscado (o escrito); [titulo] y [artista]
/// pasan a la otra ventana; [sinResultados]: la búsqueda ha terminado sin nada. Sin [estado] (no hay a dónde pasar)
/// solo se dice qué es. Abrir otra ventana cierra esta (no se añade nada).
class AvisoOtroTipo extends StatefulWidget {
  const AvisoOtroTipo({
    super.key,
    required this.actual,
    required this.estado,
    this.codigo = '',
    this.deposito = '',
    this.titulo = '',
    this.artista = '',
    this.sinResultados = false,
  });

  final MedioFoto actual;
  final EstadoApp? estado;
  final String codigo, deposito, titulo, artista;
  final bool sinResultados;

  @override
  State<AvisoOtroTipo> createState() => _AvisoOtroTipoState();
}

class _AvisoOtroTipoState extends State<AvisoOtroTipo> {
  /// Lo que dijo la BNE de cada código o Depósito Legal (null = no lo tiene o no contestó).
  static final Map<String, ProductoCodigo?> _cache = {};
  Timer? _espera;
  String _mirando = '';

  String get _clave {
    final c = widget.codigo.replaceAll(RegExp(r'[\s-]'), '');
    if (esCodigoProducto(c)) return 'c:$c';
    final dl = normalizarDepositoLegal(widget.deposito);
    if (dl.isNotEmpty) return 'd:$dl';
    final enCodigo = codigoLibro(widget.codigo);
    if (enCodigo is CodigoDepositoLegal) return 'd:${enCodigo.deposito}';
    return '';
  }

  @override
  void initState() {
    super.initState();
    _programar();
  }

  @override
  void didUpdateWidget(AvisoOtroTipo antes) {
    super.didUpdateWidget(antes);
    if (antes.codigo != widget.codigo || antes.deposito != widget.deposito) _programar();
  }

  @override
  void dispose() {
    _espera?.cancel();
    super.dispose();
  }

  void _programar() {
    _espera?.cancel();
    final k = _clave;
    if (k.isEmpty || _cache.containsKey(k)) return;
    _espera = Timer(esperaOtroTipo, () => _mirar(k));
  }

  Future<void> _mirar(String k) async {
    if (_cache.containsKey(k) || _mirando == k) return;
    setState(() => _mirando = k);
    ProductoCodigo? f;
    try {
      if (k.startsWith('c:')) {
        // Código de barras: BNE → UPCitemdb → Discogs.
        f = await buscarProductoPorCodigo(k.substring(2));
      } else {
        // Con el mismo Depósito Legal puede haber varias cosas: primero las del tipo de esta ventana.
        final l = await buscarPorDepositoLegal(k.substring(2), tipos: _tiposDe(widget.actual));
        final b = l.firstOrNull;
        if (b != null) {
          f = ProductoCodigo(
            titulo: b.titulo,
            artista: b.artista,
            anio: b.anio,
            medio: medioDeTipoBne(b.tipo),
            base: 'Biblioteca Nacional de España',
          );
        }
      }
    } catch (_) {}
    _cache[k] = f;
    if (mounted) setState(() => _mirando = '');
  }

  static String _tiposDe(MedioFoto m) => switch (m) {
    MedioFoto.disco => 'ij',
    MedioFoto.pelicula => 'g',
    MedioFoto.libro => 'atcd',
    MedioFoto.juego => 'm',
  };

  void _ir(MedioFoto m, {ProductoCodigo? ficha}) {
    final est = widget.estado;
    if (est == null) return;
    final nav = Navigator.of(context);
    final codigo = widget.codigo.trim();
    final f = ResultadoFotoDisco(
      // Un código de producto no sirve en libros ni en TMDb, y un ISBN no sirve en discos: solo si lo entiende.
      codigo: switch (m) {
        MedioFoto.libro => medioDeCodigo(codigo) == MedioFoto.libro ? codigo : '',
        MedioFoto.disco => esCodigoProducto(codigo) ? codigo : '',
        // TMDb tiene campo de código de barras (su título sale de las bases).
        MedioFoto.pelicula => esCodigoProducto(codigo) ? codigo : '',
        MedioFoto.juego => esCodigoProducto(codigo) ? codigo : '',
      },
      depositoLegal: widget.deposito.isNotEmpty
          ? widget.deposito
          : (codigoLibro(codigo) is CodigoDepositoLegal ? codigo : ''),
      // Con un ISBN o ISSN a libros solo va el código: el artista y el álbum escritos antes en la ventana de discos
      // no son el título ni el autor del libro (salían «Majete» y «Celtas Cortos» en la portable n278).
      album: ficha?.titulo.isNotEmpty == true ? ficha!.titulo : (_soloCodigo(m, codigo) ? '' : widget.titulo),
      artista: ficha?.artista.isNotEmpty == true ? ficha!.artista : (_soloCodigo(m, codigo) ? '' : widget.artista),
      medio: m,
    );
    nav.pop();
    abrirConFoto(nav.context, est, f);
  }

  static bool _soloCodigo(MedioFoto m, String codigo) =>
      m == MedioFoto.libro && medioDeCodigo(codigo) == MedioFoto.libro;

  void _fotos() {
    final est = widget.estado;
    if (est == null) return;
    final nav = Navigator.of(context);
    nav.pop();
    buscarConFotos(nav.context, est);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final hay = widget.estado != null;
    Widget boton(MedioFoto m, {ProductoCodigo? ficha, String? texto}) => TextButton.icon(
      key: ValueKey('otro-tipo-${m.name}'),
      onPressed: () => _ir(m, ficha: ficha),
      icon: Icono(_icono(m), size: 18),
      label: Text(texto ?? _buscarloComo(m)),
    );
    Widget aviso(String texto, List<Widget> botones, {bool fuerte = true}) => Padding(
      padding: const EdgeInsets.only(top: 4),
      // El texto en su línea y los botones debajo, alineados a la izquierda: en una sola tira, en el móvil el primer
      // botón quedaba junto al texto y los demás debajo con otra sangría (APK 36 en el A55).
      child: Column(
        key: const ValueKey('aviso-otro-tipo'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(texto, style: t.bodySmall?.copyWith(color: fuerte ? cs.tertiary : null)),
          if (hay && botones.isNotEmpty) Wrap(spacing: 4, children: botones),
        ],
      ),
    );

    // 1. Por el código, al momento.
    final local = medioDeCodigo(widget.codigo);
    if (local != null && local != widget.actual) {
      final revista = codigoLibro(widget.codigo) is CodigoIssn;
      return aviso(
        revista ? tr('Este código es un ISSN: es una revista.') : tr('Este código es un ISBN: es un libro.'),
        [boton(MedioFoto.libro, texto: revista ? tr('Buscarla en libros y revistas') : tr('Buscarlo en libros'))],
      );
    }
    // 2. Lo que dice la Biblioteca Nacional.
    final k = _clave;
    final ficha = _cache[k];
    final segun = ficha?.medio;
    if (ficha != null && segun != null && segun != widget.actual) {
      final que = [
        if (ficha.titulo.isNotEmpty) '«${ficha.titulo}»',
        if (ficha.anio.isNotEmpty) '(${ficha.anio})',
      ].join(' ');
      return aviso(
        ficha.base == 'Biblioteca Nacional de España'
            ? tr('Según la Biblioteca Nacional de España, esto es {x}{y}.', {
                'x': nombreMedio(segun),
                'y': que.isEmpty ? '' : ': $que',
              })
            : tr('Según {base}, esto es {x}{y}.', {
                'base': ficha.base,
                'x': nombreMedio(segun),
                'y': que.isEmpty ? '' : ': $que',
              }),
        [
          boton(
            segun,
            ficha: ficha,
            texto: switch (segun) {
              MedioFoto.disco => tr('Buscarlo en MusicBrainz'),
              MedioFoto.pelicula => tr('Buscarla en TMDb'),
              MedioFoto.libro => tr('Buscarlo en libros'),
              MedioFoto.juego => tr('Buscarlo en juegos'),
            },
          ),
        ],
      );
    }
    if (_mirando.isNotEmpty && _mirando == k) {
      return Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          tr('Mirando en las bases (Biblioteca Nacional, UPCitemdb…) qué es…'),
          key: const ValueKey('mirando-otro-tipo'),
          style: t.bodySmall,
        ),
      );
    }
    // Un código de producto en la ventana de libros: no es un libro.
    if (widget.actual == MedioFoto.libro && esCodigoProducto(widget.codigo)) {
      return aviso(
        tr('Este código no es de un libro ni de una revista (es de un producto: un disco, una película…).'),
        [boton(MedioFoto.disco), boton(MedioFoto.pelicula), boton(MedioFoto.juego)],
      );
    }
    // 3. Sin resultados: buscarlo como lo otro o con fotos.
    if (widget.sinResultados && hay) {
      return aviso(tr('¿No es {x}?', {'x': nombreMedio(widget.actual)}), [
        for (final m in MedioFoto.values)
          if (m != widget.actual) boton(m),
        TextButton.icon(
          key: const ValueKey('otro-tipo-fotos'),
          onPressed: _fotos,
          icon: const Icono(Icons.photo_camera_outlined, size: 18),
          label: Text(tr('Buscar con fotos…')),
        ),
      ], fuerte: false);
    }
    return const SizedBox.shrink();
  }
}
