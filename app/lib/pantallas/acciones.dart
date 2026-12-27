// TotalTeca 2026 – órdenes de la barra de herramientas y sus cuadros de diálogo.
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import '../util/lectores_usb.dart';
import '../util/tactil.dart' show esTactil;
import '../util/unidades_android.dart' show rutaLegible;
import '../util/elegir_archivo.dart';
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
import '../util/conectadas.dart';
import 'disco_musicbrainz.dart' show nombreDiscoMB, verDatosDiscoMB;
import 'carpetas_android.dart';
import 'adaptable.dart' show AltoQueNoBaja;
import 'destino.dart';
import 'elegir_carpetas.dart';
import 'iconos.dart';
import 'prestamos.dart' show avisarPrestamosVencidos;
import 'rapida.dart';
import 'emoji.dart';
import '../idioma/idioma.dart';

/// «Todos los archivos (*.*)», al final de la lista de tipos como en todos los programas de Windows.
XTypeGroup get tipoTodos => XTypeGroup(label: tr('Todos los archivos (*.*)'));
List<XTypeGroup> get _tiposCatalogo => [
  XTypeGroup(label: tr('Catálogos de TotalTeca (*.tteca)'), extensions: extensionesCatalogo),
  tipoTodos,
];
XTypeGroup get tipoCba => XTypeGroup(label: tr('Catálogos de CD Bank (*.cba)'), extensions: ['cba']);

Future<void> mostrarError(BuildContext context, Object e) => mostrarDialogo<void>(
  context: context,
  encajar: true,
  builder: (c) => AlertDialog(
    scrollable: true,
    icon: Icono(Icons.error_outline, color: Colors.red),
    title: Text(tr('No se ha podido completar')),
    content: SelectableText(e.toString()),
    actions: [FilledButton(onPressed: () => Navigator.pop(c), child: Text(tr('Aceptar')))],
  ),
);

Future<bool> confirmar(BuildContext context, String titulo, String texto, {String? si, String? no}) async =>
    await mostrarDialogo<bool>(
      context: context,
      encajar: true,
      builder: (c) => AlertDialog(
        scrollable: true,
        title: Text(titulo),
        content: Text(texto),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(no ?? tr('Cancelar'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(si ?? tr('Sí'))),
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
      ..showSnackBar(
        SnackBar(content: Text(rehacer ? tr('No hay nada que rehacer.') : tr('No hay nada que deshacer.'))),
      );
    return;
  }
  String? hecho;
  final ok = await _intentar(
    context,
    () => estado.enTarea(rehacer ? tr('Rehaciendo…') : tr('Deshaciendo…'), () async {
      hecho = rehacer ? await c.rehacer() : await c.deshacer();
    }),
  );
  estado.recargar(conservarCarpeta: true);
  if (ok && hecho != null && context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            // El paso se guardó en el idioma de cuando se hizo (A55: «Undone: "Prestar una unidad"»).
            rehacer
                ? tr('Rehecho: «{hecho}»', {'hecho': enIdiomaActual(hecho!)})
                : tr('Deshecho: «{hecho}»', {'hecho': enIdiomaActual(hecho!)}),
          ),
          duration: Duration(seconds: 6),
          persist: false, // con botón se quedaría fijo; así se va solo
          action: SnackBarAction(
            label: rehacer ? tr('Deshacer') : tr('Rehacer'),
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
        ..showSnackBar(SnackBar(content: Text(tr('Lectura cancelada. El catálogo no ha cambiado.'))));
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
    await mostrarError(context, tr('Espera a que termine «{tarea}».', {'tarea': estado.tarea}));
    return false;
  }
  final r = await mostrarDialogo<String>(
    context: context,
    builder: (d) => AlertDialog(
      scrollable: true,
      icon: Icono(Icons.save_outlined),
      title: Text(tr('¿Guardar los cambios en «{ruta}»?', {'ruta': p.basename(c.ruta)})),
      content: Text(tr('Si no los guardas, se perderán los cambios hechos desde que lo abriste o guardaste.')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('Cancelar'))),
        TextButton(onPressed: () => Navigator.pop(d, 'no'), child: Text(tr('No guardar'))),
        AyudaRaton(
          mensaje: tr(
            'Guarda los cambios en «{x}» '
            '(eliges dónde) y el catálogo original queda como estaba.',
            {'x': p.basename(nombreCopiaConFecha(c.ruta, DateTime.now()))},
          ),
          child: TextButton(
            onPressed: () => Navigator.pop(d, 'copia'),
            child: Text(tr('Guardar como copia con fecha…')),
          ),
        ),
        FilledButton(autofocus: true, onPressed: () => Navigator.pop(d, 'si'), child: Text(tr('Guardar'))),
      ],
    ),
  );
  if (r == null || !context.mounted) return false;
  if (r == 'no') return true;
  if (r == 'copia') return guardarCopiaConFecha(context, estado, cual ?? estado.sesion);
  return _intentar(
    context,
    () => estado.enTarea(tr('Guardando {nombre}…', {'nombre': c.nombre}), () => c.guardar(progreso: estado.avance)),
  );
}

/// Quita un catálogo de la lista de recientes, tras confirmarlo (el archivo no se toca).
Future<void> quitarReciente(BuildContext context, EstadoApp estado, String ruta) async {
  final ok = await confirmar(
    context,
    tr('Quitar de la lista de recientes'),
    tr('¿Quitar «{ruta}» de la lista?\n\nEl archivo no se borra: puedes volver a abrirlo con «Abrir».', {
      'ruta': p.basename(ruta),
    }),
    si: tr('Quitar'),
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
      ..showSnackBar(SnackBar(content: Text(tr('Todos los catálogos recientes se encuentran.'))));
    return;
  }
  final ok = await confirmar(
    context,
    tr('Quitar los que ya no se encuentran'),
    tr(
      'Se quitan de la lista (si están en un disco desconectado, conéctalo antes y cancela):\n\n'
      '{x}',
      {'x': faltan.map((r) => '• $r').join('\n')},
    ),
    si: tr('Quitar'),
  );
  if (ok) estado.quitarRecientesQueFaltan();
}

/// Vacía la lista de catálogos recientes (los archivos no se tocan).
Future<void> vaciarRecientes(BuildContext context, EstadoApp estado) async {
  final ok = await confirmar(
    context,
    tr('Vaciar la lista de recientes'),
    tr(
      'Se quitan de la lista todos los catálogos recientes. Los archivos no se borran: '
      'puedes volver a abrirlos con «Abrir».',
    ),
    si: tr('Vaciar'),
  );
  if (ok) estado.vaciarRecientes();
}

/// Abre un archivo con el programa que tenga asociado el sistema.
Future<void> abrirConElSistema(String ruta) async {
  if (Platform.isAndroid) {
    await verOriginal(ruta);
  } else if (Platform.isWindows) {
    await Process.start('explorer', [ruta]);
  } else if (Platform.isMacOS) {
    await Process.start('open', [ruta]);
  } else {
    await Process.start('xdg-open', [ruta]);
  }
}

/// Abre el Explorador en la carpeta de [ruta], con el archivo seleccionado. En Android no hay nada parecido: los
/// botones que lo usan se ocultan con [hayCarpetas].
bool get hayCarpetas => !Platform.isAndroid;

