// TotalTeca 2026 – acciones rápidas (1.1): una «Sesión rápida» temporal donde se consulta todo
// sin añadir nada a los catálogos de verdad (decisiones del usuario, 13/12/2026):
// - una sola sesión que reúne lo leído al momento: unidades o carpetas y discos del lector (con
//   MusicBrainz) o buscados a mano en MusicBrainz;
// - los catálogos .tteca o .cba consultados salen cada uno como un catálogo más, con el rayo y sin poder
//   guardarse («consultas»; pedido por el usuario en las pruebas de la n245, para no confundirlos con grupos);
// - dentro se puede hacer todo (buscar, informes, estadísticas, duplicados, fichas…);
// - se distingue con una franja ámbar, icono de rayo y nombre en cursiva; Guardar no se puede usar;
// - «Pasar a un catálogo…» lleva lo marcado (o todo) a un catálogo nuevo, abierto o guardado;
// - al cerrarla, si tiene algo, se pregunta; nunca deja rastro (ni recientes, ni abiertos, ni
//   historial de Buscar, ni copias de seguridad, ni archivos temporales).
import 'dart:io';
import 'dart:math' as math;

import 'package:file_selector/file_selector.dart';
import '../util/unidades_android.dart' show rutaLegible;
import '../util/elegir_archivo.dart';
import 'package:totalteca/pantallas/dialogo_movible.dart';
import 'package:material_ui/material_ui.dart';
import '../util/tactil.dart';
import 'package:path/path.dart' as p;

import '../estado.dart';
import '../nucleo/catalogo.dart';
import '../nucleo/modelos.dart';
import '../util/ayuda_raton.dart';
import '../util/formato.dart';
import '../util/musicbrainz.dart';
import 'acciones.dart';
import 'colecciones.dart' show extColeccion, leerColeccion;
import 'carpetas_android.dart';
import 'destino.dart';
import 'disco_musicbrainz.dart';
import 'pelicula_tmdb.dart' show buscarPeliculaTmdb;
import 'juego.dart' show buscarJuego;
import 'libro.dart' show buscarLibro;
import 'buscar_con_fotos.dart' show buscarConFotos;
import 'foto_disco.dart' show ResultadoFotoDisco;
import 'emoji.dart';
import '../idioma/idioma.dart';

/// Color de la sesión rápida (franja, icono del árbol): ámbar, el de la «T» del logo.
const colorRapida = Color(0xFFF59E0B);

/// Icono de la sesión rápida.
const iconoRapida = Icons.bolt;

/// Las acciones rápidas, en el orden en que se ofrecen.
enum AccionRapida {
  catalogos(
    Icons.folder_open_outlined,
    /*tr*/ 'Consultar catálogos…',
    /*tr*/ 'Uno o varios catálogos de TotalTeca (.tteca), de CD Bank (.cba) o una colección (.ttcol), sin convertirlos ni guardarlos.',
  ),
  unidades(
    Icons.usb_outlined,
    /*tr*/ 'Leer unidades o carpetas…',
    /*tr*/ 'Lee al momento una o varias unidades conectadas o carpetas, para buscar en ellas o sacar informes.',
  ),
  discos(
    Icons.album_outlined,
    /*tr*/ 'Leer discos del lector…',
    /*tr*/ 'Lee los CD, DVD o Blu-ray que tengas metidos; los CD de audio, con sus datos de MusicBrainz.',
  ),
  fotos(
    Icons.photo_camera_outlined,
    /*tr*/ 'Buscar con fotos…',
    /*tr*/ 'Haz o elige fotos de un disco, una película, un libro, una revista o un juego: TotalTeca reconoce qué es y lo busca.',
  ),
  musicbrainz(
    Icons.travel_explore,
    /*tr*/ 'Buscar un disco en MusicBrainz…',
    /*tr*/ 'Busca un CD por artista y álbum o por su código de barras y míralo sin tenerlo en el lector.',
  ),
  tmdb(
    Icons.local_movies_outlined,
    /*tr*/ 'Buscar una película en TMDb…',
    /*tr*/ 'Busca una película por su título y mira sus datos (póster, reparto, sinopsis…) sin tener el DVD o Blu-ray.',
  ),
  libro(
    Icons.menu_book_outlined,
    /*tr*/ 'Buscar un libro o una revista…',
    /*tr*/ 'Por su ISBN o ISSN, por título y autor o con una foto: portada, editorial, año, páginas, sinopsis…',
  ),
  juego(
    Icons.sports_esports_outlined,
    /*tr*/ 'Buscar un juego…',
    /*tr*/ 'Por título y consola, por el código de la caja, con una foto o por el archivo de la ROM: carátula, año, editora…',
  );

  const AccionRapida(this.icono, this._titulo, this._descripcion);
  final IconData icono;
  final String _titulo, _descripcion;

  String get titulo => tr(_titulo);
  String get descripcion => tr(_descripcion);
}

/// «Buscar un disco en MusicBrainz…» en la sesión rápida: el CD se añade a ella, sin tenerlo en el lector.
Future<void> buscarDiscoMusicBrainzRapido(BuildContext context, EstadoApp estado, {ResultadoFotoDisco? foto}) async {
  final nueva = estado.sesionRapida == null;
  final antes = estado.sesiones.contains(estado.sesion) ? estado.sesion : null;
  final enInicio = estado.enInicio;
  SesionCatalogo? ses;
  if (!await intentar(context, () async => ses = await estado.abrirRapida()) || !context.mounted) return;
  await anadirDiscoMusicBrainz(context, estado, catalogo: ses!.catalogo, foto: foto);
  if (nueva) estado.quitarRapidaVacia(ses!, antes: antes, enInicioAntes: enInicio);
}

