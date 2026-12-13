// TotalTeca 2026 – acciones rápidas (1.1): una «Sesión rápida» temporal donde se consulta todo
// sin añadir nada a los catálogos de verdad (decisiones del usuario, 13/12/2026):
// - una sola sesión que reúne lo consultado: catálogos .tteca o .cba de CD Bank (cada uno en un grupo
//   con su nombre y sus grupos dentro), unidades o carpetas leídas al momento y discos del lector (con
//   MusicBrainz) o buscados a mano en MusicBrainz;
// - dentro se puede hacer todo (buscar, informes, estadísticas, duplicados, fichas…);
// - se distingue con una franja ámbar, icono de rayo y nombre en cursiva; Guardar no se puede usar;
// - «Pasar a un catálogo…» lleva lo marcado (o todo) a un catálogo nuevo, abierto o guardado;
// - al cerrarla, si tiene algo, se pregunta; nunca deja rastro (ni recientes, ni abiertos, ni
//   historial de Buscar, ni copias de seguridad, ni archivos temporales).
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../estado.dart';
import '../nucleo/catalogo.dart';
import '../nucleo/modelos.dart';
import '../util/ayuda_raton.dart';
import '../util/formato.dart';
import '../util/musicbrainz.dart';
import 'acciones.dart';
import 'colecciones.dart' show extColeccion, leerColeccion;
import 'destino.dart';
import 'disco_musicbrainz.dart';
import 'emoji.dart';

/// Color de la sesión rápida (franja, icono del árbol): ámbar, el de la «T» del logo.
const colorRapida = Color(0xFFF59E0B);

/// Icono de la sesión rápida.
const iconoRapida = Icons.bolt;

/// Las acciones rápidas, en el orden en que se ofrecen.
enum AccionRapida {
  catalogos(
    Icons.folder_open_outlined,
    'Consultar catálogos…',
    'Uno o varios catálogos de TotalTeca (.tteca), de CD Bank (.cba) o una colección (.ttcol), sin convertirlos ni guardarlos.',
  ),
  unidades(
    Icons.usb_outlined,
    'Leer unidades o carpetas…',
    'Lee al momento una o varias unidades conectadas o carpetas, para buscar en ellas o sacar informes.',
  ),
  discos(
    Icons.album_outlined,
    'Leer discos del lector…',
    'Lee los CD, DVD o Blu-ray que tengas metidos; los CD de audio, con sus datos de MusicBrainz.',
  ),
  musicbrainz(
    Icons.travel_explore,
    'Buscar un disco en MusicBrainz…',
    'Busca un CD por artista y álbum o por su código de barras y míralo sin tenerlo en el lector.',
  );

  const AccionRapida(this.icono, this.titulo, this.descripcion);
  final IconData icono;
  final String titulo, descripcion;
}

/// «Buscar un disco en MusicBrainz…» en la sesión rápida: el CD se añade a ella, sin tenerlo en el lector.
Future<void> buscarDiscoMusicBrainzRapido(BuildContext context, EstadoApp estado) async {
  SesionCatalogo? ses;
  if (!await intentar(context, () async => ses = await estado.abrirRapida()) || !context.mounted) return;
  await anadirDiscoMusicBrainz(context, estado, catalogo: ses!.catalogo);
}

/// La ventana «Consulta rápida»: elegir qué consultar. Desde la tarjeta de Inicio y el botón «Rápido».
Future<void> consultaRapida(BuildContext context, EstadoApp estado) async {
  final a = await showDialog<AccionRapida>(
    context: context,
    builder: (d) => AlertDialog(
      scrollable: true,
      icon: const Icono(iconoRapida, color: colorRapida),
      title: const Text('Consulta rápida'),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Todo lo que consultes va a la «Sesión rápida», donde puedes buscar, sacar informes, ver '
              'estadísticas o duplicados como en cualquier catálogo. Al cerrarla no queda nada guardado.',
            ),
            const SizedBox(height: 8),
            for (final x in AccionRapida.values)
              ListTile(
                leading: Icono(x.icono, size: 28),
                title: Text(x.titulo),
                subtitle: Text(x.descripcion),
                onTap: () => Navigator.pop(d, x),
              ),
          ],
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancelar'))],
    ),
  );
  if (a == null || !context.mounted) return;
  await hacerAccionRapida(context, estado, a);
}

