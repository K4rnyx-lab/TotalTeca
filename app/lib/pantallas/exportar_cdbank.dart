// «Exportar a CD Bank…» (en Inicio): se eligen uno o varios catálogos y cada uno se exporta a su propio
// archivo de CD Bank, «Nombre (CDBANK).cba», porque CD Bank trabaja con un solo catálogo a la vez
// (decidido por el usuario el 17/12/2026). Los catálogos no cambian.
import 'dart:io';
import 'dart:math' as math;

import 'package:file_selector/file_selector.dart';
import '../util/elegir_archivo.dart';
import 'package:totalteca/pantallas/dialogo_movible.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../estado.dart';
import '../nucleo/catalogo.dart';
import '../nucleo/ffi.dart' show ErrorNucleo;
import '../nucleo/modelos.dart';
import '../util/formato.dart';
import '../util/papelera.dart';
import '../util/ayuda_raton.dart';
import '../util/tabla_informe.dart';
import 'acciones.dart';
import 'emoji.dart';
import 'exportar_disco.dart' show BotonExportarTabla;
import 'tabla.dart';
import '../idioma/idioma.dart';

/// Nombre del archivo de CD Bank para el catálogo [ruta]: «Nombre (CDBANK).cba».
String nombreCdBank(String ruta) => '${p.basenameWithoutExtension(ruta)} (CDBANK).cba';

/// Un catálogo que se puede exportar: abierto ([sesion]) o solo en disco.
class _Origen {
  _Origen(this.ruta, {this.sesion});
  final String ruta;
  final SesionCatalogo? sesion;
  bool marcado = false;
  String get nombre => p.basenameWithoutExtension(ruta);
}

/// Primer nombre libre junto a [ruta]: «Nombre (CDBANK) (2).cba», «… (3).cba»…
String nombreLibre(String ruta) {
  final carpeta = p.dirname(ruta), base = p.basenameWithoutExtension(ruta), ext = p.extension(ruta);
  for (var i = 2; ; i++) {
    final r = p.join(carpeta, '$base ($i)$ext');
    if (!File(r).existsSync()) return r;
  }
}

/// «Guardar como» de Windows para otro nombre del .cba, con uno libre propuesto. null = cancelado. Si se elige
/// uno que ya existe, Windows pregunta si se reemplaza.
Future<String?> elegirOtroNombreCba(String ruta) async {
  final r = await dondeGuardar(
    initialDirectory: p.dirname(ruta),
    suggestedName: p.basename(nombreLibre(ruta)),
    acceptedTypeGroups: [
      XTypeGroup(label: tr('Catálogos de CD Bank (*.cba)'), extensions: ['cba']),
      tipoTodos,
    ],
    confirmButtonText: tr('Exportar'),
  );
  if (r == null) return null;
  return p.extension(r.path).toLowerCase() == '.cba' ? r.path : '${r.path}.cba';
}