/// La ventana «Consulta rápida»: elegir qué consultar. Desde la tarjeta de Inicio y el botón «Rápido».
/// Todas las opciones se ven a la vez, sin desplazar, en cualquier pantalla (pedido por el usuario el 26/12/2026):
/// en una, dos o tres columnas según el ancho, y con menos márgenes si la pantalla es baja.
Future<void> consultaRapida(BuildContext context, EstadoApp estado) async {
  // En Android, los discos (lectores de CD/DVD por OTG) siguen en espera.
  final acciones = [
    for (final x in AccionRapida.values)
      if (!Platform.isAndroid || x != AccionRapida.discos) x,
  ];
  final a = await mostrarDialogo<AccionRapida>(
    context: context,
    encajar: true,
    builder: (d) {
      final t = MediaQuery.sizeOf(d);
      final movil = formaPantalla(d) == Forma.movil;
      final bajo = t.height < 700;
      final cols = t.width >= 840 && (bajo || t.width >= 1200) ? 3 : (t.width >= 600 ? 2 : 1);
      final margen = movil || bajo ? 12.0 : 40.0;
      final ancho = math.min(t.width - 2 * margen - 8, switch (cols) {
        3 => 1080.0,
        2 => 760.0,
        _ => 520.0,
      });
      final compacta = movil || bajo;
      final filas = <Widget>[];
      for (var i = 0; i < acciones.length; i += cols) {
        filas.add(
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var k = i; k < i + cols; k++)
                  Expanded(
                    child: k < acciones.length
                        ? _OpcionRapida(
                            accion: acciones[k],
                            compacta: compacta,
                            alElegir: () => Navigator.pop(d, acciones[k]),
                          )
                        : const SizedBox(),
                  ),
              ],
            ),
          ),
        );
      }
      return AlertDialog(
        scrollable: true,
        insetPadding: EdgeInsets.symmetric(horizontal: margen, vertical: compacta ? 12 : 24),
        titlePadding: compacta ? const EdgeInsets.fromLTRB(16, 12, 16, 0) : null,
        contentPadding: compacta ? const EdgeInsets.fromLTRB(12, 6, 12, 0) : null,
        actionsPadding: compacta ? const EdgeInsets.fromLTRB(16, 0, 16, 8) : null,
        title: Row(
          children: [
            Icono(iconoRapida, color: colorRapida),
            const SizedBox(width: 8),
            Expanded(child: Text(tr('Consulta rápida'))),
          ],
        ),
        content: SizedBox(
          width: ancho,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // En una pantalla muy baja (móvil en horizontal) la explicación no cabe con todas las opciones: la
              // franja ámbar y la ayuda ya dicen que no se guarda nada.
              if (t.height >= 480)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    tr(
                      'Los catálogos que consultes se abren aparte, cada uno con su nombre; lo que leas al momento va a la '
                      '«Sesión rápida». En todos puedes buscar, sacar informes, ver estadísticas o duplicados como en '
                      'cualquier catálogo, y al cerrarlos no queda nada guardado.',
                    ),
                    style: Theme.of(d).textTheme.bodySmall,
                  ),
                ),
              if (t.height >= 480) SizedBox(height: compacta ? 4 : 8),
              ...filas,
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('Cancelar')))],
      );
    },
  );
  if (a == null || !context.mounted) return;
  await hacerAccionRapida(context, estado, a);
}

