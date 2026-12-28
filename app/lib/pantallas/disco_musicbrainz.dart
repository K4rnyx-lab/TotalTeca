// TotalTeca 2026 – «Buscar disco en MusicBrainz»: meter en un catálogo un CD de audio SIN tenerlo en el
// lector. Se busca por artista y álbum o por código de barras, se elige la edición (y, si tiene varios
// discos, cuáles) y se añade como unidad de CD de audio con sus pistas, duraciones y datos (título,
// artista, álbum, año, género, edición de MusicBrainz y código de barras), igual que al leer el CD.
// La unidad no tiene número de serie: para actualizarla o compararla hay que meter el CD y elegir el lector.
import 'dart:io';
import 'dart:typed_data';

import 'package:totalteca/pantallas/dialogo_movible.dart';
import 'package:material_ui/material_ui.dart';

import 'cabecera_lista.dart';

import '../estado.dart';
import '../nucleo/catalogo.dart';
import '../nucleo/modelos.dart';
import '../util/ayuda_raton.dart';
import '../util/carpeta_mb.dart';
import '../util/foto_disco.dart';
import '../util/formato.dart';
import '../util/libros.dart'
    show
        BaseLibros,
        CodigoIsbn,
        CodigoIssn,
        FichaBne,
        buscarPorDepositoLegal,
        codigoLibro,
        normalizarDepositoLegal,
        sinConexionLibros;
import '../util/tabla_informe.dart';
import '../util/tactil.dart';
import '../util/musicbrainz.dart';
import 'acciones.dart';
import 'anadir_objeto.dart' show destinosObjeto, nombreDestino, preguntarAnadirOtro;
import 'comparar_carpeta_mb.dart';
import 'destino.dart' show grupoConNombre;
import 'emoji.dart';
import 'exportar_disco.dart';
import 'buscar_con_fotos.dart' show abrirConFoto;
import 'foto_disco.dart';
import 'otro_tipo.dart';
import 'texto_separado.dart';
import '../idioma/idioma.dart';
import 'boton_buscar.dart';

/// Grupo que se propone si no se dice otro (como al leer un CD de audio).
String get grupoMusicaMB => tr('Música');

/// Busca un disco en MusicBrainz y lo añade a [catalogo] (por defecto, el activo) en el grupo [grupo]
/// (si no se da, «Música», que se crea si no existe). Devuelve el id de la unidad creada (la primera,
/// si se añaden varios discos de la misma edición) o null si se cancela o falla.
/// Con [foto] (de «Buscar con fotos…»), busca con lo leído en las fotos.
Future<int?> anadirDiscoMusicBrainz(
  BuildContext context,
  EstadoApp estado, {
  Catalogo? catalogo,
  int? grupo,
  ResultadoFotoDisco? foto,
}) async {
  final c0 = catalogo ?? estado.catalogo;
  if (c0 == null) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(tr('Abre o crea primero el catálogo en el que quieres añadir el disco.'))));
    return null;
  }
  var c = c0;
  // Con «¿Añadir otro?» se repite en el mismo catálogo y grupo, como CD Bank (pedido por el usuario el 26/12/2026).
  int? primero;
  var g = grupo;
  var f = foto;
  while (true) {
    if (!context.mounted) return primero;
    final e = await mostrarDialogo<EleccionDiscoMB>(
      context: context,
      builder: (_) => DialogoDiscoMusicBrainz(catalogo: c, grupo: g, estado: estado, foto: f),
    );
    f = null;
    if (e == null || !context.mounted) return primero;
    // En la ventana se puede elegir otro catálogo abierto, abrir otro o crear uno nuevo.
    c = e.catalogo ?? c;
    final ses = estado.sesiones.where((s) => identical(s.catalogo, c)).firstOrNull;
    List<int> ids;
    try {
      ids = await crearUnidadesMB(c, e.discos, grupo: e.grupo, grupoNuevo: e.grupoNuevo);
    } catch (err) {
      if (ses != null) estado.recargarSesion(ses);
      if (context.mounted) await mostrarError(context, err);
      return primero;
    }
    primero ??= ids.first;
    g = e.grupoNuevo != null && e.grupoNuevo!.trim().isNotEmpty
        ? grupoConNombre(c, null, e.grupoNuevo!.trim())
        : e.grupo;
    if (ses != null) {
      estado.recargarSesion(ses);
      estado.activar(ses);
      estado.desplegarHasta(estado.rutaUnidad(ids.first));
      estado.irA(ids.first, null);
    }
    if (!context.mounted) break;
    final pistas = e.discos.fold<int>(0, (t, d) => t + d.disco.pistas.length);
    final hecho = e.discos.length == 1
        ? tr('«{nombre}» añadido con {x}.', {'nombre': e.discos.single.nombre, 'x': cuenta(pistas, 'pista', 'pistas')})
        : '${cuenta(e.discos.length, 'disco añadido', 'discos añadidos')} '
              '(${cuenta(pistas, 'pista', 'pistas')}).';
    final otro = await preguntarAnadirOtro(
      context,
      titulo: tr('Añadido al catálogo'),
      texto: '$hecho ${tr('¿Quieres añadir otro?')}',
      otro: tr('Añadir otro disco'),
    );
    if (!otro) break;
  }
  return primero;
}

/// Lo elegido en el diálogo: cada disco con el nombre de su unidad, y el grupo (id; null = sin grupo) o
/// el nombre del grupo que hay que crear.
class EleccionDiscoMB {
  const EleccionDiscoMB(this.discos, {this.grupo, this.grupoNuevo, this.catalogo});
  final List<({DiscoMB disco, String nombre})> discos;

  /// El catálogo elegido en la ventana (null = el que se le dio).
  final Catalogo? catalogo;
  final int? grupo;
  final String? grupoNuevo;
}

/// Nombre de la unidad para el disco [d] a partir del nombre base («Artista - Álbum - Año»): si la edición tiene
/// varios discos, con « (CD 2)» (o « (Disco 2)» si no es un CD) detrás.
String nombreDiscoMB(String base, DiscoMB d, {String formato = 'CD'}) =>
    d.discos <= 1 ? base : '$base (${etiquetaDiscoMB(d, formato: formato)})';

/// «CD 2» (o «Disco 2» si su formato no es de CD).
String etiquetaDiscoMB(DiscoMB d, {String formato = 'CD'}) =>
    '${formato.isEmpty || formato.toUpperCase().contains('CD') ? 'CD' : tr('Disco')} ${d.disco}';

/// Crea en [c] una unidad de CD de audio por cada disco, con sus pistas y los datos de MusicBrainz, en el
/// grupo [grupo] o en uno nuevo llamado [grupoNuevo]. Todo se deshace de una vez (Ctrl+Z); si algo falla,
/// no queda nada a medias. Devuelve los ids de las unidades, en orden.
Future<List<int>> crearUnidadesMB(
  Catalogo c,
  List<({DiscoMB disco, String nombre})> discos, {
  int? grupo,
  String? grupoNuevo,
}) async {
  if (discos.isEmpty) throw tr('No hay ningún disco que añadir.');
  final ids = <int>[];
  var hecho = false;
  final paso = discos.length == 1
      ? tr('Añadir «{nombre}»', {'nombre': discos.single.nombre})
      : tr('Añadir {length} discos', {'length': discos.length});
  try {
    await c.agrupar(paso, () {
      var g = grupo;
      if (grupoNuevo != null && grupoNuevo.trim().isNotEmpty) {
        // Si ya hay un grupo de primer nivel con ese nombre, se usa ese (no se crea otro igual).
        g = grupoConNombre(c, null, grupoNuevo.trim());
        if (g == null) {
          g = c.crearGrupo(grupoNuevo.trim());
          hecho = true;
        }
      }
      for (final x in discos) {
        final id = c.anadirCdAudio(x.nombre, [for (final p in x.disco.pistas) p.ms], grupo: g);
        hecho = true;
        ids.add(id);
        aplicarDiscoMB(c, id, x.disco);
      }
    });
  } catch (_) {
    if (hecho) await c.deshacer();
    rethrow;
  }
  return ids;
}