Future<void> hacerAccionRapida(BuildContext context, EstadoApp estado, AccionRapida a) => switch (a) {
  AccionRapida.catalogos => consultarCatalogos(context, estado),
  AccionRapida.unidades => leerVariasRapido(context, estado, discos: false),
  AccionRapida.discos => leerVariasRapido(context, estado, discos: true),
  AccionRapida.musicbrainz => buscarDiscoMusicBrainzRapido(context, estado),
};

/// Nombre libre para un grupo de primer nivel: «Mis discos», o «Mis discos (2)» si ya hay uno.
String nombreLibreGrupo(SesionCatalogo s, String nombre) {
  final usados = {
    for (final g in s.grupos)
      if (g.padre == null) g.nombre.toLowerCase(),
  };
  if (!usados.contains(nombre.toLowerCase())) return nombre;
  for (var n = 2; ; n++) {
    if (!usados.contains('$nombre ($n)'.toLowerCase())) return '$nombre ($n)';
  }
}

// --- consultar catálogos ---------------------------------------------------------------------------

/// Mete en la sesión rápida uno o varios catálogos (.tteca, .cba o los de una colección .ttcol), cada
/// uno en un grupo con su nombre. Los archivos elegidos no cambian.
Future<void> consultarCatalogos(BuildContext context, EstadoApp estado, [List<String>? rutas]) async {
  rutas ??= [
    for (final f in await openFiles(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'Catálogos de TotalTeca, de CD Bank y colecciones (*.tteca; *.cba; *.ttcol)',
          extensions: ['tteca', 'cba', 'ttcol'],
        ),
        tipoTodos,
      ],
      confirmButtonText: 'Consultar',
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
        await mostrarError(context, 'No se ha podido leer la colección «${p.basename(r)}»: $e');
        if (!context.mounted) return;
      }
    } else {
      lista.add(r);
    }
  }
  if (lista.isEmpty) return;
  SesionCatalogo? ses;
  if (!await intentar(context, () async => ses = await estado.abrirRapida()) || !context.mounted) return;
  final s = ses!;
  int? ultimo;
  for (final r in lista) {
    if (!context.mounted) return;
    final ok = await intentar(context, () async {
      ultimo = await _consultarUno(estado, s, r);
    });
    if (!ok) break;
  }
  estado.recargarSesion(s);
  if (ultimo != null) {
    s.desplegados.add('r');
    estado.desplegarHasta('${estado.rutaGrupo(ultimo!)}/x');
    estado.seleccionar(NodoGrupo(ultimo!));
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            '${lista.length == 1 ? '«${p.basenameWithoutExtension(lista.first)}» está' : '${lista.length} catálogos están'} '
            'en la sesión rápida. Al cerrarla no queda nada guardado.',
          ),
        ),
      );
  }
}

/// Mete un catálogo en la sesión rápida, dentro de un grupo con su nombre. Devuelve el id del grupo.
Future<int> _consultarUno(EstadoApp estado, SesionCatalogo s, String ruta) async {
  final c = s.catalogo!;
  if (!File(ruta).existsSync()) throw 'No se encuentra «$ruta».';
  s.leer();
  final nombre = nombreLibreGrupo(s, p.basenameWithoutExtension(ruta));
  if (p.extension(ruta).toLowerCase() == '.cba') {
    // CD Bank: se importa directamente en la sesión y lo nuevo se mete en su grupo.
    final antesG = {for (final g in s.grupos) g.id};
    final antesU = {for (final u in s.unidades) u.id};
    return c.agrupar('Consultar «$nombre»', () async {
      await estado.enTarea(
        'Leyendo ${p.basename(ruta)}…',
        () => c.importarCdBank(ruta),
        lectura: true,
        cuenta: ('disco importado', 'discos importados'),
      );
      s.leer();
      final padre = c.crearGrupo(nombre);
      for (final g in s.grupos) {
        if (g.padre == null && !antesG.contains(g.id)) c.moverGrupo(g.id, padre);
      }
      for (final u in s.unidadesSinGrupo()) {
        if (!antesU.contains(u.id)) c.ponerEnGrupo(u.id, padre);
      }
      return padre;
    });
  }
  // TotalTeca: se abre aparte (en su propia copia temporal, que se borra al terminar) y se copia.
  final origen = await estado.enTarea('Abriendo ${p.basename(ruta)}…', () => Catalogo.abrir(ruta));
  try {
    final so = SesionCatalogo(origen)..leer();
    return await c.agrupar('Consultar «$nombre»', () async {
      final padre = c.crearGrupo(nombre);
      final total = so.unidades.length;
      var hechas = 0;
      await estado.enTarea('Leyendo ${p.basename(ruta)}…', () async {
        for (final g in so.grupos.where((g) => g.padre == null).toList()) {
          await copiarArbolDeGrupo(so, g, c, padre);
          hechas += so.unidadesDeGrupo(g.id).length;
          if (total > 0) estado.avance((hechas / total).clamp(0, 0.99).toDouble());
        }
        for (final u in so.unidadesSinGrupo()) {
          await origen.copiarA(c, u.id, grupo: padre, nombre: u.nombre);
          if (total > 0) estado.avance((++hechas / total).clamp(0, 0.99).toDouble());
        }
      });
      return padre;
    });
  } finally {
    origen.cerrar();
  }
}

