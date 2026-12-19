// TotalTeca 2026 – campo «Qué archivos»: filtro de archivos como en Windows (*.mp3, -*.tmp…), común a
// Duplicados, Estadísticas e Informes (pedido por el usuario el 18/12/2026). Lo interpreta el núcleo
// (tt_set_name_filter).
import 'package:material_ui/material_ui.dart';

import '../util/ayuda_raton.dart';
import 'emoji.dart';
import '../idioma/idioma.dart';

/// Explicación corta de cómo se escribe el filtro.
String get explicacionFiltroArchivos => tr(
  'Como en Windows: * = cualquier texto, ? = una letra, - delante = excepto (mp3 vale por *.mp3). '
  'Solo se aplica a los archivos; vacío = todos.',
);

class CampoArchivos extends StatelessWidget {
  const CampoArchivos({
    super.key,
    required this.controlador,
    this.alPulsarIntro,
    this.alCambiar,
    this.ejemplo = '*.mp3 *.flac -*.tmp',
    this.compacto = false,
  });

  /// Sin la explicación debajo (sale al pasar el ratón por el «?» de la izquierda): ocupa una sola línea.
  final bool compacto;

  final TextEditingController controlador;
  final VoidCallback? alPulsarIntro;
  final ValueChanged<String>? alCambiar;
  final String ejemplo;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controlador,
      builder: (context, v, _) => TextField(
        key: const Key('campo-archivos'),
        controller: controlador,
        onSubmitted: (_) => alPulsarIntro?.call(),
        onChanged: alCambiar,
        decoration: InputDecoration(
          hintText: tr('Todos  (p. ej. {ejemplo})', {'ejemplo': ejemplo}),
          helperText: compacto ? null : explicacionFiltroArchivos,
          helperMaxLines: 4,
          isDense: compacto,
          prefixIcon: compacto
              ? AyudaRaton(mensaje: explicacionFiltroArchivos, child: const Icono(Icons.help_outline, size: 18))
              : null,
          suffixIcon: v.text.isEmpty
              ? null
              : IconButton(
                  tooltip: tr('Todos los archivos'),
                  icon: const Icono(Icons.close, size: 18),
                  onPressed: () {
                    controlador.clear();
                    alCambiar?.call('');
                  },
                ),
        ),
      ),
    );
  }
}