/// Id del grupo «Música» del primer nivel de [grupos], si existe.
int? grupoMusicaDe(List<Grupo> grupos) => grupos
    .where((g) => g.padre == null && g.nombre.toLowerCase() == grupoMusicaMB.toLowerCase())
    .map((g) => g.id)
    .firstOrNull;

/// Valores especiales del desplegable de grupo: sin grupo, «Música» (si aún no existe) y un grupo nuevo
/// con el nombre que se escriba.
const _sinGrupo = -1, _grupoNuevo = -2, _grupoOtro = -3;

/// La carpeta de archivos de audio cuyo disco se busca (botón derecho en una carpeta): el nombre da la búsqueda
/// y, elegida la edición, se comparan sus pistas con los archivos (solo consulta).
class CarpetaMB {
  const CarpetaMB({required this.nombre, required this.archivos, String? busqueda, this.disco})
    : busqueda = busqueda ?? nombre;
  final String nombre;
  final List<ArchivoAudio> archivos;

  /// Nombre del que salen artista, álbum y año. En la carpeta de un solo disco de un álbum doble
  /// («Álbum CD2» dentro de «Artista - Álbum - Año»), el de la carpeta del álbum.
  final String busqueda;

  /// Disco que dice el nombre de la carpeta («CD2» → 2): se marca solo ese.
  final int? disco;
}

class DialogoDiscoMusicBrainz extends StatefulWidget {
  const DialogoDiscoMusicBrainz({super.key, required this.catalogo, this.grupo, this.estado, this.carpeta, this.foto});

  /// Lo leído en las fotos («Buscar con fotos…»): se busca con ello al abrir.
  final ResultadoFotoDisco? foto;
  final Catalogo catalogo;
  final int? grupo;

  /// Si se da, la ventana busca el disco de esa carpeta y en vez de «Añadir» compara (no añade nada).
  final CarpetaMB? carpeta;

  /// Para «Exportar» (sin él, no sale ese botón).
  final EstadoApp? estado;

  @override
  State<DialogoDiscoMusicBrainz> createState() => _DialogoDiscoMusicBrainzState();
}

class _DialogoDiscoMusicBrainzState extends State<DialogoDiscoMusicBrainz> {
  final _claveCabecera = GlobalKey();
  // Paso 1: buscar y elegir la edición.
  /// 0 = artista y álbum, 1 = código de barras, 2 = Depósito Legal (discos editados en España).
  int _modo = 0;
  bool get _porCodigo => _modo == 1;
  bool get _porDeposito => _modo == 2;
  final _artista = TextEditingController(), _album = TextEditingController(), _codigo = TextEditingController();
  final _deposito = TextEditingController();

  /// Lo que la Biblioteca Nacional tiene con el Depósito Legal buscado (y su año, para ordenar las ediciones).
  List<FichaBne> _discosBne = const [];
  String _anioDeposito = '';
  String _problemaBne = '';
  bool _buscando = false;
  BusquedaMB? _busqueda;
  int? _elegida;

  // Paso 2: discos, nombre y grupo.
  EdicionMB? _edicion;
  EdicionCompletaMB? _completa;
  bool _cargando = false;
  final Set<int> _marcados = {};
  final _nombre = TextEditingController();
  final _nombreGrupo = TextEditingController();

  /// Catálogo donde se añade: el dado o el elegido en la ventana (pedido por el usuario el 26/12/2026: «Abrir otro
  /// catálogo…» y «Catálogo nuevo…» en todos los medios, como en películas, libros y juegos).
  late Catalogo _catalogo = widget.catalogo;
  late List<Grupo> _grupos = widget.catalogo.grupos();
  late int _grupo = widget.grupo ?? grupoMusicaDe(_grupos) ?? _grupoNuevo;

  /// Cada petición lleva un número: si llega la respuesta de una anterior, no se usa.
  int _peticion = 0;

  /// Año sacado del nombre de la carpeta (para poner primero las ediciones de ese año).
  String _anioCarpeta = '';

  /// De «Reconocer el disco con fotos»: canciones leídas en la parte trasera (0 = no se sabe), fotos de la portada
  /// y, cuando ya se han comparado, el parecido (0-1) de cada edición con ellas.
  int _pistasFoto = 0;
  List<String> _portadas = const [];
  Map<String, double> _parecidos = const {};
  bool _comparando = false;

  @override
  void initState() {
    super.initState();
    final c = widget.carpeta;
    if (c != null) {
      final d = datosDeNombreCarpeta(c.busqueda);
      _artista.text = d.artista;
      _album.text = d.album;
      _anioCarpeta = d.anio;
      // Con algo que buscar, se busca al abrir (se puede cambiar y volver a buscar).
      if (_consulta.isNotEmpty) WidgetsBinding.instance.addPostFrameCallback((_) => _buscar());
    }
    final f = widget.foto;
    if (f != null) WidgetsBinding.instance.addPostFrameCallback((_) => _conFoto(f));
  }

  /// El año buscado: el escrito junto al artista o el álbum («(1975) - Queen») o, si no, el de la carpeta.
  String get _anioBuscado {
    final escrito = anioEscrito(_artista.text);
    if (escrito.isNotEmpty) return escrito;
    final enAlbum = anioEscrito(_album.text);
    return enAlbum.isNotEmpty ? enAlbum : _anioCarpeta;
  }

  /// Primero las ediciones del año buscado y, con una carpeta, con tantas pistas como archivos tiene (el resto,
  /// en el orden de MusicBrainz). El año escrito a mano también ordena (aceptado por el usuario el 18/12/2026).
  List<EdicionMB> _ordenar(List<EdicionMB> l) {
    final c = widget.carpeta;
    final anio = _anioDeposito.isNotEmpty ? _anioDeposito : (_modo != 0 ? '' : _anioBuscado);
    final pistas = c?.archivos.length ?? _pistasFoto;
    if (pistas == 0 && anio.isEmpty) return l;
    int puntos(EdicionMB e) =>
        (anio.isNotEmpty && e.fecha.startsWith(anio) ? 2 : 0) + (pistas > 0 && e.pistas == pistas ? 1 : 0);
    final n = [for (var i = 0; i < l.length; i++) (i, l[i])];
    n.sort((a, b) {
      final d = puntos(b.$2) - puntos(a.$2);
      return d != 0 ? d : a.$1 - b.$1;
    });
    return [for (final x in n) x.$2];
  }

  void _comparar() {
    final r = _completa, c = widget.carpeta;
    if (r == null || c == null) return;
    final discos = [
      for (final k in (_marcados.isEmpty ? List.generate(r.discos.length, (i) => i) : (_marcados.toList()..sort())))
        r.discos[k],
    ];
    if (discos.isEmpty) return;
    mostrarComparacionCarpeta(context, widget.estado, c, discos, caratula: _edicion?.caratula ?? '');
  }

