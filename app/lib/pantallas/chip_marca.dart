// TotalTeca 2026 – botón de marcar (categorías, apartados…) que no cambia de ancho al marcarlo (pedido por el
// usuario el 28/12/2026: con la ✓ de Flutter el botón se ensanchaba y empujaba a los de al lado). La ✓ va
// siempre en su hueco: transparente si no está marcado, de color si lo está.
import 'package:material_ui/material_ui.dart';

import 'emoji.dart';

class ChipMarca extends StatelessWidget {
  const ChipMarca({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.tooltip,
    this.avatar,
  });
  final Widget label;
  final bool selected;
  final ValueChanged<bool>? onSelected;
  final String? tooltip;

  /// Si se da (p. ej. el color de una etiqueta), va en lugar de la ✓: el color de fondo dice si está marcado.
  final Widget? avatar;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return FilterChip(
      label: label,
      selected: selected,
      tooltip: tooltip,
      showCheckmark: false,
      avatar: avatar ?? Icono(Icons.check, size: 18, color: selected ? cs.onSecondaryContainer : Colors.transparent),
      onSelected: onSelected,
    );
  }
}