/// Una opción de la Consulta rápida: icono, nombre y explicación corta.
class _OpcionRapida extends StatelessWidget {
  const _OpcionRapida({required this.accion, required this.compacta, required this.alElegir});
  final AccionRapida accion;
  final bool compacta;
  final VoidCallback alElegir;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: alElegir,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 6, vertical: compacta ? 5 : 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icono(accion.icono, size: compacta ? 22 : 26, color: tema.colorScheme.primary),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(accion.titulo, style: tema.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                  Text(accion.descripcion, style: tema.textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> hacerAccionRapida(BuildContext context, EstadoApp estado, AccionRapida a) => switch (a) {
  AccionRapida.catalogos => consultarCatalogos(context, estado),
  AccionRapida.unidades => leerVariasRapido(context, estado, discos: false),
  AccionRapida.discos => leerVariasRapido(context, estado, discos: true),
  AccionRapida.fotos => buscarConFotos(context, estado),
  AccionRapida.musicbrainz => buscarDiscoMusicBrainzRapido(context, estado),
  AccionRapida.tmdb => buscarPeliculaTmdb(context, estado),
  AccionRapida.libro => buscarLibro(context, estado),
  AccionRapida.juego => buscarJuego(context, estado),
};

// --- consultar catálogos ---------------------------------------------------------------------------

/// Consulta uno o varios catálogos (.tteca, .cba o los de una colección .ttcol): cada uno se abre aparte, como
/// un catálogo más con el rayo, que no se guarda. Los archivos elegidos no cambian.
Future<void> consultarCatalogos(BuildContext context, EstadoApp estado, [List<String>? rutas]) async {
  rutas ??= [
    for (final f in await abrirVariosArchivos(
      acceptedTypeGroups: [
        XTypeGroup(
          label: tr('Catálogos de TotalTeca, de CD Bank y colecciones (*.tteca; *.cba; *.ttcol)'),
          extensions: ['tteca', 'cba', 'ttcol'],
        ),
        tipoTodos,
      ],
      confirmButtonText: tr('Consultar'),
    ))
      f.path,
  ];
  if (rutas.isEmpty || !context.mounted) return;
  // Las colecciones se cambian por sus catálogos.
  final lista = <String>[];
  for (final r in rutas) {
    if (p.extension(r).toLowerCase() == extColeccion) {
      try {
        lista.addAll([
          for (final (c, existe) in leerColeccion(r))
            if (existe) c,
        ]);
      } catch (e) {
        await mostrarError(context, tr('No se ha podido leer la colección «{r}»: {e}', {'r': p.basename(r), 'e': e}));
        if (!context.mounted) return;
      }
    } else {
      lista.add(r);
    }
  }
  if (lista.isEmpty) return;
  SesionCatalogo? ultima;
  var hechas = 0;
  for (final r in lista) {
    if (!context.mounted) return;
    final ok = await intentar(context, () async {
      ultima = await consultarUno(estado, r);
      hechas++;
    });
    if (!ok) break;
  }
  if (ultima != null) {
    estado.activar(ultima!);
    ultima!.desplegados.add('r');
    estado.seleccionar(const NodoRaiz());
    estado.avisarRapida(
      hechas == 1
          ? tr('«{nombre}» abierto para consultar: no se guarda y el archivo no cambia.', {
              'nombre': ultima!.catalogo!.nombre,
            })
          : tr('{hechas} catálogos abiertos para consultar: no se guardan y los archivos no cambian.', {
              'hechas': hechas,
            }),
    );
  }
}

/// Abre un catálogo para consultarlo (sin guardar) y lo pone en el árbol. Lo de antes no se puede «deshacer».
@visibleForTesting
Future<SesionCatalogo> consultarUno(EstadoApp estado, String ruta) async {
  if (!File(ruta).existsSync()) throw tr('No se encuentra «{ruta}».', {'ruta': ruta});
  final nombre = estado.nombreLibreConsulta(p.basenameWithoutExtension(ruta));
  if (p.extension(ruta).toLowerCase() == '.cba') {
    // CD Bank: se importa en un catálogo temporal (no se convierte ni se guarda nada).
    final c = await Catalogo.temporal(nombre);
    c.consultaDe = ruta;
    try {
      await estado.enTarea(
        tr('Leyendo {ruta}…', {'ruta': p.basename(ruta)}),
        () => c.importarCdBank(ruta),
        lectura: true,
        cuenta: (/*tr*/ 'disco importado', /*tr*/ 'discos importados'),
      );
      c.olvidarDeshacer();
    } catch (_) {
      c.cerrar();
      rethrow;
    }
    return estado.anadirConsulta(c);
  }
  // TotalTeca: se abre en una copia temporal, que se borra al cerrarla.
  final c = await estado.enTarea(
    tr('Abriendo {ruta}…', {'ruta': p.basename(ruta)}),
    () => Catalogo.consulta(ruta, nombre: nombre, progreso: estado.avance),
  );
  return estado.anadirConsulta(c);
}

// --- leer unidades, carpetas y discos al momento ---------------------------------------------------

/// Lee al momento una o varias unidades conectadas, carpetas o discos y los mete en la sesión rápida.
/// Con [discos], la ventana empieza con los discos del lector marcados; con [marcar], solo esa unidad (desde
/// el aviso de unidad conectada o disco metido).
Future<void> leerVariasRapido(BuildContext context, EstadoApp estado, {required bool discos, String? marcar}) async {
  if (!await asegurarPermisoUnidades(context) || !context.mounted) return;
  final eleccion = await mostrarDialogo<_LecturaRapida>(
    context: context,
    builder: (d) => _DialogoLeerVarias(estado: estado, discos: discos, marcar: marcar),
  );
  if (eleccion == null || eleccion.rutas.isEmpty || !context.mounted) return;
  await _leerEnRapida(context, estado, eleccion);
}

/// Lee [rutas] en la sesión rápida con las opciones de siempre; con [mb], el CD de audio de la primera ruta
/// con esos datos de MusicBrainz, ya elegidos y vistos (desde el menú de la unidad conectada).
Future<void> leerRutasEnRapida(BuildContext context, EstadoApp estado, List<String> rutas, {DiscoMB? mb}) =>
    _leerEnRapida(
      context,
      estado,
      _LecturaRapida(rutas, estado.ajustes.nivelMultimedia, estado.ajustes.incluirSistema, mb == null),
      mbFijo: mb,
    );

Future<void> _leerEnRapida(BuildContext context, EstadoApp estado, _LecturaRapida eleccion, {DiscoMB? mbFijo}) async {
  final nueva = estado.sesionRapida == null;
  final antes = estado.sesiones.contains(estado.sesion) ? estado.sesion : null;
  final enInicio = estado.enInicio;
  SesionCatalogo? ses;
  if (!await intentar(context, () async => ses = await estado.abrirRapida()) || !context.mounted) return;
  final s = ses!;
  final c = s.catalogo!;
  final nivelAntes = estado.ajustes.nivelMultimedia;
  Catalogo.nivelMultimedia = eleccion.nivelMultimedia;
  Catalogo.incluirSistema = eleccion.incluirSistema;
  int? ultima;
  var leidas = 0;
  try {
    for (final ruta in eleccion.rutas) {
      if (!context.mounted) return;
      final v = await Catalogo.volumenAsync(ruta);
      final soporte = v?.tipoSoporte ?? 0;
      final esRaiz = v != null && p.equals(p.normalize(v.raiz), p.normalize(ruta));
      var nombre = esRaiz ? (v.etiqueta.isNotEmpty ? v.etiqueta : nombreSinEtiqueta(ruta)) : p.basename(ruta);
      if (nombre.isEmpty) nombre = ruta;
      // CD de audio: sus datos de MusicBrainz (si hay varias ediciones, se elige).
      DiscoMB? mb = identical(ruta, eleccion.rutas.first) ? mbFijo : null;
      if (mb != null) nombre = nombreDiscoMB(mb.nombreUnidad, mb);
      if (mb == null && eleccion.musicBrainz && esRaiz && (soporte == 5 || soporte == 6)) {
        final r = await estado.enTarea(
          tr('Buscando el disco en MusicBrainz…'),
          () => buscarEnMusicBrainz(Catalogo.idDisco(ruta)),
        );
        if (!context.mounted) return;
        // Primero se ven los datos (pedido por el usuario): añadirlo a la sesión rápida es opcional.
        var saltar = false;
        while (r.discos.isNotEmpty) {
          mb = r.discos.length == 1 ? r.discos.first : await elegirEdicionMB(context, r.discos);
          if (mb == null || !context.mounted) break;
          final que = await verDatosDiscoMB(
            context,
            mb,
            anadir: tr('Añadir a la sesión rápida'),
            otraEdicion: r.discos.length > 1,
            estado: estado,
          );
          if (!context.mounted) return;
          if (que == RespuestaDatosMB.otraEdicion) continue;
          saltar = que == RespuestaDatosMB.noAnadir;
          break;
        }
        if (saltar) continue;
        if (mb != null) nombre = nombreDiscoMB(mb.nombreUnidad, mb);
      }
      final nombreGrupo = grupoPorContenido(ruta, soporte);
      if (!context.mounted) return;
      final ok = await intentar(context, () async {
        await c.agrupar(tr('Leer «{nombre}»', {'nombre': nombre}), () async {
          final previo = grupoConNombre(c, null, nombreGrupo);
          final g = previo ?? c.crearGrupo(nombreGrupo);
          final int id;
          try {
            id = await estado.enTarea(
              tr('Leyendo {ruta}…', {'ruta': ruta}),
              () => c.anadirUnidad(ruta, nombre: nombreLibreUnidad(c, g, nombre), grupo: g),
              lectura: true,
            );
          } catch (_) {
            // Cancelada o fallida: el grupo creado para ella no se queda vacío (P605, APK 15).
            if (previo == null) await quitarGrupoVacio(c, g);
            rethrow;
          }
          if (mb != null) {
            try {
              aplicarDiscoMB(c, id, mb);
            } catch (_) {}
          }
          ultima = id;
          leidas++;
        });
      });
      if (!ok) break;
    }
  } finally {
    Catalogo.nivelMultimedia = nivelAntes;
    Catalogo.incluirSistema = estado.ajustes.incluirSistema;
  }
  estado.recargarSesion(s);
  if (nueva && leidas == 0) estado.quitarRapidaVacia(s, antes: antes, enInicioAntes: enInicio);
  if (ultima != null && identical(estado.sesion, s)) {
    estado.desplegarHasta(estado.rutaUnidad(ultima!));
    estado.irA(ultima!, null);
  }
  if (leidas > 0) {
    estado.avisarRapida(tr('{x} en la sesión rápida.', {'x': cuenta(leidas, 'unidad leída', 'unidades leídas')}));
  }
}

/// «Disco (E:)» para una unidad sin etiqueta.
String nombreSinEtiqueta(String raiz) {
  final r = raiz.replaceAll(RegExp(r'[\\/]+$'), '');
  return r.isEmpty ? tr('Disco') : tr('Disco ({r})', {'r': r});
}

/// Elegir entre varias ediciones de MusicBrainz del mismo disco. null = ninguna (sin sus datos).
Future<DiscoMB?> elegirEdicionMB(BuildContext context, List<DiscoMB> discos) => mostrarDialogo<DiscoMB>(
  context: context,
  builder: (d) => AlertDialog(
    scrollable: true,
    title: Text(tr('Elige la edición del disco')),
    content: SizedBox(
      width: 560,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final x in discos)
            ListTile(
              leading: const Icono(Icons.album_outlined),
              title: Text(x.nombre),
              subtitle: Text(x.descripcion),
              onTap: () => Navigator.pop(d, x),
            ),
        ],
      ),
    ),
    actions: [TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('Sin datos de MusicBrainz')))],
  ),
);