  @override
  void dispose() {
    for (final t in [_artista, _album, _codigo, _deposito, _nombre, _nombreGrupo]) {
      t.dispose();
    }
    super.dispose();
  }

  bool get _puedeBuscar =>
      !_buscando &&
      switch (_modo) {
        1 => limpiarCodigoBarras(_codigo.text).isNotEmpty,
        2 => normalizarDepositoLegal(_deposito.text).isNotEmpty,
        _ => _consulta.isNotEmpty,
      };

  String get _consulta =>
      _porCodigo ? consultaCodigoBarras(_codigo.text) : consultaArtistaAlbum(_artista.text, _album.text);

  /// Busca lo escrito o, si se da, [consultas] (de las fotos): una tras otra hasta que alguna encuentre algo. Con
  /// un [deposito] (Depósito Legal), si las consultas no dan nada, se busca en la Biblioteca Nacional de España y con
  /// lo que tenga (código de barras, número de catálogo, artista y título) se busca la edición en MusicBrainz; si aún
  /// no hay nada, se prueba con [despues].
  Future<void> _buscar([List<String>? consultas, String deposito = '', List<String> despues = const []]) async {
    // Cada búsqueda que pide el usuario empieza con todos los reintentos; los pasos de la cadena los comparten.
    reiniciarReintentosMB();
    // Que se esconda el teclado al buscar (en el móvil tapaba los resultados; pedido por el usuario el 24/12/2026).
    FocusManager.instance.primaryFocus?.unfocus();
    if (consultas == null && !_puedeBuscar) return;
    if (consultas == null && _porDeposito) {
      consultas = const [];
      deposito = _deposito.text;
    }
    // Un ISBN o un ISSN en el código de barras es un libro o una revista: se dice al momento con el botón a libros,
    // sin preguntar a MusicBrainz (portable n276: estuvo minutos reintentando con MusicBrainz ocupado).
    final libro = consultas == null && _modo == 1 ? codigoLibro(_codigo.text) : null;
    if (libro is CodigoIsbn || libro is CodigoIssn) {
      ++_peticion;
      setState(() {
        _idBuscado++;
        _buscado = (codigo: _codigo.text.trim(), deposito: '');
        _buscando = false;
        _busqueda = BusquedaMB([]);
        _elegida = null;
        _discosBne = const [];
        _problemaBne = '';
      });
      return;
    }
    final n = ++_peticion;
    setState(() {
      _idBuscado++;
      _buscado = (
        codigo: _modo == 1 ? _codigo.text.trim() : '',
        deposito: _modo == 2 || deposito.trim().isNotEmpty
            ? (deposito.trim().isNotEmpty ? deposito : _deposito.text)
            : '',
      );
      _buscando = true;
      _busqueda = null;
      _elegida = null;
      _parecidos = const {};
      _discosBne = const [];
      _anioDeposito = '';
      _problemaBne = '';
    });
    var r = BusquedaMB([]);
    Future<bool> probar(List<String> qs) async {
      for (final q in qs) {
        r = await buscarEdiciones(q);
        if (!mounted || n != _peticion) return false;
        // Con algo encontrado o un problema de conexión, no se prueba la siguiente.
        if (r.ediciones.isNotEmpty || r.problema != sinResultadosMB) break;
      }
      return true;
    }

    if (!await probar(consultas ?? [_consulta])) return;
    if (r.ediciones.isEmpty && (r.problema == sinResultadosMB || r.problema.isEmpty) && deposito.trim().isNotEmpty) {
      var bne = <FichaBne>[];
      try {
        bne = await buscarPorDepositoLegal(deposito, tipos: 'ij');
      } catch (e) {
        _problemaBne = e is String ? e : sinConexionLibros;
      }
      if (!mounted || n != _peticion) return;
      setState(() {
        _discosBne = bne;
        _anioDeposito = bne.isEmpty ? '' : bne.first.anio;
        if (bne.isEmpty && _problemaBne.isEmpty) {
          _problemaBne = tr('La Biblioteca Nacional de España no tiene ningún disco con el depósito legal {x}.', {
            'x': normalizarDepositoLegal(deposito),
          });
        }
      });
      if (!await probar([
        for (final d in bne) ...[
          if (d.codigoBarras.isNotEmpty) consultaCodigoBarras(d.codigoBarras),
          if (d.catalogo.isNotEmpty) consultaCatalogo(d.catalogo),
          // Sin espacios también («74321 24254 2» se escribe a veces «74321242542»).
          if (d.catalogo.contains(' ')) consultaCatalogo(d.catalogo.replaceAll(' ', '')),
          if (d.artista.isNotEmpty || d.titulo.isNotEmpty) consultaArtistaAlbum(d.artista, d.titulo),
        ],
      ])) {
        return;
      }
    }
    if (r.ediciones.isEmpty && (r.problema == sinResultadosMB || r.problema.isEmpty) && despues.isNotEmpty) {
      if (!await probar(despues)) return;
    }
    if (r.ediciones.isEmpty && r.problema.isEmpty) r = BusquedaMB([], problema: sinResultadosMB);
    setState(() {
      _buscando = false;
      _busqueda = BusquedaMB(_ordenar(r.ediciones), total: r.total, problema: r.problema);
      _elegida = r.ediciones.isEmpty ? null : 0;
    });
    if (_portadas.isNotEmpty && r.ediciones.isNotEmpty) _compararPortadas(n);
  }

  /// «Desde una foto…»: lee el código de barras y el texto de las fotos del disco y busca con eso.
  /// El código y el Depósito Legal de la última búsqueda (para [AvisoOtroTipo]); [_idBuscado] = 0: aún no se ha buscado.
  ({String codigo, String deposito}) _buscado = (codigo: '', deposito: '');
  int _idBuscado = 0;

  Future<void> _desdeFoto() async {
    // Sin EstadoApp (no hay a dónde pasar), sin los botones para elegir otro tipo.
    final est = widget.estado;
    final f = await reconocerConFotos(context, cambiar: est != null);
    if (f == null || !mounted) return;
    if (f.medio != MedioFoto.disco && est != null) return abrirConFoto(context, est, f);
    await _conFoto(f);
  }

  Future<void> _conFoto(ResultadoFotoDisco f) async {
    _pistasFoto = f.pistas;
    _portadas = f.portadas;
    final consultas = <String>[
      if (f.codigo.isNotEmpty) consultaCodigoBarras(f.codigo),
      if (f.catalogo.isNotEmpty) consultaCatalogo(f.catalogo),
    ];
    // Si el código y el número de catálogo no dan nada, el Depósito Legal (en la BNE) y luego artista y álbum.
    final despues = <String>[
      if (f.artista.isNotEmpty || f.album.isNotEmpty) consultaArtistaAlbum(f.artista, f.album),
      // Si artista y título salieron al revés (en la portada no se sabe cuál es cuál), también así.
      if (f.artista.isNotEmpty && f.album.isNotEmpty) consultaArtistaAlbum(f.album, f.artista),
      // Si con los dos no sale nada (uno mal leído), cada uno por su lado, como título o como artista: siempre hay una
      // lista donde elegir (pedido por el usuario el 24/12/2026).
      if (f.artista.isNotEmpty && f.album.isNotEmpty) ...[
        consultaArtistaAlbum('', f.album),
        consultaArtistaAlbum('', f.artista),
        consultaArtistaAlbum(f.artista, ''),
        consultaArtistaAlbum(f.album, ''),
      ],
    ];
    final deposito = normalizarDepositoLegal(f.depositoLegal);
    if (consultas.isEmpty && despues.isEmpty && deposito.isEmpty) return;
    setState(() {
      _modo = f.codigo.isNotEmpty ? 1 : (deposito.isNotEmpty ? 2 : 0);
      if (f.codigo.isNotEmpty) _codigo.text = f.codigo;
      if (deposito.isNotEmpty) _deposito.text = deposito;
      if (f.artista.isNotEmpty || f.album.isNotEmpty) {
        _artista.text = f.artista;
        _album.text = f.album;
      }
    });
    await _buscar(consultas, deposito, despues);
  }

