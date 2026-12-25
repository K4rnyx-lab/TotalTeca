// TotalTeca 2026 – exportar los datos de un disco de MusicBrainz (pedido por el usuario el 14/12/2026): todo,
// tal como se ve (carátula, datos y pistas), en los formatos de los informes, o copiarlo todo con las separaciones
// de la pantalla (tabuladores y saltos de línea).
import 'dart:io';

import 'package:totalteca/pantallas/dialogo_movible.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../estado.dart';
import '../nucleo/catalogo.dart';
import '../util/formato.dart';
import '../util/musicbrainz.dart';
import '../util/tabla_informe.dart';
import 'acciones.dart' show mostrarError;
import 'caratula.dart';
import 'emoji.dart';
import 'informes.dart';
import '../idioma/idioma.dart';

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
  final t = TablaInforme(
    titulo: d.nombre,
    subtitulo: tr('Datos de MusicBrainz · generado el {fecha} por TotalTeca 2026', {'fecha': fechaDia(hoy)}),
    encabezados: ['Nº', tr('Título'), tr('Artista'), tr('Duración')],
    derecha: [3],
  );
  t.filas.add(FilaInforme([tr('Datos del disco'), '', '', ''], negrita: true, imagen: caratula));
  for (final (k, v) in [
    (tr('Artista'), d.artista),
    (tr('Álbum'), d.titulo),
    (tr('Año'), d.anio),
    (tr('Género'), d.genero),
    (tr('País'), d.pais),
    (tr('Formato'), formato),
    (tr('Sello'), sello),
    if (discos.length == 1 && d.discos > 1) (tr('Disco'), tr('{x} de {x2}', {'x': d.disco, 'x2': d.discos})),
    (tr('Código de barras'), d.codigoBarras),
    if (d.idEdicion.isNotEmpty) (tr('Edición en MusicBrainz'), 'https://musicbrainz.org/release/${d.idEdicion}'),
  ]) {
    if (v.isNotEmpty) t.fila([k, v, '', '']);
  }
  var pistas = 0, ms = 0;
  for (final x in discos) {
    final nombre = discos.length > 1 ? (etiqueta?.call(x) ?? 'CD ${x.disco}') : tr('Pistas');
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
  t.totales = [
    '',
    tr('Total: {x}', {'x': cuenta(pistas, 'pista', 'pistas')}),
    '',
    duracionLegible(ms),
  ];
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
  final ok = await mostrarDialogo<bool>(
    context: context,
    builder: (dc) => StatefulBuilder(
      builder: (dc, ponerEstado) {
        final admiteImagen = discos.first.idEdicion.isNotEmpty && {'docx', 'odt', 'rtf', 'html'}.contains(elegido);
        return AlertDialog(
          scrollable: true,
          title: Text(tr('Exportar los datos del disco')),
          content: SizedBox(
            width: 560,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('Todo lo que se ve: datos del disco y lista de pistas. Elige el formato:')),
                SizedBox(height: 10),
                FilaFormatos(formato: elegido, alCambiar: (k) => ponerEstado(() => elegido = k)),
                SizedBox(height: 8),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: admiteImagen && conCaratula,
                  onChanged: admiteImagen ? (v) => ponerEstado(() => conCaratula = v ?? true) : null,
                  title: Text(tr('Con la carátula')),
                  subtitle: Text(
                    admiteImagen
                        ? tr('Se descarga de Cover Art Archive (hace falta conexión a Internet).')
                        : discos.first.idEdicion.isEmpty
                        ? tr('Este disco no tiene datos de MusicBrainz, así que no hay carátula.')
                        : tr('Solo en Word, LibreOffice Writer, RTF y página web.'),
                  ),
                ),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: e.ajustes.abrirInforme,
                  onChanged: (v) => ponerEstado(
                    () => e.ajustes
                      ..abrirInforme = v ?? false
                      ..guardar(),
                  ),
                  title: Text(tr('Abrir el informe al terminar')),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dc, false), child: Text(tr('Cancelar'))),
            FilledButton(onPressed: () => Navigator.pop(dc, true), child: Text(tr('Exportar…'))),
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
    await e.enTarea(tr('Creando el informe…'), () async {
      if (conCaratula && discos.first.idEdicion.isNotEmpty && {'docx', 'odt', 'rtf', 'html'}.contains(elegido)) {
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

/// Botón «Exportar» de las ventanas con datos de un disco de MusicBrainz: exportar todo como informe o copiar
/// todo. Para una parte basta seleccionarla y Ctrl+C (decidido por el usuario el 15/12/2026: al pulsar el botón se
/// perdía la selección).
class BotonExportarDisco extends StatelessWidget {
  const BotonExportarDisco({
    super.key,
    required this.estado,
    required this.discos,
    this.formato = '',
    this.sello = '',
    this.etiqueta,
  });
  final EstadoApp estado;
  final List<DiscoMB> Function() discos;
  final String formato, sello;
  final String Function(DiscoMB d)? etiqueta;

  void _avisar(BuildContext context, String texto) => ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(texto)));

  @override
  Widget build(BuildContext context) => MenuAnchor(
    menuChildren: [
      MenuItemButton(
        leadingIcon: Icono(Icons.description_outlined),
        onPressed: () =>
            exportarDiscosMB(context, estado, discos(), formato: formato, sello: sello, etiqueta: etiqueta),
        child: Text(tr('Exportar todo (Word, Excel, texto…)…')),
      ),
      MenuItemButton(
        leadingIcon: Icono(Icons.copy_all_outlined),
        onPressed: () {
          final t = tablaDiscosMB(discos(), formato: formato, sello: sello, etiqueta: etiqueta).texto;
          Clipboard.setData(ClipboardData(text: t));
          _avisar(context, tr('Copiado todo: pégalo donde quieras (Ctrl+V).'));
        },
        child: Text(tr('Copiar todo')),
      ),
    ],
    builder: (context, menu, _) => TextButton.icon(
      onPressed: () => menu.isOpen ? menu.close() : menu.open(),
      icon: Icono(Icons.ios_share),
      label: Text(tr('Exportar')),
    ),
  );
}

/// Último formato elegido al exportar otras tablas (comparación con una carpeta, película…).
String _formatoTabla = 'docx';

/// Exporta una tabla hecha por la ventana como informe: elige el formato y dónde guardarlo, la crea y la abre
/// (si así está en las opciones de Informes). [imagen], si se da, descarga la imagen que va dentro (solo en
/// Word, Writer, RTF y página web) y la tabla la recibe en [tabla].
Future<void> exportarTabla(
  BuildContext context,
  EstadoApp e,
  String titulo,
  String nombreArchivo,
  TablaInforme Function(({String ruta, int ancho, int alto})? imagen) tabla, {
  Future<({String ruta, int ancho, int alto})?> Function()? imagen,
  String? textoImagen,
}) async {
  textoImagen ??= tr('Con la imagen');
  var elegido = _formatoTabla;
  var conImagen = true;
  final ok = await mostrarDialogo<bool>(
    context: context,
    builder: (dc) => StatefulBuilder(
      builder: (dc, ponerEstado) {
        final admite = imagen != null && {'docx', 'odt', 'rtf', 'html'}.contains(elegido);
        return AlertDialog(
          scrollable: true,
          title: Text(titulo),
          content: SizedBox(
            width: 560,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('Todo lo que se ve. Elige el formato:')),
                SizedBox(height: 10),
                FilaFormatos(formato: elegido, alCambiar: (k) => ponerEstado(() => elegido = k)),
                if (imagen != null) ...[
                  SizedBox(height: 8),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: admite && conImagen,
                    onChanged: admite ? (v) => ponerEstado(() => conImagen = v ?? true) : null,
                    title: Text(textoImagen!),
                    subtitle: Text(
                      admite
                          ? tr('Se descarga de Internet (hace falta conexión).')
                          : tr('Solo en Word, LibreOffice Writer, RTF y página web.'),
                    ),
                  ),
                ],
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: e.ajustes.abrirInforme,
                  onChanged: (v) => ponerEstado(
                    () => e.ajustes
                      ..abrirInforme = v ?? false
                      ..guardar(),
                  ),
                  title: Text(tr('Abrir el informe al terminar')),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dc, false), child: Text(tr('Cancelar'))),
            FilledButton(onPressed: () => Navigator.pop(dc, true), child: Text(tr('Exportar…'))),
          ],
        );
      },
    ),
  );
  if (ok != true || !context.mounted) return;
  _formatoTabla = elegido;
  final ruta = await elegirDestinoInforme(e, nombreArchivo, elegido);
  if (ruta == null || !context.mounted) return;
  ({String ruta, int ancho, int alto})? im;
  try {
    await e.enTarea(tr('Creando el informe…'), () async {
      if (conImagen && imagen != null && {'docx', 'odt', 'rtf', 'html'}.contains(elegido)) {
        try {
          im = await imagen();
        } catch (_) {
          im = null;
        }
      }
      await Catalogo.informeTabla(tabla(im).spec, elegido, ruta);
    });
  } catch (err) {
    if (context.mounted) await mostrarError(context, err);
    return;
  } finally {
    final x = im;
    if (x != null) {
      try {
        File(x.ruta).deleteSync();
      } catch (_) {}
    }
  }
  if (context.mounted) await avisarInformeCreado(context, e, ruta, abrir: e.ajustes.abrirInforme);
}

