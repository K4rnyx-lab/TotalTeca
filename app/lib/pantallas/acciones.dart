// TotalTeca 2026 – órdenes de la barra de herramientas y sus cuadros de diálogo.
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../estado.dart';
import '../nucleo/catalogo.dart';
import '../nucleo/modelos.dart';
import '../util/formato.dart';

const _tiposCatalogo = [
  XTypeGroup(label: 'Catálogos de TotalTeca', extensions: ['ttc', 'ttcz']),
];
const _tipoCba = XTypeGroup(label: 'Catálogos de CD Bank', extensions: ['cba']);

Future<void> mostrarError(BuildContext context, Object e) => showDialog<void>(
  context: context,
  builder: (c) => AlertDialog(
    icon: const Icon(Icons.error_outline, color: Colors.red),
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
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(titulo),
        content: Text(texto),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(no)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(si)),
        ],
      ),
    ) ??
    false;

/// Ejecuta [f] y muestra el error si lo hay. Devuelve false si falló.
Future<bool> _intentar(BuildContext context, Future<void> Function() f) async {
  try {
    await f();
    return true;
  } catch (e) {
    if (context.mounted) await mostrarError(context, e);
    return false;
  }
}

/// Antes de cerrar el catálogo (salir, abrir otro o crear uno nuevo): si es un .ttcz
/// con cambios sin guardar, pregunta si guardarlos. Devuelve false si se cancela.
/// Un .ttc se guarda solo según se trabaja, así que nunca pregunta.
Future<bool> puedeCerrarCatalogo(BuildContext context, EstadoApp estado) async {
  final c = estado.catalogo;
  if (c == null || !c.cambiosSinGuardar) return true;
  if (estado.tarea != null) {
    await mostrarError(context, 'Espera a que termine «${estado.tarea}».');
    return false;
  }
  final r = await showDialog<String>(
    context: context,
    builder: (d) => AlertDialog(
      icon: const Icon(Icons.save_outlined),
      title: Text('¿Guardar los cambios en «${p.basename(c.ruta)}»?'),
      content: const Text('Si no los guardas, se perderán los cambios hechos desde que lo abriste o guardaste.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancelar')),
        TextButton(onPressed: () => Navigator.pop(d, 'no'), child: const Text('No guardar')),
        FilledButton(autofocus: true, onPressed: () => Navigator.pop(d, 'si'), child: const Text('Guardar')),
      ],
    ),
  );
  if (r == null || !context.mounted) return false;
  if (r == 'no') return true;
  return _intentar(context, () => estado.enTarea('Guardando ${c.nombre}…', c.guardar));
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

Future<String?> _elegirDestinoCatalogo(String nombreSugerido) async {
  final r = await getSaveLocation(
    acceptedTypeGroups: _tiposCatalogo,
    suggestedName: nombreSugerido,
    confirmButtonText: 'Crear',
  );
  if (r == null) return null;
  var ruta = r.path;
  final ext = p.extension(ruta).toLowerCase();
  if (ext != '.ttc' && ext != '.ttcz') ruta = '$ruta.ttc';
  return ruta;
}

Future<void> nuevoCatalogo(BuildContext context, EstadoApp estado) async {
  if (!await puedeCerrarCatalogo(context, estado) || !context.mounted) return;
  final ruta = await _elegirDestinoCatalogo('Mi catálogo.ttc');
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
  await _intentar(context, () => estado.abrir(ruta));
}

Future<void> abrirCatalogo(BuildContext context, EstadoApp estado, [String? ruta]) async {
  if (!await puedeCerrarCatalogo(context, estado) || !context.mounted) return;
  ruta ??= (await openFile(acceptedTypeGroups: _tiposCatalogo))?.path;
  if (ruta == null || !context.mounted) return;
  if (!File(ruta).existsSync()) {
    await mostrarError(context, 'No se encuentra «$ruta».');
    return;
  }
  final r = ruta;
  await _intentar(context, () => estado.enTarea('Abriendo ${p.basename(r)}…', () => estado.abrir(r)));
}