  /// Compara las fotos de la portada con las carátulas de las ediciones encontradas y pone primero las que más se
  /// parecen (las que no tienen carátula en Cover Art Archive se quedan detrás, en su orden).
  Future<void> _compararPortadas(int n) async {
    final b = _busqueda;
    if (b == null) return;
    setState(() => _comparando = true);
    final fotos = <Uint8List>[];
    for (final p in _portadas) {
      try {
        fotos.add(await File(p).readAsBytes());
      } catch (_) {}
    }
    final ediciones = b.ediciones.take(25).toList();
    final p = fotos.isEmpty
        ? const <String, double>{}
        : await parecidoConCaratulas(fotos, {for (final e in ediciones) e.id: e.caratula});
    if (!mounted || n != _peticion) return;
    final elegida = _elegida == null ? null : b.ediciones[_elegida!];
    final orden = [for (var i = 0; i < b.ediciones.length; i++) (i, b.ediciones[i])];
    orden.sort((x, y) {
      final d = (p[y.$2.id] ?? -1).compareTo(p[x.$2.id] ?? -1);
      return d != 0 ? d : x.$1 - y.$1;
    });
    final nuevas = [for (final x in orden) x.$2];
    setState(() {
      _comparando = false;
      _parecidos = p;
      _busqueda = BusquedaMB(nuevas, total: b.total, problema: b.problema);
      _elegida = p.isNotEmpty ? 0 : (elegida == null ? null : nuevas.indexOf(elegida));
    });
  }

  Future<void> _siguiente() async {
    reiniciarReintentosMB();
    final b = _busqueda, i = _elegida;
    if (b == null || i == null || i >= b.ediciones.length) return;
    final ed = b.ediciones[i];
    final n = ++_peticion;
    setState(() {
      _edicion = ed;
      _completa = null;
      _cargando = true;
      _marcados.clear();
      _nombre.text = ed.nombreUnidad;
    });
    final r = await pedirEdicion(ed.id);
    if (!mounted || n != _peticion) return;
    setState(() {
      _cargando = false;
      _completa = r;
      final conPistas = [
        for (var k = 0; k < r.discos.length; k++)
          if (r.discos[k].pistas.isNotEmpty) k,
      ];
      // Se proponen los CD (si los hay); los DVD, vinilos… se pueden marcar a mano.
      final cds = conPistas.where((k) => _esCd(r, k)).toList();
      // La carpeta de un solo disco («CD2»): solo ese, si la edición lo tiene.
      final soloDisco = widget.carpeta?.disco;
      final esDisco = [
        for (final k in conPistas)
          if (r.discos[k].disco == soloDisco) k,
      ];
      _marcados.addAll(esDisco.isNotEmpty && r.discos.length > 1 ? esDisco : (cds.isNotEmpty ? cds : conPistas));
      if (r.discos.isNotEmpty) _nombre.text = r.discos.first.nombreUnidad;
    });
  }

  static String _formato(EdicionCompletaMB r, int k) => k < r.formatos.length ? r.formatos[k] : '';

  static bool _esCd(EdicionCompletaMB r, int k) {
    final f = _formato(r, k);
    return f.isEmpty || f.toUpperCase().contains('CD');
  }

  void _atras() => setState(() {
    ++_peticion;
    _edicion = null;
    _completa = null;
    _cargando = false;
  });

  bool get _puedeAnadir =>
      _completa != null &&
      _marcados.isNotEmpty &&
      _nombre.text.trim().isNotEmpty &&
      (_grupo != _grupoOtro || _nombreGrupo.text.trim().isNotEmpty);

  void _anadir() {
    final r = _completa;
    if (r == null || !_puedeAnadir) return;
    final base = _nombre.text.trim();
    Navigator.pop(
      context,
      EleccionDiscoMB(
        [
          for (final k in _marcados.toList()..sort())
            (disco: r.discos[k], nombre: nombreDiscoMB(base, r.discos[k], formato: _formato(r, k))),
        ],
        grupo: _grupo >= 0 ? _grupo : null,
        catalogo: identical(_catalogo, widget.catalogo) ? null : _catalogo,
        grupoNuevo: switch (_grupo) {
          _grupoNuevo => grupoMusicaMB,
          _grupoOtro => _nombreGrupo.text.trim(),
          _ => null,
        },
      ),
    );
  }

  Widget _campoArtista() => TextField(
    key: const ValueKey('artista'),
    controller: _artista,
    autofocus: true,
    decoration: InputDecoration(labelText: tr('Artista'), isDense: true),
    onChanged: (_) => setState(() {}),
    onSubmitted: (_) => _buscar(),
  );