class _LecturaRapida {
  const _LecturaRapida(this.rutas, this.nivelMultimedia, this.incluirSistema, this.musicBrainz);
  final List<String> rutas;
  final int nivelMultimedia;
  final bool incluirSistema, musicBrainz;
}

class _DialogoLeerVarias extends StatefulWidget {
  const _DialogoLeerVarias({required this.estado, required this.discos, this.marcar});
  final EstadoApp estado;
  final bool discos;
  final String? marcar;
  @override
  State<_DialogoLeerVarias> createState() => _DialogoLeerVariasState();
}

class _DialogoLeerVariasState extends State<_DialogoLeerVarias> {
  EstadoApp get e => widget.estado;

  /// Lo que se puede leer: (ruta, nombre a la vista, icono), y si está marcado.
  final _filas = <(String, String, IconData)>[];
  final _marcadas = <String>{};
  late int _nivel = e.ajustes.nivelMultimedia;
  late bool _sistema = e.ajustes.incluirSistema;
  late bool _mb = e.ajustes.musicBrainz;

  @override
  void initState() {
    super.initState();
    for (final u in e.conectadas.lista) {
      if (!u.legible || u.enLaNube) continue;
      final v = u.volumen!;
      final et = v.etiqueta.isNotEmpty
          ? v.etiqueta
          : (u.esLector
                ? (u.lector!.tipoDisco.isEmpty ? (enIngles ? 'Disc' : 'Disco') : u.lector!.tipoDisco)
                : tr('Disco local'));
      final icono = u.esLector
          ? (v.tipoSoporte == 5 || v.tipoSoporte == 6 ? Icons.album_outlined : Icons.album)
          : (v.externa ? Icons.usb_outlined : Icons.storage_outlined);
      _filas.add((u.raiz, u.letra.isEmpty ? et : '$et (${u.letra})', icono));
      if (widget.marcar != null ? u.raiz == widget.marcar : widget.discos && u.esLector) _marcadas.add(u.raiz);
    }
  }

