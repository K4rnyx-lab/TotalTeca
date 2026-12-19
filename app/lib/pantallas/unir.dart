// TotalTeca 2026 – unir catálogos: juntar en uno (nuevo o uno de ellos) varios catálogos abiertos,
// cada uno como un grupo o juntando sus grupos. Los de origen no cambian.
import 'package:totalteca/pantallas/dialogo_movible.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../estado.dart';
import '../nucleo/catalogo.dart';
import '../util/formato.dart';
import 'acciones.dart';
import 'destino.dart';
import 'emoji.dart';
import '../idioma/idioma.dart';

/// Une catálogos abiertos. Pregunta cuáles, en cuál (o en uno nuevo) y cómo, y lo confirma.
Future<void> unirCatalogos(BuildContext context, EstadoApp e) async {
  if (e.tarea != null) return;
  if (e.sesiones.length < 2) {
    await mostrarError(
      context,
      tr(
        'Para unir catálogos, ábrelos primero (salen todos en el árbol). Ahora hay '
        '{x}.',
        {'x': e.sesiones.length == 1 ? tr('solo uno abierto') : tr('ninguno abierto')},
      ),
    );
    return;
  }
  final elegidos = {for (final s in e.sesiones) s};
  SesionCatalogo? destino; // null = uno nuevo
  var comoGrupos = true;
  var cerrarOrigen = false;
  final ok = await mostrarDialogo<bool>(
    context: context,
    builder: (d) => StatefulBuilder(
      builder: (d, set) {
        final listos = elegidos.length >= (destino == null ? 1 : 2) && elegidos.length >= 2;
        String nombre(SesionCatalogo s) => s.catalogo?.nombre ?? '';
        return AlertDialog(
          scrollable: true,
          icon: const Icono(Icons.merge_type),
          title: Text(tr('Unir catálogos')),
          content: SizedBox(
            width: 520,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('Catálogos que se unen:')),
                for (final s in e.sesiones)
                  CheckboxListTile(
                    dense: true,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: elegidos.contains(s),
                    onChanged: (v) => set(() {
                      v == true ? elegidos.add(s) : elegidos.remove(s);
                      if (destino != null && !elegidos.contains(destino)) destino = null;
                    }),
                    title: Text(nombre(s)),
                    subtitle: Text(
                      '${cuenta(s.unidades.length, 'unidad', 'unidades')} · ${cuenta(s.grupos.length, 'grupo', 'grupos')}',
                    ),
                  ),
                const SizedBox(height: 8),
                Text(tr('Dónde:')),
                RadioGroup<SesionCatalogo?>(
                  groupValue: destino,
                  onChanged: (v) => set(() => destino = v),
                  child: Column(
                    children: [
                      RadioListTile<SesionCatalogo?>(
                        dense: true,
                        value: null,
                        title: Text(tr('En un catálogo nuevo…')),
                        subtitle: Text(tr('Los de origen no cambian.')),
                      ),
                      for (final s in e.sesiones)
                        if (elegidos.contains(s))
                          RadioListTile<SesionCatalogo?>(
                            dense: true,
                            value: s,
                            title: Text(tr('En «{s}»', {'s': nombre(s)})),
                            subtitle: Text(tr('Se le añade lo de los demás (los demás no cambian).')),
                          ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(tr('Cómo:')),
                RadioGroup<bool>(
                  groupValue: comoGrupos,
                  onChanged: (v) => set(() => comoGrupos = v ?? true),
                  child: Column(
                    children: [
                      RadioListTile<bool>(
                        dense: true,
                        value: true,
                        title: Text(tr('Cada catálogo como un grupo')),
                        subtitle: Text(tr('Un grupo con el nombre de cada catálogo, con todo lo suyo dentro.')),
                      ),
                      RadioListTile<bool>(
                        dense: true,
                        value: false,
                        title: Text(tr('Juntar sus grupos')),
                        subtitle: Text(
                          tr(
                            'Los grupos con el mismo nombre se juntan en uno; una unidad con un nombre que ya esté '
                            'pasa a llamarse «Nombre (2)».',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: cerrarOrigen,
                  onChanged: (v) => set(() => cerrarOrigen = v ?? false),
                  title: Text(tr('Cerrar los de origen al terminar')),
                  subtitle: Text(tr('Sus archivos no se tocan.')),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('Cancelar'))),
            FilledButton.icon(
              icon: const Icono(Icons.merge_type),
              onPressed: listos ? () => Navigator.pop(d, true) : null,
              label: Text(tr('Unir')),
            ),
          ],
        );
      },
    ),
  );
  if (ok != true || !context.mounted) return;
  final origenes = [
    for (final s in e.sesiones)
      if (elegidos.contains(s) && !identical(s, destino)) s,
  ];
  final nombres = origenes.map((s) => comillas(s.catalogo!.nombre)).join(', ');
  // Confirmación.
  final si = await confirmar(
    context,
    tr('Unir catálogos'),
    tr(
      '¿Unir {nombres} {x}'
      '{x2}?\n\n'
      'Los catálogos de origen no cambian{x3}.',
      {
        'nombres': nombres,
        'x': destino == null ? tr('en un catálogo nuevo') : tr('en «{nombre}»', {'nombre': destino!.catalogo!.nombre}),
        'x2': comoGrupos ? tr(', cada uno como un grupo') : tr(', juntando sus grupos'),
        'x3': cerrarOrigen ? tr(' (se cerrarán al terminar)') : '',
      },
    ),
    si: tr('Unir'),
  );
  if (!si || !context.mounted) return;
  var dest = destino;
  if (dest == null) {
    final ruta = await elegirDestinoCatalogo(tr('Catálogos unidos{extCatalogo}', {'extCatalogo': extCatalogo}));
    if (ruta == null || !context.mounted) return;
    try {
      await e.enTarea(tr('Creando {ruta}…', {'ruta': p.basename(ruta)}), () => e.abrir(ruta));
    } catch (err) {
      if (context.mounted) await mostrarError(context, err);
      return;
    }
    dest = e.sesion;
  }
  final dc = dest.catalogo!;
  try {
    await e.enTarea(
      tr('Uniendo catálogos…'),
      () => dc.agrupar(tr('Unir catálogos'), () async {
        for (final s in origenes) {
          final c = s.catalogo!;
          int? dentro;
          if (comoGrupos) dentro = grupoConNombre(dc, null, c.nombre) ?? dc.crearGrupo(c.nombre);
          for (final g in s.gruposHijos(null)) {
            await copiarArbolDeGrupo(s, g, dc, dentro, juntar: true);
          }
          for (final u in s.unidadesSinGrupo()) {
            await c.copiarA(dc, u.id, grupo: dentro, nombre: nombreLibreUnidad(dc, dentro, u.nombre));
          }
        }
      }),
    );
  } catch (err) {
    if (context.mounted) await mostrarError(context, err);
  }
  e.recargarSesion(dest);
  if (cerrarOrigen) {
    for (final s in origenes) {
      if (!context.mounted || !await puedeCerrarCatalogo(context, e, s)) break;
      e.cerrar(cual: s, olvidar: true);
    }
  }
  e.activar(dest);
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          tr('Hecho: {nombres} unidos en «{nombre}» (sin guardar todavía: pulsa Guardar).', {
            'nombres': nombres,
            'nombre': dc.nombre,
          }),
        ),
      ),
    );
}