  Widget _campoAlbum() => TextField(
    key: const ValueKey('album'),
    controller: _album,
    decoration: InputDecoration(labelText: tr('Álbum'), isDense: true),
    onChanged: (_) => setState(() {}),
    onSubmitted: (_) => _buscar(),
  );

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final tam = MediaQuery.sizeOf(context);
    final paso2 = _edicion != null;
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
                  const Icono(Icons.album_outlined),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      paso2
                          ? (widget.carpeta != null
                                ? comillas(_edicion!.nombre)
                                : tr('Añadir «{nombre}»', {'nombre': _edicion!.nombre}))
                          : widget.carpeta != null
                          ? tr('Buscar en MusicBrainz el disco de «{nombre}»', {'nombre': widget.carpeta!.nombre})
                          : tr('Buscar disco en MusicBrainz'),
                      style: t.titleLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(child: paso2 ? _paso2(context) : _paso1(context)),
              const SizedBox(height: 10),
              OverflowBar(
                alignment: MainAxisAlignment.end,
                overflowAlignment: OverflowBarAlignment.end,
                spacing: 8,
                children: [
                  if (paso2 && widget.estado != null && _completa != null && _completa!.discos.isNotEmpty)
                    AyudaRaton(
                      mensaje: tr('Exportar los datos y las pistas (Word, Excel, texto…) o copiarlos todos'),
                      child: BotonExportarDisco(
                        estado: widget.estado!,
                        discos: () => [
                          for (final k
                              in (_marcados.isEmpty
                                  ? List.generate(_completa!.discos.length, (i) => i)
                                  : (_marcados.toList()..sort())))
                            _completa!.discos[k],
                        ],
                        formato: _edicion?.formato ?? '',
                        sello: _edicion?.sello ?? '',
                        etiqueta: (d) {
                          final r = _completa!;
                          final k = r.discos.indexOf(d);
                          return [
                            etiquetaDiscoMB(d, formato: _formato(r, k)),
                            if (k >= 0 && k < r.titulos.length && r.titulos[k].isNotEmpty) comillas(r.titulos[k]),
                          ].join(' · ');
                        },
                      ),
                    ),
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
                    mensaje: widget.carpeta != null ? tr('Cerrar (Esc)') : tr('Cerrar sin añadir nada (Esc)'),
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(widget.carpeta != null ? tr('Cerrar') : tr('Cancelar')),
                    ),
                  ),
                  if (!paso2)
                    AyudaRaton(
                      mensaje: tr('Ver las pistas y los discos de la edición elegida (o doble clic en ella)'),
                      child: FilledButton.icon(
                        onPressed: _elegida == null ? null : _siguiente,
                        icon: const Icono(Icons.arrow_forward),
                        label: Text(tr('Siguiente')),
                      ),
                    )
                  else if (widget.carpeta != null)
                    AyudaRaton(
                      mensaje: tr(
                        'Poner lado a lado las pistas de este disco y los archivos de la carpeta (no cambia nada)',
                      ),
                      child: FilledButton.icon(
                        onPressed: _completa != null && _completa!.discos.isNotEmpty ? _comparar : null,
                        icon: const Icono(Icons.compare_arrows),
                        label: Text(tr('Comparar con los archivos de la carpeta')),
                      ),
                    )
                  else
                    AyudaRaton(
                      mensaje: tr('Añadir al catálogo el disco con sus pistas y sus datos, sin leerlo del lector'),
                      child: FilledButton.icon(
                        onPressed: _puedeAnadir ? _anadir : null,
                        icon: const Icono(Icons.add),
                        label: Text(tr('Añadir')),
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

  // --- paso 1 ---------------------------------------------------------------------------------------

  Widget _paso1(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final b = _busqueda;
    final cabecera = <Widget>[
      Text(
        widget.carpeta != null
            ? tr(
                'Artista y álbum salen del nombre de la carpeta (cámbialos si hace falta y pulsa Buscar)'
                '{x}. '
                'Elige la edición y compara sus pistas con '
                '{x2} '
                'de audio de la carpeta. No se cambia nada.',
                {
                  'x': _anioCarpeta.isEmpty
                      ? ''
                      : tr('; las ediciones de {x}, el año de la carpeta, van primero', {'x': _anioCarpeta}),
                  'x2': widget.carpeta!.archivos.length == 1
                      ? tr('el archivo')
                      : tr('los {x} archivos', {'x': miles(widget.carpeta!.archivos.length)}),
                },
              )
            : tr(
                'Para añadir un CD de audio sin tenerlo en el lector: búscalo, elige la edición y se añade con sus '
                'pistas, duraciones y datos, como si lo hubieras leído.',
              ),
      ),
      const SizedBox(height: 10),
      Align(
        alignment: Alignment.centerLeft,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SegmentedButton<int>(
            // Sin la ✓: así no cambia de ancho al elegir; lo elegido se ve por el color.
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: 0, icon: Icono(Icons.person_search_outlined), label: Text(tr('Artista y álbum'))),
              ButtonSegment(value: 1, icon: Icono(Icons.qr_code_2), label: Text(tr('Código de barras'))),
              ButtonSegment(
                value: 2,
                icon: Icono(Icons.gavel_outlined),
                label: AyudaRaton(
                  mensaje: tr(
                    'Los discos editados en España llevan el Depósito Legal («D.L. M-24507-1993»); muchos antiguos no '
                    'tienen código de barras. Se busca en la Biblioteca Nacional de España y luego en MusicBrainz',
                  ),
                  child: Text(tr('Depósito legal')),
                ),
              ),
            ],
            selected: {_modo},
            onSelectionChanged: (v) => setState(() => _modo = v.first),
          ),
        ),
      ),
      if (widget.carpeta == null) ...[
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: AyudaRaton(
            mensaje: tr(
              'Hacer o elegir fotos del disco (la parte de atrás y la portada): se leen el código de barras y el '
              'texto, y se busca con ellos',
            ),
            child: OutlinedButton.icon(
              key: const ValueKey('desde-foto'),
              onPressed: _buscando ? null : _desdeFoto,
              icon: const Icono(Icons.photo_camera_outlined),
              label: Text(tr('Desde una foto…')),
            ),
          ),
        ),
      ],
      const SizedBox(height: 10),
      LayoutBuilder(
        builder: (context, restr) {
          final boton = AyudaRaton(
            mensaje: _porDeposito
                ? tr('Buscar el disco en la Biblioteca Nacional de España y su edición en MusicBrainz (Intro)')
                : _porCodigo
                ? tr('Buscar en MusicBrainz las ediciones con este código de barras (Intro)')
                : tr(
                    'Buscar en MusicBrainz los discos de este artista y con este título (basta con uno de los dos) (Intro)',
                  ),
            child: BotonBuscar(buscando: _buscando, onPressed: _puedeBuscar ? _buscar : null),
          );
          // En el móvil en vertical, Artista y Álbum a todo el ancho, uno debajo del otro, y Buscar debajo (A55 con
          // la APK 37: lado a lado solo se veían unas diez letras de cada uno).
          if (!_porDeposito && !_porCodigo && restr.maxWidth < 480) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _campoArtista(),
                const SizedBox(height: 4),
                _campoAlbum(),
                const SizedBox(height: 8),
                Align(alignment: Alignment.centerRight, child: boton),
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (_porDeposito)
                Expanded(
                  child: TextField(
                    key: const ValueKey('deposito'),
                    controller: _deposito,
                    autofocus: !esTactil(context),
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: tr('Depósito legal'),
                      hintText: tr('Como «M-24507-1993» o «B 42771-71»'),
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _buscar(),
                  ),
                )
              else if (_porCodigo)
                Expanded(
                  child: TextField(
                    key: const ValueKey('codigo'),
                    controller: _codigo,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: tr('Código de barras (EAN o UPC)'),
                      hintText: tr('El número que hay bajo las barras, en la parte de atrás'),
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _buscar(),
                  ),
                )
              else ...[
                Expanded(child: _campoArtista()),
                const SizedBox(width: 8),
                Expanded(child: _campoAlbum()),
              ],
              const SizedBox(width: 8),
              boton,
            ],
          );
        },
      ),
      const SizedBox(height: 8),
      if (_buscando) ...[
        const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: LinearProgressIndicator()),
        const AvisoEsperaMB(),
      ] else if (b != null && b.problema.isNotEmpty && !(b.problema == sinResultadosMB && _discosBne.isNotEmpty))
        // Con la ficha de la BNE a la vista, el aviso de MusicBrainz no va en rojo (sí hay datos), y «no tiene ningún
        // disco» no se repite: ya lo dice la ficha (portable n276).
        Text(
          b.problema,
          style: TextStyle(color: b.ediciones.isEmpty && b.total == 0 && _discosBne.isEmpty ? cs.error : null),
        )
      else if (_comparando) ...[
        const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: LinearProgressIndicator()),
        Text(tr('Comparando tu foto de la portada con las carátulas…'), style: t.bodySmall),
      ] else if (b != null && (b.ediciones.isNotEmpty || b.total > 0))
        // Sin ediciones y sin problema (un ISBN, que no se busca aquí) no se dice «0 ediciones encontradas»: ya lo
        // explica el aviso de debajo (portable n278).
        Text(
          b.total > b.ediciones.length
              ? tr(
                  'MusicBrainz tiene {total} ediciones que coinciden; aquí van las '
                  '{length} que más se parecen. Si no está la tuya, afina la búsqueda.',
                  {'total': miles(b.total), 'length': b.ediciones.length},
                )
              : tr(
                  '{x}. '
                  'Elige la tuya (fíjate en el año, el país y el número de pistas).',
                  {'x': cuenta(b.ediciones.length, 'edición encontrada', 'ediciones encontradas')},
                ),
          style: t.bodySmall,
        ),
      if (!_buscando && _problemaBne.isNotEmpty) Text(_problemaBne, style: t.bodySmall),
      // Es de otro tipo (un libro, una película…): se dice y se lleva a su ventana (pedido por el usuario el
      // 24/12/2026; antes, un DVD con solo su código de barras se buscaba aquí: A55 con la APK 18).
      if (!_buscando && _idBuscado > 0)
        AvisoOtroTipo(
          actual: MedioFoto.disco,
          estado: widget.estado,
          codigo: _buscado.codigo,
          deposito: _buscado.deposito,
          titulo: _album.text.trim(),
          artista: _artista.text.trim(),
          sinResultados: b != null && b.ediciones.isEmpty && b.problema == sinResultadosMB && _discosBne.isEmpty,
        ),
      if (!_buscando)
        for (final d in _discosBne.take(3))
          _fichaBne(
            context,
            d,
            sinMusicBrainz: b != null && b.ediciones.isEmpty,
            // MusicBrainz no contestó (ocupado o sin conexión): no se sabe si la tiene (A55 con la APK 17).
            // «No tiene ningún disco» sí es una respuesta: antes salía a la vez que «no se ha podido mirar» (n276).
            sinRespuesta:
                b != null &&
                b.ediciones.isEmpty &&
                b.total == 0 &&
                b.problema.isNotEmpty &&
                b.problema != sinResultadosMB,
          ),
      const SizedBox(height: 4),
    ];
    final filas = [for (var i = 0; i < (b?.ediciones.length ?? 0); i++) _fila(context, i, b!.ediciones[i])];
    return LayoutBuilder(
      builder: (context, cons) {
        // Con poco alto, todo se desplaza junto; si no, la lista de resultados se desplaza sola.
        // La cabecera (con los campos) va con la misma clave en las dos formas: al abrir el teclado en horizontal la
        // ventana se queda baja y pasa a la lista con todo junto; sin la clave el campo se rehacía, perdía el foco y el
        // teclado se escondía (P605 con la APK 17, 24/12/2026).
        final cab = KeyedSubtree(
          key: _claveCabecera,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: cabecera),
        );
        return cabeceraYLista(
          context: context,
          cons: cons,
          cab: cab,
          filas: filas,
          altoMinimo: 330,
          relleno: _sitioBarra,
        );
      },
    );
  }

  /// Ficha del disco en la Biblioteca Nacional de España (con su Depósito Legal), con Exportar.
  Widget _fichaBne(BuildContext context, FichaBne d, {required bool sinMusicBrainz, bool sinRespuesta = false}) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
        border: Border.all(color: cs.outlineVariant),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            sinRespuesta
                ? tr('No se ha podido mirar en MusicBrainz. Datos de la Biblioteca Nacional de España:')
                : sinMusicBrainz
                ? tr('MusicBrainz no tiene esta edición. Datos de la Biblioteca Nacional de España:')
                : tr('En la Biblioteca Nacional de España:'),
            style: t.labelLarge,
          ),
          const SizedBox(height: 4),
          SelectionArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (k, v) in d.datos.where((x) => x.$1 != tr('Datos de')))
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
                    maxLines: k == tr('Contenido') ? 4 : 2,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          if (widget.estado case final estado?)
            Align(
              alignment: Alignment.centerRight,
              child: AyudaRaton(
                mensaje: tr('Exportar los datos del disco (Word, Excel, texto…) o copiarlos todos'),
                child: BotonExportarTabla(
                  estado: estado,
                  titulo: tr('Exportar los datos del disco'),
                  nombreArchivo: [d.artista, d.titulo, d.anio].where((x) => x.isNotEmpty).join(' - '),
                  tabla: (_) => tablaFichaBne(d),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _fila(BuildContext context, int i, EdicionMB e) {
    final cs = Theme.of(context).colorScheme;
    final elegida = i == _elegida;
    final detalles = [
      if (e.fecha.isNotEmpty) fechaIsoLegible(e.fecha),
      if (e.pais.isNotEmpty) e.pais,
      if (e.formato.isNotEmpty) e.formato,
      if (e.pistas > 0) cuenta(e.pistas, 'pista', 'pistas'),
      if (e.sello.isNotEmpty) e.sello,
      if (e.codigoBarras.isNotEmpty) tr('código {codigoBarras}', {'codigoBarras': e.codigoBarras}),
    ].join(' · ');
    final parecido = _parecidos[e.id];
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
            children: [
              _Caratula(e.caratula, lado: 48),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      [e.nombre, if (e.aclaracion.isNotEmpty) '(${e.aclaracion})'].join(' '),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (detalles.isNotEmpty) Text(detalles, maxLines: 2, overflow: TextOverflow.ellipsis),
                    if (parecido != null && i == 0 && parecido >= 0.7)
                      Text(
                        tr('La carátula que más se parece a tu foto ({x})', {
                          'x': conPorcentaje('${(parecido * 100).round()}'),
                        }),
                        style: TextStyle(color: cs.primary, fontWeight: FontWeight.w600),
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

  // --- paso 2 ---------------------------------------------------------------------------------------

  Widget _paso2(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ed = _edicion!;
    final r = _completa;
    if (_cargando || r == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 10),
            Text(tr('Pidiendo las pistas a MusicBrainz…')),
            AvisoEsperaMB(),
          ],
        ),
      );
    }
    if (r.discos.isEmpty) {
      return ListView(
        children: [
          Text(r.problema, style: TextStyle(color: cs.error)),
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
    final primero = r.discos.first;
    final datos = [
      (tr('Artista'), primero.artista),
      (tr('Álbum'), primero.titulo),
      (tr('Año'), primero.anio),
      (tr('Género'), primero.genero),
      (tr('País'), primero.pais),
      (tr('Formato'), ed.formato),
      (tr('Sello'), ed.sello),
      (tr('Código de barras'), primero.codigoBarras),
    ].where((x) => x.$2.isNotEmpty);
    final varios = r.discos.length > 1;
    final marcados = _marcados.toList()..sort();
    final sinDuracion = marcados.any((k) => r.discos[k].pistas.any((p) => p.ms <= 0));
    return SelectionArea(child: _listaPaso2(context, ed, r, datos, varios, marcados, sinDuracion));
  }

  Widget _listaPaso2(
    BuildContext context,
    EdicionMB ed,
    EdicionCompletaMB r,
    Iterable<(String, String)> datos,
    bool varios,
    List<int> marcados,
    bool sinDuracion,
  ) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Scrollbar(
      child: ListaSeparada(
        primary: true,
        padding: _sitioBarra,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Caratula(ed.caratula, lado: 120),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (k, v) in datos)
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
                  ],
                ),
              ),
            ],
          ),
          if (varios) ...[
            const SizedBox(height: 12),
            Text(
              widget.carpeta != null
                  ? tr('Esta edición tiene {length} discos: marca los que hay en la carpeta', {
                      'length': r.discos.length,
                    })
                  : tr('Esta edición tiene {length} discos: marca los que quieres añadir', {'length': r.discos.length}),
              style: t.titleSmall,
            ),
            Text(
              widget.carpeta != null
                  ? tr(
                      'Se comparan sus pistas con los archivos (en subcarpetas «CD1», «CD2»… o con «1-01» en el nombre).',
                    )
                  : tr('Cada uno se añade como una unidad aparte.'),
              style: t.bodySmall,
            ),
            for (var k = 0; k < r.discos.length; k++)
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _marcados.contains(k),
                onChanged: r.discos[k].pistas.isEmpty
                    ? null
                    : (v) => setState(() => v == true ? _marcados.add(k) : _marcados.remove(k)),
                title: Text(
                  [
                    etiquetaDiscoMB(r.discos[k], formato: _formato(r, k)),
                    if (_formato(r, k).isNotEmpty && !_formato(r, k).toUpperCase().contains('CD')) _formato(r, k),
                    if (k < r.titulos.length && r.titulos[k].isNotEmpty) comillas(r.titulos[k]),
                    r.discos[k].pistas.isEmpty
                        ? tr('sin lista de pistas en MusicBrainz')
                        : cuenta(r.discos[k].pistas.length, 'pista', 'pistas'),
                    if (r.discos[k].pistas.isNotEmpty) _duracionTotal(r.discos[k]),
                  ].join(' · '),
                ),
              ),
          ],
          if (widget.carpeta == null) ...[
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('nombre'),
              controller: _nombre,
              decoration: InputDecoration(
                labelText: tr('Nombre de la unidad'),
                helperText: varios ? tr('A cada disco se le añade « (CD 1)», « (CD 2)»… detrás.') : null,
                isDense: true,
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _anadir(),
            ),
            if (widget.estado != null) ...[const SizedBox(height: 12), _campoCatalogo(widget.estado!)],
            const SizedBox(height: 12),
            KeyedSubtree(
              key: ValueKey('grupos-${identityHashCode(_catalogo)}'),
              child: DropdownButtonFormField<int>(
                key: const ValueKey('grupo'),
                initialValue: _grupo,
                isExpanded: true,
                decoration: InputDecoration(labelText: tr('Grupo'), isDense: true),
                items: [
                  DropdownMenuItem(value: _sinGrupo, child: Text(tr('Sin grupo'))),
                  if (grupoMusicaDe(_grupos) == null)
                    DropdownMenuItem(
                      value: _grupoNuevo,
                      child: Text(tr('{grupoMusicaMB} (grupo nuevo)', {'grupoMusicaMB': grupoMusicaMB})),
                    ),
                  for (final (g, nivel) in _gruposEnOrden())
                    DropdownMenuItem(
                      value: g.id,
                      child: Padding(
                        padding: EdgeInsets.only(left: 16.0 * nivel),
                        child: Text(g.nombre, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  DropdownMenuItem(value: _grupoOtro, child: Text(tr('Grupo nuevo…'))),
                ],
                onChanged: (v) => setState(() => _grupo = v ?? _grupo),
              ),
            ),
            if (_grupo == _grupoOtro) ...[
              const SizedBox(height: 8),
              TextField(
                key: const ValueKey('nombreGrupo'),
                controller: _nombreGrupo,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: tr('Nombre del grupo nuevo'),
                  helperText: tr('Se crea en el primer nivel del catálogo (si ya hay uno con ese nombre, se usa ese).'),
                  isDense: true,
                ),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _anadir(),
              ),
            ],
          ],
          const SizedBox(height: 14),
          Text(tr('Pistas'), style: t.titleSmall),
          for (final k in marcados) ...[
            if (varios)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  widget.carpeta != null
                      ? etiquetaDiscoMB(r.discos[k], formato: _formato(r, k))
                      : nombreDiscoMB(_nombre.text.trim(), r.discos[k], formato: _formato(r, k)),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            for (final p in r.discos[k].pistas) _filaPista(p, r.discos[k]),
          ],
          if (marcados.isEmpty) Text(tr('Marca al menos un disco.')),
          const SizedBox(height: 10),
          if (sinDuracion && widget.carpeta == null)
            Text(
              tr('Algunas pistas no tienen duración en MusicBrainz: se añaden con duración 0.'),
              style: TextStyle(color: cs.error),
            ),
          if (widget.carpeta == null)
            Text(
              tr(
                'Se añade sin leer el disco, así que no tiene número de serie: para actualizarlo o compararlo más '
                'adelante, mete el CD en el lector y elígelo cuando TotalTeca lo pida.',
              ),
              style: t.bodySmall,
            ),
        ],
      ),
    );
  }

  /// Sube con cada «Abrir otro catálogo…»/«Catálogo nuevo…»: si se cancela o falla, el campo vuelve a enseñar el
  /// catálogo que había (A55 con la APK 30).
  int _vueltas = 0;

  static const _abrirOtro = '\u0000abrir';
  static const _catalogoNuevo = '\u0000nuevo';

  /// Catálogo donde se añade: los abiertos, «Abrir otro catálogo…» y «Catálogo nuevo…» (se abren junto a los demás
  /// y quedan elegidos).
  Widget _campoCatalogo(EstadoApp e) {
    final destinos = destinosObjeto(e);
    final actual = destinos.where((s) => identical(s.catalogo, _catalogo)).firstOrNull;
    Widget texto(String t) => Text(t, overflow: TextOverflow.ellipsis);
    return DropdownButtonFormField<Object>(
      key: ValueKey('catalogo-mb-${destinos.length}-${identityHashCode(actual)}-$_vueltas'),
      initialValue: actual,
      isExpanded: true,
      decoration: InputDecoration(labelText: tr('Catálogo'), isDense: true),
      items: [
        for (final s in destinos) DropdownMenuItem(value: s, child: texto(nombreDestino(s))),
        DropdownMenuItem(value: _abrirOtro, child: texto(tr('Abrir otro catálogo…'))),
        DropdownMenuItem(value: _catalogoNuevo, child: texto(tr('Catálogo nuevo…'))),
      ],
      onChanged: (v) async {
        if (v is SesionCatalogo) {
          _cambiarCatalogo(v.catalogo!);
          return;
        }
        final antes = e.sesiones.toSet();
        if (v == _abrirOtro) {
          await abrirCatalogo(context, e, null, true);
        } else {
          await nuevoCatalogo(context, e, junto: true);
        }
        if (!mounted) return;
        _vueltas++;
        final nuevo = destinosObjeto(e).where((s) => !antes.contains(s)).firstOrNull;
        if (nuevo != null) {
          _cambiarCatalogo(nuevo.catalogo!);
        } else {
          setState(() {}); // se canceló: vuelve a enseñar el que había
        }
      },
    );
  }

  void _cambiarCatalogo(Catalogo c) {
    if (identical(c, _catalogo)) return; // el mismo: se queda el grupo elegido
    setState(() {
      _catalogo = c;
      _grupos = c.grupos();
      _grupo = grupoMusicaDe(_grupos) ?? _grupoNuevo;
    });
  }

  /// Grupos del catálogo en orden de árbol, con su nivel (0 = primer nivel).
  List<(Grupo, int)> _gruposEnOrden() {
    final out = <(Grupo, int)>[];
    void hijos(int? padre, int nivel) {
      final l = _grupos.where((g) => g.padre == padre).toList()..sort((a, b) => compararNombres(a.nombre, b.nombre));
      for (final g in l) {
        out.add((g, nivel));
        if (nivel < 20) hijos(g.id, nivel + 1);
      }
    }

    hijos(null, 0);
    return out;
  }

  static String _duracionTotal(DiscoMB d) => duracionLegible(d.pistas.fold<int>(0, (t, p) => t + p.ms));
}

