// TotalTeca 2026 – enviar un archivo a la papelera (se puede recuperar desde ella).
import 'dart:io';

import '../idioma/idioma.dart';

/// Envía [ruta] a la papelera de Windows (o del escritorio en Linux). Lanza un error si no se puede.
Future<void> enviarAPapelera(String ruta) async {
  final ProcessResult r;
  if (Platform.isWindows) {
    // La ruta va en una variable de entorno: así no hay problemas con comillas o espacios.
    r = await Process.run(
      'powershell',
      [
        '-NoProfile',
        '-NonInteractive',
        '-Command',
        "Add-Type -AssemblyName Microsoft.VisualBasic; "
            "[Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile(\$env:TT_ARCHIVO, 'OnlyErrorDialogs', 'SendToRecycleBin')",
      ],
      environment: {'TT_ARCHIVO': ruta},
    );
  } else {
    r = await Process.run('gio', ['trash', ruta]);
  }
  if (r.exitCode != 0 || File(ruta).existsSync()) {
    throw tr('No se pudo enviar «{ruta}» a la papelera. {stderr}', {'ruta': ruta, 'stderr': r.stderr}).trim();
  }
}
