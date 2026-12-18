// TotalTeca 2026 – órdenes de la barra de herramientas y sus cuadros de diálogo.
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:totalteca/pantallas/dialogo_movible.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../estado.dart';
import '../nucleo/catalogo.dart';
import '../nucleo/ffi.dart' show ErrorNucleo;
import '../nucleo/modelos.dart';
import '../util/ayuda_raton.dart';
import '../util/documentos.dart';
import '../util/formato.dart';
import '../util/musicbrainz.dart';
import '../util/papelera.dart';
import 'disco_musicbrainz.dart' show nombreDiscoMB, verDatosDiscoMB;
import 'destino.dart';
import 'elegir_carpetas.dart';
import 'iconos.dart';
import 'prestamos.dart' show avisarPrestamosVencidos;
import 'rapida.dart';
import 'emoji.dart';

/// «Todos los archivos (*.*)», al final de la lista de tipos como en todos los programas de Windows.
const tipoTodos = XTypeGroup(label: 'Todos los archivos (*.*)');
const _tiposCatalogo = [
  XTypeGroup(label: 'Catálogos de TotalTeca (*.tteca)', extensions: extensionesCatalogo),
  tipoTodos,
];
const tipoCba = XTypeGroup(label: 'Catálogos de CD Bank (*.cba)', extensions: ['cba']);

Future<void> mostrarError(BuildContext context, Object e) => mostrarDialogo<void>(
  context: context,
  builder: (c) => AlertDialog(
    scrollable: true,
    icon: const Icono(Icons.error_outline, color: Colors.red),
    title: const Text('No se ha podido completar'),
    content: SelectableText(e.toString()),
    actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Aceptar'))],
  ),
);

Future<bool> confirmar(
  BuildContext context,
  String titulo,
  String texto, {
  String si = 'Sí',
  String no = 'Cancelar',
}) async =>
    await mostrarDialogo<bool>(
      context: context,
      builder: (c) => AlertDialog(
        scrollable: true,
        title: Text(titulo),
        content: Text(texto),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(no)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(si)),
        ],
      ),
    ) ??
    false;

/// Deshace (o, con [rehacer], rehace) la última acción del catálogo activo, sin preguntar (como en
/// Word: nada se pierde, porque se puede volver atrás). El aviso de abajo dice qué se ha hecho y
/// trae el botón contrario (Rehacer o Deshacer).
Future<void> deshacerCambio(BuildContext context, EstadoApp estado, {bool rehacer = false}) async {
  final c = estado.catalogo;
  if (c == null) return;
  final h = c.historial;
  if ((rehacer ? h.rehacer : h.deshacer).isEmpty) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(rehacer ? 'No hay nada que rehacer.' : 'No hay nada que deshacer.')));
    return;
  }
  String? hecho;
  final ok = await _intentar(
    context,
    () => estado.enTarea(rehacer ? 'Rehaciendo…' : 'Deshaciendo…', () async {
      hecho = rehacer ? await c.rehacer() : await c.deshacer();
    }),
  );
  estado.recargar(conservarCarpeta: true);
  if (ok && hecho != null && context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(rehacer ? 'Rehecho: «$hecho»' : 'Deshecho: «$hecho»'),
          duration: const Duration(seconds: 6),
          persist: false, // con botón se quedaría fijo; así se va solo
          action: SnackBarAction(
            label: rehacer ? 'Deshacer' : 'Rehacer',
            onPressed: () {
              if (context.mounted && identical(estado.catalogo, c)) {
                deshacerCambio(context, estado, rehacer: !rehacer);
              }
            },
          ),
        ),
      );
  }
}

/// Ejecuta [f] y muestra el error si lo hay. Devuelve false si falló.
Future<bool> intentar(BuildContext context, Future<void> Function() f) => _intentar(context, f);

Future<bool> _intentar(BuildContext context, Future<void> Function() f) async {
  try {
    await f();
    return true;
  } catch (e) {
    if (!context.mounted) return false;
    // Cancelar una lectura no es un error: basta con un aviso breve.
    if (e is ErrorNucleo && e.mensaje == 'Lectura cancelada.') {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Lectura cancelada. El catálogo no ha cambiado.')));
    } else {
      await mostrarError(context, e);
    }
    return false;
  }
}

/// Antes de cerrar un catálogo (el activo o [cual]): si tiene cambios sin guardar,
/// pregunta si guardarlos. Devuelve false si se cancela.
Future<bool> puedeCerrarCatalogo(BuildContext context, EstadoApp estado, [SesionCatalogo? cual]) async {
  final ses = cual ?? estado.sesion;
  if (ses.rapida) return puedeCerrarRapida(context, estado, ses);
  final c = ses.catalogo;
  if (c == null || !c.cambiosSinGuardar) return true;
  if (estado.tarea != null) {
    await mostrarError(context, 'Espera a que termine «${estado.tarea}».');
    return false;
  }
  final r = await mostrarDialogo<String>(
    context: context,
    builder: (d) => AlertDialog(
      scrollable: true,
      icon: const Icono(Icons.save_outlined),
      title: Text('¿Guardar los cambios en «${p.basename(c.ruta)}»?'),
      content: const Text('Si no los guardas, se perderán los cambios hechos desde que lo abriste o guardaste.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancelar')),
        TextButton(onPressed: () => Navigator.pop(d, 'no'), child: const Text('No guardar')),
        AyudaRaton(
          mensaje:
              'Guarda los cambios en «${p.basename(nombreCopiaConFecha(c.ruta, DateTime.now()))}» '
              '(eliges dónde) y el catálogo original queda como estaba.',
          child: TextButton(
            onPressed: () => Navigator.pop(d, 'copia'),
            child: const Text('Guardar como copia con fecha…'),
          ),
        ),
        FilledButton(autofocus: true, onPressed: () => Navigator.pop(d, 'si'), child: const Text('Guardar')),
      ],
    ),
  );
  if (r == null || !context.mounted) return false;
  if (r == 'no') return true;
  if (r == 'copia') return guardarCopiaConFecha(context, estado, cual ?? estado.sesion);
  return _intentar(context, () => estado.enTarea('Guardando ${c.nombre}…', () => c.guardar(progreso: estado.avance)));
}

/// Quita un catálogo de la lista de recientes, tras confirmarlo (el archivo no se toca).
Future<void> quitarReciente(BuildContext context, EstadoApp estado, String ruta) async {
  final ok = await confirmar(
    context,
    'Quitar de la lista de recientes',
    '¿Quitar «${p.basename(ruta)}» de la lista?\n\nEl archivo no se borra: puedes volver a abrirlo con «Abrir».',
    si: 'Quitar',
  );
  if (ok) estado.quitarReciente(ruta);
}

/// Quita de la lista los catálogos que ya no están, tras confirmarlo y enseñar cuáles.
Future<void> quitarRecientesQueFaltan(BuildContext context, EstadoApp estado) async {
  final faltan = [
    for (final r in estado.ajustes.recientes)
      if (!File(r).existsSync()) r,
  ];
  if (faltan.isEmpty) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Todos los catálogos recientes se encuentran.')));
    return;
  }
  final ok = await confirmar(
    context,
    'Quitar los que ya no se encuentran',
    'Se quitan de la lista (si están en un disco desconectado, conéctalo antes y cancela):\n\n'
        '${faltan.map((r) => '• $r').join('\n')}',
    si: 'Quitar',
  );
  if (ok) estado.quitarRecientesQueFaltan();
}

/// Vacía la lista de catálogos recientes (los archivos no se tocan).
Future<void> vaciarRecientes(BuildContext context, EstadoApp estado) async {
  final ok = await confirmar(
    context,
    'Vaciar la lista de recientes',
    'Se quitan de la lista todos los catálogos recientes. Los archivos no se borran: '
        'puedes volver a abrirlos con «Abrir».',
    si: 'Vaciar',
  );
  if (ok) estado.vaciarRecientes();
}

