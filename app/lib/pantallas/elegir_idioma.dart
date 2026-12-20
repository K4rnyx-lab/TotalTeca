// TotalTeca 2026 – elegir el idioma del programa: en el primer arranque y desde Inicio o el menú del tema.
import 'package:material_ui/material_ui.dart';

import '../estado.dart';
import '../idioma/idioma.dart';
import 'dialogo_movible.dart';
import 'emoji.dart';

/// Ventana para elegir el idioma. En el primer arranque sale marcado el de Windows. Los textos de la ventana
/// cambian con la opción marcada, para que se entienda en los dos idiomas.
Future<void> elegirIdioma(BuildContext context, EstadoApp estado, {bool primeraVez = false}) async {
  var elegido = estado.ajustes.idioma;
  final ok = await mostrarDialogo<bool>(
    context: context,
    encajar: true,
    builder: (d) => StatefulBuilder(
      builder: (d, ponerEstado) {
        final en = elegido == Idioma.en;
        return AlertDialog(
          key: const ValueKey('elegir-idioma'),
          scrollable: true,
          icon: const Icono(Icons.language),
          title: Text(primeraVez ? 'Idioma · Language' : (en ? 'Language' : 'Idioma')),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  en
                      ? 'Choose the language of TotalTeca. You can change it at any time from Home.'
                      : 'Elige el idioma de TotalTeca. Puedes cambiarlo cuando quieras desde Inicio.',
                ),
                const SizedBox(height: 8),
                RadioGroup<Idioma>(
                  groupValue: elegido,
                  onChanged: (v) => ponerEstado(() => elegido = v ?? elegido),
                  child: Column(
                    children: [
                      for (final i in Idioma.values)
                        RadioListTile<Idioma>(
                          key: ValueKey('idioma-${i.name}'),
                          contentPadding: EdgeInsets.zero,
                          value: i,
                          title: Text(i.nombre),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            if (!primeraVez)
              TextButton(onPressed: () => Navigator.pop(d, false), child: Text(en ? 'Cancel' : 'Cancelar')),
            FilledButton(autofocus: true, onPressed: () => Navigator.pop(d, true), child: Text(en ? 'OK' : 'Aceptar')),
          ],
        );
      },
    ),
  );
  // En el primer arranque, cerrar la ventana también deja el idioma marcado.
  if (ok == true || primeraVez) {
    if (elegido != idiomaActual || estado.ajustes.idiomaPorElegir) estado.cambiarIdioma(elegido);
  }
}