// --- leer unidades, carpetas y discos al momento ---------------------------------------------------

/// Lee al momento una o varias unidades conectadas, carpetas o discos y los mete en la sesión rápida.
/// Con [discos], la ventana empieza con los discos del lector marcados.
Future<void> leerVariasRapido(BuildContext context, EstadoApp estado, {required bool discos}) async {
  final eleccion = await showDialog<_LecturaRapida>(
    context: context,
    builder: (d) => _DialogoLeerVarias(estado: estado, discos: discos),
  );
  if (eleccion == null || eleccion.rutas.isEmpty || !context.mounted) return;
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
      DiscoMB? mb;
      if (eleccion.musicBrainz && esRaiz && (soporte == 5 || soporte == 6)) {
        final r = await estado.enTarea(
          'Buscando el disco en MusicBrainz…',
          () => buscarEnMusicBrainz(Catalogo.idDisco(ruta)),
        );
        if (!context.mounted) return;
        mb = r.discos.length == 1
            ? r.discos.first
            : (r.discos.isEmpty ? null : await elegirEdicionMB(context, r.discos));
        if (mb != null) nombre = mb.nombre;
      }
      final nombreGrupo = grupoPorContenido(ruta, soporte);
      if (!context.mounted) return;
      final ok = await intentar(context, () async {
        await c.agrupar('Leer «$nombre»', () async {
          final g = grupoConNombre(c, null, nombreGrupo) ?? c.crearGrupo(nombreGrupo);
          final id = await estado.enTarea(
            'Leyendo $ruta…',
            () => c.anadirUnidad(ruta, nombre: nombreLibreUnidad(c, g, nombre), grupo: g),
            lectura: true,
          );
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
  if (ultima != null && identical(estado.sesion, s)) {
    estado.desplegarHasta(estado.rutaUnidad(ultima!));
    estado.irA(ultima!, null);
  }
  if (leidas > 0 && context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('${cuenta(leidas, 'unidad leída', 'unidades leídas')} en la sesión rápida.')),
      );
  }
}

/// «Disco (E:)» para una unidad sin etiqueta.
String nombreSinEtiqueta(String raiz) {
  final r = raiz.replaceAll(RegExp(r'[\\/]+$'), '');
  return r.isEmpty ? 'Disco' : 'Disco ($r)';
}

/// Elegir entre varias ediciones de MusicBrainz del mismo disco. null = ninguna (sin sus datos).
Future<DiscoMB?> elegirEdicionMB(BuildContext context, List<DiscoMB> discos) => showDialog<DiscoMB>(
  context: context,
  builder: (d) => AlertDialog(
    scrollable: true,
    title: const Text('Elige la edición del disco'),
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
    actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Sin datos de MusicBrainz'))],
  ),
);

class _LecturaRapida {
  const _LecturaRapida(this.rutas, this.nivelMultimedia, this.incluirSistema, this.musicBrainz);
  final List<String> rutas;
  final int nivelMultimedia;
  final bool incluirSistema, musicBrainz;
}

class _DialogoLeerVarias extends StatefulWidget {
  const _DialogoLeerVarias({required this.estado, required this.discos});
  final EstadoApp estado;
  final bool discos;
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
          : (u.esLector ? (u.lector!.tipoDisco.isEmpty ? 'Disco' : u.lector!.tipoDisco) : 'Disco local');
      final icono = u.esLector
          ? (v.tipoSoporte == 5 || v.tipoSoporte == 6 ? Icons.album_outlined : Icons.album)
          : (v.externa ? Icons.usb_outlined : Icons.storage_outlined);
      _filas.add((u.raiz, '$et (${u.letra})', icono));
      if (widget.discos && u.esLector) _marcadas.add(u.raiz);
    }
  }

  Future<void> _anadirCarpetas() async {
    final rutas = await getDirectoryPaths(confirmButtonText: 'Leer estas carpetas');
    if (!mounted) return;
    setState(() {
      for (final r in rutas) {
        if (r == null) continue;
        if (!_filas.any((f) => f.$1 == r)) _filas.add((r, r, Icons.folder_outlined));
        _marcadas.add(r);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final alto = MediaQuery.sizeOf(context).height;
    return AlertDialog(
      icon: const Icono(iconoRapida, color: colorRapida),
      title: Text(widget.discos ? 'Leer discos del lector' : 'Leer unidades o carpetas'),
      content: SizedBox(
        width: 560,
        height: (alto - 280).clamp(200, 520).toDouble(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Marca lo que quieres leer. Va a la sesión rápida: al cerrarla no queda nada guardado.'),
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
                                ? 'No hay ningún disco en los lectores. Mete uno o elige una carpeta.'
                                : 'No hay unidades conectadas que leer. Elige una carpeta.',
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
              label: const Text('Añadir carpetas…'),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<int>(
              initialValue: _nivel,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Archivos de audio y vídeo'),
              items: const [
                DropdownMenuItem(value: 0, child: Text('Nada')),
                DropdownMenuItem(value: 1, child: Text('Solo duración y calidad')),
                DropdownMenuItem(value: 2, child: Text('Duración, calidad y etiquetas')),
              ],
              onChanged: (v) => setState(() => _nivel = v ?? _nivel),
            ),
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _sistema,
              onChanged: (v) => setState(() => _sistema = v ?? false),
              title: const Text('Incluir las carpetas del sistema'),
            ),
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _mb,
              onChanged: (v) => setState(() => _mb = v ?? false),
              title: const Text('Buscar los datos de los CD de audio en MusicBrainz'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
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
          label: Text(_marcadas.length <= 1 ? 'Leer' : 'Leer ${_marcadas.length}'),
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
  final s = estado.sesionRapida;
  if (s == null || estado.tarea != null) return false;
  estado.activar(s);
  if (!s.tieneAlgo) {
    await mostrarError(context, 'La sesión rápida está vacía: no hay nada que pasar.');
    return false;
  }
  final q = queSePasa(s);
  if (q.vacio) {
    await mostrarError(
      context,
      'Solo hay archivos sueltos marcados. Se pueden pasar grupos, unidades y carpetas: marca la carpeta que los tiene.',
    );
    return false;
  }
  final destino = Destino(estado, sinActual: true);
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      scrollable: true,
      icon: const Icono(Icons.drive_file_move_outline),
      title: const Text('Pasar a un catálogo'),
      content: SizedBox(
        width: 520,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              q.todo
                  ? 'Se pasa todo lo de la sesión rápida (${q.texto}). Si solo quieres una parte, márcala antes con «Seleccionar».'
                  : 'Se pasa lo marcado: ${q.texto}.',
            ),
            if (q.archivosSueltos > 0)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '${cuenta(q.archivosSueltos, 'archivo suelto marcado no se pasa', 'archivos sueltos marcados no se pasan')} '
                  '(solo grupos, unidades y carpetas).',
                  style: TextStyle(color: Theme.of(d).colorScheme.onSurfaceVariant),
                ),
              ),
            const SizedBox(height: 12),
            SelectorDestino(destino: destino),
            const SizedBox(height: 8),
            Text(
              'La sesión rápida sigue abierta, como estaba.',
              style: TextStyle(fontSize: 12, color: Theme.of(d).colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancelar')),
        ListenableBuilder(
          listenable: destino,
          builder: (_, _) => FilledButton.icon(
            icon: const Icono(Icons.drive_file_move_outline),
            onPressed: destino.listo ? () => Navigator.pop(d, true) : null,
            label: const Text('Pasar'),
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
    await destino.catalogo.agrupar('Pasar de la sesión rápida', () async {
      final dentro = destino.grupoFinal();
      await estado.enTarea('Pasando a $nombreDestino…', () async {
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
    await estado.enTarea('Guardando $nombreDestino…', destino.terminar);
  } catch (err) {
    destino.descartar();
    if (context.mounted) await mostrarError(context, err);
    return false;
  }
  estado.avisar();
  if (context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Pasado a $nombreDestino: ${q.texto}${otroAbierto ? ' (sin guardar todavía)' : ' (guardado)'}.',
          ),
        ),
      );
  }
  return true;
}

// --- cerrar ----------------------------------------------------------------------------------------

/// Antes de cerrar la sesión rápida: si tiene algo, se pregunta (no se guarda nada). false = no cerrar.
Future<bool> puedeCerrarRapida(BuildContext context, EstadoApp estado, SesionCatalogo s) async {
  while (s.tieneAlgo) {
    if (estado.tarea != null) {
      await mostrarError(context, 'Espera a que termine «${estado.tarea}».');
      return false;
    }
    final r = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        scrollable: true,
        icon: const Icono(iconoRapida, color: colorRapida),
        title: const Text('¿Cerrar la sesión rápida?'),
        content: Text(
          'Tiene ${cuenta(s.unidades.length, 'unidad', 'unidades')}. No se guarda nada: al cerrarla se borra '
          'todo sin dejar rastro. Si quieres conservar algo, pásalo antes a un catálogo.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(d, 'pasar'), child: const Text('Pasar a un catálogo…')),
          FilledButton(
            autofocus: true,
            onPressed: () => Navigator.pop(d, 'cerrar'),
            child: const Text('Cerrar sin guardar'),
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

/// Cierra la sesión rápida (preguntando si tiene algo).
Future<void> cerrarRapida(BuildContext context, EstadoApp estado) async {
  final s = estado.sesionRapida;
  if (s == null) return;
  if (!await puedeCerrarRapida(context, estado, s) || !context.mounted) return;
  estado.cerrar(cual: s);
}

// --- franja ----------------------------------------------------------------------------------------

/// Franja ámbar encima de las pantallas mientras se trabaja en la sesión rápida.
class FranjaRapida extends StatelessWidget {
  const FranjaRapida({super.key, required this.estado});
  final EstadoApp estado;

  @override
  Widget build(BuildContext context) {
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    final fondo = oscuro ? const Color(0xFF4A3305) : const Color(0xFFFEF3C7);
    final texto = oscuro ? const Color(0xFFFDE68A) : const Color(0xFF78350F);
    final libre = estado.tarea == null;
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
                Text(
                  'Sesión rápida: al cerrarla no se guarda nada',
                  style: TextStyle(color: texto, fontWeight: FontWeight.w600),
                ),
              ],
            ),
            AyudaRaton(
              mensaje: 'Añadir a la sesión rápida otros catálogos, unidades, carpetas o discos.',
              child: TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: texto, visualDensity: VisualDensity.compact),
                onPressed: libre ? () => consultaRapida(context, estado) : null,
                icon: const Icono(Icons.add, size: 18),
                label: const Text('Consultar más…'),
              ),
            ),
            AyudaRaton(
              mensaje: 'Copia lo marcado (o todo, si no hay nada marcado) a un catálogo nuevo, abierto o guardado.',
              child: TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: texto, visualDensity: VisualDensity.compact),
                onPressed: libre ? () => pasarACatalogo(context, estado) : null,
                icon: const Icono(Icons.drive_file_move_outline, size: 18),
                label: const Text('Pasar a un catálogo…'),
              ),
            ),
            AyudaRaton(
              mensaje: 'Cierra la sesión rápida y borra todo lo que tiene, sin dejar rastro.',
              child: TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: texto, visualDensity: VisualDensity.compact),
                onPressed: libre ? () => cerrarRapida(context, estado) : null,
                icon: const Icono(Icons.close, size: 18),
                label: const Text('Cerrar la sesión rápida'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