  Future<void> _anadirCarpetas() async {
    final rutas = await elegirVariasCarpetas(context, boton: tr('Leer estas carpetas'));
    if (!mounted) return;
    setState(() {
      for (final r in rutas) {
        if (!_filas.any((f) => f.$1 == r)) _filas.add((r, rutaLegible(r), Icons.folder_outlined));
        _marcadas.add(r);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final alto = MediaQuery.sizeOf(context).height;
    return AlertDialog(
      icon: Icono(iconoRapida, color: colorRapida),
      title: Text(widget.discos ? tr('Leer discos del lector') : tr('Leer unidades o carpetas')),
      content: SizedBox(
        width: 560,
        height: (alto - 280).clamp(200, 520).toDouble(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('Marca lo que quieres leer. Va a la sesión rápida: al cerrarla no queda nada guardado.')),
            const SizedBox(height: 8),
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(border: Border.all(color: cs.outlineVariant)),
                child: _filas.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            widget.discos
                                ? tr('No hay ningún disco en los lectores. Mete uno o elige una carpeta.')
                                : tr('No hay unidades conectadas que leer. Elige una carpeta.'),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    : ListView(
                        children: [
                          for (final (ruta, nombre, icono) in _filas)
                            CheckboxListTile(
                              dense: true,
                              controlAffinity: ListTileControlAffinity.leading,
                              value: _marcadas.contains(ruta),
                              onChanged: (v) =>
                                  setState(() => v == true ? _marcadas.add(ruta) : _marcadas.remove(ruta)),
                              secondary: Icono(icono),
                              title: Text(nombre, overflow: TextOverflow.ellipsis),
                            ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _anadirCarpetas,
              icon: const Icono(Icons.create_new_folder_outlined),
              label: Text(tr('Añadir carpetas…')),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<int>(
              initialValue: _nivel,
              isExpanded: true,
              decoration: InputDecoration(labelText: tr('Archivos de audio y vídeo')),
              items: [
                DropdownMenuItem(value: 0, child: Text(tr('Nada'))),
                DropdownMenuItem(value: 1, child: Text(tr('Solo duración y calidad'))),
                DropdownMenuItem(value: 2, child: Text(tr('Duración, calidad y etiquetas'))),
              ],
              onChanged: (v) => setState(() => _nivel = v ?? _nivel),
            ),
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _sistema,
              onChanged: (v) => setState(() => _sistema = v ?? false),
              title: Text(tr('Incluir las carpetas del sistema')),
            ),
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _mb,
              onChanged: (v) => setState(() => _mb = v ?? false),
              title: Text(tr('Buscar los datos de los CD de audio en MusicBrainz')),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancelar'))),
        FilledButton.icon(
          onPressed: _marcadas.isEmpty
              ? null
              : () => Navigator.pop(
                  context,
                  _LecturaRapida(
                    [
                      for (final f in _filas)
                        if (_marcadas.contains(f.$1)) f.$1,
                    ],
                    _nivel,
                    _sistema,
                    _mb,
                  ),
                ),
          icon: const Icono(Icons.play_arrow),
          label: Text(_marcadas.length <= 1 ? tr('Leer') : tr('Leer {length}', {'length': _marcadas.length})),
        ),
      ],
    );
  }
}

// --- pasar a un catálogo ---------------------------------------------------------------------------

/// Lo que se pasa de la sesión rápida: grupos (con todo lo suyo), unidades y carpetas.
@visibleForTesting
class QueSePasa {
  final grupos = <Grupo>[];
  final unidades = <Unidad>[];
  final carpetas = <Entrada>[];
  int archivosSueltos = 0;
  bool todo = false;

  bool get vacio => grupos.isEmpty && unidades.isEmpty && carpetas.isEmpty;

  String get texto {
    final partes = [
      if (grupos.isNotEmpty) cuenta(grupos.length, 'grupo', 'grupos'),
      if (unidades.isNotEmpty) cuenta(unidades.length, 'unidad', 'unidades'),
      if (carpetas.isNotEmpty) cuenta(carpetas.length, 'carpeta', 'carpetas'),
    ];
    if (partes.length < 2) return partes.join();
    return '${partes.sublist(0, partes.length - 1).join(', ')} y ${partes.last}';
  }
}

/// Lo marcado en la sesión rápida o, si no hay nada marcado, todo.
@visibleForTesting
QueSePasa queSePasa(SesionCatalogo s) {
  final q = QueSePasa();
  final m = s.marcados;
  void todo() {
    q
      ..todo = true
      ..grupos.addAll(s.grupos.where((g) => g.padre == null))
      ..unidades.addAll(s.unidadesSinGrupo());
  }

  if (m.isEmpty || m.contains('r')) {
    todo();
    return q;
  }
  // Un grupo marcado dentro de otro marcado ya va con él; igual las unidades y carpetas.
  bool grupoCubierto(int? id) {
    for (var g = id; g != null; g = s.grupo(g)?.padre) {
      if (m.contains('g$g')) return true;
    }
    return false;
  }

  bool unidadCubierta(int u) =>
      m.contains('u$u') ||
      (m.contains('s') && !s.grupos.any((g) => g.unidadesDirectas.contains(u))) ||
      s.grupos.any((g) => g.unidadesDirectas.contains(u) && grupoCubierto(g.id));
  for (final k in m) {
    final id = int.tryParse(k.substring(1));
    switch (k[0]) {
      case 's':
        q.unidades.addAll(s.unidadesSinGrupo().where((u) => !s.grupos.any((g) => g.unidadesDirectas.contains(u.id))));
      case 'g' when id != null:
        final g = s.grupo(id);
        if (g != null && !grupoCubierto(g.padre)) q.grupos.add(g);
      case 'u' when id != null:
        final u = s.unidad(id);
        final enGrupo = s.grupos.any((g) => g.unidadesDirectas.contains(id) && grupoCubierto(g.id));
        if (u != null && !enGrupo && !(m.contains('s') && !s.grupos.any((g) => g.unidadesDirectas.contains(id)))) {
          q.unidades.add(u);
        }
      case 'c' when id != null:
        try {
          final x = s.catalogo!.entrada(id);
          // Una carpeta dentro de otra marcada ya va con ella.
          final dentro = s.catalogo!.antepasados(id).any((a) => a.id != id && m.contains('c${a.id}'));
          if (!unidadCubierta(x.unidad) && !dentro) q.carpetas.add(x);
        } catch (_) {}
      case 'f':
        q.archivosSueltos++;
    }
  }
  if (q.vacio && q.archivosSueltos == 0) todo();
  return q;
}

/// «Pasar a un catálogo…»: copia lo marcado en la sesión rápida (o todo) a un catálogo de verdad
/// (nuevo, abierto o guardado) y al grupo que se elija. La sesión rápida sigue como estaba.
/// Devuelve true si se ha pasado.
Future<bool> pasarACatalogo(BuildContext context, EstadoApp estado) async {
  final s = estado.sesion.rapida ? estado.sesion : estado.sesionRapida;
  if (s == null || estado.tarea != null) return false;
  estado.activar(s);
  final deDonde = s.esConsulta ? comillas(s.catalogo!.nombre) : tr('la sesión rápida');
  if (!s.tieneAlgo) {
    await mostrarError(
      context,
      tr('{x} está vacía: no hay nada que pasar.', {
        'x': s.esConsulta ? comillas(s.catalogo!.nombre) : tr('La sesión rápida'),
      }),
    );
    return false;
  }
  final q = queSePasa(s);
  if (q.vacio) {
    await mostrarError(
      context,
      tr(
        'Solo hay archivos sueltos marcados. Se pueden pasar grupos, unidades y carpetas: marca la carpeta que los tiene.',
      ),
    );
    return false;
  }
  final destino = Destino(estado, sinActual: true);
  final ok = await mostrarDialogo<bool>(
    context: context,
    builder: (d) => AlertDialog(
      scrollable: true,
      icon: const Icono(Icons.drive_file_move_outline),
      title: Text(tr('Pasar a un catálogo')),
      content: SizedBox(
        width: 520,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              q.todo
                  ? tr(
                      'Se pasa todo lo de {deDonde} ({texto}). Si solo quieres una parte, márcala antes con «Seleccionar».',
                      {'deDonde': deDonde, 'texto': q.texto},
                    )
                  : tr('Se pasa lo marcado: {texto}.', {'texto': q.texto}),
            ),
            if (q.archivosSueltos > 0)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  tr(
                    '{x} '
                    '(solo grupos, unidades y carpetas).',
                    {
                      'x': cuenta(
                        q.archivosSueltos,
                        'archivo suelto marcado no se pasa',
                        'archivos sueltos marcados no se pasan',
                      ),
                    },
                  ),
                  style: TextStyle(color: Theme.of(d).colorScheme.onSurfaceVariant),
                ),
              ),
            const SizedBox(height: 12),
            SelectorDestino(destino: destino),
            const SizedBox(height: 8),
            Text(
              tr('{x} sigue abierta, como estaba.', {'x': s.esConsulta ? tr('La consulta') : tr('La sesión rápida')}),
              style: TextStyle(fontSize: 12, color: Theme.of(d).colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr('Cancelar'))),
        ListenableBuilder(
          listenable: destino,
          builder: (_, _) => FilledButton.icon(
            icon: const Icono(Icons.drive_file_move_outline),
            onPressed: destino.listo ? () => Navigator.pop(d, true) : null,
            label: Text(tr('Pasar')),
          ),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) {
    destino.descartar();
    return false;
  }
  final c = s.catalogo!;
  final otroAbierto = destino.abierta != null;
  final nombreDestino = destino.nombreCatalogo;
  try {
    await destino.catalogo.agrupar(tr('Pasar de {deDonde}', {'deDonde': deDonde}), () async {
      final dentro = destino.grupoFinal();
      await estado.enTarea(tr('Pasando a {nombreDestino}…', {'nombreDestino': nombreDestino}), () async {
        for (final g in q.grupos) {
          await copiarArbolDeGrupo(s, g, destino.catalogo, dentro);
        }
        for (final u in q.unidades) {
          await c.copiarA(
            destino.catalogo,
            u.id,
            grupo: dentro,
            nombre: nombreLibreUnidad(destino.catalogo, dentro, u.nombre),
          );
        }
        for (final x in q.carpetas) {
          await c.copiarA(
            destino.catalogo,
            x.unidad,
            carpeta: x.id,
            grupo: dentro,
            nombre: nombreLibreUnidad(destino.catalogo, dentro, x.nombre),
          );
        }
      });
    });
    await estado.enTarea(tr('Guardando {nombreDestino}…', {'nombreDestino': nombreDestino}), destino.terminar);
  } catch (err) {
    destino.descartar();
    if (context.mounted) await mostrarError(context, err);
    return false;
  }
  estado.avisar();
  estado.avisarRapida(
    tr('Pasado a {nombreDestino}: {texto}{x}.', {
      'nombreDestino': nombreDestino,
      'texto': q.texto,
      'x': otroAbierto ? tr(' (sin guardar todavía)') : ' (guardado)',
    }),
  );
  return true;
}

// --- cerrar ----------------------------------------------------------------------------------------

/// Antes de cerrar la sesión rápida: si tiene algo, se pregunta (no se guarda nada). false = no cerrar.
Future<bool> puedeCerrarRapida(BuildContext context, EstadoApp estado, SesionCatalogo s) async {
  // Una consulta se cierra sin preguntar: su archivo de origen sigue como estaba.
  if (s.esConsulta) return true;
  while (s.tieneAlgo) {
    if (estado.tarea != null) {
      await mostrarError(context, tr('Espera a que termine «{tarea}».', {'tarea': estado.tarea}));
      return false;
    }
    final r = await mostrarDialogo<String>(
      context: context,
      builder: (d) => AlertDialog(
        scrollable: true,
        icon: Icono(iconoRapida, color: colorRapida),
        title: Text(tr('¿Cerrar la sesión rápida?')),
        content: Text(
          tr(
            'Tiene {x}. No se guarda nada: al cerrarla se borra '
            'todo sin dejar rastro. Si quieres conservar algo, pásalo antes a un catálogo.',
            {'x': cuenta(s.unidades.length, 'unidad', 'unidades')},
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('Cancelar'))),
          TextButton(onPressed: () => Navigator.pop(d, 'pasar'), child: Text(tr('Pasar a un catálogo…'))),
          FilledButton(
            autofocus: true,
            onPressed: () => Navigator.pop(d, 'cerrar'),
            child: Text(tr('Cerrar sin guardar')),
          ),
        ],
      ),
    );
    if (r == null || !context.mounted) return false;
    if (r == 'cerrar') return true;
    await pasarACatalogo(context, estado);
    if (!context.mounted) return false;
  }
  return true;
}

/// Cierra la sesión rápida o la consulta [s] (por defecto, la activa si es temporal; si no, la sesión rápida).
/// La sesión rápida pregunta si tiene algo; una consulta se cierra sin más (su archivo no cambia).
Future<void> cerrarRapida(BuildContext context, EstadoApp estado, [SesionCatalogo? s]) async {
  s ??= estado.sesion.rapida ? estado.sesion : estado.sesionRapida;
  if (s == null) return;
  if (!await puedeCerrarRapida(context, estado, s) || !context.mounted) return;
  estado.cerrar(cual: s);
}

// --- franja ----------------------------------------------------------------------------------------

/// Franja ámbar encima de las pantallas mientras se trabaja en la sesión rápida o en una consulta. A la
/// derecha, los avisos (en lugar de abajo, donde tapaban botones).
class FranjaRapida extends StatelessWidget {
  const FranjaRapida({super.key, required this.estado});
  final EstadoApp estado;

  @override
  Widget build(BuildContext context) {
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    final fondo = oscuro ? const Color(0xFF4A3305) : const Color(0xFFFEF3C7);
    final texto = oscuro ? const Color(0xFFFDE68A) : const Color(0xFF78350F);
    final libre = estado.tarea == null;
    final consulta = estado.sesion.esConsulta;
    final aviso = estado.avisoRapida;
    return Material(
      color: fondo,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 2,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icono(iconoRapida, color: oscuro ? colorRapida : const Color(0xFFB45309), size: 20),
                const SizedBox(width: 6),
                // En el móvil en vertical la frase no cabe en una línea: se parte (Flexible) en lugar de salirse.
                Flexible(
                  child: Text(
                    consulta
                        ? tr('Consulta: no se guarda y el archivo original no cambia')
                        : tr('Sesión rápida: al cerrarla no se guarda nada'),
                    style: TextStyle(color: texto, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            AyudaRaton(
              mensaje: tr('Consultar otros catálogos o leer al momento unidades, carpetas o discos.'),
              child: TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: texto, visualDensity: VisualDensity.compact),
                onPressed: libre ? () => consultaRapida(context, estado) : null,
                icon: const Icono(Icons.add, size: 18),
                label: Text(tr('Consultar más…')),
              ),
            ),
            AyudaRaton(
              mensaje: tr('Copia lo marcado (o todo, si no hay nada marcado) a un catálogo nuevo, abierto o guardado.'),
              child: TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: texto, visualDensity: VisualDensity.compact),
                onPressed: libre ? () => pasarACatalogo(context, estado) : null,
                icon: const Icono(Icons.drive_file_move_outline, size: 18),
                label: Text(tr('Pasar a un catálogo…')),
              ),
            ),
            AyudaRaton(
              mensaje: consulta
                  ? tr('Cierra esta consulta. El archivo original sigue como estaba.')
                  : tr('Cierra la sesión rápida y borra todo lo que tiene, sin dejar rastro.'),
              child: TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: texto, visualDensity: VisualDensity.compact),
                onPressed: libre ? () => cerrarRapida(context, estado) : null,
                icon: const Icono(Icons.close, size: 18),
                label: Text(consulta ? tr('Cerrar la consulta') : tr('Cerrar la sesión rápida')),
              ),
            ),
            // El aviso se parte en varias líneas si no cabe (ventana pequeña o letra grande).
            if (aviso != null)
              Text.rich(
                TextSpan(
                  children: [
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Icono(Icons.info_outline, color: texto, size: 18),
                      ),
                    ),
                    TextSpan(text: aviso),
                  ],
                ),
                style: TextStyle(color: texto, fontStyle: FontStyle.italic),
              ),
          ],
        ),
      ),
    );
  }
}

