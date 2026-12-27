// TotalTeca 2026 – unidades en Android (pendrives por OTG, tarjetas microSD, discos USB y la memoria del aparato),
// por el canal «totalteca/unidades» (Unidades.kt). Con el permiso de leer el almacenamiento se leen con rutas
// normales (/storage/XXXX-XXXX) y el núcleo las cataloga igual que en Windows.
import 'dart:io';

import 'package:flutter/services.dart';

import '../idioma/idioma.dart';
import '../nucleo/catalogo.dart';

const _canal = MethodChannel('totalteca/unidades');

/// Una unidad montada, como la da Android.
class VolumenAndroid {
  VolumenAndroid.desdeMapa(Map<Object?, Object?> m)
    : ruta = m['ruta']! as String,
      nombre = (m['nombre'] as String?) ?? '',
      uuid = (m['uuid'] as String?) ?? '',
      extraible = m['extraible'] == true,
      principal = m['principal'] == true,
      capacidad = (m['capacidad'] as num?)?.toInt() ?? 0,
      libre = (m['libre'] as num?)?.toInt() ?? 0;

  final String ruta, nombre, uuid;
  final bool extraible, principal;
  final int capacidad, libre;

  /// El número de serie como lo da Windows, para reconocer la misma unidad en los dos sistemas: en FAT32 y exFAT
  /// Android lo escribe «1234-ABCD» y Windows «1234ABCD»; en NTFS Android da los 16 dígitos y Windows los 8 últimos.
  String get serie => serieComoWindows(uuid);
}

String serieComoWindows(String uuid) {
  final s = uuid.replaceAll('-', '').toUpperCase();
  if (!RegExp(r'^[0-9A-F]+$').hasMatch(s)) return s;
  return s.length == 16 ? s.substring(8) : s;
}

/// Las unidades montadas ahora mismo. Deja al núcleo lo que sabe Android de cada una (nombre, número de serie):
/// el núcleo no lo puede leer por sí mismo.
Future<List<VolumenAndroid>> volumenesAndroid() async {
  final r = await _canal.invokeListMethod<Map<Object?, Object?>>('volumenes');
  final lista = [for (final m in r ?? const <Map<Object?, Object?>>[]) VolumenAndroid.desdeMapa(m)];
  Catalogo.ponerPistasVolumenes([for (final v in lista) (v.ruta, v.nombre, v.serie, v.extraible ? 3 : 4, v.extraible)]);
  _ultimos = lista;
  return lista;
}

List<VolumenAndroid> _ultimos = const [];

/// Una ruta de Android como la vería la persona: «/storage/1A2B-3C4D/Fotos/Viajes» → «Almacenamiento USB › Fotos ›
/// Viajes». Usa las unidades de la última consulta; fuera de ellas (o fuera de Android) devuelve la ruta tal cual.
String rutaLegible(String ruta) {
  if (!Platform.isAndroid) return ruta;
  // «/sdcard» (lo que da EXTERNAL_STORAGE, p. ej. la carpeta de los DAT) es la memoria del aparato: sin esto se veía
  // «/sdcard/Documents/TotalTeca/DAT» (APK 36 en el A55).
  final m0 = RegExp(r'^(/sdcard|/mnt/sdcard|/storage/self/primary)(?=/|$)').firstMatch(ruta);
  if (m0 != null) ruta = '/storage/emulated/0${ruta.substring(m0.end)}';
  for (final v in _ultimos) {
    if (v.ruta.isEmpty) continue;
    if (ruta == v.ruta || ruta.startsWith('${v.ruta}/')) {
      final resto = ruta.substring(v.ruta.length).split('/').where((x) => x.isNotEmpty);
      return [v.nombre, ...resto].join(' › ');
    }
  }
  // Unidades que lee TotalTeca por USB («/lector-usb/<id>»): con su etiqueta.
  final m = RegExp(r'^(/lector-usb/[^/]+)(.*)$').firstMatch(ruta);
  if (m != null) {
    final etiqueta = Catalogo.volumen(m[1]!)?.etiqueta ?? '';
    final nombre = etiqueta.isNotEmpty ? etiqueta : tr('Unidad USB');
    return [nombre, ...m[2]!.split('/').where((x) => x.isNotEmpty)].join(' › ');
  }
  return ruta;
}

/// ¿Se pueden leer las unidades? (en Android 11 o posterior, «Acceso a todos los archivos»).
Future<bool> hayPermisoUnidades() async => await _canal.invokeMethod<bool>('permiso') ?? false;

/// Pide el permiso (ventana del sistema o, en Android 11+, sus ajustes). true = concedido.
Future<bool> pedirPermisoUnidades() async => await _canal.invokeMethod<bool>('pedirPermiso') ?? false;

/// Abre los ajustes de almacenamiento de Android (una app no puede expulsar una unidad: se hace allí).
/// Si el aparato tiene la barra de navegación en la pantalla (▢ ○ ‹). Sin ella (botones físicos, como la P605)
/// el menú no ofrece «Solo la barra de navegación a la vista». Lo pone [leerBarraNavegacion] al arrancar.
bool hayBarraNavegacion = true;

Future<void> leerBarraNavegacion() async {
  try {
    hayBarraNavegacion = await _canal.invokeMethod<bool>('barraNavegacion') ?? true;
  } catch (_) {
    hayBarraNavegacion = true;
  }
}

/// Si este aparato puede volver a TotalTeca al conectar una unidad (Android 9 o anterior). Lo pone
/// [volverAlConectarAndroid] al arrancar; el menú solo enseña la opción si es true.
bool puedeVolverAlConectar = false;

/// Activa o quita la vuelta a TotalTeca al montarse una unidad (las tabletas Samsung con Android 5 abren su
/// explorador de archivos encima). Desde Android 10 no se puede y no hace nada.
Future<void> volverAlConectarAndroid(bool activo) async {
  try {
    puedeVolverAlConectar = await _canal.invokeMethod<bool>('volverAlConectar', {'activo': activo}) ?? false;
  } catch (_) {
    puedeVolverAlConectar = false;
  }
}

/// Lleva a donde se puede expulsar: «ajustes» (Almacenamiento), «notificaciones» (la persiana) o «nada».
Future<String> abrirDondeExpulsar() async => await _canal.invokeMethod<String>('expulsar') ?? 'nada';

Future<bool> abrirAjustesAlmacenamiento() async => await _canal.invokeMethod<bool>('ajustes') ?? false;