/// Abre un archivo con el programa que tenga asociado el sistema.
Future<void> abrirConElSistema(String ruta) async {
  if (Platform.isWindows) {
    await Process.start('explorer', [ruta]);
  } else if (Platform.isMacOS) {
    await Process.start('open', [ruta]);
  } else {
    await Process.start('xdg-open', [ruta]);
  }
}

/// Abre el Explorador en la carpeta de [ruta], con el archivo seleccionado.
Future<void> mostrarEnCarpeta(String ruta) async {
  if (Platform.isWindows) {
    await Process.start('explorer', ['/select,', ruta]);
  } else {
    await abrirConElSistema(p.dirname(ruta));
  }
}

/// Carpeta «Documentos» del usuario (o su carpeta personal si no existe).
String? carpetaDocumentos() => carpetaDocumentosUsuario();

const tipoComprimido = XTypeGroup(label: 'Catálogo de TotalTeca (*.tteca)', extensions: ['tteca']);

/// Dónde crear un catálogo nuevo (siempre .tteca, aunque se elija «Todos los archivos»).
Future<String?> elegirDestinoCatalogo(String nombreSugerido, {String? carpeta, String boton = 'Crear'}) async {
  final r = await getSaveLocation(
    acceptedTypeGroups: const [tipoComprimido, tipoTodos],
    initialDirectory: carpeta,
    suggestedName: p.basenameWithoutExtension(nombreSugerido),
    confirmButtonText: boton,
  );
  if (r == null) return null;
  return conExtensionCatalogo(r.path);
}

/// Antes de abrir, crear o importar otro catálogo con alguno ya abierto: abrirlo junto a los abiertos o
/// cerrarlos y quedarse solo con el nuevo (según el ajuste, o preguntando, con «No volver a preguntar»).
/// false = cancelar.
Future<bool> antesDeAbrirOtro(
  BuildContext context,
  EstadoApp estado,
  String nombre, {
  bool coleccion = false,
  Set<String> mantener = const {},
}) async {
  if (estado.sesiones.isEmpty) return true;
  var modo = estado.ajustes.alAbrirOtro;
  if (modo == 'preguntar') {
    var recordar = false;
    final r = await mostrarDialogo<String>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, set) => AlertDialog(
          scrollable: true,
          icon: const Icono(Icons.library_books_outlined),
          title: const Text('Ya hay catálogos abiertos'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '¿Qué hacer con ${estado.sesiones.length == 1 ? '«${estado.sesiones.first.catalogo?.nombre}»' : 'los ${estado.sesiones.length} catálogos abiertos'} '
                'al abrir «$nombre»?',
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: recordar,
                onChanged: (v) => set(() => recordar = v ?? false),
                title: const Text('No volver a preguntar'),
                subtitle: const Text('Se puede cambiar en el menú de tema y avisos (arriba a la derecha).'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancelar')),
            OutlinedButton(
              onPressed: () => Navigator.pop(d, 'solo'),
              child: Text(
                coleccion ? 'Cerrar los abiertos y abrir solo esta' : 'Cerrar los abiertos y abrir solo este',
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(d, 'anadir'),
              child: Text(coleccion ? 'Abrirla junto a los abiertos' : 'Abrirlo junto a los abiertos'),
            ),
          ],
        ),
      ),
    );
    if (r == null || !context.mounted) return false;
    modo = r;
    if (recordar) {
      estado.ajustes.alAbrirOtro = r;
      estado.ajustes.guardar();
    }
  }
  if (modo != 'solo') return true;
  // Se cierran uno a uno (preguntando si hay cambios sin guardar); si se cancela alguno, no se abre.
  for (final s in [...estado.sesiones]) {
    // Los que también están en la colección que se abre se quedan abiertos.
    if (mantener.any((m) => p.equals(p.absolute(m), p.absolute(s.catalogo!.ruta)))) continue;
    if (!context.mounted || !await puedeCerrarCatalogo(context, estado, s)) return false;
    estado.cerrar(cual: s, olvidar: true);
  }
  return context.mounted;
}

Future<void> nuevoCatalogo(BuildContext context, EstadoApp estado) async {
  final ruta = await elegirDestinoCatalogo('Mi catálogo$extCatalogo');
  if (ruta == null || !context.mounted) return;
  if (File(ruta).existsSync()) {
    final ok = await confirmar(
      context,
      'El catálogo ya existe',
      '«${p.basename(ruta)}» ya existe. ¿Quieres abrirlo en lugar de crear uno nuevo?',
      si: 'Abrirlo',
    );
    if (!ok || !context.mounted) return;
  }
  if (!await antesDeAbrirOtro(context, estado, p.basename(ruta)) || !context.mounted) return;
  await _intentar(context, () => estado.abrir(ruta));
}

/// Abre un catálogo junto a los que ya están abiertos (salen todos en el árbol).
/// [alArrancar]: se están volviendo a abrir los catálogos de la última vez; no se pregunta nada.
Future<void> abrirCatalogo(BuildContext context, EstadoApp estado, [String? ruta, bool alArrancar = false]) async {
  ruta ??= (await openFile(acceptedTypeGroups: _tiposCatalogo))?.path;
  if (ruta == null || !context.mounted) return;
  if (!File(ruta).existsSync()) {
    await mostrarError(context, 'No se encuentra «$ruta».');
    return;
  }
  final r = ruta;
  if (!alArrancar &&
      estado.sesionDe(r) == null &&
      (!await antesDeAbrirOtro(context, estado, p.basename(r)) || !context.mounted)) {
    return;
  }
  if (await _intentar(context, () => estado.enTarea('Abriendo ${p.basename(r)}…', () => estado.abrir(r))) &&
      context.mounted) {
    avisarPrestamosVencidos(context, estado);
  }
}

/// Cerrar el catálogo abierto (pregunta si hay cambios sin guardar). Ya no se abrirá solo al arrancar.
Future<void> cerrarCatalogo(BuildContext context, EstadoApp estado) async {
  if (estado.catalogo == null) return;
  if (!await puedeCerrarCatalogo(context, estado) || !context.mounted) return;
  estado.cerrar(olvidar: true);
}

Future<void> guardarCatalogo(BuildContext context, EstadoApp estado) async {
  final c = estado.catalogo;
  if (c == null) return;
  if (c.esTemporal) {
    // La sesión rápida (o una consulta) no se guarda (Ctrl+S): se explica en la franja ámbar, que ya tiene
    // «Pasar a un catálogo…» (abajo tapaba botones y no se iba solo).
    estado.avisarRapida(
      c.consultaDe != null
          ? 'Una consulta no se guarda. Para conservar algo, usa «Pasar a un catálogo…».'
          : 'La sesión rápida no se guarda. Para conservar algo, usa «Pasar a un catálogo…».',
    );
    return;
  }
  final ok = await _intentar(
    context,
    () => estado.enTarea('Guardando ${c.nombre}…', () => c.guardar(progreso: estado.avance)),
  );
  estado.avisar();
  if (ok && context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('Guardado en ${c.ruta}')));
  }
}

/// «Nombre (12-12-2026).tteca» junto a [ruta]; si el nombre ya acaba en una fecha así (otra copia), se
/// cambia por la de [hoy]; si ese archivo ya existe, «Nombre (12-12-2026) (2).tteca»…
String nombreCopiaConFecha(String ruta, DateTime hoy) {
  String dos(int n) => n.toString().padLeft(2, '0');
  final fecha = '${dos(hoy.day)}-${dos(hoy.month)}-${hoy.year}';
  final base = p.basenameWithoutExtension(ruta).replaceFirst(RegExp(r' \(\d{2}-\d{2}-\d{4}\)( \(\d+\))?$'), '');
  final dir = p.dirname(ruta);
  var destino = p.join(dir, '$base ($fecha)$extCatalogo');
  for (var n = 2; File(destino).existsSync() || p.equals(destino, ruta); n++) {
    destino = p.join(dir, '$base ($fecha) ($n)$extCatalogo');
  }
  return destino;
}

