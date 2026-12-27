// TotalTeca 2026 – «Buscar un juego…» (pedido por el usuario el 24/12/2026): por título y consola, por el código de
// barras o el Depósito Legal de la caja, por el archivo de la ROM (sus huellas: los DAT de No-Intro y Redump que
// tenga el usuario y ScreenScraper) o con «Desde una foto…». Se elige el juego y se ven sus datos (carátula, consola,
// fecha, editora, desarrolladora, géneros, descripción), con «Exportar» y «Guardar la carátula…». Se pregunta a
// ScreenScraper, IGDB, TheGamesDB, RAWG y la Biblioteca Nacional; «Buscar en más bases» pregunta a las que faltan.
// Solo consulta: no cambia el catálogo.
import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../estado.dart';
import '../idioma/idioma.dart';
import '../nucleo/catalogo.dart';
import '../nucleo/modelos.dart';
import '../util/ayuda_raton.dart';
import '../util/cache_juegos.dart';
import '../util/elegir_archivo.dart';
import '../util/formato.dart';
import '../util/foto_disco.dart' show parecidoConCaratulas, MedioFoto;
import '../util/juegos.dart';
import '../util/nombres_arcade.dart';
import '../util/tabla_informe.dart';
import '../util/tactil.dart';
import 'acciones.dart' show anadirDiscoACatalogo, hayCatalogoParaAnadir, mostrarError;
import '../util/tmdb.dart' show sinColetillasEtiqueta;
import 'buscar_con_fotos.dart' show abrirConFoto;
import 'carpetas_android.dart' show elegirCarpeta;
import '../util/unidades_android.dart' show rutaLegible;
import 'caratula.dart' show descargarImagen, imagenPngTemporal;
import 'dialogo_movible.dart';
import 'emoji.dart';
import 'exportar_disco.dart';
import 'foto_disco.dart';
import 'anadir_objeto.dart';
import 'iconos.dart' show soporteJuego;
import 'otro_tipo.dart';
import 'texto_separado.dart';
import 'boton_buscar.dart';
import 'bajar_dats.dart';

/// Abre «Buscar un juego»: vacío, o con lo que sale del nombre de un archivo o carpeta ([entrada]).
/// Con [foto] (de «Buscar con fotos…»), busca con lo leído en las fotos.
///
/// Con [raiz] (un disco en el lector, pedido por el usuario el 26/12/2026): el título sale de su [etiqueta] y la
/// consola de lo que lleva el disco (PlayStation, Saturn…); la ficha ofrece «Añadir el disco al catálogo…».
Future<void> buscarJuego(
  BuildContext context,
  EstadoApp e, {
  Entrada? entrada,
  ResultadoFotoDisco? foto,
  String? raiz,
  String etiqueta = '',
}) async {
  final c = entrada != null
      ? consultaJuegoDeNombre(entrada.nombre, esArchivo: !entrada.esCarpeta)
      : raiz != null
      ? consultaJuegoDeNombre(sinColetillasEtiqueta(etiqueta))
      : (titulo: '', plataforma: '', region: '');
  var titulo = c.titulo, plataforma = c.plataforma, nombreArchivo = '';
  var serie = '';
  if (raiz != null) {
    final j = Catalogo.tipoDiscoJuego(raiz);
    if (j != null) {
      plataforma = j.plataforma;
      serie = j.serie;
    }
    // Una etiqueta que es el número de serie («SLES_01234») no es el título.
    if (RegExp(r'^[A-Z]{4}[ _-]?\d{3}[ ._]?\d{2}$', caseSensitive: false).hasMatch(etiqueta.trim())) titulo = '';
    if (esLineaTecnicaJuego(titulo)) titulo = '';
  }
  final cat = e.catalogo;
  if (entrada != null && cat != null) {
    // La consola, si el archivo no la dice, por las carpetas («Roms/MAME/mslug.zip» → Arcade).
    if (plataforma.isEmpty) plataforma = plataformaDeCarpetasDe(cat, entrada)?.nombre ?? '';
    // Una carpeta que solo se llama como la consola («MAME», «SNES») no es el título.
    if (entrada.esCarpeta && esLineaTecnicaJuego(titulo)) titulo = '';
  }
  // Un .zip o .7z con el nombre corto de un juego de arcade o Neo Geo («thoop.zip» → «Thunder Hoop»), si la consola
  // no dice otra cosa.
  if (entrada != null &&
      !entrada.esCarpeta &&
      extensionesArcade.contains(entrada.extension.toLowerCase().replaceFirst('.', '')) &&
      (plataforma.isEmpty || esPlataformaArcade(plataforma))) {
    final a = await juegoArcade(p.basenameWithoutExtension(entrada.nombre));
    if (a != null) {
      titulo = tituloArcadeLimpio(a.titulo);
      plataforma = a.neoGeo ? 'Neo Geo' : 'Arcade';
      nombreArchivo = entrada.nombre;
    }
  }
  if (!context.mounted) return;
  await mostrarDialogo<void>(
    context: context,
    builder: (_) => DialogoJuego(
      estado: e,
      titulo: titulo,
      plataforma: plataforma,
      nombreArchivo: nombreArchivo,
      foto: foto,
      // Un juego de la estantería (no una ROM ya catalogada): se puede añadir al catálogo. El disco del lector se
      // lee y se añade con «Añadir el disco al catálogo…».
      anadible: entrada == null && raiz == null,
      raizDisco: raiz,
      serieDisco: serie,
    ),
  );
}

/// La consola que dicen las carpetas de [x] (la suya, si es carpeta, y las de encima), de la más cercana a la más
/// lejana.
Plataforma? plataformaDeCarpetasDe(Catalogo c, Entrada x) {
  final id = x.esCarpeta ? x.id : x.padre;
  if (id == null) return null;
  return plataformaDeCarpetas(c.antepasados(id).reversed.map((a) => a.nombre));
}

