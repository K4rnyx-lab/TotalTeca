// TotalTeca 2026 – iconos por tipo de soporte y de archivo.
import 'package:material_ui/material_ui.dart';

import '../nucleo/modelos.dart';

const colorCarpeta = Color(0xFFD69E2E);

/// Tipos de soporte del catálogo (0 desconocido, 1 CD, 2 DVD, 3 extraíble, 4 disco duro…).
String nombreSoporte(int t) => switch (t) {
  1 => 'CD',
  2 => 'DVD',
  3 => 'Extraíble',
  4 => 'Disco duro',
  _ => 'Unidad',
};

IconData iconoSoporte(int t) => switch (t) {
  1 || 2 => Icons.album_outlined,
  3 => Icons.usb_outlined,
  _ => Icons.storage_outlined,
};

/// Categorías de la búsqueda (las de CD Bank, más juegos).
const categorias = <String, List<String>>{
  'Música': ['mp3', 'flac', 'ogg', 'opus', 'wav', 'wma', 'm4a', 'aac', 'ape', 'mpc', 'wv', 'aiff', 'dsf', 'mid'],
  'Imágenes': ['jpg', 'jpeg', 'png', 'gif', 'bmp', 'tif', 'tiff', 'webp', 'heic', 'psd', 'raw', 'cr2', 'nef', 'svg'],
  'Vídeo': ['avi', 'mkv', 'mp4', 'm4v', 'mov', 'wmv', 'mpg', 'mpeg', 'm2ts', 'ts', 'vob', 'webm', 'flv', '3gp'],
  'Comprimidos': ['zip', 'rar', '7z', 'gz', 'tar', 'bz2', 'xz', 'cab', 'iso', 'img'],
  'Documentos': ['pdf', 'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx', 'odt', 'ods', 'odp', 'rtf', 'epub', 'mobi'],
  'Textos': ['txt', 'nfo', 'diz', 'cue', 'log', 'md', 'csv', 'ini', 'xml', 'json', 'srt'],
  'Código fuente': ['c', 'cpp', 'h', 'hpp', 'cs', 'java', 'py', 'js', 'ts', 'dart', 'pas', 'bas', 'html', 'css'],
  'Ejecutables': ['exe', 'msi', 'bat', 'cmd', 'com', 'dll', 'apk', 'sh'],
  'Juegos y ROMs': [
    'nes',
    'sfc',
    'smc',
    'gb',
    'gbc',
    'gba',
    'n64',
    'z64',
    'v64',
    'nds',
    '3ds',
    'cia',
    'gen',
    'md',
    'smd',
    'sms',
    'gg',
    'pce',
    'a26',
    'lnx',
    'ngp',
    'ws',
    'cso',
    'chd',
    'gcm',
    'rvz',
    'wbfs',
    'xci',
    'nsp',
  ],
};

IconData iconoEntrada(Entrada e) {
  if (e.esCarpeta) return Icons.folder;
  final x = e.extension.toLowerCase();
  if (categorias['Música']!.contains(x)) return Icons.audio_file_outlined;
  if (categorias['Imágenes']!.contains(x)) return Icons.image_outlined;
  if (categorias['Vídeo']!.contains(x)) return Icons.video_file_outlined;
  if (categorias['Comprimidos']!.contains(x)) return Icons.folder_zip_outlined;
  if (categorias['Documentos']!.contains(x) || categorias['Textos']!.contains(x)) return Icons.description_outlined;
  if (categorias['Juegos y ROMs']!.contains(x)) return Icons.sports_esports_outlined;
  if (categorias['Ejecutables']!.contains(x)) return Icons.terminal;
  if (categorias['Código fuente']!.contains(x)) return Icons.code;
  return Icons.insert_drive_file_outlined;
}
