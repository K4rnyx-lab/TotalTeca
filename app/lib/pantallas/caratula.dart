// TotalTeca 2026 – «Guardar carátula…» en Propiedades: la carátula del disco desde Cover Art Archive
// (la misma que se ve, no se guarda en el catálogo) en el tamaño y formato que se elijan.
import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:image/image.dart' as img;
import 'package:totalteca/pantallas/dialogo_movible.dart';
import 'package:material_ui/material_ui.dart';
import '../util/elegir_archivo.dart';
import 'package:path/path.dart' as p;

import '../estado.dart';
import '../util/formato.dart';
import '../idioma/idioma.dart';
import '../util/red.dart';

/// Tamaños que ofrece Cover Art Archive: (sufijo de la dirección, nombre, explicación).
List<(String, String, String)> get tamanosCaratula => [
  ('500', tr('Mediana'), tr('500 píxeles de lado')),
  ('1200', tr('Grande'), tr('1200 píxeles de lado')),
  ('', tr('Original'), tr('tal como se subió a MusicBrainz (puede ser muy grande)')),
];

/// Dirección de la carátula de la edición [idEdicion] en el tamaño [tamano] ('' = original).
String direccionCaratula(String idEdicion, String tamano) =>
    'https://coverartarchive.org/release/$idEdicion/front${tamano.isEmpty ? '' : '-$tamano'}';

/// Pasa la imagen [datos] al formato [formato] ('jpg' o 'png'); si ya lo está, la deja como viene
/// (sin perder calidad). null si no se puede leer la imagen.
Uint8List? convertirCaratula(Uint8List datos, String formato) {
  final esPng = datos.length > 8 && datos[0] == 0x89 && datos[1] == 0x50 && datos[2] == 0x4E && datos[3] == 0x47;
  final esJpg = datos.length > 3 && datos[0] == 0xFF && datos[1] == 0xD8 && datos[2] == 0xFF;
  if ((formato == 'png' && esPng) || (formato == 'jpg' && esJpg)) return datos;
  final imagen = img.decodeImage(datos);
  if (imagen == null) return null;
  return formato == 'png' ? img.encodePng(imagen) : img.encodeJpg(imagen, quality: 95);
}

/// Nombre de archivo sin caracteres que Windows no admite.
String _nombreArchivo(String t) => t.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_').trim();

/// Descarga una imagen (carátula, póster…).
Future<Uint8List> descargarImagen(String url) => _descargar(url);

/// Descarga la imagen [url] y la deja como PNG en la carpeta temporal (para meterla en un informe). null si falla.
Future<({String ruta, int ancho, int alto})?> imagenPngTemporal(String url) async {
  try {
    final datos = await _descargar(url);
    final imagen = img.decodeImage(datos);
    if (imagen == null) return null;
    final dir = Directory(p.join(Directory.systemTemp.path, 'TotalTeca'))..createSync(recursive: true);
    final ruta = p.join(dir.path, 'imagen-${DateTime.now().microsecondsSinceEpoch}.png');
    await File(ruta).writeAsBytes(img.encodePng(imagen));
    return (ruta: ruta, ancho: imagen.width, alto: imagen.height);
  } catch (_) {
    return null;
  }
}

Future<Uint8List> _descargar(String url) async {
  final cliente = await clienteHttp(espera: const Duration(seconds: 10));
  try {
    final pet = await cliente.getUrl(Uri.parse(url));
    pet.headers.set(HttpHeaders.userAgentHeader, 'TotalTeca/1.1.0 (catalogador de discos)');
    final resp = await pet.close().timeout(const Duration(seconds: 60));
    if (resp.statusCode != 200) {
      throw HttpException(
        resp.statusCode == 404
            ? tr('Esa imagen no está en ese tamaño.')
            : tr('Error {statusCode}.', {'statusCode': resp.statusCode}),
      );
    }
    final b = BytesBuilder(copy: false);
    await for (final trozo in resp.timeout(const Duration(seconds: 60))) {
      b.add(trozo);
    }
    return b.takeBytes();
  } finally {
    cliente.close();
  }
}

