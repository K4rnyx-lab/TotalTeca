// «Exportar a CD Bank…» (en Inicio): se eligen uno o varios catálogos y cada uno se exporta a su propio
// archivo de CD Bank, «Nombre (CDBANK).cba», porque CD Bank trabaja con un solo catálogo a la vez
// (decidido por el usuario el 17/12/2026). Los catálogos no cambian.
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../estado.dart';
import '../nucleo/catalogo.dart';
import '../nucleo/ffi.dart' show ErrorNucleo;
import '../nucleo/modelos.dart';
import '../util/formato.dart';
import '../util/papelera.dart';
import 'acciones.dart';
import 'emoji.dart';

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
  final eleccion = await showDialog<_Eleccion>(
    context: context,
    builder: (d) => _DialogoElegir(origenes: origenes),
  );
  if (eleccion == null || !context.mounted) return;
  final elegidos = origenes.where((o) => o.marcado).toList();
  if (elegidos.isEmpty) return;

  String destinoDe(_Origen o) => p.join(eleccion.carpeta ?? p.dirname(o.ruta), nombreCdBank(o.ruta));
  // Reemplazar un archivo que ya existe es quitar algo: se pregunta siempre.
  final yaEstan = [for (final o in elegidos) destinoDe(o)].where((f) => File(f).existsSync()).toList();
  if (yaEstan.isNotEmpty) {
    final si = await confirmar(
      context,
      yaEstan.length == 1 ? 'Ese archivo ya existe' : 'Esos archivos ya existen',
      '${yaEstan.map((f) => '• ${p.basename(f)}').join('\n')}\n\n'
      '${yaEstan.length == 1 ? 'Se reemplazará' : 'Se reemplazarán'} por la exportación nueva '
      '(${yaEstan.length == 1 ? 'el anterior va' : 'los anteriores van'} a la papelera). ¿Seguir?',
      si: 'Reemplazar',
    );
    if (!si || !context.mounted) return;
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
          'Abriendo ${o.nombre}…',
          () => Catalogo.consulta(o.ruta, progreso: estado.avance),
        );
        propio = abierto;
        c = abierto;
      }
      // Se exporta a un archivo aparte y, al terminar bien, ocupa el sitio del anterior.
      final tmp = '$destino.exportando';
      final r = await estado.enTarea(
        'Exportando ${o.nombre} a CD Bank…',
        () => c.exportarCdBank(tmp),
        lectura: true,
        cuenta: ('unidad exportada', 'unidades exportadas'),
      );
      if (File(destino).existsSync()) await enviarAPapelera(destino);
      File(tmp).renameSync(destino);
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
  await showDialog<void>(
    context: context,
    builder: (d) => _DialogoResultado(hechos: hechos, fallos: fallos, cancelado: cancelado),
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
    final fs = await openFiles(acceptedTypeGroups: const [tipoComprimido, tipoTodos], confirmButtonText: 'Elegir');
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
    final d = await getDirectoryPath(confirmButtonText: 'Elegir');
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
      title: const Text('Exportar a CD Bank'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Marca los catálogos que quieres pasar a CD Bank. Cada uno se guarda en su propio archivo, '
                '«Nombre (CDBANK).cba», porque CD Bank trabaja con un catálogo a la vez. '
                'Tus catálogos de TotalTeca no cambian.',
              ),
              const SizedBox(height: 12),
              Container(
                constraints: BoxConstraints(maxHeight: (alto * 0.35).clamp(120, 360)),
                decoration: BoxDecoration(
                  border: Border.all(color: cs.outlineVariant),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: widget.origenes.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: Text('No hay catálogos abiertos ni recientes: usa «Elegir otro catálogo…».'),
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
                                          ? 'Abierto, con cambios sin guardar: se exporta tal como lo ves'
                                          : 'Abierto'),
                                    o.ruta,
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
                  label: const Text('Elegir otro catálogo…'),
                ),
              ),
              const SizedBox(height: 8),
              Text('Dónde guardarlos', style: t.titleSmall),
              RadioGroup<bool>(
                groupValue: _carpeta == null,
                onChanged: (v) {
                  if (v == true) setState(() => _carpeta = null);
                  if (v == false) _elegirCarpeta();
                },
                child: Column(
                  children: [
                    const RadioListTile<bool>(dense: true, value: true, title: Text('Cada uno junto a su catálogo')),
                    RadioListTile<bool>(
                      dense: true,
                      value: false,
                      title: Text(_carpeta == null ? 'En otra carpeta…' : 'En $_carpeta'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: cs.tertiaryContainer.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'Para verlo en CD Bank: File → Archives → Open from archive. CD Bank sustituye entonces lo que '
                  'tenga cargado, así que guarda antes lo tuyo con File → Archives → Guardar a archivo.\n'
                  'CD Bank no tiene etiquetas, valoraciones, datos de audio y vídeo ni comentarios de carpetas y '
                  'archivos: al terminar se dice qué no ha pasado.',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: n == 0 ? null : () => Navigator.pop(context, _Eleccion(_carpeta)),
          child: Text(n <= 1 ? 'Exportar' : 'Exportar ($n)'),
        ),
      ],
    );
  }
}

class _DialogoResultado extends StatelessWidget {
  const _DialogoResultado({required this.hechos, required this.fallos, required this.cancelado});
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
            ? 'No se ha exportado nada'
            : (hechos.length == 1 ? 'Catálogo exportado a CD Bank' : '${hechos.length} catálogos exportados a CD Bank'),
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
                ('Guardado en', ruta),
                ('Grupos', miles(r.grupos)),
                ('Unidades', miles(r.unidades)),
                ('Carpetas', miles(r.carpetas)),
                ('Archivos', miles(r.archivos)),
                if (r.alias > 0) ('Nombres alternativos', miles(r.alias)),
                if (r.ubicaciones > 0) ('Ubicaciones', miles(r.ubicaciones)),
                if (r.personas > 0) ('Personas', miles(r.personas)),
                if (r.prestamos > 0) ('Préstamos', miles(r.prestamos)),
                if (r.ejemplares > 0) ('Ejemplares', miles(r.ejemplares)),
              ]),
              if (r.perdidos.values.any((v) => v > 0)) ...[
                const SizedBox(height: 4),
                Text('No pasa a CD Bank (no lo tiene):', style: t.bodyMedium),
                TablaDatos([
                  for (final e in r.perdidos.entries)
                    if (e.value > 0) (e.key, miles(e.value)),
                ]),
              ],
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => mostrarEnCarpeta(ruta),
                  icon: const Icono(Icons.folder_open_outlined),
                  label: const Text('Mostrar en la carpeta'),
                ),
              ),
              const Divider(),
            ],
            if (cancelado) const Text('Exportación cancelada: los catálogos que faltaban no se han exportado.'),
            for (final (nombre, msg) in fallos) Text('«$nombre» no se pudo exportar: $msg'),
          ],
        ),
      ),
      actions: [FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Aceptar'))],
    );
  }
}
