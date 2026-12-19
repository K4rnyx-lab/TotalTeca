// TotalTeca 2026 – «Reparar nombres mal leídos» (aceptado por el usuario el 18/12/2026): nombres guardados en
// UTF-8 que CD Bank leyó como Windows-1252 («SÃ©nÃ©gal», «â€“»). Se arreglan sin tener el disco: primero se ven
// todos (cómo están y cómo quedarán), se eligen y, tras confirmar, se reparan de una vez (Ctrl+Z lo deshace).
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:totalteca/pantallas/dialogo_movible.dart';

import '../estado.dart';
import '../nucleo/catalogo.dart';
import '../util/ayuda_raton.dart';
import '../util/formato.dart';
import '../util/tabla_informe.dart';
import 'acciones.dart';
import 'emoji.dart';
import 'exportar_disco.dart' show BotonExportarTabla;
import 'tabla.dart';
import '../idioma/idioma.dart';

/// Busca los nombres mal leídos del catálogo activo, los enseña y repara los que se elijan.
Future<void> repararNombresMalLeidos(BuildContext context, EstadoApp e) async {
  final c = e.catalogo;
  if (c == null) return;
  final List<ReparacionNombre> lista;
  try {
    lista = await e.enTarea(tr('Buscando nombres mal leídos…'), c.reparacionesNombres);
  } catch (err) {
    if (context.mounted) await mostrarError(context, err);
    return;
  }
  if (!context.mounted) return;
  if (lista.isEmpty) {
    await mostrarDialogo<void>(
      context: context,
      builder: (d) => AlertDialog(
        scrollable: true,
        icon: const Icono(Icons.check_circle_outline),
        title: Text(tr('No hay nombres mal leídos')),
        content: Text(tr('Todos los nombres del catálogo se ven bien: no hay nada que reparar.')),
        actions: [FilledButton(onPressed: () => Navigator.pop(d), child: Text(tr('Aceptar')))],
      ),
    );
    return;
  }
  final elegidos = await mostrarDialogo<List<ReparacionNombre>>(
    context: context,
    builder: (d) => DialogoRepararNombres(estado: e, lista: lista),
  );
  if (elegidos == null || elegidos.isEmpty || !context.mounted) return;
  final ok = await confirmar(
    context,
    tr('¿Reparar {x}?', {'x': cuenta(elegidos.length, 'nombre', 'nombres')}),
    tr(
      'Se cambian en el catálogo tal como se ve en la columna «Quedará». Los discos no se tocan.\n\n'
      'Si algo no te gusta, Deshacer (Ctrl+Z) lo deja todo como estaba. El catálogo no cambia de verdad '
      'hasta que lo guardes.',
    ),
    si: tr('Reparar'),
  );
  if (!ok || !context.mounted) return;
  int n = 0;
  try {
    n = await e.enTarea(
      tr('Reparando nombres…'),
      () => c.repararNombres(elegidos.length == lista.length ? null : elegidos),
    );
  } catch (err) {
    if (context.mounted) await mostrarError(context, err);
    return;
  } finally {
    e.recargar(conservarCarpeta: true);
  }
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(tr('{x}. Ctrl+Z lo deshace.', {'x': cuenta(n, 'nombre reparado', 'nombres reparados')})),
        duration: const Duration(seconds: 6),
        persist: false, // con botón se quedaría fijo hasta pulsarlo (n266)
        action: SnackBarAction(label: tr('Deshacer'), onPressed: () => deshacerCambio(context, e)),
      ),
    );
}

/// La vista previa: cada nombre como está y como quedará, con casillas para elegir cuáles se reparan.
class DialogoRepararNombres extends StatefulWidget {
  const DialogoRepararNombres({super.key, required this.estado, required this.lista});
  final EstadoApp estado;
  final List<ReparacionNombre> lista;

  @override
  State<DialogoRepararNombres> createState() => _DialogoRepararNombresState();
}

class _DialogoRepararNombresState extends State<DialogoRepararNombres> {
  String _filtro = '';

  /// Los elegidos (por posición en la lista); al abrir, todos.
  late final Set<ReparacionNombre> _elegidos = {...widget.lista};

  List<ReparacionNombre> get _filas {
    final f = _filtro.trim().toLowerCase();
    if (f.isEmpty) return widget.lista;
    return [
      for (final r in widget.lista)
        if ('${r.donde} ${r.que} ${r.antes} ${r.despues}'.toLowerCase().contains(f)) r,
    ];
  }

  int get _supuestos => widget.lista.where((r) => r.supuesto).length;

  TablaInforme _tabla(({String ruta, int ancho, int alto})? _) {
    final hoy = DateTime.now();
    final t = TablaInforme(
      titulo: tr('Nombres mal leídos: {x}', {'x': widget.estado.catalogo?.nombre ?? ''}),
      subtitulo: tr('Generado el {fecha} por TotalTeca 2026', {'fecha': fechaDia(hoy)}),
      encabezados: [tr('Dónde'), tr('Qué es'), tr('Ahora'), tr('Quedará'), tr('Seguro')],
    );
    for (final r in _filas) {
      t.fila([r.donde, r.que, r.antes, r.despues, r.supuesto ? tr('Probable') : tr('Sí')]);
    }
    return t;
  }

