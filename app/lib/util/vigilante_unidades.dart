// TotalTeca 2026 – vigila qué unidades hay conectadas (pendrives, discos USB,
// tarjetas y discos metidos en el lector) y avisa cuando aparece o desaparece una.
//
// Basta con mirar cada pocos segundos qué raíces existen: en Windows, las letras
// de unidad (un lector de CD/DVD sin disco no cuenta como «existente»); en Linux,
// lo que el escritorio monta en /media y /run/media. Las que ya estaban al empezar
// no avisan.
import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../nucleo/modelos.dart';
import 'unidades_android.dart';

/// Unidades de la nube que se montan solas al iniciar sesión (Google Drive para escritorio,
/// etc.): no avisan al conectarse.
bool esUnidadEnLaNube(Volumen v) {
  final t = '${v.etiqueta} ${v.sistemaArchivos}'.toLowerCase();
  return ['google drive', 'googledrivefs', 'onedrive', 'dropbox', 'icloud'].any(t.contains);
}

class VigilanteUnidades {
  VigilanteUnidades(this.alCambiar, {this.cada = const Duration(seconds: 3)});

  /// Se llama con las raíces nuevas y las que se han quitado ("E:\" o "/media/usuario/USBDISK").
  final void Function(Set<String> nuevas, Set<String> quitadas) alCambiar;
  final Duration cada;

  Timer? _reloj;
  Set<String>? _antes;
  bool _mirando = false;

  void empezar() {
    _reloj ??= Timer.periodic(cada, (_) => _mirar());
    _mirar();
  }

  void parar() {
    _reloj?.cancel();
    _reloj = null;
  }

  Future<void> _mirar() async {
    if (_mirando) return;
    _mirando = true;
    try {
      final ahora = await raicesConectadas();
      final antes = _antes;
      _antes = ahora;
      if (antes == null) return; // primera vez: solo se toma nota
      final nuevas = ahora.difference(antes), quitadas = antes.difference(ahora);
      if (nuevas.isNotEmpty || quitadas.isNotEmpty) alCambiar(nuevas, quitadas);
    } finally {
      _mirando = false;
    }
  }

  static Future<Set<String>> raicesConectadas() async {
    final out = <String>{};
    if (Platform.isAndroid) {
      // Lo que Android tiene montado (pendrives por OTG, microSD, discos USB y la memoria del aparato).
      try {
        for (final v in await volumenesAndroid()) {
          out.add(v.ruta);
        }
      } catch (_) {}
    } else if (Platform.isWindows) {
      for (var l = 'A'.codeUnitAt(0); l <= 'Z'.codeUnitAt(0); l++) {
        final r = '${String.fromCharCode(l)}:\\';
        try {
          if (await Directory(r).exists()) out.add(r);
        } catch (_) {}
      }
    } else {
      final usuario = Platform.environment['USER'] ?? '';
      for (final base in ['/media/$usuario', '/run/media/$usuario', '/media']) {
        try {
          final d = Directory(base);
          if (!await d.exists()) continue;
          await for (final x in d.list(followLinks: false)) {
            if (x is Directory && p.basename(x.path) != usuario) out.add(x.path);
          }
        } catch (_) {}
      }
    }
    return out;
  }
}