Future<void> exportarACdBank(BuildContext context, EstadoApp estado) async {
  final origenes = <_Origen>[
    for (final s in estado.sesiones)
      if (s.catalogo != null && !s.rapida && !s.ejemplo && s.catalogo!.ruta.isNotEmpty)
        _Origen(s.catalogo!.ruta, sesion: s),
  ];
  for (final r in estado.ajustes.recientes) {
    if (origenes.any((o) => p.equals(o.ruta, r)) || !File(r).existsSync()) continue;
    origenes.add(_Origen(r));
  }
  // El catálogo activo, marcado de entrada.
  final activo = estado.catalogo?.ruta;
  for (final o in origenes) {
    if (activo != null && p.equals(o.ruta, activo)) o.marcado = true;
  }
  final eleccion = await mostrarDialogo<_Eleccion>(
    context: context,
    builder: (d) => _DialogoElegir(origenes: origenes),
  );
  if (eleccion == null || !context.mounted) return;
  final elegidos = origenes.where((o) => o.marcado).toList();
  if (elegidos.isEmpty) return;

  final destinos = {for (final o in elegidos) o: p.join(eleccion.carpeta ?? p.dirname(o.ruta), nombreCdBank(o.ruta))};
  String destinoDe(_Origen o) => destinos[o]!;
  // Android: el sitio de cada .cba se elige con el selector del sistema (memoria, microSD o nube).
  if (Platform.isAndroid) {
    for (final o in elegidos) {
      final r = await dondeGuardar(
        suggestedName: nombreCdBank(o.ruta),
        acceptedTypeGroups: [
          XTypeGroup(label: tr('Catálogos de CD Bank (*.cba)'), extensions: ['cba']),
        ],
      );
      if (r == null || !context.mounted) return;
      destinos[o] = r.path;
    }
  }
  // Reemplazar un archivo que ya existe es quitar algo: se pregunta siempre. También se puede guardar con otro
  // nombre (pedido por el usuario en la n265).
  final yaEstan = [
    for (final o in elegidos)
      if (File(destinoDe(o)).existsSync()) o,
  ];
  if (yaEstan.isNotEmpty && !Platform.isAndroid) {
    final uno = yaEstan.length == 1;
    final r = await mostrarDialogo<String>(
      context: context,
      builder: (d) => AlertDialog(
        scrollable: true,
        title: Text(uno ? tr('Ese archivo ya existe') : tr('Esos archivos ya existen')),
        content: Text(
          tr(
            '{x}\n\n'
            'Puedes reemplazar{x2} por la exportación nueva ({x3} '
            'a la papelera) o guardar{x2} con otro nombre.',
            {
              'x': yaEstan.map((o) => '• ${p.basename(destinoDe(o))}').join('\n'),
              'x2': uno ? (enIngles ? ' it' : 'lo') : (enIngles ? ' them' : 'los'),
              'x3': uno ? tr('el anterior va') : tr('los anteriores van'),
            },
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('Cancelar'))),
          OutlinedButton(
            key: const ValueKey('otro-nombre'),
            onPressed: () => Navigator.pop(d, 'otro'),
            child: Text(tr('Otro nombre…')),
          ),
          FilledButton(onPressed: () => Navigator.pop(d, 'reemplazar'), child: Text(tr('Reemplazar'))),
        ],
      ),
    );
    if (r == null || !context.mounted) return;
    if (r == 'otro') {
      for (final o in yaEstan) {
        final nuevo = await elegirOtroNombreCba(destinoDe(o));
        if (nuevo == null || !context.mounted) return;
        destinos[o] = nuevo;
      }
    }
  }

  final hechos = <(String, ResultadoExportacionCdBank)>[];
  final fallos = <(String, String)>[];
  var cancelado = false;
  for (final o in elegidos) {
    if (cancelado || !context.mounted) break;
    final destino = destinoDe(o);
    Catalogo? propio;
    try {
      final Catalogo c;
      if (o.sesion?.catalogo != null) {
        c = o.sesion!.catalogo!;
      } else {
        final abierto = await estado.enTarea(
          tr('Abriendo {nombre}…', {'nombre': o.nombre}),
          () => Catalogo.consulta(o.ruta, progreso: estado.avance),
        );
        propio = abierto;
        c = abierto;
      }
      // Se exporta a un archivo aparte y, al terminar bien, ocupa el sitio del anterior.
      final tmp = '$destino.exportando';
      final r = await estado.enTarea(
        tr('Exportando {nombre} a CD Bank…', {'nombre': o.nombre}),
        () => c.exportarCdBank(tmp),
        lectura: true,
        cuenta: (/*tr*/ 'unidad exportada', /*tr*/ 'unidades exportadas'),
      );
      if (File(destino).existsSync()) await enviarAPapelera(destino);
      File(tmp).renameSync(destino);
      await devolverAlOriginal(destino);
      hechos.add((destino, r));
    } catch (e) {
      final msg = e is ErrorNucleo ? e.mensaje : '$e';
      if (msg == 'Exportación cancelada.') {
        cancelado = true;
      } else {
        fallos.add((o.nombre, msg));
      }
      try {
        final tmp = File('$destino.exportando');
        if (tmp.existsSync()) tmp.deleteSync();
      } catch (_) {}
    } finally {
      if (propio != null) {
        final temporales = [propio.rutaTrabajo];
        propio.cerrar();
        for (final f in temporales) {
          try {
            if (File(f).existsSync()) File(f).deleteSync();
          } catch (_) {}
        }
      }
    }
  }
  if (!context.mounted) return;
  await mostrarDialogo<void>(
    context: context,
    builder: (d) => _DialogoResultado(estado: estado, hechos: hechos, fallos: fallos, cancelado: cancelado),
  );
}

