// Conexiones a Internet (MusicBrainz, Cover Art Archive, TMDb).

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import '../idioma/idioma.dart';

SecurityContext? _contexto;
bool _preparado = false;

/// Cliente para una petición a Internet. En Android usa los certificados raíz que lleva el programa
/// (assets/certificados/raices.pem, los de Mozilla): Android 5 y 6 no traen los recientes, como el de
/// Let's Encrypt que usa MusicBrainz, y la conexión segura se rechazaba («No se puede conectar con…», P605 con
/// Android 5.1, 22/12/2026). En Windows, los del sistema, que Windows mantiene al día.
Future<HttpClient> clienteHttp({Duration espera = const Duration(seconds: 8)}) async {
  await prepararRed();
  return HttpClient(context: _contexto)..connectionTimeout = espera;
}

/// Carga los certificados del programa (en Android) y los pone en todas las conexiones, también en las
/// imágenes de red (carátulas, pósteres). Se llama al arrancar; [clienteHttp] también la llama, por si acaso.
Future<void> prepararRed() async {
  if (!_preparado) {
    _preparado = true;
    if (Platform.isAndroid) {
      try {
        final pem = await rootBundle.load('assets/certificados/raices.pem');
        // Solo los del programa (sin los del sistema): juntarlos daría certificados repetidos.
        _contexto = SecurityContext(withTrustedRoots: false)..setTrustedCertificatesBytes(pem.buffer.asUint8List());
      } catch (_) {
        _contexto = null; // si algo falla, los del sistema, como antes
      }
      if (_contexto != null) HttpOverrides.global = _ConCertificados();
    }
  }
}

class _ConCertificados extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => super.createHttpClient(context ?? _contexto);
}

/// El motivo de un fallo de una base en palabras: sin «FormatException: Unexpected character…» ni «TimeoutException
/// after…» (salía en la ventana de libros cuando una base contestaba con una página de error en lugar de datos).
String motivoLegible(Object e, {String base = ''}) {
  if (e is String) return e;
  if (e is FormatException) {
    return base.isEmpty
        ? tr('Una de las bases ha contestado algo que no se entiende. Vuelve a intentarlo más tarde.')
        : tr('{x} ha contestado algo que no se entiende. Vuelve a intentarlo más tarde.', {'x': base});
  }
  if (e is TimeoutException) {
    return base.isEmpty
        ? tr('Una de las bases tarda demasiado en contestar. Vuelve a intentarlo más tarde.')
        : tr('{x} tarda demasiado en contestar. Vuelve a intentarlo más tarde.', {'x': base});
  }
  return '$e';
}