/// Un .zip o .7z de juego: está en una carpeta con nombre de consola («MAME», «Neo Geo», «SNES», «Mega Drive»…).
bool esJuegoComprimido(Catalogo c, Entrada x) {
  if (x.esCarpeta || !extensionesArcade.contains(x.extension.toLowerCase().replaceFirst('.', ''))) return false;
  return plataformaDeCarpetasDe(c, x) != null;
}

/// Un .zip o .7z de arcade o Neo Geo: está en una carpeta de esas consolas («MAME», «Neo Geo», «FBNeo»…).
bool esJuegoArcade(Catalogo c, Entrada x) {
  if (!esJuegoComprimido(c, x)) return false;
  return esPlataformaArcade(plataformaDeCarpetasDe(c, x)!.nombre);
}

/// Una carpeta de arcade o Neo Geo con algún .zip o .7z dentro (sin bajar a las subcarpetas).
bool carpetaArcade(Catalogo c, Entrada x) {
  if (!x.esCarpeta) return false;
  final p = plataformaDeCarpetasDe(c, x);
  if (p == null || !esPlataformaArcade(p.nombre)) return false;
  return c.contenido(x.unidad, x.id).any((h) => !h.esCarpeta && esJuegoArcade(c, h));
}

/// Pide las claves de las bases de juegos (con la guía para conseguir cada una) y la carpeta de los DAT, y las
/// guarda en los ajustes. true si se guardó.
Future<bool> pedirClavesJuegos(BuildContext context, EstadoApp e, {String motivo = ''}) async {
  final r = await mostrarDialogo<bool>(
    context: context,
    builder: (_) => _DialogoClavesJuegos(estado: e, motivo: motivo),
  );
  return r == true;
}

class _DialogoClavesJuegos extends StatefulWidget {
  const _DialogoClavesJuegos({required this.estado, required this.motivo});
  final EstadoApp estado;
  final String motivo;

  @override
  State<_DialogoClavesJuegos> createState() => _DialogoClavesJuegosState();
}

class _DialogoClavesJuegosState extends State<_DialogoClavesJuegos> {
  late final a = widget.estado.ajustes;
  late final _ctl = {
    'ssDevId': TextEditingController(text: a.ssDevId),
    'ssDevClave': TextEditingController(text: a.ssDevClave),
    'ssUsuario': TextEditingController(text: a.ssUsuario),
    'ssClave': TextEditingController(text: a.ssClave),
    'igdbId': TextEditingController(text: a.igdbId),
    'igdbSecreto': TextEditingController(text: a.igdbSecreto),
    'tgdb': TextEditingController(text: a.tgdbClave),
    'rawg': TextEditingController(text: a.rawgClave),
  };
  late String? _dats = a.carpetaDats;

  /// La carpeta que se usará: la elegida o la de siempre.
  String? get _carpetaDats => _dats ?? a.carpetaDatsPorDefecto;

  @override
  void dispose() {
    for (final c in _ctl.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _guardar() {
    String v(String k) => _ctl[k]!.text.trim();
    a
      ..ssDevId = v('ssDevId')
      ..ssDevClave = v('ssDevClave')
      ..ssUsuario = v('ssUsuario')
      ..ssClave = v('ssClave')
      ..igdbId = v('igdbId')
      ..igdbSecreto = v('igdbSecreto')
      ..tgdbClave = v('tgdb')
      ..rawgClave = v('rawg')
      ..carpetaDats = _dats
      ..guardar();
    olvidarTokenIgdb();
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    const compiladas = ClavesJuegos.compiladas;
    final t = Theme.of(context).textTheme;
    Widget campo(String k, String etiqueta, {bool oculto = false}) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: TextField(
        key: ValueKey('clave-$k'),
        controller: _ctl[k],
        obscureText: oculto,
        decoration: InputDecoration(labelText: etiqueta, isDense: true, border: const OutlineInputBorder()),
      ),
    );
    Widget base(String nombre, bool lleva, String guia, List<Widget> campos) => Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(nombre, style: t.titleSmall),
          if (lleva)
            Text(
              tr('El programa ya lleva una clave de {base}: no hace falta poner ninguna.', {'base': nombre}),
              style: t.bodySmall,
            ),
          Text(guia, style: t.bodySmall),
          ...campos,
        ],
      ),
    );
    return AlertDialog(
      scrollable: true,
      icon: const Icono(Icons.key_outlined),
      title: Text(tr('Claves de las bases de juegos')),
      content: SizedBox(
        width: 640,
        child: SelectionArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.motivo.isNotEmpty) ...[
                Text(widget.motivo, style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
              ],
              Text(
                tr(
                  'Las bases de juegos piden registrarse (gratis, para uso personal). Basta con una; con más, hay '
                  'más datos. Sin ninguna, solo se busca en la Biblioteca Nacional de España (juegos editados en '
                  'España).',
                ),
              ),
              base(
                'ScreenScraper',
                compiladas.tiene(BaseJuegos.screenscraper),
                tr(
                  'La mejor para las ROM (las reconoce por sus huellas). Pide claves de desarrollador: regístrate en '
                  'screenscraper.fr y pídelas en su foro («Demande d\'identifiants développeur»). Tu usuario y '
                  'contraseña de la web son opcionales y dan más búsquedas al día.',
                ),
                [
                  campo('ssDevId', tr('Identificador de desarrollador (devid)')),
                  campo('ssDevClave', tr('Contraseña de desarrollador (devpassword)'), oculto: true),
                  campo('ssUsuario', tr('Tu usuario de ScreenScraper (opcional)')),
                  campo('ssClave', tr('Tu contraseña de ScreenScraper (opcional)'), oculto: true),
                ],
              ),
              base(
                'IGDB',
                compiladas.tiene(BaseJuegos.igdb),
                tr(
                  '1. Entra en dev.twitch.tv con una cuenta de Twitch (activa la verificación en dos pasos).\n'
                  '2. En «Your Console» → «Applications» → «Register Your Application»: nombre «TotalTeca», '
                  'OAuth Redirect URL «http://localhost», categoría «Application Integration».\n'
                  '3. Pulsa «Manage»: copia el «Client ID» y, con «New Secret», el «Client Secret».',
                ),
                [campo('igdbId', tr('Client ID')), campo('igdbSecreto', tr('Client Secret'), oculto: true)],
              ),
              base(
                'TheGamesDB',
                compiladas.tiene(BaseJuegos.theGamesDb),
                tr(
                  'Regístrate en forums.thegamesdb.net y pide una clave de API en api.thegamesdb.net («Request API '
                  'Key»). Usa la «Public Key».',
                ),
                [campo('tgdb', tr('Clave de API'))],
              ),
              base(
                'RAWG',
                compiladas.tiene(BaseJuegos.rawg),
                tr('Regístrate en rawg.io y copia tu clave en rawg.io/apidocs («Get API Key»).'),
                [campo('rawg', tr('Clave de API'))],
              ),
              const SizedBox(height: 14),
              Text(tr('DAT de No-Intro y Redump'), style: t.titleSmall),
              Text(
                tr(
                  'Con los DAT (listas de las ROM y discos de cada consola con sus huellas), TotalTeca reconoce las '
                  'ROM sin Internet. Bájalos aquí (de libretro-database, en GitHub) o pon en la carpeta los que '
                  'tengas (.dat o .xml de datomatic.no-intro.org y redump.org).',
                ),
                style: t.bodySmall,
              ),
              const SizedBox(height: 4),
              Text(
                key: const ValueKey('carpeta-dats'),
                _carpetaDats == null
                    ? tr('Carpeta de los DAT: no se sabe dónde ponerla en este aparato; elige una.')
                    : (_dats == null
                          ? tr('Carpeta de los DAT (la de siempre): {c}', {
                              'c': rutaLegible(lugarVisible(_carpetaDats!)),
                            })
                          : tr('Carpeta de los DAT (elegida): {c}', {'c': rutaLegible(lugarVisible(_carpetaDats!))})),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FilledButton.tonalIcon(
                    key: const ValueKey('bajar-dats'),
                    onPressed: _carpetaDats == null
                        ? null
                        : () async {
                            final c = _carpetaDats!;
                            try {
                              Directory(c).createSync(recursive: true);
                            } catch (_) {}
                            await bajarDats(context, c);
                          },
                    icon: const Icono(Icons.download_outlined),
                    label: Text(tr('Bajar o actualizar los DAT…')),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final c = await elegirCarpetaDats(context);
                      if (c != null) setState(() => _dats = c);
                    },
                    icon: const Icono(Icons.folder_open_outlined),
                    label: Text(tr('Elegir otra carpeta…')),
                  ),
                  if (_dats != null && a.carpetaDatsPorDefecto != null)
                    TextButton(onPressed: () => setState(() => _dats = null), child: Text(tr('Usar la de siempre'))),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                tr(
                  'Se guardan en los ajustes de TotalTeca de este aparato. Si dejas vacía una clave, se usa la que '
                  'lleva el programa (si lleva).',
                ),
                style: t.bodySmall,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancelar'))),
        FilledButton(onPressed: _guardar, child: Text(tr('Guardar'))),
      ],
    );
  }
}