Future<void> mostrarEnCarpeta(String ruta) async {
  if (Platform.isWindows) {
    await Process.start('explorer', ['/select,', ruta]);
  } else {
    await abrirConElSistema(p.dirname(ruta));
  }
}

/// Carpeta «Documentos» del usuario (o su carpeta personal si no existe).
String? carpetaDocumentos() => carpetaDocumentosUsuario();

XTypeGroup get tipoComprimido => XTypeGroup(label: tr('Catálogo de TotalTeca (*.tteca)'), extensions: ['tteca']);

/// Dónde crear un catálogo nuevo (siempre .tteca, aunque se elija «Todos los archivos»).
Future<String?> elegirDestinoCatalogo(String nombreSugerido, {String? carpeta, String? boton}) async {
  final r = await dondeGuardar(
    acceptedTypeGroups: [tipoComprimido, tipoTodos],
    initialDirectory: carpeta,
    suggestedName: p.basenameWithoutExtension(nombreSugerido),
    confirmButtonText: boton ?? tr('Crear'),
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
          icon: Icono(Icons.library_books_outlined),
          title: Text(tr('Ya hay catálogos abiertos')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr(
                  '¿Qué hacer con {x} '
                  'al abrir «{nombre}»?',
                  {
                    'x': estado.sesiones.length == 1
                        ? comillas(estado.sesiones.first.catalogo?.nombre)
                        : tr('los {length} catálogos abiertos', {'length': estado.sesiones.length}),
                    'nombre': nombre,
                  },
                ),
              ),
              SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: recordar,
                onChanged: (v) => set(() => recordar = v ?? false),
                title: Text(tr('No volver a preguntar')),
                subtitle: Text(tr('Se puede cambiar en el menú de tema y avisos (arriba a la derecha).')),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('Cancelar'))),
            OutlinedButton(
              onPressed: () => Navigator.pop(d, 'solo'),
              child: Text(
                coleccion ? tr('Cerrar los abiertos y abrir solo esta') : tr('Cerrar los abiertos y abrir solo este'),
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(d, 'anadir'),
              child: Text(coleccion ? tr('Abrirla junto a los abiertos') : tr('Abrirlo junto a los abiertos')),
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

/// [junto]: se abre junto a los abiertos sin preguntar (desde la ventana de añadir al catálogo: cerrar los demás
/// dejaría sin el catálogo de donde se venía; A55 con la APK 29).
Future<void> nuevoCatalogo(BuildContext context, EstadoApp estado, {bool junto = false}) async {
  final ruta = await elegirDestinoCatalogo(tr('Mi catálogo{extCatalogo}', {'extCatalogo': extCatalogo}));
  if (ruta == null || !context.mounted) return;
  if (File(ruta).existsSync()) {
    final ok = await confirmar(
      context,
      tr('El catálogo ya existe'),
      tr('«{ruta}» ya existe. ¿Quieres abrirlo en lugar de crear uno nuevo?', {'ruta': p.basename(ruta)}),
      si: tr('Abrirlo'),
    );
    if (!ok || !context.mounted) return;
  }
  if (!junto && (!await antesDeAbrirOtro(context, estado, p.basename(ruta)) || !context.mounted)) return;
  await _intentar(context, () => estado.abrir(ruta));
}

/// Abre un catálogo junto a los que ya están abiertos (salen todos en el árbol).
/// [alArrancar]: se están volviendo a abrir los catálogos de la última vez; no se pregunta nada.
/// También sirve para abrirlo junto a los abiertos sin preguntar (ventana de añadir al catálogo).
Future<void> abrirCatalogo(BuildContext context, EstadoApp estado, [String? ruta, bool alArrancar = false]) async {
  ruta ??= (await abrirUnArchivo(acceptedTypeGroups: _tiposCatalogo))?.path;
  if (ruta == null || !context.mounted) return;
  if (!File(ruta).existsSync()) {
    await mostrarError(context, tr('No se encuentra «{ruta}».', {'ruta': ruta}));
    return;
  }
  final r = ruta;
  if (!alArrancar &&
      estado.sesionDe(r) == null &&
      (!await antesDeAbrirOtro(context, estado, p.basename(r)) || !context.mounted)) {
    return;
  }
  if (await _intentar(
        context,
        () => estado.enTarea(tr('Abriendo {r}…', {'r': p.basename(r)}), () => estado.abrir(r)),
      ) &&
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
          ? tr('Una consulta no se guarda. Para conservar algo, usa «Pasar a un catálogo…».')
          : tr('La sesión rápida no se guarda. Para conservar algo, usa «Pasar a un catálogo…».'),
    );
    return;
  }
  final ok = await _intentar(
    context,
    () => estado.enTarea(tr('Guardando {nombre}…', {'nombre': c.nombre}), () => c.guardar(progreso: estado.avance)),
  );
  estado.avisar();
  if (ok && context.mounted) avisoGuardado(context, tr('Guardado en {ruta}', {'ruta': rutaVisible(c.ruta)}));
}

/// «Nombre (12-12-2026).tteca» junto a [ruta]; si el nombre ya acaba en una fecha así (otra copia), se
/// cambia por la de [hoy]; si ese archivo ya existe, «Nombre (12-12-2026) (2).tteca»…
String nombreCopiaConFecha(String ruta, DateTime hoy) {
  String dos(int n) => n.toString().padLeft(2, '0');
  // Según el idioma: día-mes-año en castellano y mes-día-año en inglés.
  final fecha = enIngles
      ? '${dos(hoy.month)}-${dos(hoy.day)}-${hoy.year}'
      : '${dos(hoy.day)}-${dos(hoy.month)}-${hoy.year}';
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
  final r = await dondeGuardar(
    acceptedTypeGroups: [tipoComprimido, tipoTodos],
    initialDirectory: Directory(p.dirname(propuesto)).existsSync() ? p.dirname(propuesto) : null,
    suggestedName: p.basename(propuesto),
    confirmButtonText: tr('Guardar copia'),
  );
  if (r == null || !context.mounted) return false;
  final destino = conExtensionCatalogo(r.path);
  final original = c.ruta;
  if (p.equals(p.absolute(destino), p.absolute(original)) || p.equals(p.absolute(destino), p.absolute(c.rutaTrabajo))) {
    await mostrarError(context, tr('Elige otro nombre: así el catálogo original queda como estaba.'));
    return false;
  }
  if (destino != r.path && File(destino).existsSync()) {
    final si = await confirmar(
      context,
      tr('Reemplazar archivo'),
      tr(
        'Ya existe «{destino}» en esa carpeta. ¿Quieres reemplazarlo por este catálogo? '
        'Se perderá lo que contenga ahora.',
        {'destino': p.basename(destino)},
      ),
      si: tr('Reemplazar'),
    );
    if (!si || !context.mounted) return false;
  }
  final ok = await _intentar(
    context,
    () => estado.enTarea(
      tr('Guardando {destino}…', {'destino': p.basename(destino)}),
      () => c.guardarComo(destino, progreso: estado.avance),
    ),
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
            tr(
              'Copia guardada en {destino}. «{original}» queda como estaba; '
              'a partir de ahora trabajas en la copia.',
              {'destino': destino, 'original': p.basename(original)},
            ),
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
    encajar: true,
    builder: (d) => StatefulBuilder(
      builder: (d, ponerEstado) => AlertDialog(
        scrollable: true,
        icon: Icono(Icons.inventory_outlined),
        title: Text(tr('Conserva tus catálogos originales')),
        content: SizedBox(
          width: anchoAviso(d, 520),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr(
                  'TotalTeca trabaja en una copia y el catálogo solo cambia cuando pulsas «Guardar». Si quieres '
                  'conservar un catálogo tal como está (por ejemplo, antes de hacer muchos cambios), guarda los '
                  'cambios en otro archivo:\n\n'
                  '• «Copia con fecha» (en la barra de herramientas, {menuCatalogo} y al cerrar): '
                  'guarda los cambios en «Nombre (día-mes-año).tteca» y el original queda como estaba.\n'
                  '• «Guardar como»: con el nombre y en la carpeta que elijas.\n\n'
                  'Además, al guardar se aparta una copia de seguridad de la versión anterior (menú del tema: '
                  '«Copias de seguridad al guardar»). Los archivos de CD Bank (.cba) nunca se cambian.',
                  {
                    // En el móvil no hay botón derecho (A55, visita guiada de la APK 14).
                    'menuCatalogo': esTactil(d)
                        ? tr('en el menú del catálogo (mantenlo pulsado)')
                        : tr('en el botón derecho del catálogo'),
                  },
                ),
              ),
              SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: noMostrar,
                onChanged: (v) => ponerEstado(() => noMostrar = v ?? false),
                title: Text(tr('No volver a mostrar')),
              ),
            ],
          ),
        ),
        actions: [FilledButton(autofocus: true, onPressed: () => Navigator.pop(d), child: Text(tr('Entendido')))],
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
  final r = await dondeGuardar(
    acceptedTypeGroups: [tipoComprimido, tipoTodos],
    suggestedName: c.nombre,
    confirmButtonText: tr('Guardar'),
  );
  if (r == null || !context.mounted) return;
  // Siempre .tteca: si se escribe otra extensión, se le añade.
  final destino = conExtensionCatalogo(r.path);
  if (p.equals(p.absolute(destino), p.absolute(c.rutaTrabajo))) {
    await mostrarError(context, tr('Elige otro archivo.'));
    return;
  }
  // Windows solo avisa si existe el nombre tal como se escribió; con la extensión añadida se pregunta aquí.
  if (destino != r.path && !p.equals(p.absolute(destino), p.absolute(c.ruta)) && File(destino).existsSync()) {
    final si = await confirmar(
      context,
      tr('Reemplazar archivo'),
      tr(
        'Ya existe «{destino}» en esa carpeta. ¿Quieres reemplazarlo por este catálogo? '
        'Se perderá lo que contenga ahora.',
        {'destino': p.basename(destino)},
      ),
      si: tr('Reemplazar'),
    );
    if (!si || !context.mounted) return;
  }
  final ok = await _intentar(
    context,
    () => estado.enTarea(
      tr('Guardando {destino}…', {'destino': p.basename(destino)}),
      () => c.guardarComo(destino, progreso: estado.avance),
    ),
  );
  if (ok) {
    estado.ajustes.anotarReciente(destino);
    estado.ajustes.abiertos = [destino];
    estado.ajustes.guardar();
  }
  estado.avisar();
  if (ok && context.mounted) {
    avisoGuardado(
      context,
      tr('Guardado en {destino}. A partir de ahora trabajas en ese archivo.', {'destino': lugarVisible(destino)}),
    );
  }
}