/// «Guardar como copia con fecha…»: guarda los cambios de [cual] (o del activo) en una copia nueva con la
/// fecha de hoy en el nombre; el archivo original no se toca y, desde entonces, se trabaja en la copia
/// (como con «Guardar como»). Devuelve false si se cancela o falla.
Future<bool> guardarCopiaConFecha(BuildContext context, EstadoApp estado, [SesionCatalogo? cual]) async {
  final s = cual ?? estado.sesion;
  final c = s.catalogo;
  if (c == null) return false;
  if (c.esTemporal) {
    await guardarCatalogo(context, estado);
    return false;
  }
  final propuesto = nombreCopiaConFecha(c.ruta, DateTime.now());
  final r = await getSaveLocation(
    acceptedTypeGroups: const [tipoComprimido, tipoTodos],
    initialDirectory: Directory(p.dirname(propuesto)).existsSync() ? p.dirname(propuesto) : null,
    suggestedName: p.basename(propuesto),
    confirmButtonText: 'Guardar copia',
  );
  if (r == null || !context.mounted) return false;
  final destino = conExtensionCatalogo(r.path);
  final original = c.ruta;
  if (p.equals(p.absolute(destino), p.absolute(original)) || p.equals(p.absolute(destino), p.absolute(c.rutaTrabajo))) {
    await mostrarError(context, 'Elige otro nombre: así el catálogo original queda como estaba.');
    return false;
  }
  if (destino != r.path && File(destino).existsSync()) {
    final si = await confirmar(
      context,
      'Reemplazar archivo',
      'Ya existe «${p.basename(destino)}» en esa carpeta. ¿Quieres reemplazarlo por este catálogo? '
          'Se perderá lo que contenga ahora.',
      si: 'Reemplazar',
    );
    if (!si || !context.mounted) return false;
  }
  final ok = await _intentar(
    context,
    () => estado.enTarea('Guardando ${p.basename(destino)}…', () => c.guardarComo(destino, progreso: estado.avance)),
  );
  if (ok) {
    final a = estado.ajustes;
    a.anotarReciente(destino);
    a.abiertos = [for (final x in a.abiertos) p.equals(x, original) ? destino : x];
    a.guardar();
  }
  estado.avisar();
  if (ok && context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Copia guardada en $destino. «${p.basename(original)}» queda como estaba; '
            'a partir de ahora trabajas en la copia.',
          ),
        ),
      );
  }
  return ok;
}

/// Al arrancar (hasta marcar «No volver a mostrar»): cómo conservar los catálogos tal como están.
Future<void> avisoConservarOriginales(BuildContext context, EstadoApp estado) async {
  var noMostrar = false;
  await mostrarDialogo<void>(
    context: context,
    builder: (d) => StatefulBuilder(
      builder: (d, ponerEstado) => AlertDialog(
        scrollable: true,
        icon: const Icono(Icons.inventory_outlined),
        title: const Text('Conserva tus catálogos originales'),
        content: SizedBox(
          width: 520,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'TotalTeca trabaja en una copia y el catálogo solo cambia cuando pulsas «Guardar». Si quieres '
                'conservar un catálogo tal como está (por ejemplo, antes de hacer muchos cambios), guarda los '
                'cambios en otro archivo:\n\n'
                '• «Copia con fecha» (en la barra de herramientas, en el botón derecho del catálogo y al cerrar): '
                'guarda los cambios en «Nombre (día-mes-año).tteca» y el original queda como estaba.\n'
                '• «Guardar como»: con el nombre y en la carpeta que elijas.\n\n'
                'Además, al guardar se aparta una copia de seguridad de la versión anterior (menú del tema: '
                '«Copias de seguridad al guardar»). Los archivos de CD Bank (.cba) nunca se cambian.',
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: noMostrar,
                onChanged: (v) => ponerEstado(() => noMostrar = v ?? false),
                title: const Text('No volver a mostrar'),
              ),
            ],
          ),
        ),
        actions: [FilledButton(autofocus: true, onPressed: () => Navigator.pop(d), child: const Text('Entendido'))],
      ),
    ),
  );
  if (noMostrar) {
    estado.ajustes
      ..avisoOriginales = false
      ..guardar();
  }
}

Future<void> guardarCatalogoComo(BuildContext context, EstadoApp estado) async {
  final c = estado.catalogo;
  if (c == null) return;
  if (c.esTemporal) return guardarCatalogo(context, estado);
  final r = await getSaveLocation(
    acceptedTypeGroups: const [tipoComprimido, tipoTodos],
    suggestedName: c.nombre,
    confirmButtonText: 'Guardar',
  );
  if (r == null || !context.mounted) return;
  // Siempre .tteca: si se escribe otra extensión, se le añade.
  final destino = conExtensionCatalogo(r.path);
  if (p.equals(p.absolute(destino), p.absolute(c.rutaTrabajo))) {
    await mostrarError(context, 'Elige otro archivo.');
    return;
  }
  // Windows solo avisa si existe el nombre tal como se escribió; con la extensión añadida se pregunta aquí.
  if (destino != r.path && !p.equals(p.absolute(destino), p.absolute(c.ruta)) && File(destino).existsSync()) {
    final si = await confirmar(
      context,
      'Reemplazar archivo',
      'Ya existe «${p.basename(destino)}» en esa carpeta. ¿Quieres reemplazarlo por este catálogo? '
          'Se perderá lo que contenga ahora.',
      si: 'Reemplazar',
    );
    if (!si || !context.mounted) return;
  }
  final ok = await _intentar(
    context,
    () => estado.enTarea('Guardando ${p.basename(destino)}…', () => c.guardarComo(destino, progreso: estado.avance)),
  );
  if (ok) {
    estado.ajustes.anotarReciente(destino);
    estado.ajustes.abiertos = [destino];
    estado.ajustes.guardar();
  }
  estado.avisar();
  if (ok && context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('Guardado en $destino. A partir de ahora trabajas en ese archivo.')));
  }
}