  void _marcar(Iterable<ReparacionNombre> rs, bool si) => setState(() {
    for (final r in rs) {
      si ? _elegidos.add(r) : _elegidos.remove(r);
    }
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final tam = MediaQuery.sizeOf(context);
    final filas = _filas;
    final alto = math.min(900.0, tam.height - 48);
    final todasMarcadas = filas.isNotEmpty && filas.every(_elegidos.contains);
    return Dialog(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: math.min(1200, tam.width - 48), minHeight: alto, maxHeight: alto),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('Reparar nombres mal leídos'), style: t.titleLarge),
              const SizedBox(height: 6),
              Text(
                tr(
                  'Estos {x} con las letras '
                  'cambiadas (por ejemplo «SÃ©nÃ©gal» en vez de «Sénégal»), casi siempre al importarlos de CD Bank. '
                  'Se arreglan sin tener el disco conectado. Quita la marca de los que no quieras cambiar.'
                  '{x2}',
                  {
                    'x': cuenta(widget.lista.length, 'nombre se leyó', 'nombres se leyeron'),
                    'x2': _supuestos > 0
                        ? tr(
                            ' En {x} se perdió alguna letra al '
                            'importarlo y se pone la más probable («Probable» en la columna «Seguro»): revísalos.',
                            {'x': cuenta(_supuestos, 'nombre', 'nombres')},
                          )
                        : '',
                  },
                ),
                style: t.bodyMedium,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  SizedBox(
                    width: 280,
                    child: TextField(
                      key: const ValueKey('filtro-reparar'),
                      decoration: InputDecoration(
                        isDense: true,
                        prefixIcon: Icono(Icons.search, size: 20),
                        hintText: tr('Filtrar'),
                      ),
                      onChanged: (x) => setState(() => _filtro = x),
                    ),
                  ),
                  const SizedBox(width: 12),
                  TextButton(
                    onPressed: filas.isEmpty ? null : () => _marcar(filas, !todasMarcadas),
                    child: Text(todasMarcadas ? tr('Quitar todas las marcas') : tr('Marcar todos')),
                  ),
                  if (_supuestos > 0)
                    TextButton(
                      onPressed: () => _marcar(widget.lista.where((r) => r.supuesto), false),
                      child: Text(tr('Quitar los «Probable»')),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Tabla<ReparacionNombre>(
                  estado: widget.estado,
                  prefijo: 'reparar',
                  filas: filas,
                  vacia: tr('Nada con este filtro.'),
                  alPulsar: (r) => _marcar([r], !_elegidos.contains(r)),
                  ayuda: (r) => tr('{que}: {donde}\nAhora: {antes}\nQuedará: {despues}', {
                    'que': r.que,
                    'donde': r.donde,
                    'antes': r.antes,
                    'despues': r.despues,
                  }),
                  columnas: [
                    ColumnaTabla(
                      'marca',
                      '',
                      ancho: 40,
                      texto: (r) => _elegidos.contains(r) ? '✓' : '',
                      celda: (context, r) => Checkbox(
                        value: _elegidos.contains(r),
                        visualDensity: VisualDensity.compact,
                        onChanged: (v) => _marcar([r], v ?? false),
                      ),
                    ),
                    ColumnaTabla('donde', tr('Dónde'), ancho: 300, texto: (r) => r.donde),
                    ColumnaTabla('que', tr('Qué es'), ancho: 140, texto: (r) => r.que),
                    ColumnaTabla('antes', tr('Ahora'), ancho: 260, texto: (r) => r.antes),
                    ColumnaTabla('despues', tr('Quedará'), ancho: 260, texto: (r) => r.despues),
                    ColumnaTabla(
                      'seguro',
                      tr('Seguro'),
                      ancho: 90,
                      texto: (r) => r.supuesto ? tr('Probable') : tr('Sí'),
                      celda: (context, r) => Text(
                        r.supuesto ? tr('Probable') : tr('Sí'),
                        style: TextStyle(color: r.supuesto ? cs.error : null),
                      ),
                    ),
                  ],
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
                      nombreArchivo: tr('Nombres mal leídos - {x}', {'x': widget.estado.catalogo?.nombre ?? ''}),
                      tabla: _tabla,
                    ),
                  ),
                  TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancelar'))),
                  FilledButton.icon(
                    key: const ValueKey('reparar-elegidos'),
                    icon: const Icono(Icons.auto_fix_high),
                    onPressed: _elegidos.isEmpty
                        ? null
                        : () => Navigator.pop(context, [
                            for (final r in widget.lista)
                              if (_elegidos.contains(r)) r,
                          ]),
                    label: Text(tr('Reparar {x}…', {'x': cuenta(_elegidos.length, 'nombre', 'nombres')})),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