/// Carátula pequeña desde Cover Art Archive (sin conexión o sin carátula, un icono de disco).
class _Caratula extends StatelessWidget {
  const _Caratula(this.url, {required this.lado});
  final String url;
  final double lado;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hueco = Container(
      color: cs.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Icono(Icons.album, size: lado * 0.6, color: cs.onSurfaceVariant),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox.square(
        dimension: lado,
        child: Image.network(
          url,
          fit: BoxFit.cover,
          cacheWidth: lado > 60 ? 250 : 96,
          errorBuilder: (_, _, _) => hueco,
          loadingBuilder: (_, hijo, progreso) => progreso == null ? hijo : hueco,
        ),
      ),
    );
  }
}

/// Qué se decidió al ver los datos de un disco leído en el lector ([verDatosDiscoMB]).
enum RespuestaDatosMB { anadir, anadirCatalogo, otraEdicion, noAnadir }

/// Muestra los datos de MusicBrainz de un disco que está en el lector (carátula, artista, álbum, año,
/// pistas…) SIN añadir nada (pedido por el usuario): con [anadir] (p. ej. «Añadir a la sesión rápida»),
/// ofrece añadirlo; con [otraEdicion], volver a elegir la edición. Cerrar = no añadirlo.
Future<RespuestaDatosMB> verDatosDiscoMB(
  BuildContext context,
  DiscoMB d, {
  String? anadir,
  bool otraEdicion = false,
  EstadoApp? estado,
  bool anadirCatalogo = false,
}) async {
  final t = Theme.of(context).textTheme;
  final datos = [
    (tr('Artista'), d.artista),
    (tr('Álbum'), d.titulo),
    (tr('Año'), d.anio),
    (tr('Género'), d.genero),
    (tr('País'), d.pais),
    if (d.discos > 1) (tr('Disco'), tr('{x} de {x2}', {'x': d.disco, 'x2': d.discos})),
    (tr('Código de barras'), d.codigoBarras),
    (tr('Pistas'), '${d.pistas.length} (${duracionLegible(d.pistas.fold<int>(0, (t, p) => t + p.ms))})'),
  ].where((x) => x.$2.isNotEmpty);
  final r = await mostrarDialogo<RespuestaDatosMB>(
    context: context,
    builder: (dc) => AlertDialog(
      scrollable: true,
      title: Text(d.nombre, maxLines: 2, overflow: TextOverflow.ellipsis),
      content: SizedBox(
        width: 620,
        child: SelectionArea(
          child: TextoSeparado(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Caratula(DiscoMB.caratula(d.idEdicion), lado: 120),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final (k, v) in datos)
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
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(tr('Pistas'), style: t.titleSmall),
                for (final p in d.pistas) _filaPista(p, d),
                const SizedBox(height: 10),
                Text(
                  anadir == null
                      ? tr('Datos de MusicBrainz: todavía no se ha añadido nada.')
                      : tr(
                          'Datos de MusicBrainz: todavía no se ha añadido nada. Si lo añades, TotalTeca lee el disco '
                          'y pone estos datos en sus pistas.',
                        ),
                  style: t.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        if (estado != null)
          AyudaRaton(
            mensaje: tr('Exportar los datos y las pistas (Word, Excel, texto…) o copiarlos todos'),
            child: BotonExportarDisco(estado: estado, discos: () => [d]),
          ),
        if (otraEdicion)
          AyudaRaton(
            mensaje: tr('Volver a la lista de ediciones de este disco'),
            child: TextButton.icon(
              onPressed: () => Navigator.pop(dc, RespuestaDatosMB.otraEdicion),
              icon: const Icono(Icons.arrow_back),
              label: Text(tr('Otra edición')),
            ),
          ),
        TextButton(
          onPressed: () => Navigator.pop(dc, RespuestaDatosMB.noAnadir),
          child: Text(anadir == null ? tr('Cerrar') : tr('No añadirlo')),
        ),
        // Con «Añadir a un catálogo…» (lo principal), leerlo en la sesión rápida queda como segunda opción.
        if (anadir != null && anadirCatalogo)
          TextButton.icon(
            onPressed: () => Navigator.pop(dc, RespuestaDatosMB.anadir),
            icon: const Icono(Icons.bolt),
            label: Text(anadir),
          )
        else if (anadir != null)
          FilledButton.icon(
            onPressed: () => Navigator.pop(dc, RespuestaDatosMB.anadir),
            icon: const Icono(Icons.add),
            label: Text(anadir),
          ),
        if (anadirCatalogo)
          AyudaRaton(
            mensaje: tr('Leer el disco y añadirlo a un catálogo con estos datos, sin pasar por la sesión rápida'),
            child: FilledButton.icon(
              onPressed: () => Navigator.pop(dc, RespuestaDatosMB.anadirCatalogo),
              icon: const Icono(Icons.add_to_drive_outlined),
              label: Text(tr('Añadir a un catálogo…')),
            ),
          ),
      ],
    ),
  );
  return r ?? RespuestaDatosMB.noAnadir;
}

Widget _filaPista(PistaMB p, DiscoMB d) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 1),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(width: 30, child: Text(p.numero.toString().padLeft(2, '0'))),
      Expanded(child: Text(p.artista.isNotEmpty && p.artista != d.artista ? '${p.titulo} — ${p.artista}' : p.titulo)),
      const SizedBox(width: 8),
      Text(p.ms > 0 ? duracionLegible(p.ms) : '—'),
    ],
  ),
);