Future<void> importarCdBank(BuildContext context, EstadoApp estado) async {
  final cba = await openFile(acceptedTypeGroups: const [tipoCba, tipoTodos], confirmButtonText: 'Importar');
  if (cba == null || !context.mounted) return;
  // Lo normal es convertirlo en un catálogo nuevo de TotalTeca; también se puede añadir al abierto.
  var nuevo = true;
  if (estado.catalogo != null) {
    final donde = await mostrarDialogo<bool>(
      context: context,
      builder: (d) => AlertDialog(
        scrollable: true,
        icon: const Icono(Icons.download_outlined),
        title: const Text('Importar catálogo de CD Bank'),
        content: Text(
          '¿Dónde quieres los datos de «${cba.name}»?\n\n'
          'En los dos casos el catálogo se guarda al terminar.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancelar')),
          OutlinedButton(
            onPressed: () => Navigator.pop(d, false),
            child: Text('Añadirlos a «${estado.catalogo!.nombre}»'),
          ),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('En un catálogo nuevo')),
        ],
      ),
    );
    if (donde == null || !context.mounted) return;
    nuevo = donde;
    if (nuevo && (!await antesDeAbrirOtro(context, estado, p.basenameWithoutExtension(cba.path)) || !context.mounted)) {
      return;
    }
  }
  var reemplazar = false;
  String? nuevoEn;
  Catalogo? temporal;
  if (nuevo) {
    final destino = await elegirDestinoCatalogo('${p.basenameWithoutExtension(cba.path)}$extCatalogo');
    if (destino == null || !context.mounted) return;
    // Si ya existe un catálogo con ese nombre (por ejemplo, de importar antes el mismo .cba),
    // importar en él duplicaría todo: se pregunta qué hacer.
    if (File(destino).existsSync()) {
      final que = await mostrarDialogo<String>(
        context: context,
        builder: (d) => AlertDialog(
          scrollable: true,
          icon: const Icono(Icons.warning_amber_rounded),
          title: const Text('Ese catálogo ya existe'),
          content: Text(
            '«${p.basename(destino)}» ya existe. Si ya importaste antes «${cba.name}» en él, '
            'importarlo otra vez duplicaría todos sus grupos y unidades.\n\n'
            '¿Qué quieres hacer?',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancelar')),
            OutlinedButton(
              onPressed: () => Navigator.pop(d, 'anadir'),
              child: const Text('Añadir los datos igualmente'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(d, 'reemplazar'),
              child: const Text('Reemplazarlo (el antiguo va a la papelera)'),
            ),
          ],
        ),
      );
      if (que == null || !context.mounted) return;
      reemplazar = que == 'reemplazar';
      if (!reemplazar && !await _intentar(context, () => estado.abrir(destino)) || !context.mounted) return;
    }
    if (!File(destino).existsSync() || reemplazar) {
      // Se importa en un catálogo temporal y el de verdad solo se crea (o se reemplaza) al terminar
      // bien: si se cancela o falla, no queda ningún catálogo vacío ni se pierde el anterior.
      nuevoEn = destino;
      final dir = Directory(p.join(Directory.systemTemp.path, 'TotalTeca'))..createSync(recursive: true);
      final tmp = p.join(dir.path, 'importando-${DateTime.now().millisecondsSinceEpoch}$extTrabajo');
      if (!await _intentar(context, () async => temporal = await Catalogo.abrir(tmp)) || !context.mounted) return;
    }
  } else if (estado.catalogo!.ruta.isNotEmpty) {
    final si = await confirmar(
      context,
      'Añadir al catálogo abierto',
      'Los grupos y unidades de «${cba.name}» se añadirán a «${estado.catalogo!.nombre}». '
          'Si ya lo importaste antes en este catálogo, quedarán repetidos. ¿Seguir?',
      si: 'Añadir',
    );
    if (!si || !context.mounted) return;
  }
  final c = temporal ?? estado.catalogo!;
  ResultadoImportacion? r;
  var ok = await _intentar(context, () async {
    r = await estado.enTarea(
      'Importando ${cba.name}…',
      () => c.importarCdBank(cba.path),
      lectura: true,
      cuenta: ('disco importado', 'discos importados'),
    );
    if (nuevoEn == null) {
      // Se guarda ya en el formato de TotalTeca: si no, al abrirlo desde Recientes saldría vacío.
      await estado.enTarea('Guardando ${c.nombre}…', () => c.guardar(progreso: estado.avance));
    }
  });
  if (temporal != null) {
    final temporales = [temporal!.rutaTrabajo, temporal!.ruta];
    final destino = nuevoEn!;
    if (ok && context.mounted) {
      ok = await _intentar(context, () async {
        if (reemplazar) {
          // Si el que se reemplaza está abierto, se cierra antes (los demás siguen abiertos).
          final abierto = estado.sesionDe(destino);
          if (abierto != null) estado.cerrar(cual: abierto);
          await enviarAPapelera(destino);
        }
        await estado.enTarea(
          'Guardando ${p.basename(destino)}…',
          () => temporal!.guardarComo(destino, progreso: estado.avance),
        );
      });
    }
    temporal!.cerrar();
    for (final f in temporales) {
      try {
        if (p.isWithin(Directory.systemTemp.path, f) && File(f).existsSync()) File(f).deleteSync();
      } catch (_) {}
    }
    if (!ok || !context.mounted) return;
    if (!await _intentar(
          context,
          () => estado.enTarea('Abriendo ${p.basename(destino)}…', () => estado.abrir(destino)),
        ) ||
        !context.mounted) {
      return;
    }
  }
  estado.recargar();
  if (!ok || !context.mounted) return;
  final res = r!;
  await mostrarDialogo<void>(
    context: context,
    builder: (d) => AlertDialog(
      scrollable: true,
      icon: const Icono(Icons.check_circle_outline, color: Colors.green),
      title: const Text('Catálogo de CD Bank importado'),
      content: TablaDatos([
        ('Grupos', miles(res.grupos)),
        ('Unidades', miles(res.unidades)),
        ('Carpetas', miles(res.carpetas)),
        ('Archivos', miles(res.archivos)),
        ('Tamaño total', tamanoLegible(res.bytes)),
        if (res.alias > 0) ('Nombres alternativos', miles(res.alias)),
        if (res.personas > 0) ('Personas (préstamos)', miles(res.personas)),
        if (res.prestamos > 0) ('Préstamos', miles(res.prestamos)),
        ('Guardado en', estado.catalogo?.ruta ?? c.ruta),
        if (res.conDiferencias > 0)
          (
            'Aviso',
            '${cuenta(res.conDiferencias, 'unidad', 'unidades')} con totales distintos de los que guardaba CD Bank',
          ),
      ]),
      actions: [FilledButton(onPressed: () => Navigator.pop(d), child: const Text('Aceptar'))],
    ),
  );
}

Future<void> nuevoGrupo(BuildContext context, EstadoApp estado) async {
  final c = estado.catalogo;
  if (c == null) return;
  final sel = estado.seleccion;
  final padre = sel is NodoGrupo ? estado.grupo(sel.id) : null;
  final ctl = TextEditingController();
  final nombre = await mostrarDialogo<String>(
    context: context,
    builder: (d) => AlertDialog(
      scrollable: true,
      title: Text(padre == null ? 'Nuevo grupo' : 'Nuevo grupo dentro de «${padre.nombre}»'),
      content: TextField(
        controller: ctl,
        autofocus: true,
        decoration: const InputDecoration(labelText: 'Nombre del grupo', hintText: 'Por ejemplo: Discos duros'),
        onSubmitted: (v) => Navigator.pop(d, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(d, ctl.text), child: const Text('Crear')),
      ],
    ),
  );
  if (nombre == null || nombre.trim().isEmpty || !context.mounted) return;
  await _intentar(context, () async {
    final id = c.crearGrupo(nombre.trim(), padre: padre?.id);
    estado.recargar();
    if (padre != null) estado.desplegados.add(estado.rutaGrupo(padre.id));
    estado.seleccionar(NodoGrupo(id));
  });
}

/// Añadir una unidad o carpeta (o actualizarla, si ya estaba catalogada).
/// Con [rutaDada] (una unidad recién conectada) no se pregunta la carpeta.
/// Devuelve true si se llegó a leer (false si se canceló o falló).
Future<bool> anadirUnidad(BuildContext context, EstadoApp estado, [String? rutaDada]) async {
  Catalogo.incluirSistema = estado.ajustes.incluirSistema; // también lo usa el plan de lectura
  final c = estado.catalogo;
  if (c == null) return false;
  final ruta = rutaDada ?? await getDirectoryPath(confirmButtonText: 'Leer esta unidad o carpeta');
  if (ruta == null || !context.mounted) return false;
  PlanLectura? plan;
  if (!await _intentar(
    context,
    () async => plan = await estado.enTarea('Examinando $ruta…', () => c.planLectura(ruta), lectura: true),
  )) {
    return false;
  }
  if (!context.mounted) return false;
  final sel = estado.seleccion;
  final eleccion = await mostrarDialogo<_EleccionLectura>(
    context: context,
    builder: (d) =>
        _DialogoLectura(estado: estado, ruta: ruta, plan: plan!, grupoInicial: sel is NodoGrupo ? sel.id : null),
  );
  if (eleccion == null || !context.mounted) return false;
  return _leer(context, estado, ruta, eleccion);
}

