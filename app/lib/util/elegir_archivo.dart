// TotalTeca 2026 – elegir archivos para abrir. En Windows, el diálogo de file_selector; en Android, un selector
// propio (MainActivity.kt, canal «totalteca/archivos») que copia el archivo a trozos a la caché con su nombre de
// verdad: el de file_selector lo cargaba entero en memoria (la P600 se cerraba con 50 MB) y lo llamaba «….bin».
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../idioma/idioma.dart';
import 'formato.dart';

const _canal = MethodChannel('totalteca/archivos');

/// Copia en curso de un archivo elegido en Android (bajarlo de Google Drive u otra nube puede tardar).
class CopiaEnCurso {
  const CopiaEnCurso({
    required this.nombre,
    required this.hecho,
    required this.total,
    this.nube,
    this.indice = 0,
    this.cuantos = 1,
  });
  final String nombre;
  final int hecho;

  /// -1 = no se sabe (la app de la nube no lo dice).
  final int total;
  final String? nube;
  final int indice, cuantos;

  double? get fraccion => total > 0 ? (hecho / total).clamp(0.0, 1.0) : null;
}

/// La ventana enseña el progreso mientras no es null (pedido por el usuario tras la APK 38: al abrir un catálogo
/// de Drive no se veía nada mientras se bajaba).
final copiaEnCurso = ValueNotifier<CopiaEnCurso?>(null);

var _avisosPuestos = false;

void _escucharCopias() {
  if (_avisosPuestos) return;
  _avisosPuestos = true;
  _canal.setMethodCallHandler((llamada) async {
    if (llamada.method != 'copiando') return null;
    final m = llamada.arguments;
    if (m is! Map) {
      copiaEnCurso.value = null;
      return null;
    }
    final uri = m['uri'] as String?;
    copiaEnCurso.value = CopiaEnCurso(
      nombre: m['nombre'] as String? ?? '',
      hecho: (m['hecho'] as num?)?.toInt() ?? 0,
      total: (m['total'] as num?)?.toInt() ?? -1,
      nube: uri == null ? null : nubeDeOrigen(uri),
      indice: (m['indice'] as num?)?.toInt() ?? 0,
      cuantos: (m['cuantos'] as num?)?.toInt() ?? 1,
    );
    return null;
  });
}

Future<List<XFile>> _elegirEnAndroid(bool varios) async {
  _escucharCopias();
  final List<Map<Object?, Object?>>? r;
  try {
    r = await _canal.invokeListMethod<Map<Object?, Object?>>('elegir', {'varios': varios});
  } finally {
    copiaEnCurso.value = null;
  }
  return [
    for (final m in r ?? const <Map<Object?, Object?>>[]) XFile(m['ruta']! as String, name: m['nombre'] as String?),
  ];
}

/// Como [openFile] de file_selector.
Future<XFile?> abrirUnArchivo({List<XTypeGroup> acceptedTypeGroups = const [], String? confirmButtonText}) async {
  if (Platform.isAndroid) {
    final l = await _elegirEnAndroid(false);
    return l.isEmpty ? null : l.first;
  }
  return openFile(acceptedTypeGroups: acceptedTypeGroups, confirmButtonText: confirmButtonText);
}

/// Como [openFiles] de file_selector.
Future<List<XFile>> abrirVariosArchivos({List<XTypeGroup> acceptedTypeGroups = const [], String? confirmButtonText}) {
  if (Platform.isAndroid) return _elegirEnAndroid(true);
  return openFiles(acceptedTypeGroups: acceptedTypeGroups, confirmButtonText: confirmButtonText);
}