class _Eleccion {
  const _Eleccion(this.carpeta);

  /// null = cada archivo junto a su catálogo.
  final String? carpeta;
}

class _DialogoElegir extends StatefulWidget {
  const _DialogoElegir({required this.origenes});
  final List<_Origen> origenes;

  @override
  State<_DialogoElegir> createState() => _DialogoElegirState();
}

class _DialogoElegirState extends State<_DialogoElegir> {
  String? _carpeta;

  Future<void> _otro() async {
    final fs = await abrirVariosArchivos(
      acceptedTypeGroups: [tipoComprimido, tipoTodos],
      confirmButtonText: tr('Elegir'),
    );
    if (!mounted) return;
    setState(() {
      for (final f in fs) {
        final ya = widget.origenes.where((o) => p.equals(o.ruta, f.path)).firstOrNull;
        if (ya != null) {
          ya.marcado = true;
        } else {
          widget.origenes.add(_Origen(f.path)..marcado = true);
        }
      }
    });
  }

  Future<void> _elegirCarpeta() async {
    final d = await getDirectoryPath(confirmButtonText: tr('Elegir'));
    if (d != null && mounted) setState(() => _carpeta = d);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final n = widget.origenes.where((o) => o.marcado).length;
    final alto = MediaQuery.sizeOf(context).height;
    return AlertDialog(
      icon: const Icono(Icons.upload_outlined),
      title: Text(tr('Exportar a CD Bank')),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr(
                  'Marca los catálogos que quieres pasar a CD Bank. Cada uno se guarda en su propio archivo, '
                  '«Nombre (CDBANK).cba», porque CD Bank trabaja con un catálogo a la vez. '
                  'Tus catálogos de TotalTeca no cambian.',
                ),
              ),
              const SizedBox(height: 12),
              Container(
                constraints: BoxConstraints(maxHeight: (alto * 0.35).clamp(120, 360)),
                decoration: BoxDecoration(
                  border: Border.all(color: cs.outlineVariant),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: widget.origenes.isEmpty
                    ? Padding(
                        padding: EdgeInsets.all(12),
                        child: Text(tr('No hay catálogos abiertos ni recientes: usa «Elegir otro catálogo…».')),
                      )
                    : Scrollbar(
                        child: ListView(
                          shrinkWrap: true,
                          children: [
                            for (final o in widget.origenes)
                              CheckboxListTile(
                                dense: true,
                                controlAffinity: ListTileControlAffinity.leading,
                                value: o.marcado,
                                onChanged: (v) => setState(() => o.marcado = v ?? false),
                                title: Text(o.nombre),
                                subtitle: Text(
                                  [
                                    if (o.sesion != null)
                                      (o.sesion!.catalogo!.cambiosSinGuardar
                                          ? tr('Abierto, con cambios sin guardar: se exporta tal como lo ves')
                                          : tr('Abierto')),
                                    lugarVisible(o.ruta),
                                  ].join(' · '),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                        ),
                      ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _otro,
                  icon: const Icono(Icons.add),
                  label: Text(tr('Elegir otro catálogo…')),
                ),
              ),
              // Android: el sitio de cada uno se elige después, con el selector del sistema.
              if (!Platform.isAndroid) ...[
                const SizedBox(height: 8),
                Text(tr('Dónde guardarlos'), style: t.titleSmall),
                RadioGroup<bool>(
                  groupValue: _carpeta == null,
                  onChanged: (v) {
                    if (v == true) setState(() => _carpeta = null);
                    if (v == false) _elegirCarpeta();
                  },
                  child: Column(
                    children: [
                      RadioListTile<bool>(dense: true, value: true, title: Text(tr('Cada uno junto a su catálogo'))),
                      RadioListTile<bool>(
                        dense: true,
                        value: false,
                        title: Text(_carpeta == null ? tr('En otra carpeta…') : tr('En {x}', {'x': _carpeta})),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: cs.tertiaryContainer.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  tr(
                    'Para verlo en CD Bank: File → Archives → Open from archive. CD Bank sustituye entonces lo que '
                    'tenga cargado, así que guarda antes lo tuyo con File → Archives → Guardar a archivo.\n'
                    'CD Bank no tiene etiquetas, valoraciones, datos de audio y vídeo ni comentarios de carpetas y '
                    'archivos: al terminar se dice qué no ha pasado.',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancelar'))),
        FilledButton(
          onPressed: n == 0 ? null : () => Navigator.pop(context, _Eleccion(_carpeta)),
          child: Text(n <= 1 ? tr('Exportar') : tr('Exportar ({n})', {'n': n})),
        ),
      ],
    );
  }
}

class _DialogoResultado extends StatelessWidget {
  const _DialogoResultado({required this.estado, required this.hechos, required this.fallos, required this.cancelado});
  final EstadoApp estado;
  final List<(String, ResultadoExportacionCdBank)> hechos;
  final List<(String, String)> fallos;
  final bool cancelado;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final bien = fallos.isEmpty && !cancelado;
    return AlertDialog(
      scrollable: true,
      icon: Icono(
        bien ? Icons.check_circle_outline : Icons.warning_amber_rounded,
        color: bien ? Colors.green : Colors.orange,
      ),
      title: Text(
        hechos.isEmpty
            ? tr('No se ha exportado nada')
            : (hechos.length == 1
                  ? tr('Catálogo exportado a CD Bank')
                  : tr('{length} catálogos exportados a CD Bank', {'length': hechos.length})),
      ),
      content: SizedBox(
        width: 560,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (ruta, r) in hechos) ...[
              Text(p.basename(ruta), style: t.titleSmall),
              const SizedBox(height: 4),
              TablaDatos([
                (tr('Guardado en'), lugarVisible(ruta)),
                (tr('Grupos'), miles(r.grupos)),
                (tr('Unidades'), miles(r.unidades)),
                (tr('Carpetas'), miles(r.carpetas)),
                (tr('Archivos'), miles(r.archivos)),
                if (r.alias > 0) (tr('Nombres alternativos'), miles(r.alias)),
                if (r.ubicaciones > 0) (tr('Ubicaciones'), miles(r.ubicaciones)),
                if (r.personas > 0) (tr('Personas'), miles(r.personas)),
                if (r.prestamos > 0) (tr('Préstamos'), miles(r.prestamos)),
                if (r.ejemplares > 0) (tr('Ejemplares'), miles(r.ejemplares)),
              ]),
              if (r.perdidos.values.any((v) => v > 0)) ...[
                const SizedBox(height: 4),
                Text(tr('No pasa a CD Bank (no lo tiene):'), style: t.bodyMedium),
                TablaDatos([
                  for (final e in r.perdidos.entries)
                    if (e.value > 0) (tr(e.key), miles(e.value)),
                ]),
                if (r.cambios.isNotEmpty)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      key: ValueKey('ver-cambios-${p.basename(ruta)}'),
                      onPressed: () => verCambiosCdBank(context, estado, p.basename(ruta), r),
                      icon: const Icono(Icons.list_alt_outlined),
                      label: Text(
                        tr('Ver cuáles… ({textosCambiados} nombres o textos cambian)', {
                          'textosCambiados': miles(r.textosCambiados),
                        }),
                      ),
                    ),
                  ),
              ],
              if (hayCarpetas)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => mostrarEnCarpeta(ruta),
                    icon: const Icono(Icons.folder_open_outlined),
                    label: Text(tr('Mostrar en la carpeta')),
                  ),
                ),
              const Divider(),
            ],
            if (cancelado) Text(tr('Exportación cancelada: los catálogos que faltaban no se han exportado.')),
            for (final (nombre, msg) in fallos)
              Text(tr('«{nombre}» no se pudo exportar: {msg}', {'nombre': nombre, 'msg': msg})),
          ],
        ),
      ),
      actions: [FilledButton(onPressed: () => Navigator.pop(context), child: Text(tr('Aceptar')))],
    );
  }
}