/// Dónde está conectada ahora la unidad [u] (la carpeta desde la que se catalogó): entre las
/// unidades conectadas, buscándola por su número de serie o, si no aparece, pidiendo la carpeta.
/// Con [rutaDada] no se busca. Comprueba que estén sus carpetas elegidas. null = no se encontró.
Future<String?> localizarUnidad(
  BuildContext context,
  EstadoApp estado,
  Unidad u, {
  String? rutaDada,
  String boton = 'Actualizar con esta carpeta',
}) async {
  // Primero, entre las unidades conectadas que ya conoce el panel (rápido y fiable); si no, buscándola.
  String? enUnidad(String raiz) {
    final partes = u.rutaOrigen.split(RegExp(r'[\\/]')).where((x) => x.isNotEmpty);
    final r = partes.isEmpty ? raiz : p.joinAll([raiz, ...partes]);
    return Directory(r).existsSync() ? r : null;
  }

  var ruta = rutaDada;
  if (ruta == null && u.serie.isNotEmpty) {
    for (final x in estado.conectadas.lista) {
      if (x.volumen?.serie == u.serie) ruta ??= enUnidad(x.volumen!.raiz.isEmpty ? x.raiz : x.volumen!.raiz);
    }
  }
  ruta ??= await Catalogo.rutaConectadaAsync(u, limite: const Duration(seconds: 30));
  if (!context.mounted) return null;
  if (ruta == null) {
    final ok = await confirmar(
      context,
      'Elige dónde está la unidad',
      u.serie.isEmpty && u.tipoSoporte == 5
          // CD de audio añadido sin leer el disco («Buscar disco en MusicBrainz»): no hay nada con qué buscarlo.
          ? '«${u.nombre}» se añadió sin leer el disco (por ejemplo, desde MusicBrainz), así que TotalTeca no '
                'puede encontrarlo solo. Mete el CD en el lector y elige su unidad.'
          : 'No encuentro «${u.nombre}» conectada${u.serie.isEmpty ? '' : ' (número de serie ${u.serie})'}. '
                'Conéctala y elige su carpeta${u.rutaOrigen.isEmpty ? '' : ' «${u.rutaOrigen}»'}.',
      si: 'Elegir carpeta',
    );
    if (!ok || !context.mounted) return null;
    final nueva = await getDirectoryPath(confirmButtonText: boton);
    if (nueva == null || !context.mounted) return null;
    ruta = nueva;
    // Si eliges una carpeta de la misma unidad (por número de serie), se usa el sitio desde el que
    // se catalogó: así da igual elegir la raíz o una de sus carpetas.
    final v = await Catalogo.volumenAsync(nueva);
    if (!context.mounted) return null;
    if (v != null && u.serie.isNotEmpty && v.serie == u.serie) ruta = enUnidad(v.raiz) ?? ruta;
  }
  // Una unidad hecha con algunas carpetas: tienen que estar dentro de lo que se va a leer.
  if (u.soloCarpetas.isNotEmpty) {
    final base = ruta;
    final faltan = [
      for (final f in u.soloCarpetas)
        if (!Directory(p.joinAll([base, ...f.split('/')])).existsSync()) f,
    ];
    if (faltan.length == u.soloCarpetas.length) {
      await mostrarError(
        context,
        'En «$base» no están las carpetas de esta unidad (${u.soloCarpetas.map((f) => '«$f»').join(', ')}). '
        'Elige la carpeta que las contiene (normalmente, la raíz de la unidad${u.rutaOrigen.isEmpty ? '' : ' y luego «${u.rutaOrigen}»'}).',
      );
      return null;
    }
  }
  return ruta;
}

/// Volver a leer la unidad seleccionada desde su ruta de origen.
/// Con [rutaDada] (la unidad ya localizada) no se busca. Devuelve true si se llegó a leer.
Future<bool> actualizarUnidad(BuildContext context, EstadoApp estado, {Unidad? unidad, String? rutaDada}) async {
  Catalogo.incluirSistema = estado.ajustes.incluirSistema; // también lo usa el plan de lectura
  final c = estado.catalogo;
  if (c == null) return false;
  final u = unidad ?? (estado.ubicacion == null ? null : estado.unidad(estado.ubicacion!.unidad));
  if (u == null) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Selecciona primero en el árbol la unidad que quieres actualizar.')));
    return false;
  }
  final ruta = await localizarUnidad(context, estado, u, rutaDada: rutaDada);
  if (ruta == null || !context.mounted) return false;
  final rutaFinal = ruta;
  PlanLectura? plan;
  if (!await _intentar(
    context,
    () async => plan = await estado.enTarea(
      'Examinando $rutaFinal…',
      () => c.planLectura(rutaFinal, solo: u.soloCarpetas),
      lectura: true,
    ),
  )) {
    return false;
  }
  if (!context.mounted) return false;
  final eleccion = await mostrarDialogo<_EleccionLectura>(
    context: context,
    builder: (d) => _DialogoLectura(estado: estado, ruta: rutaFinal, plan: plan!, actualizar: u),
  );
  if (eleccion == null || !context.mounted) return false;
  return _leer(context, estado, rutaFinal, eleccion);
}

Future<bool> _leer(BuildContext context, EstadoApp estado, String ruta, _EleccionLectura e) async {
  final c = estado.catalogo!;
  Catalogo.nivelMultimedia = estado.ajustes.nivelMultimedia;
  Catalogo.incluirSistema = estado.ajustes.incluirSistema;
  final dest = e.destino;
  // Lecturas que hay que hacer: una unidad (entera o con las carpetas elegidas) o una por carpeta.
  final lecturas = e.porSeparado
      ? [
          for (final f in e.solo)
            (ruta: p.joinAll([ruta, ...f.split('/')]), nombre: f.split('/').last, solo: const <String>[]),
        ]
      : [(ruta: ruta, nombre: e.nombre, solo: e.solo)];
  final que = lecturas.length == 1 ? '«${lecturas.first.nombre}»' : cuenta(lecturas.length, 'unidad', 'unidades');
  if (dest != null && dest.esOtro) {
    // Añadir a otro catálogo: se lee en él, se guarda y se cierra; el abierto no cambia.
    final nombreDestino = dest.nombreCatalogo;
    final yaAbierto = dest.abierta != null;
    final ok = await _intentar(context, () async {
      final otro = dest.otro!;
      final grupo = dest.grupoFinal();
      for (final l in lecturas) {
        final id = await estado.enTarea(
          'Leyendo ${l.ruta}…',
          () => otro.anadirUnidad(l.ruta, nombre: l.nombre, grupo: grupo, solo: l.solo),
          lectura: true,
        );
        if (e.discoMB != null && lecturas.length == 1) aplicarDiscoMB(otro, id, e.discoMB!);
      }
      await estado.enTarea('Guardando $nombreDestino…', dest.terminar);
    });
    if (!ok) dest.descartar();
    if (ok && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              '$que añadida${lecturas.length == 1 ? '' : 's'} a $nombreDestino'
              '${yaAbierto ? ' (sin guardar todavía)' : ' (guardado)'}.',
            ),
          ),
        );
    }
    return ok;
  }
  int? nueva;
  // Añadir (con el grupo nuevo, si se crea, y los datos de MusicBrainz) se deshace de una vez.
  final paso = e.actualizar != null
      ? 'Actualizar «${e.nombre}»'
      : lecturas.length == 1
      ? 'Añadir «${lecturas.first.nombre}»'
      : 'Añadir $que';
  var ok = false;
  await c.agrupar(paso, () async {
    ok = await _intentar(context, () async {
      if (e.actualizar != null) {
        await estado.enTarea(
          'Actualizando ${e.nombre}…',
          () => c.actualizarUnidad(ruta, e.actualizar!, solo: e.soloCambiado ? e.solo : null),
          lectura: true,
        );
      } else {
        final grupo = dest?.grupoFinal() ?? e.grupo;
        for (final l in lecturas) {
          nueva = await estado.enTarea(
            'Leyendo ${l.ruta}…',
            () => c.anadirUnidad(l.ruta, nombre: l.nombre, grupo: grupo, solo: l.solo),
            lectura: true,
          );
        }
      }
    });
    final id = e.actualizar ?? nueva;
    if (ok && id != null && e.discoMB != null && lecturas.length == 1) {
      try {
        aplicarDiscoMB(c, id, e.discoMB!, codigoBarrasActual: estado.unidad(id)?.codigoBarras ?? '');
      } catch (_) {
        // Sin datos de MusicBrainz la unidad sigue bien leída.
      }
    }
  });
  final id = e.actualizar ?? nueva;
  estado.recargar();
  if (!ok || !context.mounted) return ok;
  if (id != null) {
    estado.desplegarHasta(estado.rutaUnidad(id));
    estado.irA(id, null);
  }
  final u = id == null ? null : estado.unidad(id);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          lecturas.length > 1
              ? '$que añadidas, una por carpeta.'
              : u == null
              ? 'Lectura terminada.'
              : '«${u.nombre}»: ${cuenta(u.archivos, 'archivo', 'archivos')} en ${cuenta(u.carpetas, 'carpeta', 'carpetas')}.',
        ),
      ),
    );
  return true;
}

