// TotalTeca 2026 – colecciones (.ttcol): una lista de catálogos que se abren todos de una vez.
//
// El archivo no lleva datos de los catálogos, solo dónde están: cada uno con su ruta relativa
// a la colección (sirve aunque la carpeta o el pendrive cambien de sitio o de letra) y la
// absoluta (por si la colección se mueve sola a otra carpeta). Al abrirla, cada catálogo se
// abre como siempre y se guarda en su propio .tteca.
import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:totalteca/pantallas/dialogo_movible.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../estado.dart';
import 'acciones.dart';
import 'emoji.dart';
import 'prestamos.dart' show avisarPrestamosVencidos;

const extColeccion = '.ttcol';
const _tiposColeccion = [
  XTypeGroup(label: 'Colecciones de TotalTeca (*.ttcol)', extensions: ['ttcol']),
  tipoTodos,
];

/// Nombre de la colección que se ve (sin la extensión).
String nombreColeccion(String ruta) => p.basenameWithoutExtension(ruta);

/// Escribe la colección [ruta] con los catálogos [catalogos] (rutas de .tteca).
void escribirColeccion(String ruta, List<String> catalogos) {
  final dir = p.dirname(p.absolute(ruta));
  final lista = [
    for (final c in catalogos)
      {
        'ruta': p.rootPrefix(p.absolute(c)).toLowerCase() == p.rootPrefix(dir).toLowerCase()
            ? p.relative(p.absolute(c), from: dir)
            : p.absolute(c),
        'absoluta': p.absolute(c),
      },
  ];
  File(ruta).writeAsStringSync(
    const JsonEncoder.withIndent('  ')
        .convert({'programa': 'TotalTeca 2026', 'tipo': 'coleccion', 'version': 1, 'catalogos': lista}),
  );
}

/// Catálogos de la colección [ruta], en su orden. Para cada uno: la ruta donde está (la relativa
/// si existe; si no, la absoluta) y si se ha encontrado. Lanza un error si el archivo no es una colección.
List<(String, bool)> leerColeccion(String ruta) {
  final Object? j;
  try {
    j = jsonDecode(File(ruta).readAsStringSync());
  } catch (_) {
    throw '«${p.basename(ruta)}» no es una colección de TotalTeca.';
  }
  if (j is! Map || j['tipo'] != 'coleccion' || j['catalogos'] is! List) {
    throw '«${p.basename(ruta)}» no es una colección de TotalTeca.';
  }
  final dir = p.dirname(p.absolute(ruta));
  return [
    for (final c in j['catalogos'] as List)
      if (c is Map && c['ruta'] is String)
        () {
          final rel = p.normalize(p.join(dir, c['ruta'] as String));
          final abs = c['absoluta'] is String ? c['absoluta'] as String : rel;
          if (File(rel).existsSync()) return (rel, true);
          if (File(abs).existsSync()) return (abs, true);
          return (rel, false);
        }(),
  ];
}

/// «Guardar colección…»: guarda en un .ttcol la lista de los catálogos abiertos.
Future<void> guardarColeccion(BuildContext context, EstadoApp estado) async {
  // La sesión rápida no tiene archivo ni deja rastro: no entra en las colecciones.
  final sesiones = [
    for (final s in estado.sesiones)
      if (!s.rapida && !s.ejemplo) s,
  ];
  if (sesiones.isEmpty) return;
  // Un catálogo nuevo que aún no se ha guardado no tiene archivo: se guarda antes.
  final sinArchivo = [
    for (final s in sesiones)
      if (!File(s.catalogo!.ruta).existsSync()) s,
  ];
  if (sinArchivo.isNotEmpty) {
    final si = await confirmar(
      context,
      'Guardar antes los catálogos nuevos',
      'La colección solo apunta a archivos de catálogo, y '
          '${sinArchivo.length == 1 ? '«${sinArchivo.first.catalogo!.nombre}» aún no se ha guardado' : 'estos catálogos aún no se han guardado: ${sinArchivo.map((s) => '«${s.catalogo!.nombre}»').join(', ')}'}. '
          '¿Quieres guardarlos ahora?',
      si: 'Guardarlos y seguir',
    );
    if (!si || !context.mounted) return;
    for (final s in sinArchivo) {
      final ok = await intentar(
        context,
        () => estado.enTarea('Guardando ${s.catalogo!.nombre}…', () => s.catalogo!.guardar(progreso: estado.avance)),
      );
      if (!ok || !context.mounted) return;
    }
    estado.avisar();
  }
  final primero = estado.ajustes.coleccionesRecientes.isEmpty ? null : estado.ajustes.coleccionesRecientes.first;
  final r = await getSaveLocation(
    acceptedTypeGroups: _tiposColeccion,
    initialDirectory: primero == null ? p.dirname(sesiones.first.catalogo!.ruta) : p.dirname(primero),
    suggestedName: 'Mi colección$extColeccion',
    confirmButtonText: 'Guardar',
  );
  if (r == null || !context.mounted) return;
  final destino = p.extension(r.path).toLowerCase() == extColeccion ? r.path : '${r.path}$extColeccion';
  // Windows solo avisa si existe el nombre tal como se escribió; con la extensión añadida se pregunta aquí.
  if (destino != r.path && File(destino).existsSync()) {
    final si = await confirmar(
      context,
      'Reemplazar colección',
      'Ya existe «${p.basename(destino)}» en esa carpeta. ¿Quieres reemplazarla por esta? '
          'Los catálogos no se tocan: solo cambia la lista.',
      si: 'Reemplazar',
    );
    if (!si || !context.mounted) return;
  }
  try {
    escribirColeccion(destino, [for (final s in sesiones) s.catalogo!.ruta]);
  } catch (e) {
    if (context.mounted) await mostrarError(context, 'No se ha podido guardar la colección: $e');
    return;
  }
  estado.ajustes.anotarColeccion(destino);
  estado.avisar();
  if (context.mounted) {
    final n = sesiones.length;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Colección «${nombreColeccion(destino)}» guardada con $n ${n == 1 ? 'catálogo' : 'catálogos'}.',
          ),
        ),
      );
  }
}