/// Los nombres y textos que cambian al pasar a CD Bank (letras que no tiene, que salen como «?», o recortados):
/// dónde están, cómo están en TotalTeca y cómo quedan, para poder renombrarlos si se quiere.
Future<void> verCambiosCdBank(BuildContext context, EstadoApp estado, String archivo, ResultadoExportacionCdBank r) =>
    mostrarDialogo<void>(
      context: context,
      builder: (d) => _DialogoCambios(estado: estado, archivo: archivo, r: r),
    );

class _DialogoCambios extends StatefulWidget {
  const _DialogoCambios({required this.estado, required this.archivo, required this.r});
  final EstadoApp estado;
  final String archivo;
  final ResultadoExportacionCdBank r;

  @override
  State<_DialogoCambios> createState() => _DialogoCambiosState();
}

class _DialogoCambiosState extends State<_DialogoCambios> {
  String _filtro = '';

  List<CambioCdBank> get _filas {
    final f = _filtro.trim().toLowerCase();
    if (f.isEmpty) return widget.r.cambios;
    return [
      for (final c in widget.r.cambios)
        if ('${c.donde} ${c.que} ${c.original} ${c.queda}'.toLowerCase().contains(f)) c,
    ];
  }

  TablaInforme _tabla(({String ruta, int ancho, int alto})? _) {
    final hoy = DateTime.now();
    final t = TablaInforme(
      titulo: tr('Lo que cambia al pasar a CD Bank: {archivo}', {'archivo': widget.archivo}),
      subtitulo: tr('Generado el {fecha} por TotalTeca 2026', {'fecha': fechaDia(hoy)}),
      encabezados: [tr('Dónde'), tr('Qué es'), tr('En TotalTeca'), tr('En CD Bank')],
    );
    for (final c in _filas) {
      t.fila([c.donde, c.que, c.original, c.queda]);
    }
    return t;
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final tam = MediaQuery.sizeOf(context);
    final r = widget.r;
    final filas = _filas;
    return Dialog(
      child: ConstrainedBox(
        // Alto fijo según la ventana y la lista ocupa todo lo que queda (sin hueco bajo los botones).
        constraints: BoxConstraints(
          maxWidth: math.min(1100, tam.width - 48),
          minHeight: math.min(900, tam.height - 48),
          maxHeight: math.min(900, tam.height - 48),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('Lo que cambia al pasar a CD Bank'), style: t.titleLarge),
              const SizedBox(height: 6),
              Text(
                tr(
                  'CD Bank solo tiene las letras de Europa occidental: las demás (otros alfabetos, emojis, algunos '
                  'símbolos) salen como «?». Y algunos textos tienen un largo máximo. Si quieres, cambia estos nombres '
                  'en TotalTeca y vuelve a exportar.'
                  '{x}',
                  {
                    'x': r.textosCambiados > r.cambios.length
                        ? tr(' Se ven los {length} primeros de {textosCambiados}.', {
                            'length': miles(r.cambios.length),
                            'textosCambiados': miles(r.textosCambiados),
                          })
                        : '',
                  },
                ),
                style: t.bodyMedium,
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: 280,
                child: TextField(
                  key: const ValueKey('filtro-cambios'),
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: Icono(Icons.search, size: 20),
                    hintText: tr('Filtrar'),
                  ),
                  onChanged: (x) => setState(() => _filtro = x),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: SizedBox(
                  child: Tabla<CambioCdBank>(
                    estado: widget.estado,
                    prefijo: 'cdbank',
                    filas: filas,
                    vacia: tr('Nada con este filtro.'),
                    ayuda: (c) => tr('{que}: {donde}\nEn TotalTeca: {original}\nEn CD Bank: {queda}', {
                      'que': c.que,
                      'donde': c.donde,
                      'original': c.original,
                      'queda': c.queda,
                    }),
                    columnas: [
                      ColumnaTabla('donde', tr('Dónde'), ancho: 300, texto: (c) => c.donde),
                      ColumnaTabla('que', tr('Qué es'), ancho: 140, texto: (c) => c.que),
                      ColumnaTabla('original', tr('En TotalTeca'), ancho: 280, texto: (c) => c.original),
                      ColumnaTabla('queda', tr('En CD Bank'), ancho: 280, texto: (c) => c.queda),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              OverflowBar(
                alignment: MainAxisAlignment.end,
                overflowAlignment: OverflowBarAlignment.end,
                spacing: 8,
                children: [
                  AyudaRaton(
                    mensaje: tr('Exportar la lista (Word, Excel, texto…) o copiarla toda'),
                    child: BotonExportarTabla(
                      estado: widget.estado,
                      titulo: tr('Exportar la lista'),
                      nombreArchivo:
                          '${tr('Cambios al pasar a CD Bank')} - ${p.basenameWithoutExtension(widget.archivo)}',
                      tabla: _tabla,
                    ),
                  ),
                  FilledButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cerrar'))),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
