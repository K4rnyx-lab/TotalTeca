// TotalTeca 2026 – elegir archivos para abrir. En Windows, el diálogo de file_selector; en Android, un selector
// propio (MainActivity.kt, canal «totalteca/archivos») que copia el archivo a trozos a la caché con su nombre de
// verdad: el de file_selector lo cargaba entero en memoria (la P600 se cerraba con 50 MB) y lo llamaba «….bin».
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';

const _canal = MethodChannel('totalteca/archivos');

Future<List<XFile>> _elegirEnAndroid(bool varios) async {
  final r = await _canal.invokeListMethod<Map<Object?, Object?>>('elegir', {'varios': varios});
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
