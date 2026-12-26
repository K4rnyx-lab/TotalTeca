import 'package:material_ui/material_ui.dart';
import '../idioma/idioma.dart';
import 'emoji.dart';

/// Botón «Buscar» de las ventanas de búsqueda (MusicBrainz, TMDb, libros, juegos). Mientras busca, sigue con su color,
/// lleva una ruedecita girando y dice «Buscando…», para que se note aunque la pantalla brille (P605 con la APK 30:
/// al tocar Buscar no se notaba que buscaba).
class BotonBuscar extends StatelessWidget {
  const BotonBuscar({super.key, required this.buscando, required this.onPressed});

  final bool buscando;

  /// null = apagado (faltan datos).
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return FilledButton.icon(
      // Mientras busca no hace nada al tocarlo, pero no se apaga: así se ve marcado.
      onPressed: buscando ? () {} : onPressed,
      icon: buscando
          ? SizedBox(
              key: const ValueKey('buscando'),
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: cs.onPrimary),
            )
          : const Icono(Icons.search),
      label: Text(buscando ? tr('Buscando…') : tr('Buscar')),
    );
  }
}