class _EleccionLectura {
  _EleccionLectura({
    required this.nombre,
    this.grupo,
    this.actualizar,
    this.destino,
    this.solo = const [],
    this.porSeparado = false,
    this.discoMB,
    this.soloCambiado = false,
  });
  final String nombre;

  /// Al actualizar: se ha cambiado qué carpetas se leen (la unidad recordará las nuevas).
  final bool soloCambiado;

  /// Datos del CD de audio elegidos en MusicBrainz (se ponen en las pistas al terminar).
  final DiscoMB? discoMB;
  final int? grupo;

  /// Catálogo y grupo de destino al añadir.
  final Destino? destino;

  /// Solo estas carpetas de la ruta (relativas, con '/'); vacía = todo.
  final List<String> solo;

  /// Cada carpeta de [solo] como unidad aparte.
  final bool porSeparado;

  /// Id de la unidad que se sustituye (null = añadir como nueva).
  final int? actualizar;
}

/// Grupo propuesto al añadir un disco (CD, DVD, Blu-ray), según lo que tiene (decisión del usuario,
/// 11/12/2026): «Música» si es un CD de audio o mixto, «Películas» si es un disco de vídeo (DVD-Vídeo,
/// Blu-ray o Video CD, por sus carpetas) y «Datos» si no. Para discos duros, pendrives y demás, según
/// el tipo de unidad ([grupoPorSoporte]): lo que llevan no se sabe hasta leerlos.
String grupoPorContenido(String ruta, int soporte) {
  const opticos = {1, 2, 5, 6, soporteBluRay};
  if (!opticos.contains(soporte)) return grupoPorSoporte(soporte);
  if (soporte == 5 || soporte == 6) return 'Música';
  return esDiscoVideo(ruta) ? 'Películas' : 'Datos';
}

/// La carpeta (o la raíz del disco) tiene en su primer nivel VIDEO_TS, BDMV, MPEGAV, MPEG2, SVCD o VCD.
bool esDiscoVideo(String ruta) {
  const video = {'VIDEO_TS', 'BDMV', 'MPEGAV', 'MPEG2', 'SVCD', 'VCD'};
  try {
    return Directory(ruta)
        .listSync(followLinks: false)
        .any((x) => x is Directory && video.contains(p.basename(x.path).toUpperCase()));
  } catch (_) {
    return false; // sin disco o sin permiso: no se sabe
  }
}

/// Grupo propuesto al añadir una unidad, según su tipo de disco.
String grupoPorSoporte(int soporte) => switch (soporte) {
  1 || 2 => 'CD y DVD',
  5 || 6 => 'CD de audio',
  soporteBluRay => 'Blu-ray',
  3 => 'Pendrives y tarjetas',
  4 => 'Discos duros',
  _ => 'Otras unidades',
};

class _DialogoLectura extends StatefulWidget {
  const _DialogoLectura({
    required this.estado,
    required this.ruta,
    required this.plan,
    this.grupoInicial,
    this.actualizar,
  });
  final EstadoApp estado;
  final String ruta;
  final PlanLectura plan;
  final int? grupoInicial;

  /// Si viene de «Actualizar unidad», la unidad elegida.
  final Unidad? actualizar;

  @override
  State<_DialogoLectura> createState() => _DialogoLecturaState();
}

class _DialogoLecturaState extends State<_DialogoLectura> {
  late final TextEditingController _nombre;
  int? _grupo;
  late bool _actualizar;
  late final Destino _dest = Destino(widget.estado, grupoInicial: widget.grupoInicial);
  bool _entregado = false;
  late PlanLectura _plan = widget.plan;
  late List<String> _solo = widget.actualizar?.soloCarpetas ?? const [];
  bool _porSeparado = false;
  bool _examinando = false;
  late String _sugerido;

  // CD de audio: datos de MusicBrainz.
  late final bool _cdAudio = const {5, 6}.contains(Catalogo.volumen(widget.ruta)?.tipoSoporte);
  bool _buscandoMB = false;
  ConsultaMB? _consultaMB;
  DiscoMB? _discoMB;

  Future<void> _buscarMB() async {
    setState(() => _buscandoMB = true);
    final r = await buscarEnMusicBrainz(Catalogo.idDisco(widget.ruta));
    if (!mounted) return;
    setState(() {
      _buscandoMB = false;
      _consultaMB = r;
      _elegirDiscoMB(r.discos.isEmpty ? null : r.discos.first);
    });
  }

  void _elegirDiscoMB(DiscoMB? d) {
    _discoMB = d;
    // Si el nombre es el sugerido (o el de otra edición), pasa a «Artista - Álbum - Año» (y « (CD 2)» si
    // la edición tiene varios discos).
    if (d != null && widget.actualizar == null && _nombre.text == _sugerido) {
      _nombre.text = nombreDiscoMB(d.nombreUnidad, d);
      _sugerido = _nombre.text;
    }
  }