/// «Abrir colección…»: abre todos los catálogos de la colección (los que ya estén abiertos se quedan).
Future<void> abrirColeccion(BuildContext context, EstadoApp estado, [String? ruta]) async {
  ruta ??= (await openFile(acceptedTypeGroups: _tiposColeccion))?.path;
  if (ruta == null || !context.mounted) return;
  if (!File(ruta).existsSync()) {
    final quitar = await confirmar(
      context,
      'No se encuentra la colección',
      'No se encuentra «$ruta» (¿se ha movido o está en un disco desconectado?). '
          '¿Quieres quitarla de la lista de colecciones recientes? El archivo no se borra.',
      si: 'Quitarla de la lista',
      no: 'Dejarla',
    );
    if (quitar) {
      estado.ajustes.quitarColeccionReciente(ruta);
      estado.avisar();
    }
    return;
  }
  final List<(String, bool)> lista;
  try {
    lista = leerColeccion(ruta);
  } catch (e) {
    await mostrarError(context, e);
    return;
  }
  final estan = [
    for (final (r, ok) in lista)
      if (ok) r,
  ];
  final faltan = [
    for (final (r, ok) in lista)
      if (!ok) r,
  ];
  final nuevos = [
    for (final r in estan)
      if (estado.sesionDe(r) == null) r,
  ];
  if (nuevos.isNotEmpty &&
      (!await antesDeAbrirOtro(context, estado, p.basename(ruta), coleccion: true, mantener: estan.toSet()) ||
          !context.mounted)) {
    return;
  }
  estado.ajustes.anotarColeccion(ruta);
  for (final r in nuevos) {
    if (!context.mounted) return;
    await intentar(context, () => estado.enTarea('Abriendo ${p.basename(r)}…', () => estado.abrir(r)));
  }
  // Se termina en el primero de la colección, como al abrirla por primera vez.
  if (estan.isNotEmpty) {
    final s = estado.sesionDe(estan.first);
    if (s != null) estado.activar(s);
    estado.verCatalogo();
  }
  estado.avisar();
  if (!context.mounted) return;
  if (nuevos.isNotEmpty) avisarPrestamosVencidos(context, estado);
  if (faltan.isNotEmpty) await _avisarQueFaltan(context, estado, ruta, faltan);
}

/// Algunos catálogos de la colección no están: se dice cuáles y se ofrece quitarlos de ella.
Future<void> _avisarQueFaltan(BuildContext context, EstadoApp estado, String coleccion, List<String> faltan) async {
  final uno = faltan.length == 1;
  final quitar = await mostrarDialogo<bool>(
    context: context,
    builder: (d) => AlertDialog(
      scrollable: true,
      icon: const Icono(Icons.warning_amber_rounded),
      title: Text(
        faltan.length == 1 ? 'Falta un catálogo de la colección' : 'Faltan ${faltan.length} catálogos de la colección',
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            uno
                ? 'No se ha encontrado (¿se ha movido, borrado o está en un disco desconectado?):'
                : 'No se han encontrado (¿se han movido, borrado o están en un disco desconectado?):',
          ),
          const SizedBox(height: 8),
          for (final f in faltan) Text('•  $f'),
          const SizedBox(height: 12),
          Text(
            uno
                ? 'Puedes dejar la colección como está (se abrirá cuando vuelva a estar) o quitarlo de ella. '
                      'Quitarlo no borra ningún archivo.'
                : 'Puedes dejar la colección como está (se abrirán cuando vuelvan a estar) o quitarlos de ella. '
                      'Quitarlos no borra ningún archivo.',
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Dejarla como está')),
        FilledButton(
          onPressed: () => Navigator.pop(d, true),
          child: Text(uno ? 'Quitarlo de la colección' : 'Quitarlos de la colección'),
        ),
      ],
    ),
  );
  if (quitar != true) return;
  try {
    final quedan = [
      for (final (r, _) in leerColeccion(coleccion))
        if (!faltan.contains(r)) r,
    ];
    escribirColeccion(coleccion, quedan);
  } catch (e) {
    if (context.mounted) await mostrarError(context, 'No se ha podido cambiar la colección: $e');
  }
}

/// Las colecciones recientes, para los menús (con lo necesario para abrirlas).
List<(String, bool)> coleccionesRecientes(EstadoApp estado) => [
  for (final r in estado.ajustes.coleccionesRecientes) (r, File(r).existsSync()),
];