/// Pregunta el tamaño y el formato, dónde guardarla, y la descarga.
Future<void> guardarCaratula(BuildContext context, EstadoApp e, String idEdicion, String nombre) async {
  // Las opciones de la última vez.
  var tamano = tamanosCaratula.any((x) => x.$1 == e.ajustes.caratulaTamano) ? e.ajustes.caratulaTamano : '1200';
  var formato = e.ajustes.caratulaFormato == 'png' ? 'png' : 'jpg';
  final ok = await mostrarDialogo<bool>(
    context: context,
    builder: (d) => StatefulBuilder(
      builder: (d, ponerEstado) => AlertDialog(
        scrollable: true,
        title: Text(tr('Guardar carátula')),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('Tamaño'), style: Theme.of(d).textTheme.titleSmall),
              RadioGroup<String>(
                groupValue: tamano,
                onChanged: (v) => ponerEstado(() => tamano = v ?? tamano),
                child: Column(
                  children: [
                    for (final (k, t, ayuda) in tamanosCaratula)
                      RadioListTile(dense: true, value: k, title: Text(t), subtitle: Text(ayuda)),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(tr('Formato'), style: Theme.of(d).textTheme.titleSmall),
              RadioGroup<String>(
                groupValue: formato,
                onChanged: (v) => ponerEstado(() => formato = v ?? formato),
                child: Column(
                  children: [
                    RadioListTile(
                      dense: true,
                      value: 'jpg',
                      title: Text('JPG'),
                      subtitle: Text(tr('Ocupa poco; el de casi todas las carátulas')),
                    ),
                    RadioListTile(
                      dense: true,
                      value: 'png',
                      title: Text('PNG'),
                      subtitle: Text(tr('Sin pérdida de calidad al convertirla; ocupa más')),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                tr('Se descarga de Cover Art Archive (hace falta conexión a Internet).'),
                style: Theme.of(d).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr('Cancelar'))),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(tr('Guardar…'))),
        ],
      ),
    ),
  );
  if (ok != true || !context.mounted) return;
  e.ajustes
    ..caratulaTamano = tamano
    ..caratulaFormato = formato
    ..guardar();
  final nombreTam = tamanosCaratula.firstWhere((x) => x.$1 == tamano).$2;
  final carpeta = e.ajustes.carpetaInformes;
  final destino = await dondeGuardar(
    suggestedName: '${_nombreArchivo(nombre.isEmpty ? tr('Carátula') : nombre)} ($nombreTam).$formato',
    initialDirectory: carpeta != null && Directory(carpeta).existsSync() ? carpeta : null,
    acceptedTypeGroups: [
      formato == 'png'
          ? XTypeGroup(label: tr('Imagen PNG'), extensions: ['png'])
          : XTypeGroup(label: tr('Imagen JPG'), extensions: ['jpg', 'jpeg']),
      XTypeGroup(label: tr('Todos los archivos (*.*)'), extensions: ['*']),
    ],
  );
  if (destino == null || !context.mounted) return;
  var ruta = destino.path;
  if (!{'.$formato', if (formato == 'jpg') '.jpeg'}.contains(p.extension(ruta).toLowerCase())) ruta += '.$formato';
  try {
    final datos = await e.enTarea(
      tr('Descargando la carátula…'),
      () => _descargar(direccionCaratula(idEdicion, tamano)),
    );
    final listo = convertirCaratula(datos, formato);
    if (listo == null) throw FormatException(tr('La imagen descargada no se puede leer.'));
    await File(ruta).writeAsBytes(listo);
    await devolverAlOriginal(ruta);
    e.ajustes
      ..carpetaInformes = p.dirname(ruta)
      ..guardar();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(tr('Carátula guardada en «{ruta}».', {'ruta': lugarVisible(ruta)}))));
  } catch (err) {
    if (!context.mounted) return;
    await mostrarDialogo<void>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(tr('No se ha podido guardar la carátula')),
        content: Text(
          err is SocketException || err is HandshakeException
              ? tr('No hay conexión con Cover Art Archive. Comprueba la conexión a Internet y vuelve a intentarlo.')
              : '$err',
        ),
        actions: [FilledButton(onPressed: () => Navigator.pop(d), child: Text(tr('Aceptar')))],
      ),
    );
  }
}

/// Nombre propuesto para la carátula: «Artista - Álbum - Año» (sin lo que falte; [otro] si no hay álbum).
/// Con la primera letra de cada palabra en mayúscula (pedido por el usuario); el resto, como venga.
String nombreCaratula(String artista, String album, String anio, String otro) => mayusculaCadaPalabra(
  album.isEmpty ? otro : [if (artista.isNotEmpty) artista, album, if (anio.isNotEmpty) anio].join(' - '),
);

/// Descarga la carátula de la edición [idEdicion] (500 px) y la deja como PNG en la carpeta temporal, para
/// meterla en un informe. null si no hay conexión o la edición no tiene carátula.
Future<({String ruta, int ancho, int alto})?> caratulaPngTemporal(String idEdicion) async {
  try {
    final datos = await _descargar(direccionCaratula(idEdicion, '500'));
    final imagen = img.decodeImage(datos);
    if (imagen == null) return null;
    final dir = Directory(p.join(Directory.systemTemp.path, 'TotalTeca'))..createSync(recursive: true);
    final ruta = p.join(dir.path, 'caratula-${DateTime.now().microsecondsSinceEpoch}.png');
    await File(ruta).writeAsBytes(img.encodePng(imagen));
    return (ruta: ruta, ancho: imagen.width, alto: imagen.height);
  } catch (_) {
    return null;
  }
}
