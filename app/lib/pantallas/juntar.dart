// TotalTeca 2026 – «Juntar» dos unidades: el contenido de una pasa a otra (las carpetas con el
// mismo nombre se juntan y, de un archivo repetido, se queda el más reciente).

import 'package:material_ui/material_ui.dart';

import '../estado.dart';
import '../nucleo/catalogo.dart';
import '../nucleo/modelos.dart';
import '../util/formato.dart';
import 'acciones.dart';
import 'emoji.dart';

/// Texto con lo que ha pasado al juntar.
String resumenJuntar(({int anadidos, int sustituidos, int iguales}) r) {
  final partes = [
    cuenta(r.anadidos, 'archivo añadido', 'archivos añadidos'),
    if (r.sustituidos > 0) '${cuenta(r.sustituidos, 'sustituido', 'sustituidos')} por uno más reciente',
    if (r.iguales > 0) cuenta(r.iguales, 'que ya estaba', 'que ya estaban'),
  ];
  return partes.join(', ');
}

/// Explicación común a todas las ventanas de «Juntar».
const explicacionJuntar =
    'Las carpetas con el mismo nombre se juntan en una; si un archivo está en las dos, se queda el más '
    'reciente; lo demás se añade. Los archivos de tus discos no se tocan.';

/// Unidad de [c] llamada [nombre] (sin distinguir mayúsculas) en [grupo] (null = «Sin grupo»).
Unidad? unidadConNombre(Catalogo c, int? grupo, String nombre) {
  final us = c.unidades();
  final gs = c.grupos();
  final conGrupo = {for (final g in gs) ...g.unidadesDirectas};
  final ids = grupo == null ? null : gs.where((g) => g.id == grupo).expand((g) => g.unidadesDirectas).toSet();
  for (final u in us) {
    if (u.nombre.toLowerCase() != nombre.toLowerCase()) continue;
    if (ids == null ? !conGrupo.contains(u.id) : ids.contains(u.id)) return u;
  }
  return null;
}

/// Botón derecho de una unidad: «Juntar con otra unidad…» del mismo catálogo.
Future<void> juntarConOtra(BuildContext context, EstadoApp e, Unidad u) async {
  final c = e.catalogo;
  if (c == null || e.tarea != null) return;
  final otras = [
    for (final x in e.unidades)
      if (x.id != u.id) x,
  ]..sort((a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()));
  if (otras.isEmpty) {
    await mostrarError(context, 'No hay otra unidad en el catálogo con la que juntarla.');
    return;
  }
  final r = await showDialog<(Unidad, bool)>(
    context: context,
    builder: (d) => _DialogoJuntar(estado: e, origen: u, otras: otras),
  );
  if (r == null || !context.mounted) return;
  final (destino, quitar) = r;
  final paso = 'Juntar «${u.nombre}» con «${destino.nombre}»';
  ({int anadidos, int sustituidos, int iguales})? res;
  final ok = await intentar(
    context,
    () => e.enTarea(
      'Juntando «${u.nombre}» con «${destino.nombre}»…',
      () => c.agrupar(paso, () async {
        res = await c.juntarEn(c, u.id, en: destino.id);
        if (quitar) await c.eliminarUnidad(u.id);
      }),
    ),
  );
  e.recargar(conservarCarpeta: !quitar);
  e.desplegarHasta(e.rutaUnidad(destino.id));
  e.seleccionar(NodoUnidad(destino.id));
  if (!ok || res == null || !context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          'Juntada «${u.nombre}» en «${destino.nombre}»: ${resumenJuntar(res!)}'
          '${quitar ? '; «${u.nombre}» se ha quitado' : ''} (sin guardar todavía).',
        ),
      ),
    );
}

class _DialogoJuntar extends StatefulWidget {
  const _DialogoJuntar({required this.estado, required this.origen, required this.otras});
  final EstadoApp estado;
  final Unidad origen;
  final List<Unidad> otras;
  @override
  State<_DialogoJuntar> createState() => _DialogoJuntarState();
}

class _DialogoJuntarState extends State<_DialogoJuntar> {
  Unidad? _elegida;
  bool _quitar = true;
  String _filtro = '';

  @override
  void initState() {
    super.initState();
    // Si hay otra con el mismo nombre, es la candidata más probable.
    final n = widget.origen.nombre.toLowerCase();
    _elegida = widget.otras.where((x) => x.nombre.toLowerCase() == n).firstOrNull;
  }

  String _grupos(Unidad x) {
    final gs = [
      for (final g in widget.estado.grupos)
        if (g.unidadesDirectas.contains(x.id)) g.nombre,
    ];
    return gs.isEmpty ? 'Sin grupo' : gs.join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final u = widget.origen;
    final f = _filtro.toLowerCase();
    final lista = [
      for (final x in widget.otras)
        if (f.isEmpty || x.nombre.toLowerCase().contains(f)) x,
    ];
    final alto = MediaQuery.sizeOf(context).height;
    return AlertDialog(
      title: Text('Juntar «${u.nombre}» con otra unidad'),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('El contenido de «${u.nombre}» pasa a la unidad que elijas. $explicacionJuntar'),
            const SizedBox(height: 12),
            if (widget.otras.length > 8)
              TextField(
                autofocus: true,
                decoration: const InputDecoration(
                  prefixIcon: Icono(Icons.search),
                  hintText: 'Buscar unidad por nombre',
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _filtro = v),
              ),
            const SizedBox(height: 4),
            ConstrainedBox(
              // Nada fuera de pantalla: la lista se ajusta al alto de la ventana.
              constraints: BoxConstraints(maxHeight: (alto * 0.4).clamp(120, 360)),
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: cs.outlineVariant),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: lista.isEmpty
                    ? const Padding(padding: EdgeInsets.all(12), child: Text('Ninguna unidad con ese nombre.'))
                    // Lista sencilla (no perezosa): dentro de un diálogo, una ListView no se puede medir.
                    : SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final x in lista)
                              ListTile(
                                dense: true,
                                selected: x.id == _elegida?.id,
                                leading: Icono(
                                  x.id == _elegida?.id ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                                  size: 20,
                                ),
                                title: Text(x.nombre),
                                subtitle: Text('${_grupos(x)} · ${tamanoLegible(x.usado)}'),
                                onTap: () => setState(() => _elegida = x),
                              ),
                          ],
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _quitar,
              onChanged: (v) => setState(() => _quitar = v ?? true),
              title: Text('Quitar «${u.nombre}» del catálogo al terminar'),
              subtitle: const Text('Así queda una sola unidad con todo. Se puede deshacer con Ctrl+Z.'),
            ),
          ],
        ),
      ),
      scrollable: true,
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: _elegida == null ? null : () => Navigator.pop(context, (_elegida!, _quitar)),
          child: Text(_elegida == null ? 'Juntar' : 'Juntar con «${_elegida!.nombre}»'),
        ),
      ],
    );
  }
}