/// Como [getSaveLocation] de file_selector. En Android, el selector del sistema («Guardar como» en la memoria, la
/// microSD o cualquier nube con su app: Google Drive, OneDrive, Dropbox…): devuelve una ruta local donde escribir y,
/// después de escribir, hay que llamar a [devolverAlOriginal] con esa ruta para que llegue a su sitio.
Future<FileSaveLocation?> dondeGuardar({
  List<XTypeGroup> acceptedTypeGroups = const [],
  String? initialDirectory,
  String? suggestedName,
  String? confirmButtonText,
}) async {
  if (!Platform.isAndroid) {
    return getSaveLocation(
      acceptedTypeGroups: acceptedTypeGroups,
      initialDirectory: initialDirectory,
      suggestedName: suggestedName,
      confirmButtonText: confirmButtonText,
    );
  }
  // Con la extensión del primer tipo (Android no la añade sola).
  var nombre = suggestedName ?? 'archivo';
  final ext = acceptedTypeGroups.expand((g) => g.extensions ?? const <String>[]).firstOrNull;
  if (ext != null && ext != '*' && !nombre.toLowerCase().endsWith('.${ext.toLowerCase()}')) nombre = '$nombre.$ext';
  final r = await _canal.invokeMapMethod<String, Object?>('crear', {'nombre': nombre, 'tipo': _tipoMime(nombre)});
  if (r == null) return null;
  return FileSaveLocation(r['ruta']! as String);
}

String _tipoMime(String nombre) {
  final ext = nombre.contains('.') ? nombre.substring(nombre.lastIndexOf('.') + 1).toLowerCase() : '';
  return switch (ext) {
    'txt' => 'text/plain',
    'csv' => 'text/csv',
    'html' || 'htm' => 'text/html',
    'rtf' => 'application/rtf',
    'pdf' => 'application/pdf',
    'jpg' || 'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    'xlsx' => 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'docx' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'ods' => 'application/vnd.oasis.opendocument.spreadsheet',
    'odt' => 'application/vnd.oasis.opendocument.text',
    _ => 'application/octet-stream',
  };
}

/// Android: escribe [ruta] (una copia local de [abrirUnArchivo] o [dondeGuardar]) en su original, esté en la
/// memoria, la microSD o una nube. true = hecho; false = no tiene original (o no es Android).
Future<bool> devolverAlOriginal(String ruta) async {
  if (!Platform.isAndroid) return false;
  final hecho = await _canal.invokeMethod<bool>('devolver', {'ruta': ruta}) ?? false;
  if (hecho) {
    // Si el original está en una nube, su app lo sube después y por su cuenta: con poca conexión tarda.
    final uri = await origenDe(ruta);
    final nube = uri == null ? null : nubeDeOrigen(uri);
    _nubeAvisada = nube;
    if (nube != null) {
      avisosGlobales.currentState?.showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 8),
          // Flotante y con icono: detrás de una ventana (p. ej. «Informe creado») pasaba desapercibido.
          behavior: SnackBarBehavior.floating,
          content: Row(
            children: [
              const Icon(Icons.cloud_upload_outlined, color: Colors.white),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  tr('Guardado. {nube} lo está subiendo a la nube: con poca conexión puede tardar unos minutos.', {
                    'nube': nube,
                  }),
                ),
              ),
            ],
          ),
        ),
      );
    }
  }
  return hecho;
}

String? _nubeAvisada;

/// La nube a la que se devolvió el último archivo guardado (null = ninguna), y la olvida. «Guardar» la usa para
/// decir en su propio aviso que se está subiendo: el suyo sustituye al de [devolverAlOriginal] (antes lo tapaba).
String? tomarNubeAvisada() {
  final n = _nubeAvisada;
  _nubeAvisada = null;
  return n;
}

/// Para avisos que no dependen de una pantalla (p. ej. al guardar en la nube).
final avisosGlobales = GlobalKey<ScaffoldMessengerState>();

/// Android: abre el original de [ruta] (en la memoria, la microSD o una nube) con la app que lo entienda.
Future<bool> verOriginal(String ruta) async {
  if (!Platform.isAndroid) return false;
  return await _canal.invokeMethod<bool>('ver', {'ruta': ruta}) ?? false;
}

/// Android: de dónde vino [ruta] (content://…), o null.
Future<String?> origenDe(String ruta) async {
  if (!Platform.isAndroid) return null;
  return _canal.invokeMethod<String>('origen', {'ruta': ruta});
}
