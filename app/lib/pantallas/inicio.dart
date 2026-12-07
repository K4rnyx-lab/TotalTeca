// TotalTeca 2026 – pantalla de bienvenida (sin catálogo abierto).
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../estado.dart';
import 'logo.dart';

class Inicio extends StatelessWidget {
  const Inicio({
    super.key,
    required this.estado,
    required this.nuevo,
    required this.abrir,
    required this.importar,
    required this.abrirReciente,
  });
  final EstadoApp estado;
  final VoidCallback? nuevo, abrir, importar;
  final void Function(String ruta)? abrirReciente;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final recientes = estado.ajustes.recientes;
    Widget grande(IconData i, String titulo, String texto, VoidCallback? f) => SizedBox(
      width: 230,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: f,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(i, size: 36, color: Theme.of(context).colorScheme.primary),
                const SizedBox(height: 10),
                Text(titulo, style: t.titleMedium),
                const SizedBox(height: 4),
                Text(texto, style: t.bodySmall),
              ],
            ),
          ),
        ),
      ),
    );
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const LogoTotalTeca(tamano: 96),
            const SizedBox(height: 16),
            Text('TotalTeca 2026', style: t.headlineMedium),
            Text('Catalogador Y Gestor Multimedia', style: t.titleMedium),
            const SizedBox(height: 28),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [
                grande(
                  Icons.note_add_outlined,
                  'Nuevo catálogo',
                  'Empieza un catálogo vacío y añade tus unidades.',
                  nuevo,
                ),
                grande(Icons.folder_open_outlined, 'Abrir catálogo', 'Abre un catálogo .ttc o .ttcz.', abrir),
                grande(
                  Icons.download_outlined,
                  'Importar de CD Bank',
                  'Trae tu catálogo .cba con sus grupos, unidades y archivos.',
                  importar,
                ),
              ],
            ),
            if (recientes.isNotEmpty) ...[
              const SizedBox(height: 28),
              Text('Catálogos recientes', style: t.titleSmall),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 714),
                child: Card(
                  child: Column(
                    children: [
                      for (final r in recientes)
                        ListTile(
                          dense: true,
                          leading: const Icon(Icons.history),
                          title: Text(p.basename(r)),
                          subtitle: Text(p.dirname(r), overflow: TextOverflow.ellipsis),
                          onTap: abrirReciente == null ? null : () => abrirReciente!(r),
                        ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 24),
            Text('Creado por K4rNyX, junto con Claude (Anthropic).', style: t.bodySmall),
          ],
        ),
      ),
    );
  }
}