/// «Datos del disco en MusicBrainz…» de un CD de audio (o mixto) que está en el lector [raiz] (pedido por el
/// usuario): lo busca, eliges la edición y ves sus datos (con «Exportar»), sin añadir nada. Desde ahí se puede
/// leer en la sesión rápida con esos datos. Si no está en MusicBrainz, ofrece buscarlo a mano.
Future<void> datosDiscoDelLector(BuildContext context, EstadoApp estado, String raiz) async {
  final ctx = Navigator.of(context, rootNavigator: true).context;
  final r = await estado.enTarea(
    tr('Buscando el disco en MusicBrainz…'),
    () => buscarEnMusicBrainz(Catalogo.idDisco(raiz)),
  );
  if (!ctx.mounted) return;
  if (r.discos.isEmpty) {
    final aMano = await mostrarDialogo<bool>(
      context: ctx,
      builder: (d) => AlertDialog(
        icon: const Icono(Icons.album_outlined),
        title: Text(tr('Datos del disco en MusicBrainz')),
        content: Text(
          tr('{problema}\n\nPuedes buscarlo a mano por artista y álbum o por el código de barras de la caja.', {
            'problema': r.problema,
          }),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr('Cerrar'))),
          FilledButton.icon(
            onPressed: () => Navigator.pop(d, true),
            icon: const Icono(Icons.search),
            label: Text(tr('Buscar a mano…')),
          ),
        ],
      ),
    );
    if (aMano == true && ctx.mounted) await buscarDiscoMusicBrainzRapido(ctx, estado);
    return;
  }
  while (true) {
    if (!ctx.mounted) return;
    final mb = r.discos.length == 1 ? r.discos.first : await elegirEdicionMB(ctx, r.discos);
    if (mb == null || !ctx.mounted) return;
    final que = await verDatosDiscoMB(
      ctx,
      mb,
      anadir: tr('Leerlo en la sesión rápida'),
      otraEdicion: r.discos.length > 1,
      estado: estado,
      anadirCatalogo: hayCatalogoParaAnadir(estado),
    );
    if (que == RespuestaDatosMB.otraEdicion) continue;
    if (que == RespuestaDatosMB.anadirCatalogo && ctx.mounted) {
      await anadirDiscoACatalogo(ctx, estado, raiz, consultaMB: r, discoMB: mb);
      return;
    }
    if (que == RespuestaDatosMB.anadir && ctx.mounted) await leerRutasEnRapida(ctx, estado, [raiz], mb: mb);
    return;
  }
}

