// TotalTeca 2026 – lectores de CD/DVD/Blu-ray por USB en Android (canal «totalteca/lectores», LectoresUsb.kt).
//
// Android no monta estos lectores: se busca cada pocos segundos (con las unidades conectadas) si hay uno nuevo, se
// pide permiso, se abre y se le pasa al núcleo, que habla con él y lee sus discos. Desde ahí lo ven como un lector más
// (Catalogo.lectores, volumen, leer, MusicBrainz…) con la raíz «/lector-usb/<id>».
//
// Igual con los discos y pendrives en NTFS o exFAT que Android no monta (Android 5 de Samsung y NTFS, por ejemplo):
// el núcleo lee su tabla de particiones y cada volumen se ve como una unidad («/lector-usb/<id>», «/lector-usb/<id>-2»…).
import 'dart:io';
import 'dart:isolate';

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

  /// Es la raíz de un lector USB, o de un volumen de un disco USB que lee TotalTeca.
  static bool esRaizLector(String raiz) => raiz.startsWith('/lector-usb/');

  /// Suelta el disco USB de la raíz [raiz] (para quitarlo): lo deja el núcleo y se cierra la conexión de Android.
  /// No se vuelve a abrir hasta que se desconecte y se conecte otra vez.
  static Future<void> soltar(String raiz) async {
    final m = RegExp(r'^/lector-usb/(\d+)').firstMatch(raiz);
    if (m == null) return;
    final id = int.parse(m.group(1)!);
    Catalogo.desconectarLectorUsb(raizDe(id));
    _apuntados.remove(id);
    _descartados.add(id);
    try {
      await _canal.invokeMethod<bool>('cerrar', {'id': id});
    } catch (_) {}
  }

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
        final fd = r['fd'] as int, entrada = r['entrada'] as int, salida = r['salida'] as int;
        final interfaz = r['interfaz'] as int;
        // En segundo plano: leer la tabla de particiones y el principio de NTFS puede tardar un poco.
        final info = await Isolate.run(() => Catalogo.conectarLectorUsb(raiz, fd, entrada, salida, interfaz));
        if (info.lector || info.volumenes.isNotEmpty) {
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