Future<void> guardarCatalogo(BuildContext context, EstadoApp estado) async {
  final c = estado.catalogo;
  if (c == null) return;
  if (!c.comprimido) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Los catálogos .ttc se guardan solos según trabajas. Para una copia, usa «Guardar como».'),
        ),
      );
    return;
  }
  final ok = await _intentar(context, () => estado.enTarea('Guardando ${c.nombre}…', c.guardar));
  if (ok && context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('Guardado en ${c.ruta}')));
  }
}

Future<void> guardarCatalogoComo(BuildContext context, EstadoApp estado) async {
  final c = estado.catalogo;
  if (c == null) return;
  final r = await getSaveLocation(
    acceptedTypeGroups: const [
      XTypeGroup(label: 'Comprimido (.ttcz)', extensions: ['ttcz']),
      XTypeGroup(label: 'Sin comprimir (.ttc)', extensions: ['ttc']),
    ],
    suggestedName: '${c.nombre}.ttcz',
    confirmButtonText: 'Guardar',
  );
  if (r == null || !context.mounted) return;
  var destino = r.path;
  final ext = p.extension(destino).toLowerCase();
  if (ext != '.ttc' && ext != '.ttcz') destino = '$destino.ttcz';
  if (p.equals(p.absolute(destino), p.absolute(c.rutaTrabajo))) {
    await mostrarError(context, 'Elige un archivo distinto del catálogo abierto.');
    return;
  }
  final ok = await _intentar(context, () => estado.enTarea('Guardando copia…', () => c.guardarComo(destino)));
  if (ok && context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('Copia guardada en $destino')));
  }
}

