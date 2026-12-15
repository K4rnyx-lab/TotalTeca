// TotalTeca 2026 – exportar los datos de un disco de MusicBrainz (pedido por el usuario el 14/12/2026): todo,
// tal como se ve (carátula, datos y pistas), en los formatos de los informes; o copiar o guardar como texto
// todo o solo lo seleccionado, con las separaciones de la pantalla (tabuladores y saltos de línea).
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../estado.dart';
import '../nucleo/catalogo.dart';
import '../util/formato.dart';
import '../util/musicbrainz.dart';
import '../util/tabla_informe.dart';
import 'acciones.dart' show carpetaDocumentos, mostrarError;
import 'caratula.dart';
import 'emoji.dart';
import 'informes.dart';

/// La tabla con los datos de [discos] (de la misma edición), como en pantalla: datos del disco (con la
/// carátula debajo, si se da) y las pistas de cada disco. [etiqueta] nombra cada disco si hay varios
/// («CD 2 · «Extras»»).
TablaInforme tablaDiscosMB(
  List<DiscoMB> discos, {
  String formato = '',
  String sello = '',
  ({String ruta, int ancho, int alto})? caratula,
  String Function(DiscoMB d)? etiqueta,
}) {
  final d = discos.first;
  final hoy = DateTime.now();
  String dos(int n) => n.toString().padLeft(2, '0');
  final t = TablaInforme(
    titulo: d.nombre,
    subtitulo: 'Datos de MusicBrainz · generado el ${dos(hoy.day)}/${dos(hoy.month)}/${hoy.year} por TotalTeca 2026',
    encabezados: const ['Nº', 'Título', 'Artista', 'Duración'],
    derecha: const [3],
  );
  t.filas.add(FilaInforme(const ['Datos del disco', '', '', ''], negrita: true, imagen: caratula));
  for (final (k, v) in [
    ('Artista', d.artista),
    ('Álbum', d.titulo),
    ('Año', d.anio),
    ('Género', d.genero),
    ('País', d.pais),
    ('Formato', formato),
    ('Sello', sello),
    if (discos.length == 1 && d.discos > 1) ('Disco', '${d.disco} de ${d.discos}'),
    ('Código de barras', d.codigoBarras),
    if (d.idEdicion.isNotEmpty) ('Edición en MusicBrainz', 'https://musicbrainz.org/release/${d.idEdicion}'),
  ]) {
    if (v.isNotEmpty) t.fila([k, v, '', '']);
  }
  var pistas = 0, ms = 0;
  for (final x in discos) {
    final nombre = discos.length > 1 ? (etiqueta?.call(x) ?? 'CD ${x.disco}') : 'Pistas';
    t.fila([nombre, '', '', ''], negrita: true);
    for (final p in x.pistas) {
      t.fila([
        p.numero.toString().padLeft(2, '0'),
        p.titulo,
        p.artista.isNotEmpty && p.artista != x.artista ? p.artista : '',
        p.ms > 0 ? duracionLegible(p.ms) : '—',
      ]);
      pistas++;
      ms += p.ms > 0 ? p.ms : 0;
    }
  }
  t.totales = ['', 'Total: ${cuenta(pistas, 'pista', 'pistas')}', '', duracionLegible(ms)];
  return t;
}

/// Último formato elegido al exportar un disco (mientras el programa está abierto).
String _formatoDisco = 'docx';

/// Exporta los datos de [discos] como informe: elige el formato (y si lleva la carátula), dónde guardarlo,
/// y lo crea (y lo abre, si así está en las opciones de Informes).
Future<void> exportarDiscosMB(
  BuildContext context,
  EstadoApp e,
  List<DiscoMB> discos, {
  String formato = '',
  String sello = '',
  String Function(DiscoMB d)? etiqueta,
}) async {
  if (discos.isEmpty) return;
  var elegido = _formatoDisco;
  var conCaratula = true;
  final ok = await showDialog<bool>(
    context: context,
    builder: (dc) => StatefulBuilder(
      builder: (dc, ponerEstado) {
        final admiteImagen =
            discos.first.idEdicion.isNotEmpty && const {'docx', 'odt', 'rtf', 'html'}.contains(elegido);
        return AlertDialog(
          scrollable: true,
          title: const Text('Exportar los datos del disco'),
          content: SizedBox(
            width: 560,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Todo lo que se ve: datos del disco y lista de pistas. Elige el formato:'),
                const SizedBox(height: 10),
                FilaFormatos(formato: elegido, alCambiar: (k) => ponerEstado(() => elegido = k)),
                const SizedBox(height: 8),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: admiteImagen && conCaratula,
                  onChanged: admiteImagen ? (v) => ponerEstado(() => conCaratula = v ?? true) : null,
                  title: const Text('Con la carátula'),
                  subtitle: Text(
                    admiteImagen
                        ? 'Se descarga de Cover Art Archive (hace falta conexión a Internet).'
                        : discos.first.idEdicion.isEmpty
                        ? 'Este disco no tiene datos de MusicBrainz, así que no hay carátula.'
                        : 'Solo en Word, LibreOffice Writer, RTF y página web.',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dc, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(dc, true), child: const Text('Exportar…')),
          ],
        );
      },
    ),
  );
  if (ok != true || !context.mounted) return;
  _formatoDisco = elegido;
  final ruta = await elegirDestinoInforme(e, discos.first.nombreUnidad, elegido);
  if (ruta == null || !context.mounted) return;
  ({String ruta, int ancho, int alto})? imagen;
  try {
    await e.enTarea('Creando el informe…', () async {
      if (conCaratula && discos.first.idEdicion.isNotEmpty && const {'docx', 'odt', 'rtf', 'html'}.contains(elegido)) {
        imagen = await caratulaPngTemporal(discos.first.idEdicion);
      }
      final t = tablaDiscosMB(discos, formato: formato, sello: sello, caratula: imagen, etiqueta: etiqueta);
      await Catalogo.informeTabla(t.spec, elegido, ruta);
    });
  } catch (err) {
    if (context.mounted) await mostrarError(context, err);
    return;
  } finally {
    final im = imagen;
    if (im != null) {
      try {
        File(im.ruta).deleteSync();
      } catch (_) {}
    }
  }
  if (context.mounted) await avisarInformeCreado(context, e, ruta, abrir: e.ajustes.abrirInforme);
}