/// Elige la carpeta de los DAT (en Android, con el explorador propio de TotalTeca).
Future<String?> elegirCarpetaDats(BuildContext context) async {
  try {
    return await elegirCarpeta(context, boton: tr('Elegir'));
  } catch (_) {
    return null;
  }
}

/// La ficha del juego como tabla de informe (con la carátula debajo de los datos, si se da).
TablaInforme tablaJuego(Juego j, {({String ruta, int ancho, int alto})? caratula}) {
  final t = TablaInforme(
    titulo: j.nombre,
    subtitulo: tr('Datos del juego · generado el {fecha} por TotalTeca 2026', {'fecha': fechaDia(DateTime.now())}),
    encabezados: [tr('Dato'), tr('Valor')],
  );
  t.filas.add(FilaInforme([tr('Datos del juego'), ''], negrita: true, imagen: caratula));
  for (final (k, v) in j.datos) {
    t.fila([k, v]);
  }
  for (final MapEntry(:key, :value) in j.enlaces.entries) {
    if (value.isEmpty) continue;
    t.fila([
      tr('Página en {base}', {'base': key.nombre}),
      value,
    ]);
  }
  if (j.descripcion.isNotEmpty) {
    t.fila([tr('Descripción'), ''], negrita: true);
    t.fila(['', j.descripcion]);
  }
  t.notas.add(creditoJuegos);
  return t;
}

class DialogoJuego extends StatefulWidget {
  const DialogoJuego({
    super.key,
    required this.estado,
    this.titulo = '',
    this.plataforma = '',
    this.nombreArchivo = '',
    this.foto,
    this.anadible = false,
    this.raizDisco,
    this.serieDisco = '',
  });
  final EstadoApp estado;
  final String titulo, plataforma;

  /// Abierta desde el disco del lector: «Añadir el disco al catálogo…» lo lee y lo añade con el nombre del juego en
  /// «Juegos › consola», sin pasar por la sesión rápida.
  final String? raizDisco;

  /// Número de serie del disco («SLES-01234»), si se ha reconocido: se ve en la ventana.
  final String serieDisco;

  /// Se abrió para un juego físico (Consulta rápida, fotos, a mano), no desde una ROM del catálogo: la ficha
  /// ofrece «Añadir al catálogo…» (salvo si se busca con «Archivo de la ROM…»).
  final bool anadible;

  /// El nombre del .zip o .7z de arcade desde el que se abrió («wrally.zip»): ScreenScraper lo reconoce por él,
  /// como con «Archivo de la ROM…» (P605 con la APK 26: desde el menú solo se buscaba por el título).
  final String nombreArchivo;

  /// Lo leído en las fotos («Buscar con fotos…»): [ResultadoFotoDisco.album] es el título, [artista] la consola.
  final ResultadoFotoDisco? foto;

  @override
  State<DialogoJuego> createState() => _DialogoJuegoState();
}

