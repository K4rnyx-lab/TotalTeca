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
import 'package:material_ui/material_ui.dart';

import '../idioma/idioma.dart';
import '../nucleo/catalogo.dart';
import 'elegir_archivo.dart' show avisosGlobales;

class LectoresUsb {
  static const _canal = MethodChannel('totalteca/lectores');

  /// id del dispositivo USB → raíz del lector apuntado en el núcleo.
  static final _apuntados = <int, String>{};

  /// Dispositivos que ya se han probado y no son lectores, o cuyo permiso se ha negado (no se vuelven a pedir).
  static final _descartados = <int>{};

  static bool _mirando = false;

  /// Dispositivos vistos en la última vuelta (id → nombre) y los que se han ido solos hace poco (nombre → cuándo).
  static final _vistos = <int, String>{};
  static final _idos = <String, DateTime>{};

  /// Cuándo empezó a trabajar cada dispositivo (id → al aparecer o al empezar a arrancar un disco): solo cuenta como
  /// falta de corriente si se va poco después (al girar el disco). Sacarlo y meterlo a mano un rato después no avisa
  /// (A55 al pasar del hub a la toma directa, 27/12/2026).
  static final _desde = <int, DateTime>{};

  /// Lo apunta Conectadas cuando un lector USB empieza a arrancar un disco («Leyendo el disco…») o se mete uno.
  static void anotarArranque(String raiz, DateTime ahora) {
    final m = RegExp(r'^/lector-usb/(\d+)').firstMatch(raiz);
    if (m != null) _desde[int.parse(m.group(1)!)] = ahora;
  }

  /// Último aviso de falta de corriente de cada aparato (no se repite antes de 2 minutos).
  static final _avisados = <String, DateTime>{};

  /// Lo que se hace cuando un aparato se desconecta y vuelve a conectarse solo (por defecto, un aviso flotante).
  static void Function(String nombre) alFaltarCorriente = avisarFaltaCorriente;

  /// Mira la lista de dispositivos de esta vuelta ([lista]: id y nombre) y devuelve el nombre del que se ha
  /// desconectado y vuelto a conectar solo en menos de 20 s (con otro id: Android lo ve como nuevo), o null. Es lo
  /// que pasa cuando a un lector de CD/DVD o a un disco le falta corriente: se reinicia al girar el disco (P605 con un
  /// lector ASUS sin hub alimentado, 26/12/2026). Lo que se suelta con «Quitar con seguridad» no cuenta.
  static String? revisarReconexiones(List<(int, String)> lista, DateTime ahora) {
    final presentes = {for (final (id, _) in lista) id};
    for (final e in _vistos.entries.toList()) {
      if (!presentes.contains(e.key)) {
        final desde = _desde.remove(e.key);
        final alArrancar = desde != null && ahora.difference(desde) <= const Duration(seconds: 45);
        if (!_soltados.contains(e.key) && alArrancar) _idos[e.value] = ahora;
        _vistos.remove(e.key);
      }
    }
    _idos.removeWhere((_, t) => ahora.difference(t) > const Duration(seconds: 20));
    _soltados.retainAll(presentes);
    String? aviso;
    for (final (id, nombre) in lista) {
      if (_vistos.containsKey(id)) continue;
      _vistos[id] = nombre;
      _desde[id] = ahora;
      if (nombre.isEmpty || _idos.remove(nombre) == null) continue;
      final antes = _avisados[nombre];
      if (antes != null && ahora.difference(antes) < const Duration(minutes: 2)) continue;
      _avisados[nombre] = ahora;
      aviso = nombre;
    }
    return aviso;
  }

  /// Ids soltados con «Quitar con seguridad» (su desconexión no es falta de corriente).
  static final _soltados = <int>{};

  /// Para las pruebas: olvida lo visto.
  static void reiniciarParaPruebas() {
    _vistos.clear();
    _idos.clear();
    _avisados.clear();
    _soltados.clear();
    _desde.clear();
  }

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
    _soltados.add(id);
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
      final reconectado = revisarReconexiones([
        for (final c in lista) (c['id'] as int, (c['nombre'] as String?) ?? ''),
      ], DateTime.now());
      if (reconectado != null) alFaltarCorriente(reconectado);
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

/// Aviso de que a un lector o disco USB le falta corriente (pedido por el usuario el 26/12/2026).
void avisarFaltaCorriente(String nombre) {
  avisosGlobales.currentState?.showSnackBar(
    SnackBar(
      duration: const Duration(seconds: 20),
      behavior: SnackBarBehavior.floating,
      showCloseIcon: true,
      content: Row(
        children: [
          const Icon(Icons.power_off_outlined, color: Colors.white),
          const SizedBox(width: 12),
          Expanded(child: Text(textoFaltaCorriente(nombre))),
        ],
      ),
    ),
  );
}

/// El texto de [avisarFaltaCorriente].
String textoFaltaCorriente(String nombre) => tr(
  '«{nombre}» se ha desconectado y vuelto a conectar solo: seguramente le falta corriente (pasa con los lectores '
  'de CD/DVD y los discos de 2,5" al arrancar el motor). Conéctalo a un hub USB con alimentación propia o usa un '
  'cable en Y.',
  {'nombre': nombre},
);