/// Hueco a la derecha de las listas con barra de desplazamiento, para que la barra no tape la flecha de los
/// desplegables ni las duraciones (visto por el usuario el 15/12/2026).
const _sitioBarra = EdgeInsets.only(right: 16);

/// Lo que pasa mientras se espera a MusicBrainz (reintentos con cuenta atrás), bajo la barra de progreso; nada
/// si no hay nada especial.
class AvisoEsperaMB extends StatelessWidget {
  const AvisoEsperaMB({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String>(
    valueListenable: esperaMB,
    builder: (context, texto, _) => texto.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 4),
            child: Text(
              tr('{texto} Puedes cerrar la ventana si no quieres esperar.', {'texto': texto}),
              key: const ValueKey('espera-mb'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
  );
}

/// Los datos de un disco de la Biblioteca Nacional de España, para exportarlos.
TablaInforme tablaFichaBne(FichaBne d) {
  final t = TablaInforme(
    titulo: [d.artista, d.titulo].where((x) => x.isNotEmpty).join(' - '),
    subtitulo: tr('Datos del disco · generado el {fecha} por TotalTeca 2026', {'fecha': fechaDia(DateTime.now())}),
    encabezados: [tr('Dato'), tr('Valor')],
  );
  for (final (k, v) in d.datos) {
    t.fila([k, v]);
  }
  t.fila([
    tr('Página en {base}', {'base': BaseLibros.bne.nombre}),
    d.enlace,
  ]);
  return t;
}