/// Guarda [texto] en un archivo .txt (UTF-8 con saltos de línea de Windows, para que el Bloc de notas lo lea bien).
Future<void> guardarComoTexto(BuildContext context, EstadoApp e, String texto, String nombre) async {
  final carpeta = e.ajustes.carpetaInformes;
  final destino = await getSaveLocation(
    initialDirectory: carpeta != null && Directory(carpeta).existsSync() ? carpeta : carpetaDocumentos(),
    suggestedName: '${nombre.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')}.txt',
    acceptedTypeGroups: const [
      XTypeGroup(label: 'Texto (*.txt)', extensions: ['txt']),
      XTypeGroup(label: 'Todos los archivos (*.*)', extensions: ['*']),
    ],
    confirmButtonText: 'Guardar',
  );
  if (destino == null || !context.mounted) return;
  var ruta = destino.path;
  if (p.extension(ruta).toLowerCase() != '.txt') ruta += '.txt';
  try {
    final normal = texto.replaceAll('\r\n', '\n').replaceAll('\n', '\r\n');
    await File(ruta).writeAsString('﻿$normal');
  } catch (err) {
    if (context.mounted) await mostrarError(context, err);
    return;
  }
  if (context.mounted) await avisarInformeCreado(context, e, ruta, abrir: false);
}

/// Botón «Exportar» de las ventanas con datos de un disco de MusicBrainz: exportar todo como informe, copiar
/// todo, copiar lo seleccionado o guardarlo como texto. [seleccion] da el texto seleccionado ahora mismo
/// (ya con tabuladores y saltos de línea, ver TextoSeparado).
class BotonExportarDisco extends StatelessWidget {
  const BotonExportarDisco({
    super.key,
    required this.estado,
    required this.discos,
    required this.seleccion,
    this.formato = '',
    this.sello = '',
    this.etiqueta,
  });
  final EstadoApp estado;
  final List<DiscoMB> Function() discos;
  final String Function() seleccion;
  final String formato, sello;
  final String Function(DiscoMB d)? etiqueta;

  void _avisar(BuildContext context, String texto) => ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(texto)));

  @override
  Widget build(BuildContext context) => MenuAnchor(
    menuChildren: [
      MenuItemButton(
        leadingIcon: const Icono(Icons.description_outlined),
        onPressed: () =>
            exportarDiscosMB(context, estado, discos(), formato: formato, sello: sello, etiqueta: etiqueta),
        child: const Text('Exportar todo (Word, Excel, texto…)…'),
      ),
      MenuItemButton(
        leadingIcon: const Icono(Icons.copy_all_outlined),
        onPressed: () {
          final t = tablaDiscosMB(discos(), formato: formato, sello: sello, etiqueta: etiqueta).texto;
          Clipboard.setData(ClipboardData(text: t));
          _avisar(context, 'Copiado todo: pégalo donde quieras (Ctrl+V).');
        },
        child: const Text('Copiar todo'),
      ),
      const Divider(),
      MenuItemButton(
        leadingIcon: const Icono(Icons.content_copy),
        onPressed: () {
          final s = seleccion();
          if (s.isEmpty) return _avisar(context, 'No hay nada seleccionado: arrastra el ratón sobre el texto.');
          Clipboard.setData(ClipboardData(text: s));
          _avisar(context, 'Copiado lo seleccionado (también se puede con Ctrl+C).');
        },
        child: const Text('Copiar lo seleccionado'),
      ),
      MenuItemButton(
        leadingIcon: const Icono(Icons.save_outlined),
        onPressed: () {
          final s = seleccion();
          if (s.isEmpty) return _avisar(context, 'No hay nada seleccionado: arrastra el ratón sobre el texto.');
          guardarComoTexto(context, estado, s, discos().first.nombreUnidad);
        },
        child: const Text('Guardar lo seleccionado como texto (.txt)…'),
      ),
    ],
    builder: (context, menu, _) => TextButton.icon(
      onPressed: () => menu.isOpen ? menu.close() : menu.open(),
      icon: const Icono(Icons.ios_share),
      label: const Text('Exportar'),
    ),
  );
}
