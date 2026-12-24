// TotalTeca 2026 – Clave personal de Discogs: con ella se buscan DVD, Blu-ray y discos por su código de barras
// cuando la Biblioteca Nacional y UPCitemdb no los tienen (decidido por el usuario el 24/12/2026).
import 'package:material_ui/material_ui.dart';

import '../estado.dart';
import '../idioma/idioma.dart';
import '../util/tactil.dart';
import 'dialogo_movible.dart';
import 'emoji.dart';

/// Pide la clave de Discogs (con la guía para conseguirla) y la guarda en los ajustes. true si se guardó.
Future<bool> pedirClaveDiscogs(BuildContext context, EstadoApp e, {String motivo = ''}) async {
  final ctl = TextEditingController(text: e.ajustes.discogsToken);
  final r = await mostrarDialogo<String>(
    context: context,
    builder: (d) => AlertDialog(
      scrollable: true,
      icon: const Icono(Icons.key_outlined),
      title: Text(tr('Clave de Discogs')),
      content: SizedBox(
        width: 600,
        child: SelectionArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (motivo.isNotEmpty) ...[
                Text(motivo, style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
              ],
              Text(
                tr(
                  'Con una clave de Discogs (gratis), TotalTeca también busca por el código de barras los DVD, '
                  'Blu-ray y discos que no tienen la Biblioteca Nacional ni UPCitemdb. Se consigue una sola vez:',
                ),
              ),
              const SizedBox(height: 6),
              Text(
                tr(
                  '1. Entra en www.discogs.com y crea una cuenta (o inicia sesión).\n'
                  '2. Pulsa tu foto (arriba a la derecha) → «Ajustes» → «Desarrolladores».\n'
                  '3. Pulsa «Generar nuevo token».\n'
                  '4. Copia el token y pégalo aquí.',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctl,
                autofocus: !esTactil(d),
                decoration: InputDecoration(labelText: tr('Token personal'), border: const OutlineInputBorder()),
              ),
              const SizedBox(height: 6),
              Text(
                tr(
                  'Se guarda en los ajustes de TotalTeca de este aparato. Si la dejas vacía, se usa la que lleva el '
                  'programa (si lleva) o no se busca en Discogs.',
                ),
                style: Theme.of(d).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('Cancelar'))),
        FilledButton(onPressed: () => Navigator.pop(d, ctl.text.trim()), child: Text(tr('Guardar'))),
      ],
    ),
  );
  if (r == null) return false;
  e.ajustes
    ..discogsToken = r.replaceAll(RegExp(r'\s+'), '')
    ..guardar();
  return true;
}
