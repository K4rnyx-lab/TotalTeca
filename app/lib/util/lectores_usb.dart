// TotalTeca 2026 – lectores de CD/DVD/Blu-ray por USB en Android (canal «totalteca/lectores», LectoresUsb.kt).
//
// Android no monta estos lectores: se busca cada pocos segundos (con las unidades conectadas) si hay uno nuevo, se
// pide permiso, se abre y se le pasa al núcleo, que habla con él y lee sus discos. Desde ahí lo ven como un lector más
// (Catalogo.lectores, volumen, leer, MusicBrainz…) con la raíz «/lector-usb/<id>».
import 'dart:io';

import 'package:flutter/services.dart';

import '../nucleo/catalogo.dart';

class LectoresUsb {
  static const _canal = MethodChannel('totalteca/lectores');

  /// id del dispositivo USB → raíz del lector apuntado en el núcleo.
  static final _apuntados = <int, String>{};

  /// Dispositivos que ya se han probado y no son lectores, o cuyo permiso se ha negado (no se vuelven a pedir).
  static final _descartados = <int>{};

  static bool _mirando = false;

  /// Raíz con la que se ve el lector del dispositivo [id].
  static String raizDe(int id) => '/lector-usb/$id';

  /// Es la raíz de un lector USB.
  static bool esRaizLector(String raiz) => raiz.startsWith('/lector-usb/');

  /// Mira los lectores USB conectados: apunta los nuevos (pidiendo permiso) y quita los desconectados.
  static Future<void> revisar() async {
    if (!Platform.isAndroid || _mirando) return;
    _mirando = true;
    try {
      final lista = await _canal.invokeListMethod<Map<dynamic, dynamic>>('candidatos') ?? const [];
      final presentes = {for (final c in lista) c['id'] as int};
      for (final id in _apuntados.keys.toList()) {
        if (!presentes.contains(id)) Catalogo.desconectarLectorUsb(_apuntados.remove(id)!);
      }
      _descartados.retainAll(presentes);
      for (final c in lista) {
        final id = c['id'] as int;
        if (_apuntados.containsKey(id) || _descartados.contains(id) || c['probar'] != true) continue;
        final r = await _canal.invokeMapMethod<String, dynamic>('abrir', {'id': id});
        if (r == null || r['error'] != null) {
          _descartados.add(id);
          continue;
        }
        final raiz = raizDe(id);
        final info = Catalogo.conectarLectorUsb(
          raiz,
          r['fd'] as int,
          r['entrada'] as int,
          r['salida'] as int,
          r['interfaz'] as int,
        );
        if (info.lector) {
          _apuntados[id] = raiz;
        } else {
          _descartados.add(id);
          await _canal.invokeMethod<bool>('cerrar', {'id': id});
        }
      }
    } catch (_) {
      // Sin canal (pruebas) o un fallo al mirar: se vuelve a intentar en la próxima vuelta.
    } finally {
      _mirando = false;
    }
  }
}
