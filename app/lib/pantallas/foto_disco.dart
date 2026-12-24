// TotalTeca 2026 – «Reconocer el disco con fotos»: se hacen (en Android) o se eligen fotos del disco (la parte
// trasera y la portada), TotalTeca lee el código de barras y el texto, propone el código, el número de catálogo,
// el artista y el título (se pueden cambiar o elegir de las líneas leídas) y vuelve a «Buscar disco en MusicBrainz»
// para buscarlo. Las fotos marcadas como portada sirven luego para poner primero la edición cuya carátula se parece.
// La misma ventana sirve para libros (ISBN o ISSN, título y autor) y películas (título), pedido por el usuario el
// 24/12/2026.
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../idioma/idioma.dart';
import '../util/ayuda_raton.dart';
import '../util/codigo_barras.dart';
import '../util/formato.dart';
import '../util/foto_disco.dart';
import '../util/libros.dart' show codigoLibro, codigosEnTexto, CodigoDepositoLegal, CodigoIsbn, CodigoIssn;
import '../util/tactil.dart';
import 'acciones.dart' show confirmar;
import 'dialogo_movible.dart';
import 'emoji.dart';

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
  });
  final String codigo, catalogo, depositoLegal, artista, album;

  /// Canciones leídas en la parte trasera (para poner primero las ediciones con ese número de pistas).
  final int pistas;

  /// Fotos de la portada (rutas), para compararlas con las carátulas.
  final List<String> portadas;
}

/// Qué se quiere reconocer con las fotos.
enum MedioFoto { disco, libro, pelicula }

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
Future<ResultadoFotoDisco?> reconocerConFotos(BuildContext context, {MedioFoto medio = MedioFoto.disco}) =>
    mostrarDialogo<ResultadoFotoDisco>(
      context: context,
      builder: (_) => DialogoFotoDisco(medio: medio),
    );

class DialogoFotoDisco extends StatefulWidget {
  const DialogoFotoDisco({super.key, this.medio = MedioFoto.disco});
  final MedioFoto medio;

  @override
  State<DialogoFotoDisco> createState() => _DialogoFotoDiscoState();
}

class _DialogoFotoDiscoState extends State<DialogoFotoDisco> {
  /// En un libro: el código de barras leído no es un ISBN ni un ISSN (es de un producto: partituras, cuadernos…).
  String _codigoNoLibro = '';
  final List<_Foto> _fotos = [];
  final _codigo = TextEditingController(),
      _catalogo = TextEditingController(),
      _deposito = TextEditingController(),
      _artista = TextEditingController(),
      _album = TextEditingController();

  /// Campos que el usuario ha cambiado a mano: ya no se rellenan solos.
  final Set<TextEditingController> _tocados = {};
  bool _camara = false;
  String _aviso = '';
  int _pistas = 0;

  @override
  void initState() {
    super.initState();
    hayCamara().then((v) {
      if (mounted) setState(() => _camara = v);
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

  MedioFoto get _medio => widget.medio;

  /// Los campos que tiene cada medio.
  List<TextEditingController> get _usados => switch (_medio) {
    MedioFoto.disco => [_codigo, _catalogo, _deposito, _artista, _album],
    MedioFoto.libro => [_codigo, _album, _artista],
    MedioFoto.pelicula => [_album, _deposito],
  };

  bool get _leyendo => _fotos.any((f) => f.estado == _Estado.leyendo);

  bool get _puedeBuscar => !_leyendo && _usados.any((c) => c.text.trim().isNotEmpty);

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
      final sinCodigo = f.codigo.isEmpty || _medio == MedioFoto.pelicula;
      if (sinCodigo && !_fotos.any((o) => o.portada) && f.problema.isEmpty) f.portada = true;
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
    final d = analizarTexto(textos);
    void poner(TextEditingController c, String v) {
      if (!_tocados.contains(c) && v.isNotEmpty) c.text = v;
    }

    switch (_medio) {
      case MedioFoto.disco:
        final codigo = listas.map((f) => f.codigo).firstWhere((c) => c.isNotEmpty, orElse: () => d.codigo);
        poner(_codigo, codigo);
        poner(_catalogo, d.catalogo);
        poner(_deposito, d.depositoLegal);
        poner(_artista, d.artista);
        poner(_album, d.album);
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
        poner(_album, d.artista);
        poner(_artista, d.album);
      case MedioFoto.pelicula:
        poner(_album, d.artista);
        poner(_deposito, d.depositoLegal);
    }
  }

  void _quitar(_Foto f) => setState(() {
    _fotos.remove(f);
    _rellenar();
  });

  void _buscar() {
    // Que se esconda el teclado al buscar (en el móvil tapaba los resultados; pedido por el usuario el 24/12/2026).
    FocusManager.instance.primaryFocus?.unfocus();
    if (!_puedeBuscar) return;
    Navigator.pop(
      context,
      ResultadoFotoDisco(
        codigo: _codigo.text.trim(),
        catalogo: _catalogo.text.trim(),
        depositoLegal: _deposito.text.trim(),
        artista: _artista.text.trim(),
        album: _album.text.trim(),
        pistas: _pistas,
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
          if (l.texto.trim().length > 1 && vistas.add(l.texto.trim())) l.texto.trim(),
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
                    MedioFoto.disco => tr('Reconocer el disco con fotos'),
                    MedioFoto.libro => tr('Reconocer el libro con fotos'),
                    MedioFoto.pelicula => tr('Reconocer la película con fotos'),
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
                  MedioFoto.pelicula => tr('Buscar la película en TMDb con este título'),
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
        Text(switch (_medio) {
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
          MedioFoto.pelicula => tr(
            'Haz o elige una foto de la carátula de la película. TotalTeca lee el título, lo busca en TMDb y pone '
            'primero la película cuyo póster se parece más a tu foto. Puedes cambiar el título antes de buscar.',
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
        if (_fotos.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(tr('Datos para buscar'), style: t.titleSmall),
          const SizedBox(height: 6),
          _campos(context),
          if (_medio == MedioFoto.libro && _codigoNoLibro.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                tr(
                  'El código de barras {x} no es de un libro: los ISBN empiezan por 978 o 979 y las revistas por 977. Es el '
                  'código de un producto (partituras, cuadernos, material de papelería…), que no sale en las bases de libros. '
                  'Busca por el título y el autor, o haz una foto de la página de créditos por si trae el ISBN.',
                  {'x': _codigoNoLibro},
                ),
                key: const ValueKey('codigo-no-libro'),
                style: t.bodySmall?.copyWith(color: cs.error),
              ),
            ),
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
            }, style: t.titleSmall),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [for (final l in lineas) _lineaElegible(l)]),
          ],
        ],
      ],
    );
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
        campo(_album, tr('Título'), key: const ValueKey('foto-album')),
        campo(_deposito, tr('Depósito legal (ediciones de España)'), key: const ValueKey('foto-deposito')),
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
