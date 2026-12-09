// Fuentes reales para las pruebas de pantalla: las de prueba de Flutter tienen todas las letras
// igual de anchas (cuadrados) y exageran lo que ocupa el texto.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

Future<void> cargarFuentesReales() async {
  final fuentes = p.join(Platform.environment['FLUTTER_ROOT'] ?? '/opt/flutter', 'bin/cache/artifacts/material_fonts');
  Future<ByteData> leer(String ruta) => File(ruta).readAsBytes().then(ByteData.sublistView);
  // En Windows, Flutter escribe con Segoe UI, que no se puede incluir aquí: se usa Roboto en su lugar,
  // que ocupa casi lo mismo.
  for (final familia in ['Roboto', 'Segoe UI']) {
    final f = FontLoader(familia);
    for (final n in ['Regular', 'Medium', 'Bold', 'Italic']) {
      f.addFont(leer(p.join(fuentes, 'Roboto-$n.ttf')));
    }
    await f.load();
  }
  await (FontLoader('MaterialIcons')..addFont(leer(p.join(fuentes, 'MaterialIcons-Regular.otf')))).load();
  // Para las estrellas de la valoración (★), que Roboto no tiene (en Windows salen de Segoe UI Symbol).
  const dejavu = '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf';
  if (File(dejavu).existsSync()) await (FontLoader('DejaVu Sans')..addFont(leer(dejavu))).load();
}