/// Botón «Exportar» (exportar todo como informe o copiar todo) para una tabla cualquiera.
class BotonExportarTabla extends StatelessWidget {
  const BotonExportarTabla({
    super.key,
    required this.estado,
    required this.titulo,
    required this.nombreArchivo,
    required this.tabla,
    this.imagen,
    this.textoImagen,
  });
  final EstadoApp estado;
  final String titulo, nombreArchivo;
  final String? textoImagen;
  final TablaInforme Function(({String ruta, int ancho, int alto})? imagen) tabla;
  final Future<({String ruta, int ancho, int alto})?> Function()? imagen;

  @override
  Widget build(BuildContext context) => MenuAnchor(
    menuChildren: [
      MenuItemButton(
        leadingIcon: const Icono(Icons.description_outlined),
        onPressed: () =>
            exportarTabla(context, estado, titulo, nombreArchivo, tabla, imagen: imagen, textoImagen: textoImagen),
        child: Text(tr('Exportar todo (Word, Excel, texto…)…')),
      ),
      MenuItemButton(
        leadingIcon: const Icono(Icons.copy_all_outlined),
        onPressed: () {
          Clipboard.setData(ClipboardData(text: tabla(null).texto));
          ScaffoldMessenger.maybeOf(context)
            ?..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(tr('Copiado todo: pégalo donde quieras (Ctrl+V).'))));
        },
        child: Text(tr('Copiar todo')),
      ),
    ],
    builder: (context, menu, _) => TextButton.icon(
      onPressed: () => menu.isOpen ? menu.close() : menu.open(),
      icon: const Icono(Icons.ios_share),
      label: Text(tr('Exportar')),
    ),
  );
}