  Widget _musicBrainz() {
    final aj = widget.estado.ajustes;
    final r = _consultaMB;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: aj.musicBrainz,
          onChanged: (v) {
            setState(() {
              aj
                ..musicBrainz = v ?? true
                ..guardar();
              if (!aj.musicBrainz) _discoMB = null;
            });
            if (aj.musicBrainz && _consultaMB == null) _buscarMB();
            if (aj.musicBrainz && _consultaMB != null) setState(() => _elegirDiscoMB(_consultaMB!.discos.firstOrNull));
          },
          title: const Text('Buscar los datos del disco en MusicBrainz (Internet)'),
          subtitle: const Text('Título, artista, año, género, nombres de las pistas y código de barras.'),
        ),
        if (aj.musicBrainz)
          Padding(
            padding: const EdgeInsets.only(left: 40, bottom: 4),
            child: _buscandoMB
                ? const Row(
                    children: [
                      SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                      SizedBox(width: 8),
                      Text('Buscando el disco en MusicBrainz…'),
                    ],
                  )
                : r == null
                ? const SizedBox.shrink()
                : r.discos.isEmpty
                ? Text(r.problema)
                : r.discos.length == 1
                ? Text('Encontrado: ${r.discos.first.descripcion}', maxLines: 3, overflow: TextOverflow.ellipsis)
                : DropdownButton<DiscoMB>(
                    isExpanded: true,
                    value: _discoMB,
                    // En la lista abierta, cada edición entera (en dos líneas si hace falta: la fila crece);
                    // cerrada, en una línea recortada con «…».
                    itemHeight: null,
                    selectedItemBuilder: (_) => [
                      for (final d in r.discos)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(d.descripcion, maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    items: [
                      for (final d in r.discos)
                        DropdownMenuItem(
                          value: d,
                          child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(d.descripcion)),
                        ),
                    ],
                    onChanged: (d) => setState(() => _elegirDiscoMB(d)),
                  ),
          ),
        if (aj.musicBrainz && !_buscandoMB && _discoMB != null)
          Padding(
            padding: const EdgeInsets.only(left: 32),
            child: Align(
              alignment: Alignment.centerLeft,
              child: AyudaRaton(
                mensaje: 'Ver la carátula, los datos y las pistas de esta edición antes de añadir',
                child: TextButton.icon(
                  onPressed: () => verDatosDiscoMB(context, _discoMB!, estado: widget.estado),
                  icon: const Icono(Icons.visibility_outlined),
                  label: const Text('Ver los datos del disco…'),
                ),
              ),
            ),
          ),
      ],
    );
  }

  @override
  void dispose() {
    _dest.removeListener(_alCambiarDestino);
    if (!_entregado) _dest.descartar(); // cancelado: el otro catálogo se cierra sin guardar
    super.dispose();
  }

  PlanLectura get plan => _plan;

  /// Unidad que se sustituiría: la elegida o la que coincide con la ruta (y las mismas carpetas).
  int? get _destino =>
      widget.actualizar?.id ?? (!_porSeparado && plan.unidadCoincidente > 0 ? plan.unidadCoincidente : null);

  Future<void> _elegirCarpetas() async {
    final r = await elegirCarpetas(context, widget.ruta, iniciales: _solo, juntasInicial: !_porSeparado);
    if (r == null || !mounted) return;
    // Al actualizar, sigue siendo una sola unidad (con las carpetas que se elijan).
    await _cambiarSeleccion(r.carpetas, widget.actualizar == null && !r.juntas);
  }

  Future<void> _cambiarSeleccion(List<String> solo, bool porSeparado) async {
    // Nombre sugerido: la carpeta, si es una sola; si no, el del volumen. Si lo cambiaste, se respeta.
    final nuevoSugerido = solo.length == 1 ? solo.first.split('/').last : _sugeridoBase;
    if (_nombre.text == _sugerido) _nombre.text = nuevoSugerido;
    _sugerido = nuevoSugerido;
    setState(() {
      _solo = solo;
      _porSeparado = porSeparado && solo.length > 1;
    });
    if (_porSeparado) return; // cada carpeta se lee al añadir
    setState(() => _examinando = true);
    try {
      final c = widget.estado.catalogo!;
      final nuevo = await c.planLectura(widget.ruta, solo: solo);
      if (!mounted) return;
      setState(() {
        _plan = nuevo;
        _actualizar = _destino != null;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo examinar: $e')));
      }
    } finally {
      if (mounted) setState(() => _examinando = false);
    }
  }

  String get _sugeridoBase {
    final etiqueta = widget.plan.etiqueta;
    if (etiqueta.isNotEmpty && etiqueta != '/') return etiqueta;
    final base = p.basename(widget.ruta).replaceAll(RegExp(r'[:\\/]'), '');
    final esRaiz = widget.plan.rutaOrigen.isEmpty || base.length <= 1;
    if (!esRaiz && base.isNotEmpty) return base;
    // Disco sin etiqueta (muchos CD/DVD): un nombre provisional que se puede cambiar.
    final soporte = Catalogo.volumen(widget.ruta)?.soporteMostrado ?? 0;
    final que = switch (soporte) {
      1 => 'CD',
      2 => 'DVD',
      soporteBluRay => 'Blu-ray',
      3 => 'Unidad extraíble',
      _ => 'Disco',
    };
    final serie = widget.plan.serie;
    return '$que sin etiqueta${serie.isEmpty ? '' : ' ($serie)'}';
  }

  @override
  void initState() {
    super.initState();
    _sugerido = _sugeridoBase;
    _nombre = TextEditingController(text: widget.actualizar?.nombre ?? _sugerido);
    _grupo = widget.grupoInicial;
    _actualizar = _destino != null;
    // Para que lo añadido no quede en «Sin grupo»: un grupo según el tipo de disco (se puede cambiar).
    if (widget.actualizar == null && widget.grupoInicial == null) {
      _dest.sugerencia = grupoPorContenido(widget.ruta, Catalogo.volumen(widget.ruta)?.soporteMostrado ?? 0);
      _dest.aplicarSugerencia();
    }
    _dest.addListener(_alCambiarDestino);
    if (_cdAudio && widget.estado.ajustes.musicBrainz) _buscarMB();
  }

  void _alCambiarDestino() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final destino = _destino == null ? null : widget.estado.unidad(_destino!);
    final cambios = plan.cambios;
    final avisoAmbito =
        (cambios?.ambitoDistinto ?? false) ||
        (widget.actualizar != null &&
            widget.actualizar!.rutaOrigen.isNotEmpty &&
            !p.equals(widget.actualizar!.rutaOrigen, plan.rutaOrigen.isEmpty ? widget.ruta : plan.rutaOrigen));
    return AlertDialog(
      title: Text(widget.actualizar != null ? 'Actualizar «${widget.actualizar!.nombre}»' : 'Añadir unidad o carpeta'),
      // En dos columnas (lo que se va a leer | nombre, catálogo y grupo) para que se vea entera sin
      // desplazamiento; con una ventana estrecha, en una sola columna que se puede desplazar.
      content: Builder(
        builder: (context) {
          final ancho = MediaQuery.sizeOf(context).width;
          final dos = ancho >= 1000;
          final izquierda = <Widget>[
            TablaDatos([
              ('Ruta', widget.ruta),
              if (plan.etiqueta.isNotEmpty) ('Etiqueta del volumen', plan.etiqueta),
              if (plan.serie.isNotEmpty) ('Número de serie', plan.serie),
              if (plan.sistemaArchivos.isNotEmpty) ('Sistema de archivos', plan.sistemaArchivos),
              if (_solo.isNotEmpty)
                (_solo.length == 1 ? 'Solo la carpeta' : 'Solo las carpetas', _solo.join(_porSeparado ? ', ' : '\n')),
              if (!_porSeparado) ('Elementos encontrados', _examinando ? 'Examinando…' : miles(plan.elementos)),
              if (plan.errores > 0) ('No se pudieron leer', cuenta(plan.errores, 'elemento', 'elementos')),
            ]),
            if (widget.actualizar == null) ...[
              const SizedBox(height: 8),
              RadioGroup<bool>(
                groupValue: _solo.isNotEmpty,
                onChanged: (v) {
                  if (_examinando) return;
                  if (v == true) {
                    _elegirCarpetas();
                  } else {
                    _cambiarSeleccion(const [], false);
                  }
                },
                child: Column(
                  children: [
                    const RadioListTile(
                      dense: true,
                      value: false,
                      title: Text('Toda la unidad'),
                      subtitle: Text('Todas sus carpetas y archivos'),
                    ),
                    RadioListTile(
                      dense: true,
                      value: true,
                      title: const Text('Solo algunas carpetas o archivos…'),
                      subtitle: const Text(
                        'Los eliges con casillas: cada carpeta entra con todo su contenido; también archivos o pistas sueltas',
                      ),
                      secondary: _solo.isEmpty
                          ? null
                          : TextButton(onPressed: _examinando ? null : _elegirCarpetas, child: const Text('Cambiar…')),
                    ),
                  ],
                ),
              ),
            ],
            // Actualizar: se puede ampliar (o reducir) qué carpetas o archivos de la unidad se leen.
            if (widget.actualizar != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _solo.isEmpty
                          ? 'Se lee toda la unidad.'
                          : 'Se leen ${cuenta(_solo.length, 'carpeta o archivo', 'carpetas o archivos')} elegidos.',
                    ),
                  ),
                  TextButton.icon(
                    icon: const Icono(Icons.checklist, size: 18),
                    onPressed: _examinando ? null : _elegirCarpetas,
                    label: const Text('Elegir qué se lee…'),
                  ),
                  if (_solo.isNotEmpty)
                    TextButton(
                      onPressed: _examinando ? null : () => _cambiarSeleccion(const [], false),
                      child: const Text('Toda la unidad'),
                    ),
                ],
              ),
            ],
            if (_porSeparado) ...[
              const SizedBox(height: 12),
              Text(
                'Se añadirán ${cuenta(_solo.length, 'unidad', 'unidades')}, una por carpeta, cada una con el '
                'nombre de su carpeta y todo su contenido.',
              ),
            ],
            if (plan.mismoVolumen.isNotEmpty && destino == null && !_dest.esOtro && !_porSeparado) ...[
              const SizedBox(height: 12),
              Text(
                'Del mismo volumen ya hay en el catálogo: '
                '${plan.mismoVolumen.map((u) => '«${u.nombre}» (${u.ruta.isEmpty ? 'unidad completa' : u.ruta})').join(', ')}. '
                'Se añadirá como entrada aparte, sin tocar las demás.',
              ),
            ],
            if (destino != null && !_dest.esOtro) ...[
              const SizedBox(height: 16),
              if (widget.actualizar == null)
                Text(
                  'Esta ruta ya está catalogada como «${destino.nombre}».',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              if (cambios != null) ...[
                const SizedBox(height: 8),
                TablaDatos([
                  ('Nuevos', miles(cambios.nuevos)),
                  ('Quitados', miles(cambios.quitados)),
                  ('Modificados', miles(cambios.modificados)),
                  ('Sin cambios', miles(cambios.iguales)),
                ]),
              ],
              if (avisoAmbito || (cambios?.aviso.isNotEmpty ?? false)) ...[
                const SizedBox(height: 8),
                _Aviso(
                  cambios?.aviso.isNotEmpty ?? false
                      ? cambios!.aviso
                      : 'La ruta no es la misma que se catalogó. Si actualizas, el contenido de «${destino.nombre}» '
                            'se sustituirá por el de esta ruta.',
                ),
              ],
              if (widget.actualizar == null) ...[
                const SizedBox(height: 8),
                RadioGroup<bool>(
                  groupValue: _actualizar,
                  onChanged: (v) => setState(() => _actualizar = v ?? true),
                  child: const Column(
                    children: [
                      RadioListTile(value: true, title: Text('Actualizar la unidad existente')),
                      RadioListTile(value: false, title: Text('Añadir como unidad nueva')),
                    ],
                  ),
                ),
              ],
            ],
          ];
          final derecha = <Widget>[
            if (!_actualizar || _dest.esOtro) ...[
              if (!_porSeparado) ...[
                TextField(
                  controller: _nombre,
                  autofocus: true,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'Nombre en el catálogo',
                    helperText: plan.etiqueta.isEmpty || plan.etiqueta == '/'
                        ? 'El disco no tiene etiqueta: escribe aquí el nombre con el que quieres verlo.'
                        : null,
                    errorText: _nombre.text.trim().isEmpty ? 'Escribe un nombre' : null,
                  ),
                ),
                const SizedBox(height: 12),
              ],
              SelectorDestino(destino: _dest),
              const SizedBox(height: 8),
            ],
            DropdownButtonFormField<int>(
              initialValue: widget.estado.ajustes.nivelMultimedia,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Archivos de audio y vídeo',
                helperText: 'Solo se lee el principio de cada archivo; las carátulas, nunca.',
              ),
              items: const [
                DropdownMenuItem(value: 0, child: Text('No leer nada (lo más rápido)')),
                DropdownMenuItem(value: 1, child: Text('Solo duración y calidad (códecs, resolución, bitrate…)')),
                DropdownMenuItem(value: 2, child: Text('Duración, calidad y etiquetas (título, artista, álbum…)')),
              ],
              onChanged: (v) => setState(() {
                widget.estado.ajustes
                  ..nivelMultimedia = v ?? 2
                  ..guardar();
              }),
            ),
            if (!_cdAudio)
              AyudaRaton(
                mensaje:
                    'Windows y macOS guardan en el primer nivel de cada unidad carpetas internas suyas: '
                    'System Volume Information, la papelera (\$RECYCLE.BIN), .Trashes… No sirven para buscar '
                    'nada y por eso no se leen. Márcala solo si quieres que salgan en el catálogo.',
                child: CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: widget.estado.ajustes.incluirSistema,
                  title: const Text('Incluir las carpetas del sistema (System Volume Information, papelera…)'),
                  onChanged: (v) => setState(() {
                    widget.estado.ajustes
                      ..incluirSistema = v ?? false
                      ..guardar();
                  }),
                ),
              ),
            const SizedBox(height: 8),
            if (_cdAudio) _musicBrainz(),
          ];
          return SizedBox(
            width: dos ? 880 : 520,
            child: SingleChildScrollView(
              child: dos
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: izquierda,
                          ),
                        ),
                        const SizedBox(width: 24),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [const SizedBox(height: 4), ...derecha],
                          ),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [...izquierda, const SizedBox(height: 16), ...derecha],
                    ),
            ),
          );
        },
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        ListenableBuilder(
          listenable: _dest,
          builder: (context, _) {
            final actualizar = _actualizar && !_dest.esOtro;
            return FilledButton.icon(
              icon: Icono(actualizar ? Icons.sync : Icons.add),
              label: Text(actualizar ? 'Actualizar' : 'Añadir'),
              onPressed: _dest.cargando || _examinando || (!actualizar && !_porSeparado && _nombre.text.trim().isEmpty)
                  ? null
                  : () {
                      _entregado = !actualizar;
                      Navigator.pop(
                        context,
                        _EleccionLectura(
                          nombre: actualizar ? (destino?.nombre ?? _nombre.text) : _nombre.text.trim(),
                          grupo: _grupo,
                          actualizar: actualizar ? _destino : null,
                          destino: actualizar ? null : _dest,
                          solo: _solo,
                          porSeparado: _porSeparado,
                          discoMB: widget.estado.ajustes.musicBrainz ? _discoMB : null,
                          soloCambiado:
                              widget.actualizar != null &&
                              _solo.join('\n') != widget.actualizar!.soloCarpetas.join('\n'),
                        ),
                      );
                    },
            );
          },
        ),
      ],
    );
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso(this.texto);
  final String texto;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: Colors.amber.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: Colors.amber.shade700),
    ),
    child: Row(
      children: [
        Icono(Icons.warning_amber, color: Colors.amber.shade800),
        const SizedBox(width: 8),
        Expanded(child: Text(texto)),
      ],
    ),
  );
}