Future<void> importarCdBank(BuildContext context, EstadoApp estado) async {
  final cba = await openFile(acceptedTypeGroups: const [_tipoCba], confirmButtonText: 'Importar');
  if (cba == null || !context.mounted) return;
  if (estado.catalogo == null) {
    final ok = await confirmar(
      context,
      'Importar catálogo de CD Bank',
      'Primero elige dónde crear el catálogo de TotalTeca que recibirá los datos de «${cba.name}».',
      si: 'Elegir destino',
    );
    if (!ok || !context.mounted) return;
    final destino = await _elegirDestinoCatalogo('${p.basenameWithoutExtension(cba.path)}.ttc');
    if (destino == null || !context.mounted) return;
    if (!await _intentar(context, () => estado.abrir(destino)) || !context.mounted) return;
  }
  final c = estado.catalogo!;
  ResultadoImportacion? r;
  final ok = await _intentar(context, () async {
    r = await estado.enTarea('Importando ${cba.name}…', () => c.importarCdBank(cba.path));
  });
  estado.recargar();
  if (!ok || !context.mounted) return;
  final res = r!;
  await showDialog<void>(
    context: context,
    builder: (d) => AlertDialog(
      icon: const Icon(Icons.check_circle_outline, color: Colors.green),
      title: const Text('Catálogo de CD Bank importado'),
      content: _Tabla([
        ('Grupos', miles(res.grupos)),
        ('Unidades', miles(res.unidades)),
        ('Carpetas', miles(res.carpetas)),
        ('Archivos', miles(res.archivos)),
        ('Tamaño total', tamanoLegible(res.bytes)),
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
  final nombre = await showDialog<String>(
    context: context,
    builder: (d) => AlertDialog(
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
Future<void> anadirUnidad(BuildContext context, EstadoApp estado, [String? rutaDada]) async {
  final c = estado.catalogo;
  if (c == null) return;
  final ruta = rutaDada ?? await getDirectoryPath(confirmButtonText: 'Leer esta unidad o carpeta');
  if (ruta == null || !context.mounted) return;
  PlanLectura? plan;
  if (!await _intentar(
    context,
    () async => plan = await estado.enTarea('Examinando $ruta…', () => c.planLectura(ruta)),
  )) {
    return;
  }
  if (!context.mounted) return;
  final sel = estado.seleccion;
  final eleccion = await showDialog<_EleccionLectura>(
    context: context,
    builder: (d) =>
        _DialogoLectura(estado: estado, ruta: ruta, plan: plan!, grupoInicial: sel is NodoGrupo ? sel.id : null),
  );
  if (eleccion == null || !context.mounted) return;
  await _leer(context, estado, ruta, eleccion);
}

/// Volver a leer la unidad seleccionada desde su ruta de origen.
Future<void> actualizarUnidad(BuildContext context, EstadoApp estado) async {
  final c = estado.catalogo;
  if (c == null) return;
  final u = estado.ubicacion == null ? null : estado.unidad(estado.ubicacion!.unidad);
  if (u == null) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Selecciona primero en el árbol la unidad que quieres actualizar.')));
    return;
  }
  var ruta = Catalogo.rutaConectada(u);
  if (ruta == null) {
    final ok = await confirmar(
      context,
      'Elige dónde está la unidad',
      'No encuentro «${u.nombre}» conectada${u.serie.isEmpty ? '' : ' (número de serie ${u.serie})'}. '
          'Conéctala y elige su carpeta${u.rutaOrigen.isEmpty ? '' : ' «${u.rutaOrigen}»'}.',
      si: 'Elegir carpeta',
    );
    if (!ok || !context.mounted) return;
    final nueva = await getDirectoryPath(confirmButtonText: 'Actualizar con esta carpeta');
    if (nueva == null || !context.mounted) return;
    ruta = nueva;
  }
  final rutaFinal = ruta;
  PlanLectura? plan;
  if (!await _intentar(
    context,
    () async => plan = await estado.enTarea('Examinando $rutaFinal…', () => c.planLectura(rutaFinal)),
  )) {
    return;
  }
  if (!context.mounted) return;
  final eleccion = await showDialog<_EleccionLectura>(
    context: context,
    builder: (d) => _DialogoLectura(estado: estado, ruta: rutaFinal, plan: plan!, actualizar: u),
  );
  if (eleccion == null || !context.mounted) return;
  await _leer(context, estado, rutaFinal, eleccion);
}

Future<void> _leer(BuildContext context, EstadoApp estado, String ruta, _EleccionLectura e) async {
  final c = estado.catalogo!;
  int? nueva;
  final ok = await _intentar(context, () async {
    if (e.actualizar != null) {
      await estado.enTarea('Actualizando ${e.nombre}…', () => c.actualizarUnidad(ruta, e.actualizar!));
    } else {
      nueva = await estado.enTarea('Leyendo $ruta…', () => c.anadirUnidad(ruta, nombre: e.nombre, grupo: e.grupo));
    }
  });
  estado.recargar();
  if (!ok || !context.mounted) return;
  final id = e.actualizar ?? nueva;
  if (id != null) estado.irA(id, null);
  final u = id == null ? null : estado.unidad(id);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          u == null
              ? 'Lectura terminada.'
              : '«${u.nombre}»: ${cuenta(u.archivos, 'archivo', 'archivos')} en ${cuenta(u.carpetas, 'carpeta', 'carpetas')}.',
        ),
      ),
    );
}

class _EleccionLectura {
  _EleccionLectura({required this.nombre, this.grupo, this.actualizar});
  final String nombre;
  final int? grupo;

  /// Id de la unidad que se sustituye (null = añadir como nueva).
  final int? actualizar;
}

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

  PlanLectura get plan => widget.plan;

  /// Unidad que se sustituiría: la elegida o la que coincide con la ruta.
  int? get _destino => widget.actualizar?.id ?? (plan.unidadCoincidente > 0 ? plan.unidadCoincidente : null);

  @override
  void initState() {
    super.initState();
    final sugerido = plan.etiqueta.isNotEmpty ? plan.etiqueta : p.basename(widget.ruta);
    _nombre = TextEditingController(text: widget.actualizar?.nombre ?? sugerido);
    _grupo = widget.grupoInicial;
    _actualizar = _destino != null;
  }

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
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _Tabla([
                ('Ruta', widget.ruta),
                if (plan.etiqueta.isNotEmpty) ('Etiqueta del volumen', plan.etiqueta),
                if (plan.serie.isNotEmpty) ('Número de serie', plan.serie),
                if (plan.sistemaArchivos.isNotEmpty) ('Sistema de archivos', plan.sistemaArchivos),
                ('Elementos encontrados', miles(plan.elementos)),
                if (plan.errores > 0) ('No se pudieron leer', cuenta(plan.errores, 'elemento', 'elementos')),
              ]),
              if (plan.mismoVolumen.isNotEmpty && destino == null) ...[
                const SizedBox(height: 12),
                Text(
                  'Del mismo volumen ya hay en el catálogo: '
                  '${plan.mismoVolumen.map((u) => '«${u.nombre}» (${u.ruta.isEmpty ? 'unidad completa' : u.ruta})').join(', ')}. '
                  'Se añadirá como entrada aparte, sin tocar las demás.',
                ),
              ],
              if (destino != null) ...[
                const SizedBox(height: 16),
                if (widget.actualizar == null)
                  Text(
                    'Esta ruta ya está catalogada como «${destino.nombre}».',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                if (cambios != null) ...[
                  const SizedBox(height: 8),
                  _Tabla([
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
              if (!_actualizar) ...[
                const SizedBox(height: 16),
                TextField(
                  controller: _nombre,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Nombre en el catálogo'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int?>(
                  initialValue: _grupo,
                  decoration: const InputDecoration(labelText: 'Grupo'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Sin grupo')),
                    for (final g in widget.estado.grupos) DropdownMenuItem(value: g.id, child: Text(g.nombre)),
                  ],
                  onChanged: (v) => setState(() => _grupo = v),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton.icon(
          icon: Icon(_actualizar ? Icons.sync : Icons.add),
          label: Text(_actualizar ? 'Actualizar' : 'Añadir al catálogo'),
          onPressed: () => Navigator.pop(
            context,
            _EleccionLectura(
              nombre: _actualizar ? (destino?.nombre ?? _nombre.text) : _nombre.text.trim(),
              grupo: _grupo,
              actualizar: _actualizar ? _destino : null,
            ),
          ),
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
        Icon(Icons.warning_amber, color: Colors.amber.shade800),
        const SizedBox(width: 8),
        Expanded(child: Text(texto)),
      ],
    ),
  );
}

class _Tabla extends StatelessWidget {
  const _Tabla(this.filas);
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

Future<void> mostrarAyuda(BuildContext context) => showDialog<void>(
  context: context,
  builder: (d) => AlertDialog(
    title: const Text('TotalTeca 2026 – Ayuda'),
    content: SizedBox(
      width: 560,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(Catalogo.version(), style: const TextStyle(fontWeight: FontWeight.bold)),
            const Text('Catalogador y gestor multimedia. Creado por K4rNyX, junto con Claude (Anthropic).'),
            const SizedBox(height: 16),
            const Text('Atajos de teclado', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            const _Tabla([
              ('Ctrl+N', 'Nuevo catálogo'),
              ('Ctrl+O', 'Abrir catálogo'),
              ('Ctrl+S', 'Guardar (.ttcz)'),
              ('Ctrl+Mayús+S', 'Guardar como'),
              ('Ctrl+I', 'Importar catálogo de CD Bank'),
              ('Ctrl+D', 'Añadir unidad o carpeta'),
              ('F5', 'Actualizar la unidad seleccionada'),
              ('Ctrl+G', 'Nuevo grupo'),
              ('Ctrl+1 / Ctrl+F / Ctrl+R', 'Catálogo / Buscar / Informes'),
              ('Flechas', 'Moverse por el árbol; derecha/izquierda abren y cierran'),
              ('Intro', 'Abrir la carpeta o ir al resultado'),
              ('Botón derecho', 'Menú de lo que hay debajo: cambiar nombre, mover, eliminar, propiedades…'),
              ('F2', 'Cambiar el nombre'),
              ('Supr', 'Eliminar del catálogo (pide confirmación; el disco no se toca)'),
              ('Alt+Intro', 'Propiedades'),
              ('Ctrl+más / Ctrl+menos', 'Tamaño de letra'),
              ('F1', 'Esta ayuda'),
            ]),
            const SizedBox(height: 16),
            const Text('Búsqueda', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            const _Tabla([
              ('mario kart', 'Contiene las dos palabras'),
              ('"super mario 64"', 'Frase exacta'),
              ('larry -traduccion', 'Excluye una palabra'),
              ('zelda O metroid', 'Cualquiera de las dos (también OR)'),
              ('mari*', 'Palabras que empiezan así'),
              ('cancion', 'Encuentra también «canción» (sin tildes)'),
            ]),
          ],
        ),
      ),
    ),
    actions: [FilledButton(onPressed: () => Navigator.pop(d), child: const Text('Cerrar'))],
  ),
);