/// Aviso tras guardar: [texto] y, si el original está en una nube, que su app lo está subiendo (un solo aviso:
/// el de [devolverAlOriginal] quedaba tapado por este).
void avisoGuardado(BuildContext context, String texto) {
  final nube = tomarNubeAvisada();
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      nube == null
          ? SnackBar(content: Text(texto))
          : SnackBar(
              duration: const Duration(seconds: 8),
              behavior: SnackBarBehavior.floating,
              content: Row(
                children: [
                  const Icono(Icons.cloud_upload_outlined, color: Colors.white),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${texto.endsWith('.') ? texto : '$texto.'} '
                      '${tr('{nube} lo está subiendo a la nube: con poca conexión puede tardar unos minutos.', {'nube': nube})}',
                    ),
                  ),
                ],
              ),
            ),
    );
}

Future<void> importarCdBank(BuildContext context, EstadoApp estado) async {
  final cba = await abrirUnArchivo(acceptedTypeGroups: [tipoCba, tipoTodos], confirmButtonText: 'Importar');
  if (cba == null || !context.mounted) return;
  // Lo normal es convertirlo en un catálogo nuevo de TotalTeca; también se puede añadir al abierto.
  var nuevo = true;
  if (estado.catalogo != null) {
    final donde = await mostrarDialogo<bool>(
      context: context,
      builder: (d) => AlertDialog(
        scrollable: true,
        icon: Icono(Icons.download_outlined),
        title: Text(tr('Importar catálogo de CD Bank')),
        content: Text(
          tr(
            '¿Dónde quieres los datos de «{name}»?\n\n'
            'En los dos casos el catálogo se guarda al terminar.',
            {'name': cba.name},
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('Cancelar'))),
          OutlinedButton(
            onPressed: () => Navigator.pop(d, false),
            child: Text(tr('Añadirlos a «{nombre}»', {'nombre': estado.catalogo!.nombre})),
          ),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(tr('En un catálogo nuevo'))),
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
          icon: Icono(Icons.warning_amber_rounded),
          title: Text(tr('Ese catálogo ya existe')),
          content: Text(
            tr(
              '«{destino}» ya existe. Si ya importaste antes «{name}» en él, '
              'importarlo otra vez duplicaría todos sus grupos y unidades.\n\n'
              '¿Qué quieres hacer?',
              {'destino': p.basename(destino), 'name': cba.name},
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('Cancelar'))),
            OutlinedButton(onPressed: () => Navigator.pop(d, 'anadir'), child: Text(tr('Añadir los datos igualmente'))),
            FilledButton(
              onPressed: () => Navigator.pop(d, 'reemplazar'),
              child: Text(tr('Reemplazarlo (el antiguo va a la papelera)')),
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
      tr('Añadir al catálogo abierto'),
      tr(
        'Los grupos y unidades de «{name}» se añadirán a «{nombre}». '
        'Si ya lo importaste antes en este catálogo, quedarán repetidos. ¿Seguir?',
        {'name': cba.name, 'nombre': estado.catalogo!.nombre},
      ),
      si: tr('Añadir'),
    );
    if (!si || !context.mounted) return;
  }
  final c = temporal ?? estado.catalogo!;
  ResultadoImportacion? r;
  var ok = await _intentar(context, () async {
    r = await estado.enTarea(
      tr('Importando {name}…', {'name': cba.name}),
      () => c.importarCdBank(cba.path),
      lectura: true,
      cuenta: (/*tr*/ 'disco importado', /*tr*/ 'discos importados'),
    );
    if (nuevoEn == null) {
      // Se guarda ya en el formato de TotalTeca: si no, al abrirlo desde Recientes saldría vacío.
      await estado.enTarea(tr('Guardando {nombre}…', {'nombre': c.nombre}), () => c.guardar(progreso: estado.avance));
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
          tr('Guardando {destino}…', {'destino': p.basename(destino)}),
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
          () =>
              estado.enTarea(tr('Abriendo {destino}…', {'destino': p.basename(destino)}), () => estado.abrir(destino)),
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
      icon: Icono(Icons.check_circle_outline, color: Colors.green),
      title: Text(tr('Catálogo de CD Bank importado')),
      content: TablaDatos([
        (tr('Grupos'), miles(res.grupos)),
        (tr('Unidades'), miles(res.unidades)),
        (tr('Carpetas'), miles(res.carpetas)),
        (tr('Archivos'), miles(res.archivos)),
        (tr('Tamaño total'), tamanoLegible(res.bytes)),
        if (res.alias > 0) (tr('Nombres alternativos'), miles(res.alias)),
        if (res.personas > 0) (tr('Personas (préstamos)'), miles(res.personas)),
        if (res.prestamos > 0) (tr('Préstamos'), miles(res.prestamos)),
        (tr('Guardado en'), rutaVisible(estado.catalogo?.ruta ?? c.ruta)),
        if (res.conDiferencias > 0)
          (
            tr('Aviso'),
            tr('{x} con totales distintos de los que guardaba CD Bank', {
              'x': cuenta(res.conDiferencias, 'unidad', 'unidades'),
            }),
          ),
      ]),
      actions: [FilledButton(onPressed: () => Navigator.pop(d), child: Text(tr('Aceptar')))],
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
      title: Text(padre == null ? tr('Nuevo grupo') : tr('Nuevo grupo dentro de «{nombre}»', {'nombre': padre.nombre})),
      content: TextField(
        controller: ctl,
        autofocus: true,
        decoration: InputDecoration(labelText: tr('Nombre del grupo'), hintText: tr('Por ejemplo: Discos duros')),
        onSubmitted: (v) => Navigator.pop(d, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('Cancelar'))),
        FilledButton(onPressed: () => Navigator.pop(d, ctl.text), child: Text(tr('Crear'))),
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
///
/// Desde las ventanas de datos de un disco del lector (pedido por el usuario: añadirlo sin pasar por la sesión
/// rápida): [consultaMB] y [discoMB] = las ediciones de MusicBrainz ya buscadas y la elegida (no se vuelve a buscar);
/// [nombre] = nombre propuesto («Los chicos del coro (2004)»); [grupo] = grupo propuesto («Juegos › PlayStation 2»).
Future<bool> anadirUnidad(
  BuildContext context,
  EstadoApp estado, [
  String? rutaDada,
  ({ConsultaMB? consultaMB, DiscoMB? discoMB, String? nombre, String? grupo})? datos,
]) => _anadirEn(context, estado, rutaDada, null, datos);

/// Hay algún catálogo de verdad abierto (no la sesión rápida ni una consulta): se le puede añadir un disco.
bool hayCatalogoParaAnadir(EstadoApp estado) =>
    estado.sesiones.any((s) => s.catalogo != null && !s.rapida && !s.esConsulta && !s.ejemplo);

/// «Añadir a un catálogo…» desde las ventanas de datos de un disco del lector (MusicBrainz, TMDb, juegos): lo lee y
/// lo añade a un catálogo de verdad sin pasar por la sesión rápida (pedido por el usuario el 26/12/2026). Si lo
/// activo es la sesión rápida o una consulta, se pasa antes al primer catálogo abierto (en la ventana se puede
/// elegir otro).
Future<bool> anadirDiscoACatalogo(
  BuildContext context,
  EstadoApp estado,
  String raiz, {
  ConsultaMB? consultaMB,
  DiscoMB? discoMB,
  String? nombre,
  String? grupo,
}) async {
  final actual = estado.sesion;
  if (actual.catalogo == null || actual.rapida || actual.esConsulta || actual.ejemplo) {
    final real = estado.sesiones
        .where((s) => s.catalogo != null && !s.rapida && !s.esConsulta && !s.ejemplo)
        .firstOrNull;
    if (real == null) return false;
    estado.activar(real);
  }
  return anadirUnidad(context, estado, raiz, (consultaMB: consultaMB, discoMB: discoMB, nombre: nombre, grupo: grupo));
}

/// Catálogo (si era otro) y grupo de la unidad que se acaba de añadir: la siguiente («¿Añadir otra?») va al mismo
/// sitio, como en CD Bank.
typedef _Seguido = ({String? rutaOtro, int? grupo, String tipo});

/// Grupo que se propone por lo que tiene la unidad o el disco («Música», «Películas», «Juegos › PC»…).
String _tipoDe(String ruta) => grupoPorContenido(ruta, Catalogo.volumen(ruta)?.soporteMostrado ?? 0);

Future<bool> _anadirEn(
  BuildContext context,
  EstadoApp estado,
  String? rutaDada,
  _Seguido? seguido, [
  ({ConsultaMB? consultaMB, DiscoMB? discoMB, String? nombre, String? grupo})? datos,
]) async {
  Catalogo.incluirSistema = estado.ajustes.incluirSistema; // también lo usa el plan de lectura
  final c = estado.catalogo;
  if (c == null) return false;
  if (!await asegurarPermisoUnidades(context) || !context.mounted) return false;
  final ruta = rutaDada ?? await elegirCarpeta(context, boton: tr('Leer esta unidad o carpeta'));
  if (ruta == null || !context.mounted) return false;
  PlanLectura? plan;
  if (!await _intentar(
    context,
    () async => plan = await estado.enTarea(
      tr('Examinando {ruta}…', {'ruta': rutaLegible(ruta)}),
      () => c.planLectura(ruta),
      lectura: true,
    ),
  )) {
    return false;
  }
  if (!context.mounted) return false;
  final sel = estado.seleccion;
  // «¿Añadir otra?» con un disco de otro tipo (un CD de audio tras un DVD): se propone su grupo y no el del anterior
  // (portable n278: el CD de audio salía con «Películas»).
  final mismoTipo = seguido != null && seguido.tipo == _tipoDe(ruta);
  if (seguido != null && !mismoTipo) seguido = (rutaOtro: seguido.rutaOtro, grupo: null, tipo: seguido.tipo);
  final eleccion = await mostrarDialogo<_EleccionLectura>(
    context: context,
    builder: (d) => _DialogoLectura(
      estado: estado,
      ruta: ruta,
      plan: plan!,
      grupoInicial: seguido != null
          ? (seguido.rutaOtro == null ? seguido.grupo : null)
          : (sel is NodoGrupo ? sel.id : null),
      rutaOtroInicial: seguido?.rutaOtro,
      grupoOtroInicial: seguido?.grupo,
      datos: datos,
    ),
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
  String? boton,
}) async {
  boton ??= tr('Actualizar con esta carpeta');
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
      tr('Elige dónde está la unidad'),
      u.serie.isEmpty && u.tipoSoporte == 5
          // CD de audio añadido sin leer el disco («Buscar disco en MusicBrainz»): no hay nada con qué buscarlo.
          ? tr(
              '«{nombre}» se añadió sin leer el disco (por ejemplo, desde MusicBrainz), así que TotalTeca no '
              'puede encontrarlo solo. Mete el CD en el lector y elige su unidad.',
              {'nombre': u.nombre},
            )
          : tr(
              'No encuentro «{nombre}» conectada{x}. '
              'Conéctala y elige su carpeta{x2}.',
              {
                'nombre': u.nombre,
                'x': u.serie.isEmpty ? '' : tr(' (número de serie {serie})', {'serie': u.serie}),
                'x2': u.rutaOrigen.isEmpty ? '' : ' ${comillas(u.rutaOrigen)}',
              },
            ),
      si: tr('Elegir carpeta'),
    );
    if (!ok || !context.mounted) return null;
    final nueva = await elegirCarpeta(context, boton: boton);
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
        tr(
          'En «{base}» no están las carpetas de esta unidad ({x}). '
          'Elige la carpeta que las contiene (normalmente, la raíz de la unidad{x2}).',
          {
            'base': rutaLegible(base),
            'x': u.soloCarpetas.map((f) => comillas(f)).join(', '),
            'x2': u.rutaOrigen.isEmpty ? '' : tr(' y luego «{rutaOrigen}»', {'rutaOrigen': u.rutaOrigen}),
          },
        ),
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
  if (!await asegurarPermisoUnidades(context) || !context.mounted) return false;
  final u = unidad ?? (estado.ubicacion == null ? null : estado.unidad(estado.ubicacion!.unidad));
  if (u == null) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(tr('Selecciona primero en el árbol la unidad que quieres actualizar.'))));
    return false;
  }
  if (esObjetoFisico(u)) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          tr(
            '«{nombre}» es un juego o un libro en papel: no se lee en ninguna unidad, así que no hay nada que actualizar.',
            {'nombre': u.nombre},
          ),
        ),
      ),
    );
    return false;
  }
  final ruta = await localizarUnidad(context, estado, u, rutaDada: rutaDada);
  if (ruta == null || !context.mounted) return false;
  final rutaFinal = ruta;
  PlanLectura? plan;
  if (!await _intentar(
    context,
    () async => plan = await estado.enTarea(
      tr('Examinando {rutaFinal}…', {'rutaFinal': rutaFinal}),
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
  final que = lecturas.length == 1 ? comillas(lecturas.first.nombre) : cuenta(lecturas.length, 'unidad', 'unidades');
  if (dest != null && dest.esOtro) {
    // Añadir a otro catálogo: se lee en él, se guarda y se cierra; el abierto no cambia.
    final nombreDestino = dest.nombreCatalogo;
    final yaAbierto = dest.abierta != null;
    final rutaOtro = dest.otro!.ruta;
    int? grupoUsado;
    final ok = await _intentar(context, () async {
      final otro = dest.otro!;
      final grupo = dest.grupoFinal();
      grupoUsado = grupo;
      for (final l in lecturas) {
        final id = await estado.enTarea(
          tr('Leyendo {ruta}…', {'ruta': rutaLegible(l.ruta)}),
          () => otro.anadirUnidad(l.ruta, nombre: l.nombre, grupo: grupo, solo: l.solo),
          lectura: true,
        );
        if (e.discoMB != null && lecturas.length == 1) aplicarDiscoMB(otro, id, e.discoMB!);
      }
      await estado.enTarea(tr('Guardando {nombreDestino}…', {'nombreDestino': nombreDestino}), dest.terminar);
    });
    if (!ok) dest.descartar();
    if (ok && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              tr(
                '{que} añadida{x} a {nombreDestino}'
                '{x2}.',
                {
                  'que': que,
                  'x': lecturas.length == 1 ? '' : 's',
                  'nombreDestino': nombreDestino,
                  'x2': yaAbierto ? tr(' (sin guardar todavía)') : ' (guardado)',
                },
              ),
            ),
          ),
        );
      await _ofrecerOtra(context, estado, ruta, (rutaOtro: rutaOtro, grupo: grupoUsado, tipo: _tipoDe(ruta)), que);
    }
    return ok;
  }
  int? nueva, grupoUsado;
  // Añadir (con el grupo nuevo, si se crea, y los datos de MusicBrainz) se deshace de una vez.
  final paso = e.actualizar != null
      ? tr('Actualizar «{nombre}»', {'nombre': e.nombre})
      : lecturas.length == 1
      ? tr('Añadir «{nombre}»', {'nombre': lecturas.first.nombre})
      : tr('Añadir {que}', {'que': que});
  var ok = false;
  await c.agrupar(paso, () async {
    ok = await _intentar(context, () async {
      if (e.actualizar != null) {
        await estado.enTarea(
          tr('Actualizando {nombre}…', {'nombre': e.nombre}),
          () => c.actualizarUnidad(ruta, e.actualizar!, solo: e.soloCambiado ? e.solo : null),
          lectura: true,
        );
      } else {
        final creado = dest?.creaGrupo ?? false;
        final grupo = dest?.grupoFinal() ?? e.grupo;
        grupoUsado = grupo;
        var leidas = 0;
        try {
          for (final l in lecturas) {
            nueva = await estado.enTarea(
              tr('Leyendo {ruta}…', {'ruta': rutaLegible(l.ruta)}),
              () => c.anadirUnidad(l.ruta, nombre: l.nombre, grupo: grupo, solo: l.solo),
              lectura: true,
            );
            leidas++;
          }
        } catch (_) {
          // Cancelada o fallida antes de leer nada: el grupo nuevo no se queda vacío.
          if (creado && leidas == 0 && grupo != null) await quitarGrupoVacio(c, grupo);
          rethrow;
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
              ? tr('{que} añadidas, una por carpeta.', {'que': que})
              : u == null
              ? tr('Lectura terminada.')
              : tr('«{nombre}»: {x} en {x2}.', {
                  'nombre': u.nombre,
                  'x': cuenta(u.archivos, 'archivo', 'archivos'),
                  'x2': cuenta(u.carpetas, 'carpeta', 'carpetas'),
                }),
        ),
      ),
    );
  if (e.actualizar == null && context.mounted) {
    await _ofrecerOtra(context, estado, ruta, (
      rutaOtro: null,
      grupo: grupoUsado,
      tipo: _tipoDe(ruta),
    ), u == null ? que : comillas(u.nombre));
  }
  return true;
}

const _otraCarpeta = '\u0000otra';

/// La unidad conectada en la que está [ruta] (la de raíz más larga que la contiene).
UnidadConectada? conectadaDe(EstadoApp estado, String ruta) {
  String n(String x) => (Platform.isWindows ? x.toLowerCase() : x).replaceAll('\\', '/');
  final r = n(ruta);
  UnidadConectada? mejor;
  for (final u in estado.conectadas.lista) {
    final raiz = n(u.raiz);
    final base = raiz.endsWith('/') ? raiz : '$raiz/';
    if ((r == raiz || r.startsWith(base) || '$r/' == base) && (mejor == null || u.raiz.length > mejor.raiz.length)) {
      mejor = u;
    }
  }
  return mejor;
}

/// «¿Añadir otra?» tras añadir una unidad (como CD Bank): con un lector de discos, espera al siguiente disco y lo lee
/// solo; si no, la lista de unidades conectadas para elegir la siguiente. Va al mismo catálogo y grupo ([s]).
Future<void> _ofrecerOtra(BuildContext context, EstadoApp estado, String ruta, _Seguido s, String que) async {
  final conectada = conectadaDe(estado, ruta);
  estado.anadiendoSeguido = true;
  String? siguiente;
  try {
    siguiente = await mostrarDialogo<String>(
      context: context,
      builder: (_) => DialogoAnadirOtra(
        estado: estado,
        que: que,
        raizLector: conectada != null && conectada.esLector ? conectada.raiz : null,
      ),
    );
  } finally {
    estado.anadiendoSeguido = false;
    estado.alTerminarSeguido?.call(siguiente);
  }
  if (siguiente == null || !context.mounted) return;
  final r = siguiente == _otraCarpeta
      ? await elegirCarpeta(context, boton: tr('Leer esta unidad o carpeta'))
      : siguiente;
  if (r == null || !context.mounted) return;
  await _anadirEn(context, estado, r, s);
}

/// Huella de lo que hay en una unidad o lector: cambia al meter otro disco.
String _huellaConectada(UnidadConectada? u) {
  if (u == null || !u.legible) return '';
  final v = u.volumen, l = u.lector;
  return '${v?.serie}|${v?.etiqueta}|${v?.capacidad}|${l?.pistasAudio}|${l?.duracionAudio}';
}

/// Ventana «¿Añadir otra?»: devuelve la raíz de la siguiente unidad, [_otraCarpeta] para elegir una carpeta o null
/// (Terminar).
class DialogoAnadirOtra extends StatefulWidget {
  const DialogoAnadirOtra({super.key, required this.estado, required this.que, this.raizLector});
  final EstadoApp estado;

  /// Lo que se acaba de añadir («UNIDAD1»), para el texto.
  final String que;

  /// Lector de discos en el que estaba lo añadido: se espera al siguiente disco y se lee solo.
  final String? raizLector;

  @override
  State<DialogoAnadirOtra> createState() => _DialogoAnadirOtraState();
}

class _DialogoAnadirOtraState extends State<DialogoAnadirOtra> {
  Conectadas get _c => widget.estado.conectadas;
  late String _huella = _huellaConectada(_lector);

  /// El disco que se acaba de añadir: si vuelve a aparecer (el lector se ha reiniciado o se ha vuelto a meter el
  /// mismo), no se lee otra vez (portable n276, punto 28: el CD de un juego se leía solo tras desconectarse).
  late final String _anadido;
  bool _hecho = false;

  UnidadConectada? get _lector {
    final r = widget.raizLector;
    if (r == null) return null;
    return _c.lista.where((u) => u.raiz == r).firstOrNull;
  }

  @override
  void initState() {
    super.initState();
    _anadido = _huella;
    _c.addListener(_alCambiar);
  }

  @override
  void dispose() {
    _c.removeListener(_alCambiar);
    super.dispose();
  }

  void _alCambiar() {
    if (!mounted || _hecho) return;
    final l = _lector;
    if (widget.raizLector != null) {
      final h = _huellaConectada(l);
      // Al sacar el disco se olvida el anterior: se lee el siguiente que se meta, salvo el que se acaba de añadir.
      if (h.isEmpty) {
        _huella = '';
      } else if (h != _huella && h != _anadido) {
        _hecho = true;
        Navigator.pop(context, widget.raizLector);
        return;
      }
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final lector = widget.raizLector;
    final unidades = [
      for (final u in _c.lista)
        if (u.legible && !u.enLaNube && u.raiz != lector) u,
    ];
    final ancho = MediaQuery.sizeOf(context).width;
    return AlertDialog(
      scrollable: true,
      icon: const Icono(Icons.check_circle_outline),
      title: Text(tr('Añadido al catálogo')),
      content: SizedBox(
        width: ancho < 560 ? ancho - 48 : 500,
        // Al sacar una unidad la ventana no encoge (no se mueve a saltos mientras se cambian unidades).
        child: AltoQueNoBaja(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                tr('Se ha añadido {que}. ¿Quieres añadir otra unidad o disco al mismo catálogo y grupo?', {
                  'que': widget.que,
                }),
              ),
              const SizedBox(height: 14),
              if (lector != null)
                Row(
                  key: const ValueKey('esperando-disco'),
                  children: [
                    const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        tr(
                          'Saca el disco y mete el siguiente en {lector}: se leerá solo en cuanto el lector lo reconozca.',
                          {
                            'lector': UnidadConectada(lector, null, null).letra.isEmpty
                                ? tr('el lector')
                                : UnidadConectada(lector, null, null).letra,
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              // También con lector, la lista de las demás unidades conectadas: así no hace falta buscarlas con la
              // ventana de carpetas de Windows (pedido por el usuario en la portable n278).
              if (lector != null && unidades.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(tr('O elige otra unidad conectada:'), style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
              ],
              if (lector == null || unidades.isNotEmpty) ...[
                if (lector == null)
                  Text(
                    unidades.isEmpty
                        ? tr('Conecta la siguiente unidad: aparecerá aquí.')
                        : tr('Elige la siguiente unidad (si aún no está, conéctala: aparecerá aquí):'),
                    style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                  ),
                const SizedBox(height: 6),
                for (final u in unidades)
                  Card(
                    margin: const EdgeInsets.symmetric(vertical: 3),
                    child: ListTile(
                      key: ValueKey('otra-${u.raiz}'),
                      dense: true,
                      leading: Icono(
                        iconoSoporte(u.volumen!.soporteMostrado),
                        color: colorSoporte(context, u.volumen!.soporteMostrado),
                      ),
                      title: Text(
                        [
                          if (u.letra.isNotEmpty) u.letra,
                          if (u.volumen!.etiqueta.isNotEmpty) u.volumen!.etiqueta,
                          if (u.volumen!.etiqueta.isEmpty && u.letra.isEmpty) rutaLegible(u.raiz),
                        ].join('  '),
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: widget.estado.unidadesConSerie(u.volumen!.serie).isEmpty
                          ? null
                          : Text(tr('Ya está en un catálogo abierto (se ofrecerá actualizarla)')),
                      onTap: () => Navigator.pop(context, u.raiz),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('otra-carpeta'),
          onPressed: () => Navigator.pop(context, _otraCarpeta),
          child: Text(tr('Otra carpeta…')),
        ),
        FilledButton(
          key: const ValueKey('terminar-anadir'),
          autofocus: true,
          onPressed: () => Navigator.pop(context),
          child: Text(tr('Terminar')),
        ),
      ],
    );
  }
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
  // Disco de juego de consola (PlayStation, Saturn…; pedido por el usuario): «Juegos › consola».
  final juego = Catalogo.tipoDiscoJuego(ruta);
  if (juego != null) return '${tr('Juegos')} › ${juego.plataforma}';
  if (soporte == 5 || soporte == 6) return tr('Música');
  return esDiscoVideo(ruta) ? tr('Películas') : tr('Datos');
}

/// La carpeta (o la raíz del disco) tiene en su primer nivel VIDEO_TS, BDMV, MPEGAV, MPEG2, SVCD o VCD.
/// También HVDVD_TS (HD DVD) y los discos de los lectores USB de Android (el núcleo los mira).
bool esDiscoVideo(String ruta) => const {'dvd', 'bluray', 'hddvd', 'vcd'}.contains(Catalogo.tipoDiscoVideo(ruta));

/// Quita un grupo recién creado para una lectura que no ha llegado a terminar (sigue vacío).
Future<void> quitarGrupoVacio(Catalogo c, int grupo) async {
  try {
    await c.eliminarGrupo(grupo, conUnidades: false);
  } catch (_) {
    // Si no se puede quitar, solo queda un grupo vacío.
  }
}

/// Grupo propuesto al añadir una unidad, según su tipo de disco.
String grupoPorSoporte(int soporte) => switch (soporte) {
  1 || 2 => tr('CD y DVD'),
  5 || 6 => tr('CD de audio'),
  soporteBluRay => 'Blu-ray',
  3 => tr('Pendrives y tarjetas'),
  4 => tr('Discos duros'),
  _ => tr('Otras unidades'),
};

class _DialogoLectura extends StatefulWidget {
  const _DialogoLectura({
    required this.estado,
    required this.ruta,
    required this.plan,
    this.grupoInicial,
    this.actualizar,
    this.rutaOtroInicial,
    this.grupoOtroInicial,
    this.datos,
  });
  final EstadoApp estado;
  final String ruta;
  final PlanLectura plan;

  /// Datos ya buscados del disco (ver [anadirUnidad]).
  final ({ConsultaMB? consultaMB, DiscoMB? discoMB, String? nombre, String? grupo})? datos;
  final int? grupoInicial;

  /// «¿Añadir otra?» tras añadir a otro catálogo: se propone ese catálogo y su grupo.
  final String? rutaOtroInicial;
  final int? grupoOtroInicial;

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

  /// Casilla de MusicBrainz: la del ajuste, o marcada si la edición ya viene elegida de la ventana de datos.
  late bool _conMB = widget.estado.ajustes.musicBrainz || widget.datos?.discoMB != null;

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
          value: _conMB,
          onChanged: (v) {
            setState(() {
              aj
                ..musicBrainz = v ?? true
                ..guardar();
              _conMB = aj.musicBrainz;
              if (!aj.musicBrainz) _discoMB = null;
            });
            if (_conMB && _consultaMB == null) _buscarMB();
            if (_conMB && _consultaMB != null) setState(() => _elegirDiscoMB(_consultaMB!.discos.firstOrNull));
          },
          title: Text(tr('Buscar los datos del disco en MusicBrainz (Internet)')),
          subtitle: Text(tr('Título, artista, año, género, nombres de las pistas y código de barras.')),
        ),
        if (_conMB)
          Padding(
            padding: const EdgeInsets.only(left: 40, bottom: 4),
            child: _buscandoMB
                ? Row(
                    children: [
                      SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                      SizedBox(width: 8),
                      Text(tr('Buscando el disco en MusicBrainz…')),
                    ],
                  )
                : r == null
                ? const SizedBox.shrink()
                : r.discos.isEmpty
                ? Text(r.problema)
                : r.discos.length == 1
                ? Text(
                    tr('Encontrado: {descripcion}', {'descripcion': r.discos.first.descripcion}),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  )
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
        if (_conMB && !_buscandoMB && _discoMB != null)
          Padding(
            padding: const EdgeInsets.only(left: 32),
            child: Align(
              alignment: Alignment.centerLeft,
              child: AyudaRaton(
                mensaje: tr('Ver la carátula, los datos y las pistas de esta edición antes de añadir'),
                child: TextButton.icon(
                  onPressed: () => verDatosDiscoMB(context, _discoMB!, estado: widget.estado),
                  icon: const Icono(Icons.visibility_outlined),
                  label: Text(tr('Ver los datos del disco…')),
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
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('No se pudo examinar: {e}', {'e': e}))));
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
      3 => tr('Unidad extraíble'),
      _ => tr('Disco'),
    };
    final serie = widget.plan.serie;
    return tr('{que} sin etiqueta{x}', {'que': que, 'x': serie.isEmpty ? '' : ' ($serie)'});
  }

  @override
  void initState() {
    super.initState();
    _sugerido = _sugeridoBase;
    _nombre = TextEditingController(text: widget.actualizar?.nombre ?? _sugerido);
    _grupo = widget.grupoInicial;
    _actualizar = _destino != null;
    // Para que lo añadido no quede en «Sin grupo»: un grupo según el tipo de disco (se puede cambiar).
    // Con un grupo ya dado («¿Añadir otra?» lo repite) la propuesta solo sirve para el nombre de «Grupo nuevo…».
    if (widget.actualizar == null) {
      _dest.sugerencia =
          widget.datos?.grupo ?? grupoPorContenido(widget.ruta, Catalogo.volumen(widget.ruta)?.soporteMostrado ?? 0);
      if (widget.grupoInicial == null) _dest.aplicarSugerencia();
    }
    final nombreDado = widget.datos?.nombre;
    if (widget.actualizar == null && nombreDado != null && nombreDado.trim().isNotEmpty) {
      _nombre.text = nombreDado.trim();
      _sugerido = _nombre.text;
    }
    _dest.addListener(_alCambiarDestino);
    final otro = widget.rutaOtroInicial;
    if (widget.actualizar == null && otro != null) _dest.elegirOtro(otro, grupo: widget.grupoOtroInicial);
    final yaMB = widget.datos?.discoMB;
    if (_cdAudio && yaMB != null) {
      // Ya buscado en la ventana de datos del disco: esa edición (y las demás para poder cambiarla).
      _consultaMB = widget.datos?.consultaMB ?? ConsultaMB([yaMB]);
      _elegirDiscoMB(yaMB);
    } else if (_cdAudio && widget.estado.ajustes.musicBrainz) {
      _buscarMB();
    }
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
      title: Text(
        widget.actualizar != null
            ? tr('Actualizar «{nombre}»', {'nombre': widget.actualizar!.nombre})
            : tr('Añadir unidad o carpeta'),
      ),
      // En dos columnas (lo que se va a leer | nombre, catálogo y grupo) para que se vea entera sin
      // desplazamiento; con una ventana estrecha, en una sola columna que se puede desplazar.
      content: Builder(
        builder: (context) {
          final ancho = MediaQuery.sizeOf(context).width;
          final dos = ancho >= 1000;
          final izquierda = <Widget>[
            TablaDatos([
              (tr('Ruta'), rutaLegible(widget.ruta)),
              if (plan.etiqueta.isNotEmpty) (tr('Etiqueta del volumen'), plan.etiqueta),
              if (plan.serie.isNotEmpty) (tr('Número de serie'), plan.serie),
              if (plan.sistemaArchivos.isNotEmpty) (tr('Sistema de archivos'), plan.sistemaArchivos),
              if (_solo.isNotEmpty)
                (
                  _solo.length == 1 ? tr('Solo la carpeta') : tr('Solo las carpetas'),
                  _solo.join(_porSeparado ? ', ' : '\n'),
                ),
              if (!_porSeparado) (tr('Elementos encontrados'), _examinando ? tr('Examinando…') : miles(plan.elementos)),
              if (plan.errores > 0) (tr('No se pudieron leer'), cuenta(plan.errores, 'elemento', 'elementos')),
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
                    RadioListTile(
                      dense: true,
                      value: false,
                      title: Text(tr('Toda la unidad')),
                      subtitle: Text(tr('Todas sus carpetas y archivos')),
                    ),
                    RadioListTile(
                      dense: true,
                      value: true,
                      title: Text(tr('Solo algunas carpetas o archivos…')),
                      subtitle: Text(
                        tr(
                          'Los eliges con casillas: cada carpeta entra con todo su contenido; también archivos o pistas sueltas',
                        ),
                      ),
                      secondary: _solo.isEmpty
                          ? null
                          : TextButton(onPressed: _examinando ? null : _elegirCarpetas, child: Text(tr('Cambiar…'))),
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
                          ? tr('Se lee toda la unidad.')
                          : tr('Se leen {x} elegidos.', {
                              'x': cuenta(_solo.length, 'carpeta o archivo', 'carpetas o archivos'),
                            }),
                    ),
                  ),
                  TextButton.icon(
                    icon: const Icono(Icons.checklist, size: 18),
                    onPressed: _examinando ? null : _elegirCarpetas,
                    label: Text(tr('Elegir qué se lee…')),
                  ),
                  if (_solo.isNotEmpty)
                    TextButton(
                      onPressed: _examinando ? null : () => _cambiarSeleccion(const [], false),
                      child: Text(tr('Toda la unidad')),
                    ),
                ],
              ),
            ],
            if (_porSeparado) ...[
              const SizedBox(height: 12),
              Text(
                tr(
                  'Se añadirán {x}, una por carpeta, cada una con el '
                  'nombre de su carpeta y todo su contenido.',
                  {'x': cuenta(_solo.length, 'unidad', 'unidades')},
                ),
              ),
            ],
            if (plan.mismoVolumen.isNotEmpty && destino == null && !_dest.esOtro && !_porSeparado) ...[
              const SizedBox(height: 12),
              Text(
                tr(
                  'Del mismo volumen ya hay en el catálogo: '
                  '{x}. '
                  'Se añadirá como entrada aparte, sin tocar las demás.',
                  {
                    'x': plan.mismoVolumen
                        .map((u) => '${comillas(u.nombre)} (${u.ruta.isEmpty ? tr('unidad completa') : u.ruta})')
                        .join(', '),
                  },
                ),
              ),
            ],
            if (destino != null && !_dest.esOtro) ...[
              const SizedBox(height: 16),
              if (widget.actualizar == null)
                Text(
                  tr('Esta ruta ya está catalogada como «{nombre}».', {'nombre': destino.nombre}),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              if (cambios != null) ...[
                const SizedBox(height: 8),
                TablaDatos([
                  (tr('Nuevos'), miles(cambios.nuevos)),
                  (tr('Quitados'), miles(cambios.quitados)),
                  (tr('Modificados'), miles(cambios.modificados)),
                  (tr('Sin cambios'), miles(cambios.iguales)),
                ]),
              ],
              if (avisoAmbito || (cambios?.aviso.isNotEmpty ?? false)) ...[
                const SizedBox(height: 8),
                _Aviso(
                  cambios?.aviso.isNotEmpty ?? false
                      ? cambios!.aviso
                      : tr(
                          'La ruta no es la misma que se catalogó. Si actualizas, el contenido de «{nombre}» '
                          'se sustituirá por el de esta ruta.',
                          {'nombre': destino.nombre},
                        ),
                ),
              ],
              if (widget.actualizar == null) ...[
                const SizedBox(height: 8),
                RadioGroup<bool>(
                  groupValue: _actualizar,
                  onChanged: (v) => setState(() => _actualizar = v ?? true),
                  child: Column(
                    children: [
                      RadioListTile(value: true, title: Text(tr('Actualizar la unidad existente'))),
                      RadioListTile(value: false, title: Text(tr('Añadir como unidad nueva'))),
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
                  // Con el dedo no: el teclado salía solo y tapaba media ventana (P605, APK 14).
                  autofocus: !esTactil(context),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: tr('Nombre en el catálogo'),
                    helperText: plan.etiqueta.isEmpty || plan.etiqueta == '/'
                        ? tr('El disco no tiene etiqueta: escribe aquí el nombre con el que quieres verlo.')
                        : null,
                    errorText: _nombre.text.trim().isEmpty ? tr('Escribe un nombre') : null,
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
              decoration: InputDecoration(
                labelText: tr('Archivos de audio y vídeo'),
                helperText: tr('Solo se lee el principio de cada archivo; las carátulas, nunca.'),
                helperMaxLines: 3,
              ),
              // En el menú, cada opción con margen arriba y abajo: en el móvil van en dos líneas y quedaban pegadas
              // a la siguiente (A55, APK 16). En el campo, en una línea.
              selectedItemBuilder: (_) => [
                for (final t in nivelesMultimedia) Text(t, maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
              items: [
                for (final (i, t) in nivelesMultimedia.indexed)
                  DropdownMenuItem(
                    value: i,
                    child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(t)),
                  ),
              ],
              onChanged: (v) => setState(() {
                widget.estado.ajustes
                  ..nivelMultimedia = v ?? 2
                  ..guardar();
              }),
            ),
            if (!_cdAudio)
              AyudaRaton(
                mensaje: tr(
                  'Windows y macOS guardan en el primer nivel de cada unidad carpetas internas suyas: '
                  'System Volume Information, la papelera (\$RECYCLE.BIN), .Trashes… No sirven para buscar '
                  'nada y por eso no se leen. Márcala solo si quieres que salgan en el catálogo.',
                ),
                child: CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: widget.estado.ajustes.incluirSistema,
                  title: Text(tr('Incluir las carpetas del sistema (System Volume Information, papelera…)')),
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
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancelar'))),
        ListenableBuilder(
          listenable: _dest,
          builder: (context, _) {
            final actualizar = _actualizar && !_dest.esOtro;
            return FilledButton.icon(
              icon: Icono(actualizar ? Icons.sync : Icons.add),
              label: Text(actualizar ? tr('Actualizar') : tr('Añadir')),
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
                          discoMB: _conMB ? _discoMB : null,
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
  final conectada = estado.conectadas.lista.where((u) => u.raiz == raiz).firstOrNull;
  // En Android, los pendrives y tarjetas solo los puede expulsar el sistema; los lectores USB, TotalTeca.
  if (Platform.isAndroid && !LectoresUsb.esRaizLector(raiz)) return expulsarEnAndroid(context);
  final quitar = !(conectada?.esLector ?? false);
  final letra = conectada?.letra ?? '';
  final error = await estado.conectadas.enPausa(() => Catalogo.expulsar(raiz));
  // Disco o pendrive USB que lee TotalTeca (Android no lo monta): se suelta para poder quitarlo.
  if (error == null && quitar && LectoresUsb.esRaizLector(raiz)) await LectoresUsb.soltar(raiz);
  await estado.conectadas.refrescar();
  if (!context.mounted) return;
  if (error != null) {
    await mostrarError(context, error);
    return;
  }
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          quitar && LectoresUsb.esRaizLector(raiz)
              ? tr('Ya puedes quitar «{nombre}» con seguridad.', {'nombre': conectada?.volumen?.etiqueta ?? ''})
              : quitar
              ? tr('Ya puedes quitar {raiz} con seguridad.', {'raiz': raiz})
              : letra.isEmpty
              ? tr('Lector de CD/DVD abierto.')
              : tr('Lector {raiz} abierto.', {'raiz': letra}),
        ),
      ),
    );
}

/// Opciones de «Archivos de audio y vídeo» al añadir (0 nada, 1 duración y calidad, 2 también etiquetas).
List<String> get nivelesMultimedia => [
  tr('No leer nada (lo más rápido)'),
  tr('Solo duración y calidad (códecs, resolución, bitrate…)'),
  tr('Duración, calidad y etiquetas (título, artista, álbum…)'),
];