/// «Datos del disco en MusicBrainz…» de un CD de audio del catálogo: si está en el lector, se busca por el
/// disco; si no, con la edición de MusicBrainz que se guardó al añadirlo. Solo para verlos y exportarlos.
Future<void> datosDiscoCatalogado(BuildContext context, EstadoApp estado, Unidad u) async {
  final ctx = Navigator.of(context, rootNavigator: true).context;
  final ruta = await Catalogo.rutaConectadaAsync(u);
  if (!ctx.mounted) return;
  if (ruta != null) return datosDiscoDelLector(ctx, estado, ruta);
  var pistas = estado.contenido(u.id, null);
  final carpeta = pistas.where((x) => x.esCarpeta && x.nombre == 'Pistas de audio').firstOrNull;
  if (carpeta != null) pistas = estado.contenido(u.id, carpeta.id);
  final id = pistas.map((x) => x.multimedia.idMusicBrainz).where((x) => x.isNotEmpty).firstOrNull;
  if (id == null) {
    await mostrarDialogo<void>(
      context: ctx,
      builder: (d) => AlertDialog(
        icon: const Icono(Icons.album_outlined),
        title: Text(tr('Datos del disco en MusicBrainz')),
        content: Text(
          tr(
            '«{nombre}» se añadió sin datos de MusicBrainz y no está en el lector. Mete el CD y vuelve a '
            'intentarlo, o actualiza la unidad con la casilla «Buscar los datos del disco en MusicBrainz».',
            {'nombre': u.nombre},
          ),
        ),
        actions: [FilledButton(onPressed: () => Navigator.pop(d), child: Text(tr('Cerrar')))],
      ),
    );
    return;
  }
  final r = await estado.enTarea(tr('Pidiendo los datos a MusicBrainz…'), () => pedirEdicion(id));
  if (!ctx.mounted) return;
  if (r.discos.isEmpty) {
    await mostrarError(ctx, r.problema);
    return;
  }
  // El disco de la edición con el mismo número de pistas (en las de varios discos); si no, el primero.
  final n = pistas.where((x) => x.duracion > 0).length;
  final d = r.discos.where((x) => x.pistas.length == n).firstOrNull ?? r.discos.first;
  await verDatosDiscoMB(ctx, d, estado: estado);
}
