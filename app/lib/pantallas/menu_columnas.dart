// TotalTeca 2026 – menú del botón derecho en los títulos de las columnas, el mismo en todas las listas
// (pedido por el usuario en la n265: Buscar, Duplicados, Préstamos… como la lista del catálogo): casillas para
// quitar o poner columnas (la primera siempre está), ajustar todas a lo escrito, anchos iniciales y mostrarlas
// todas.
import 'package:material_ui/material_ui.dart';

import 'casilla_menu.dart';
import 'menus.dart';
import '../idioma/idioma.dart';

Future<void> menuColumnas(
  BuildContext context,
  Offset pos, {
  required List<(String id, String titulo)> columnas,
  required Set<String> ocultas,
  required void Function(String id, bool visible) alCambiar,
  required VoidCallback alAjustarTodas,
  required VoidCallback alAnchosIniciales,
  required VoidCallback alMostrarTodas,
  VoidCallback? alCambiarOrden,
}) async {
  final cs = Theme.of(context).colorScheme;
  final r = await menuUnico<int>(
    context: context,
    position: RelativeRect.fromLTRB(pos.dx, pos.dy, pos.dx, pos.dy),
    items: [
      PopupMenuItem(
        enabled: false,
        height: 28,
        child: Text(
          tr('Columnas'),
          style: TextStyle(fontWeight: FontWeight.w600, color: cs.primary),
        ),
      ),
      for (final (i, (id, titulo)) in columnas.indexed)
        CasillaMenu(
          height: 32,
          marcada: i == 0 || !ocultas.contains(id),
          enabled: i > 0,
          alCambiar: (v) {
            alCambiar(id, v);
            return true;
          },
          child: Text(titulo),
        ),
      const PopupMenuDivider(height: 7),
      PopupMenuItem(value: 1, height: 30, child: Text(tr('Ajustar las columnas a lo escrito'))),
      PopupMenuItem(value: 2, height: 30, child: Text(tr('Anchos iniciales'))),
      PopupMenuItem(value: 3, height: 30, child: Text(tr('Mostrar todas las columnas'))),
      if (alCambiarOrden != null)
        PopupMenuItem(value: 4, height: 30, child: Text(tr('Cambiar el orden de las columnas…'))),
    ],
  );
  if (r == 1) alAjustarTodas();
  if (r == 2) alAnchosIniciales();
  if (r == 3) alMostrarTodas();
  if (r == 4) alCambiarOrden?.call();
}