class TablaDatos extends StatelessWidget {
  const TablaDatos(this.filas, {super.key});
  final List<(String, String)> filas;
  @override
  Widget build(BuildContext context) => Table(
    columnWidths: const {0: IntrinsicColumnWidth(), 1: FlexColumnWidth()},
    defaultVerticalAlignment: TableCellVerticalAlignment.top,
    children: [
      for (final (k, v) in filas)
        TableRow(
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 16, bottom: 4),
              child: Text(k, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ),
            Padding(padding: const EdgeInsets.only(bottom: 4), child: SelectableText(v)),
          ],
        ),
    ],
  );
}

/// Expulsa un CD/DVD o quita con seguridad un pendrive o disco USB.
Future<void> expulsarUnidad(BuildContext context, EstadoApp estado, String raiz) async {
  final quitar = !(estado.conectadas.lista.where((u) => u.raiz == raiz).firstOrNull?.esLector ?? false);
  final error = await estado.conectadas.enPausa(() => Catalogo.expulsar(raiz));
  await estado.conectadas.refrescar();
  if (!context.mounted) return;
  if (error != null) {
    await mostrarError(context, error);
    return;
  }
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(quitar ? 'Ya puedes quitar $raiz con seguridad.' : 'Lector $raiz abierto.')));
}