class _DialogoJuegoState extends State<DialogoJuego> {
  final _claveCabecera = GlobalKey();
  late final _titulo = TextEditingController(text: widget.titulo),
      _plataforma = TextEditingController(text: widget.plataforma),
      _codigo = TextEditingController();

  /// La base a la que se está preguntando ahora (con un título raro se recorren todas y puede tardar).
  String _mirandoBase = '';
  bool _buscando = false, _completando = false, _comparando = false, _leyendoRom = false;
  BusquedaJuegos? _busqueda;
  ConsultaJuego? _consulta;
  int? _elegido;
  Juego? _juego;
  int _peticion = 0;

  /// Lo que falta de completar la ficha: «Añadir al catálogo…» se ve ya y, si se pulsa antes, espera a que acabe
  /// (antes el botón no salía mientras tanto y con un juego nuevo parecía que no estaba: portable n276).
  Future<Object?>? _completado;

  /// Huellas de la ROM elegida con «Archivo de la ROM…» (y su nombre en los DAT, si está).
  ({String nombre, String crc32, String md5, String sha1, int tamano})? _rom;

  /// El título que puso la ROM: si luego se escribe otro, la búsqueda ya no es de esa ROM.
  String _tituloRom = '';
  String _enDat = '', _problemaRom = '', _arcade = '';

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
    _titulo.dispose();
    _plataforma.dispose();
    _codigo.dispose();
    super.dispose();
  }

  /// Lo escrito: 12-13 cifras son un código de barras; si no, un Depósito Legal.
  ConsultaJuego _consultaActual() {
    final cod = _codigo.text.trim();
    final cifras = cod.replaceAll(RegExp(r'[\s-]'), '');
    final esCodigo = RegExp(r'^\d{12,13}$').hasMatch(cifras);
    final rom = _rom;
    return ConsultaJuego(
      titulo: _titulo.text.trim(),
      plataforma: _plataforma.text.trim(),
      codigo: esCodigo ? cifras : '',
      depositoLegal: esCodigo ? '' : cod,
      crc32: rom?.crc32 ?? '',
      md5: rom?.md5 ?? '',
      sha1: rom?.sha1 ?? '',
      tamano: rom?.tamano ?? -1,
      nombreArchivo: rom?.nombre ?? widget.nombreArchivo,
    );
  }

  bool get _puedeBuscar => !_buscando && !_leyendoRom && !_consultaActual().vacia;

  Future<void> _buscar({bool mas = false}) async {
    FocusManager.instance.primaryFocus?.unfocus();
    // Otro título escrito tras «Archivo de la ROM…»: se busca otro juego, sin las huellas de aquella ROM. Antes la
    // ficha de ese otro juego salía sin «Añadir al catálogo…», como si fuera la ROM (portable n276).
    if (!mas && _rom != null && _titulo.text.trim() != _tituloRom) {
      setState(() {
        _rom = null;
        _enDat = '';
        _arcade = '';
        _problemaRom = '';
      });
    }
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
    _mirandoBase = '';
    final r = await buscarJuegos(
      c,
      anterior: anterior,
      alMirar: (base) {
        if (mounted && n == _peticion) setState(() => _mirandoBase = base);
      },
    );
    if (!mounted || n != _peticion) return;
    setState(() {
      _buscando = false;
      _mirandoBase = '';
      _busqueda = r;
      _elegido = r.juegos.isEmpty ? null : (_elegido ?? 0);
      // El título que dio el código de barras o el Depósito Legal pasa al campo.
      if (!mas && r.tituloDe.isNotEmpty && (_titulo.text.trim().isEmpty || r.tituloDe == baseNombresArcade)) {
        _titulo.text = r.titulo;
      }
    });
    if (_portadas.isNotEmpty && r.juegos.length > 1) await _compararPortadas(n);
    // Por las huellas (es justo esa ROM), un solo juego: directamente sus datos.
    if (!mas && r.porHuella && r.juegos.length == 1 && mounted && n == _peticion) await _siguiente();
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
    final juegos = b.juegos.take(25).where((j) => j.portada.isNotEmpty).toList();
    final par = fotos.isEmpty
        ? const <String, double>{}
        : await parecidoConCaratulas(fotos, {for (final j in juegos) j.clave: j.portada});
    if (!mounted || n != _peticion) return;
    final orden = [for (var i = 0; i < b.juegos.length; i++) (i, b.juegos[i])];
    orden.sort((x, y) {
      final d = (par[y.$2.clave] ?? -1).compareTo(par[x.$2.clave] ?? -1);
      return d != 0 ? d : x.$1 - y.$1;
    });
    setState(() {
      _comparando = false;
      _parecidos = par;
      _busqueda = BusquedaJuegos(
        [for (final x in orden) x.$2],
        consultadas: b.consultadas,
        sinClave: b.sinClave,
        claveMal: b.claveMal,
        limite: b.limite,
        problema: b.problema,
        tituloDe: b.tituloDe,
        titulo: b.titulo,
        porHuella: b.porHuella,
      );
      _elegido = b.juegos.isEmpty ? null : 0;
    });
  }

  Future<void> _desdeFoto() async {
    final f = await reconocerConFotos(context, medio: MedioFoto.juego);
    if (f == null || !mounted) return;
    if (f.medio != MedioFoto.juego) return abrirConFoto(context, e, f);
    await _conFoto(f);
  }

  Future<void> _conFoto(ResultadoFotoDisco f) async {
    setState(() {
      _codigo.text = f.codigo.isNotEmpty ? f.codigo : f.depositoLegal;
      _titulo.text = f.album;
      if (f.artista.isNotEmpty) _plataforma.text = f.artista;
      _portadas = f.portadas;
      _juego = null;
    });
    await _buscar();
    // Con el código y el título no sale nada: solo con el título, para dar siempre una lista donde elegir.
    final b = _busqueda;
    if (!mounted || b == null || b.juegos.isNotEmpty || b.problema.isNotEmpty) return;
    if (f.album.isNotEmpty && _codigo.text.isNotEmpty) {
      _codigo.clear();
      await _buscar();
    }
  }

  /// «Archivo de la ROM…»: sus huellas (CRC32, MD5, SHA-1) para reconocerla en los DAT y en ScreenScraper.
  Future<void> _elegirRom() async {
    final x = await abrirUnArchivo(
      acceptedTypeGroups: [
        XTypeGroup(
          label: tr('ROM e imágenes de juegos'),
          extensions: [...extensionesJuego, 'zip', 'iso', 'bin', 'cue', 'img', '7z'],
        ),
        XTypeGroup(label: tr('Todos los archivos (*.*)'), extensions: ['*']),
      ],
    );
    if (x == null || !mounted) return;
    final nombre = x.name.isNotEmpty ? x.name : p.basename(x.path);
    setState(() {
      _leyendoRom = true;
      _problemaRom = '';
      _enDat = '';
      _arcade = '';
      _rom = null;
    });
    try {
      // Las imágenes de disco grandes (DVD, Blu-ray) no se leen enteras: solo su tamaño.
      final h = await Catalogo.huellasRom(x.path, maxBytes: 1024 * 1024 * 1024);
      final rom = (
        // Dentro de un .zip o .7z, el nombre de la ROM (sin las carpetas de dentro).
        nombre: (h['inner'] as String?)?.isNotEmpty == true ? p.basename(h['inner'] as String) : nombre,
        crc32: (h['crc32'] as String?) ?? '',
        md5: (h['md5'] as String?) ?? '',
        sha1: (h['sha1'] as String?) ?? '',
        tamano: (h['size'] as num?)?.toInt() ?? -1,
      );
      final q = consultaJuegoDeNombre(rom.nombre, esArchivo: true);
      var titulo = q.titulo, plataforma = q.plataforma, enDat = '';
      final dats = e.ajustes.prepararCarpetaDats();
      if (dats != null && rom.crc32.isNotEmpty && Directory(dats).existsSync()) {
        final r = await Catalogo.buscarEnDats(dats, crc32: rom.crc32, md5: rom.md5, sha1: rom.sha1, tamano: rom.tamano);
        if (r.isNotEmpty) {
          final juego = '${r.first['game'] ?? ''}';
          enDat = tr('Está en «{dat}» como «{juego}».', {'dat': '${r.first['dat'] ?? ''}', 'juego': juego});
          final d = consultaJuegoDeNombre(juego);
          titulo = d.titulo;
          plataforma = plataformaDeTexto('${r.first['dat'] ?? ''}')?.nombre ?? plataforma;
        }
      }
      // Arcade y Neo Geo: el nombre corto del .zip o .7z en la lista de MAME y FinalBurn Neo («thoop.zip» →
      // «Thunder Hoop»), sin conexión.
      var arcade = '';
      final ext = p.extension(nombre).toLowerCase().replaceFirst('.', '');
      if (enDat.isEmpty && extensionesArcade.contains(ext)) {
        final a = await juegoArcade(p.basenameWithoutExtension(nombre));
        if (a != null) {
          titulo = tituloArcadeLimpio(a.titulo);
          plataforma = a.neoGeo ? 'Neo Geo' : 'Arcade';
          arcade = tr('Según la lista de MAME y FinalBurn Neo: «{titulo}» ({datos}).', {
            'titulo': a.titulo,
            'datos': [a.fabricante, a.anio].where((x) => x.isNotEmpty).join(', '),
          });
        }
      }
      if (!mounted) return;
      setState(() {
        _rom = rom;
        _tituloRom = titulo.trim();
        _enDat = enDat;
        _arcade = arcade;
        _titulo.text = titulo;
        if (plataforma.isNotEmpty) _plataforma.text = plataforma;
        _leyendoRom = false;
        if (h['partial'] == true) {
          _problemaRom = tr('El archivo es muy grande: no se ha leído entero y se busca por su nombre.');
        }
      });
      await _buscar();
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _leyendoRom = false;
        _problemaRom = '$err';
      });
    }
  }

  Future<void> _siguiente({bool todas = false}) async {
    final b = _busqueda, i = _elegido;
    if (b == null || i == null || i >= b.juegos.length) return;
    final j = b.juegos[i];
    if (_enDat.isNotEmpty && j.nombreOficial.isEmpty) {
      j.nombreOficial = RegExp(r'«([^»]*)»\.?$').firstMatch(_enDat)?.group(1) ?? '';
    }
    final n = ++_peticion;
    setState(() {
      _juego = j;
      _completando = true;
    });
    final f = _completado = completarJuego(j, todas: todas);
    await f;
    if (!mounted || n != _peticion) return;
    setState(() => _completando = false);
  }

  void _atras() => setState(() {
    ++_peticion;
    _juego = null;
    _completando = false;
  });

  /// «Añadir al catálogo…»: el juego como unidad de tipo «Juego» en «Juegos › Consola». Con «Añadir otro», la
  /// ventana vuelve a la búsqueda vacía (con la misma consola); si no, se cierra.
  /// «Añadir el disco al catálogo…»: se cierra la ventana y se lee el disco del lector con el nombre del juego.
  void _anadirDisco() {
    final j = _juego;
    if (j == null) return;
    final plat = plataformaParaAnadir(j.plataforma, _consulta?.plataforma ?? _plataforma.text);
    final datos = [if (plat.isNotEmpty) plat, if (j.anio.isNotEmpty) j.anio];
    final nombre = datos.isEmpty ? j.titulo : '${j.titulo} (${datos.join(', ')})';
    final ctx = Navigator.of(context, rootNavigator: true).context;
    Navigator.pop(context);
    anadirDiscoACatalogo(
      ctx,
      e,
      widget.raizDisco!,
      nombre: nombre,
      grupo: [tr('Juegos'), if (plat.isNotEmpty) plat].join(' › '),
    );
  }

  Future<void> _anadir() async {
    if (_completando) {
      try {
        await _completado;
      } catch (_) {}
      if (!mounted) return;
    }
    final j = _juego;
    if (j == null) return;
    final plat = plataformaParaAnadir(j.plataforma, _consulta?.plataforma ?? _plataforma.text);
    final o = ObjetoFisico(
      nombre: [if (plat.isNotEmpty) plat, if (j.anio.isNotEmpty) j.anio].isEmpty
          ? j.titulo
          : '${j.titulo} (${[if (plat.isNotEmpty) plat, if (j.anio.isNotEmpty) j.anio].join(', ')})',
      soporte: soporteJuego,
      notas: notasDeFicha(
        j.datos,
        enlaces: {for (final x in j.enlaces.entries) x.key.nombre: x.value},
        imagen: j.portadaGrande.isNotEmpty ? j.portadaGrande : j.portada,
        etiquetaImagen: tr('Carátula'),
        descripcion: j.descripcion,
        etiquetaDescripcion: tr('Descripción'),
      ),
      codigoBarras: j.codigoBarras.isNotEmpty ? j.codigoBarras : (_consulta?.codigo ?? ''),
      grupo: [tr('Juegos'), if (plat.isNotEmpty) plat],
    );
    final otro = await anadirObjetoAlCatalogo(context, e, o);
    if (!mounted || otro == null) return;
    if (!otro) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      ++_peticion;
      _juego = null;
      _completando = false;
      _busqueda = null;
      _consulta = null;
      _elegido = null;
      _rom = null;
      _enDat = '';
      _problemaRom = '';
      _arcade = '';
      _portadas = const [];
      _parecidos = const {};
      _titulo.clear();
      _codigo.clear();
      if (plat.isNotEmpty) _plataforma.text = plat;
    });
  }

  Future<void> _ponerClaves([String motivo = '']) async {
    final ok = await pedirClavesJuegos(context, e, motivo: motivo);
    if (ok && mounted && _consulta != null) await _buscar();
  }

  Future<void> _guardarCaratula() async {
    final j = _juego;
    if (j == null || (j.portadaGrande.isEmpty && j.portada.isEmpty)) return;
    final carpeta = e.ajustes.carpetaInformes;
    final url = j.portadaGrande.isNotEmpty ? j.portadaGrande : j.portada;
    final png = url.toLowerCase().contains('.png') || url.contains('screenscraper');
    final ext = png ? 'png' : 'jpg';
    final destino = await dondeGuardar(
      suggestedName: '${j.nombre.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_')}.$ext',
      initialDirectory: carpeta != null && Directory(carpeta).existsSync() ? carpeta : null,
      acceptedTypeGroups: [
        png
            ? XTypeGroup(label: tr('Imagen PNG'), extensions: ['png'])
            : XTypeGroup(label: tr('Imagen JPG'), extensions: ['jpg', 'jpeg']),
        XTypeGroup(label: tr('Todos los archivos (*.*)'), extensions: ['*']),
      ],
    );
    if (destino == null || !mounted) return;
    var ruta = destino.path;
    if (p.extension(ruta).isEmpty) ruta += '.$ext';
    try {
      final datos = await e.enTarea(tr('Descargando la carátula…'), () async {
        try {
          return await imagenJuego(url);
        } catch (_) {
          return imagenJuego(j.portada);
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
        ..showSnackBar(SnackBar(content: Text(tr('Carátula guardada en «{ruta}».', {'ruta': lugarVisible(ruta)}))));
    } catch (err) {
      if (mounted) await mostrarError(context, err is SocketException ? sinConexionJuegos : err);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final tam = MediaQuery.sizeOf(context);
    final movil = tam.shortestSide < 600 && esTactil(context);
    final j = _juego;
    final paso2 = j != null;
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
              const Icono(Icons.sports_esports_outlined),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  paso2 ? comillas(j.titulo) : tr('Buscar un juego'),
                  style: t.titleLarge,
                  maxLines: movil ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (!paso2)
                IconButton(
                  key: const ValueKey('claves-juegos'),
                  tooltip: tr('Claves de las bases de juegos y DAT…'),
                  onPressed: _ponerClaves,
                  icon: const Icono(Icons.key_outlined),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(child: paso2 ? _paso2(context, j) : _paso1(context)),
          const SizedBox(height: 6),
          Text(creditoJuegos, style: t.bodySmall),
          const SizedBox(height: 6),
          OverflowBar(
            alignment: MainAxisAlignment.end,
            overflowAlignment: OverflowBarAlignment.end,
            spacing: 8,
            overflowSpacing: 4,
            children: [
              if (paso2 && !_completando && widget.raizDisco != null && hayCatalogoParaAnadir(e))
                AyudaRaton(
                  mensaje: tr('Leer el disco y añadirlo a un catálogo con el nombre del juego'),
                  child: FilledButton.tonalIcon(
                    key: const ValueKey('anadir-disco-juego'),
                    onPressed: _anadirDisco,
                    icon: const Icono(Icons.add_to_drive_outlined),
                    label: Text(tr('Añadir el disco al catálogo…')),
                  ),
                ),
              if (paso2 && widget.anadible && _rom == null)
                AyudaRaton(
                  mensaje: tr('Añadir este juego (cartucho, disco o caja) a un catálogo, con sus datos'),
                  child: FilledButton.tonalIcon(
                    key: const ValueKey('anadir-juego'),
                    onPressed: _anadir,
                    icon: const Icono(Icons.add),
                    label: Text(tr('Añadir al catálogo…')),
                  ),
                ),
              if (paso2 && !_completando) ...[
                AyudaRaton(
                  mensaje: tr('Exportar los datos del juego (Word, Excel, texto…) o copiarlos todos'),
                  child: BotonExportarTabla(
                    estado: e,
                    titulo: tr('Exportar los datos del juego'),
                    nombreArchivo: j.nombre,
                    tabla: (im) => tablaJuego(j, caratula: im),
                    imagen: j.portada.isEmpty
                        ? null
                        : () => imagenPngTemporal(j.portadaGrande.isNotEmpty ? j.portadaGrande : j.portada),
                    textoImagen: tr('Con la carátula'),
                  ),
                ),
                if (j.portada.isNotEmpty)
                  AyudaRaton(
                    mensaje: tr('Guardar la carátula en el mayor tamaño que haya'),
                    child: TextButton.icon(
                      onPressed: _guardarCaratula,
                      icon: const Icono(Icons.image_outlined),
                      label: Text(tr('Guardar la carátula…')),
                    ),
                  ),
                if (j.enlaces.length < BaseJuegos.values.length)
                  AyudaRaton(
                    mensaje: tr('Preguntar por este juego a las bases que aún no lo han dado, por si tienen más datos'),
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
                      for (final x in BaseJuegos.values)
                        if (!b.consultadas.contains(x) && !b.sinClave.contains(x)) x.nombre,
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
                      ? tr('Ver los datos del juego elegido')
                      : tr('Ver los datos del juego elegido (o doble clic en él)'),
                  child: FilledButton.icon(
                    key: const ValueKey('siguiente-juego'),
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
    Widget campo(TextEditingController c, String etiqueta, Key key, {String? ayuda, Widget? sufijo}) => TextField(
      key: key,
      controller: c,
      decoration: InputDecoration(labelText: etiqueta, isDense: true, helperText: ayuda, suffixIcon: sufijo),
      onChanged: (_) => setState(() {}),
      onSubmitted: (_) => _buscar(),
    );
    final titulo = campo(_titulo, tr('Título'), const ValueKey('juego-titulo'));
    final plataforma = campo(
      _plataforma,
      tr('Consola u ordenador'),
      const ValueKey('juego-plataforma'),
      sufijo: PopupMenuButton<String>(
        tooltip: tr('Elegir de la lista'),
        icon: const Icono(Icons.arrow_drop_down),
        onSelected: (v) => setState(() => _plataforma.text = v),
        itemBuilder: (_) => [
          for (final x in [...plataformas]..sort((a, b) => a.nombre.compareTo(b.nombre)))
            PopupMenuItem(value: x.nombre, height: 32, child: Text(x.nombre)),
        ],
      ),
    );
    final codigo = campo(_codigo, tr('Código de barras o depósito legal'), const ValueKey('juego-codigo'));
    final botones = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        AyudaRaton(
          mensaje: tr('Buscar con estos datos (Intro)'),
          child: BotonBuscar(
            key: const ValueKey('buscar-juego'),
            buscando: _buscando,
            onPressed: _puedeBuscar ? _buscar : null,
          ),
        ),
        AyudaRaton(
          mensaje: tr('Hacer o elegir fotos de la caja, el cartucho o el disco: TotalTeca lee el código y el título'),
          child: OutlinedButton.icon(
            key: const ValueKey('juego-foto'),
            onPressed: _buscando ? null : _desdeFoto,
            icon: const Icono(Icons.photo_camera_outlined),
            label: Text(tr('Desde una foto…')),
          ),
        ),
        AyudaRaton(
          mensaje: tr(
            'Elegir el archivo del juego (ROM o imagen de disco): se reconoce por sus huellas en los DAT de No-Intro '
            'y Redump y en ScreenScraper',
          ),
          child: OutlinedButton.icon(
            key: const ValueKey('juego-rom'),
            onPressed: _buscando || _leyendoRom ? null : _elegirRom,
            icon: const Icono(Icons.memory_outlined),
            label: Text(tr('Archivo de la ROM…')),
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
              titulo,
              const SizedBox(height: 6),
              plataforma,
              const SizedBox(height: 6),
              codigo,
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
                Expanded(flex: 3, child: titulo),
                const SizedBox(width: 8),
                Expanded(flex: 2, child: plataforma),
                const SizedBox(width: 8),
                SizedBox(width: 200, child: codigo),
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
    final rom = _rom;
    String nombres(Set<BaseJuegos> s) => [
      for (final x in BaseJuegos.values)
        if (s.contains(x)) x.nombre,
    ].join(', ');
    final cabecera = <Widget>[
      Text(
        tr(
          'Escribe el título y, si quieres, la consola; o el código de barras o el depósito legal de la caja. También '
          'puedes hacer una foto o elegir el archivo de la ROM.',
        ),
      ),
      const SizedBox(height: 10),
      _campos(context),
      if (_leyendoRom)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(tr('Leyendo el archivo para sacar sus huellas…'), style: t.bodySmall),
        )
      else if (rom != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: SelectionArea(
            child: Text(
              [
                tr('Archivo: {nombre} ({tamano})', {'nombre': rom.nombre, 'tamano': tamanoLegible(rom.tamano)}),
                if (rom.crc32.isNotEmpty) 'CRC32 ${rom.crc32.toUpperCase()} · SHA-1 ${rom.sha1}',
                if (_enDat.isNotEmpty) _enDat,
                if (_arcade.isNotEmpty) _arcade,
              ].join('\n'),
              style: t.bodySmall,
            ),
          ),
        ),
      if (_problemaRom.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(_problemaRom, style: TextStyle(color: cs.error)),
        ),
      if (!_buscando)
        AvisoOtroTipo(
          actual: MedioFoto.juego,
          estado: e,
          codigo: _consultaActual().codigo,
          titulo: _titulo.text.trim(),
          artista: '',
          sinResultados: b != null && b.juegos.isEmpty && b.problema.isEmpty,
        ),
      const SizedBox(height: 8),
      if (_buscando)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const LinearProgressIndicator(),
              if (_mirandoBase.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  tr('Mirando en {x}…', {'x': _mirandoBase}),
                  key: const ValueKey('juego-mirando'),
                  style: t.bodySmall,
                ),
              ],
            ],
          ),
        )
      else if (_comparando)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const LinearProgressIndicator(),
            const SizedBox(height: 4),
            Text(tr('Comparando tu foto de la carátula con las de los resultados…'), style: t.bodySmall),
          ],
        )
      else if (b != null && b.problema.isNotEmpty)
        Text(b.problema, style: TextStyle(color: cs.error))
      else if (b != null) ...[
        if (b.tituloDe.isNotEmpty && _arcade.isEmpty)
          Text(
            b.tituloDe == baseNombresArcade
                ? tr('Según la lista de MAME y FinalBurn Neo, es «{titulo}».', {'titulo': b.titulo})
                : tr('Según {base}, el código es de «{titulo}».', {'base': b.tituloDe, 'titulo': b.titulo}),
            style: t.bodySmall,
          ),
        Text(
          b.juegos.isEmpty
              ? (b.consultadas.isEmpty && b.titulo.isEmpty && (_consulta?.codigo.trim().isNotEmpty ?? false)
                    // Solo el código y ninguna base lo conoce (pasa mucho con los juegos de PC).
                    ? tr(
                        'El código {x} no está en la Biblioteca Nacional ni en UPCitemdb. Escribe el título o haz una '
                        'foto de la portada.',
                        {'x': _consulta!.codigo.trim()},
                      )
                    : b.consultadas.isEmpty
                    ? tr('No se ha podido buscar: escribe el título (o pon las claves de las bases de juegos).')
                    : tr(
                        'No se ha encontrado nada con estos datos en {x}. Prueba con menos palabras o sin la consola.',
                        {'x': nombres(b.consultadas).replaceAll(', ', tr(' ni '))},
                      ))
              : b.porHuella
              ? tr('Reconocido por las huellas del archivo.')
              : tr('{x}. Elige el tuyo.', {'x': cuenta(b.juegos.length, 'resultado', 'resultados')}),
          style: t.bodySmall,
        ),
        if (b.claveMal.isNotEmpty || b.limite.isNotEmpty || b.sinClave.length >= 4)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                if (b.claveMal.isNotEmpty)
                  Text(tr('No aceptan la clave: {x}.', {'x': nombres(b.claveMal)}), style: t.bodySmall),
                if (b.limite.isNotEmpty)
                  Text(tr('No dejan buscar más por hoy: {x}.', {'x': nombres(b.limite)}), style: t.bodySmall),
                if (b.sinClave.length >= 4)
                  Text(
                    tr('Sin claves de las bases de juegos, solo se ha mirado en la Biblioteca Nacional.'),
                    style: t.bodySmall,
                  ),
                TextButton(
                  key: const ValueKey('poner-claves'),
                  onPressed: _ponerClaves,
                  child: Text(tr('Poner las claves…')),
                ),
              ],
            ),
          ),
      ],
      const SizedBox(height: 4),
    ];
    final filas = [for (var i = 0; i < (b?.juegos.length ?? 0); i++) _fila(context, i, b!.juegos[i])];
    return LayoutBuilder(
      builder: (context, cons) {
        // La cabecera con los campos lleva siempre la misma clave: si no, al abrir el teclado el campo se rehace y el
        // teclado se esconde (como en libros, APK 17).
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

  Widget _fila(BuildContext context, int i, Juego x) {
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
              CaratulaJuego(x.portada, ancho: 46),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (i == 0 && parecido != null && parecido >= 0.7)
                      Text(
                        tr('La carátula que más se parece a tu foto ({x})', {
                          'x': conPorcentaje('${(parecido * 100).round()}'),
                        }),
                        style: TextStyle(color: cs.primary, fontWeight: FontWeight.w600),
                      ),
                    Text(x.titulo, style: const TextStyle(fontWeight: FontWeight.w600)),
                    if (x.plataforma.isNotEmpty) Text(x.plataforma, maxLines: 2, overflow: TextOverflow.ellipsis),
                    Text(
                      [
                        if (x.anio.isNotEmpty) x.anio,
                        if (x.editora.isNotEmpty) x.editora,
                        [
                          for (final b in BaseJuegos.values)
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

  Widget _paso2(BuildContext context, Juego j) {
    final t = Theme.of(context).textTheme;
    final estrecho = MediaQuery.sizeOf(context).width < 560;
    final datos = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (k, v) in j.datos)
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
        for (final MapEntry(:key, :value) in j.enlaces.entries)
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
    final caratula = CaratulaJuego(j.portadaGrande.isNotEmpty ? j.portadaGrande : j.portada, ancho: 160);
    return SelectionArea(
      child: TextoSeparado(
        child: Scrollbar(
          child: ListaSeparada(
            primary: true,
            padding: const EdgeInsets.only(right: 16),
            children: [
              if (estrecho) ...[
                Center(child: caratula),
                const SizedBox(height: 10),
                datos,
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    caratula,
                    const SizedBox(width: 14),
                    Expanded(child: datos),
                  ],
                ),
              if (j.descripcion.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(tr('Descripción'), style: t.titleSmall),
                Text(j.descripcion),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Carátula desde Internet (sin conexión o sin carátula, un mando).
/// La carátula de [url]: de la caché del aparato o descargada (y guardada para la próxima vez).
Future<Uint8List> imagenJuego(String url) async {
  final guardada = imagenGuardada(url);
  if (guardada != null) return guardada;
  final datos = await descargarImagen(url);
  guardarImagen(url, datos);
  return datos;
}

class CaratulaJuego extends StatefulWidget {
  const CaratulaJuego(this.url, {super.key, required this.ancho});
  final String url;
  final double ancho;

  @override
  State<CaratulaJuego> createState() => _CaratulaJuegoState();
}

class _CaratulaJuegoState extends State<CaratulaJuego> {
  Future<Uint8List>? _datos;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void didUpdateWidget(CaratulaJuego antes) {
    super.didUpdateWidget(antes);
    if (antes.url != widget.url) _cargar();
  }

  void _cargar() => _datos = widget.url.isEmpty ? null : imagenJuego(widget.url);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ancho = widget.ancho;
    final alto = ancho * 1.4;
    final vacio = Container(
      width: ancho,
      height: alto,
      decoration: BoxDecoration(color: cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(4)),
      child: Icono(Icons.sports_esports_outlined, color: cs.onSurfaceVariant, size: ancho / 2),
    );
    if (_datos == null) return vacio;
    return FutureBuilder<Uint8List>(
      future: _datos,
      builder: (_, s) => s.data == null
          ? vacio
          : ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Image.memory(
                s.data!,
                width: ancho,
                height: alto,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => vacio,
              ),
            ),
    );
  }
}
