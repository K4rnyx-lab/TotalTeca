// TotalTeca 2026 – carpeta «Documentos» del usuario.
//
// En Windows se pregunta al sistema (SHGetFolderPathW, CSIDL_PERSONAL), porque «Documentos» puede
// estar en otro sitio (otra unidad, OneDrive…) y no en %USERPROFILE%\Documents. Si falla, o en otros
// sistemas, se usa la carpeta personal: Documents, Documentos o la propia carpeta.
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:path/path.dart' as p;

String? _documentos;
bool _mirado = false;

/// Carpeta «Documentos» del usuario (o su carpeta personal si no hay). null si no se sabe.
/// Android: copias de seguridad en Documentos › TotalTeca › Copias de seguridad de la memoria del aparato, donde se
/// ven con «Mis archivos». Sin permiso para escribir ahí, en la carpeta de la app en la memoria
/// (Android/data/es.k4rnyx.totalteca/files), que también se ve con un explorador hasta Android 10. Se mira cada vez:
/// el permiso puede darse después de arrancar.
String carpetaCopiasAndroid() {
  final base = Platform.environment['EXTERNAL_STORAGE'] ?? '/storage/emulated/0';
  final docs = p.join(base, 'Documents', 'TotalTeca', 'Copias de seguridad');
  if (_sePuedeEscribir(docs)) return docs;
  return p.join(base, 'Android', 'data', 'es.k4rnyx.totalteca', 'files', 'Copias de seguridad');
}

/// Android: la carpeta de los DAT de juegos, en Documentos › TotalTeca › DAT de la memoria del aparato (se ve con «Mis
/// archivos» y se pueden poner DAT a mano); sin permiso, en la carpeta de la app.
String carpetaDatsAndroid() {
  final base = Platform.environment['EXTERNAL_STORAGE'] ?? '/storage/emulated/0';
  final docs = p.join(base, 'Documents', 'TotalTeca', 'DAT');
  if (_sePuedeEscribir(docs)) return docs;
  return p.join(base, 'Android', 'data', 'es.k4rnyx.totalteca', 'files', 'DAT');
}

bool _sePuedeEscribir(String carpeta) {
  try {
    Directory(carpeta).createSync(recursive: true);
    final prueba = File(p.join(carpeta, '.prueba'))..writeAsStringSync('');
    prueba.deleteSync();
    return true;
  } catch (_) {
    return false;
  }
}

String? carpetaDocumentosUsuario() {
  if (_mirado) return _documentos;
  _mirado = true;
  if (Platform.isWindows) {
    final d = _documentosWindows();
    if (d != null && Directory(d).existsSync()) return _documentos = d;
  }
  final env = Platform.environment;
  final casa = Platform.isWindows ? env['USERPROFILE'] : env['HOME'];
  if (casa == null) return null;
  for (final n in ['Documents', 'Documentos']) {
    final d = p.join(casa, n);
    if (Directory(d).existsSync()) return _documentos = d;
  }
  return _documentos = casa;
}

typedef _SHGetFolderPathC = Int32 Function(IntPtr hwnd, Int32 csidl, IntPtr token, Uint32 flags, Pointer<Utf16> ruta);
typedef _SHGetFolderPathD = int Function(int hwnd, int csidl, int token, int flags, Pointer<Utf16> ruta);

String? _documentosWindows() {
  const csidlPersonal = 0x0005; // «Mis documentos», con su ubicación real si se ha movido.
  const maxPath = 260;
  try {
    final f = DynamicLibrary.open(
      'shell32.dll',
    ).lookupFunction<_SHGetFolderPathC, _SHGetFolderPathD>('SHGetFolderPathW');
    final buf = calloc<Uint16>(maxPath + 1);
    try {
      if (f(0, csidlPersonal, 0, 0, buf.cast<Utf16>()) != 0) return null;
      final r = buf.cast<Utf16>().toDartString();
      return r.isEmpty ? null : r;
    } finally {
      calloc.free(buf);
    }
  } catch (_) {
    return null;
  }
}
