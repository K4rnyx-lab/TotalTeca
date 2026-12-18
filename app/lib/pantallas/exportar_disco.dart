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
  final ok = await mostrarDialogo<bool>(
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
    ],
    builder: (context, menu, _) => TextButton.icon(
      onPressed: () => menu.isOpen ? menu.close() : menu.open(),
      icon: const Icono(Icons.ios_share),
      label: const Text('Exportar'),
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
  String textoImagen = 'Con la imagen',
}) async {
  var elegido = _formatoTabla;
  var conImagen = true;
  final ok = await mostrarDialogo<bool>(
    context: context,
    builder: (dc) => StatefulBuilder(
      builder: (dc, ponerEstado) {
        final admite = imagen != null && const {'docx', 'odt', 'rtf', 'html'}.contains(elegido);
        return AlertDialog(
          scrollable: true,
          title: Text(titulo),
          content: SizedBox(
            width: 560,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Todo lo que se ve. Elige el formato:'),
                const SizedBox(height: 10),
                FilaFormatos(formato: elegido, alCambiar: (k) => ponerEstado(() => elegido = k)),
                if (imagen != null) ...[
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: admite && conImagen,
                    onChanged: admite ? (v) => ponerEstado(() => conImagen = v ?? true) : null,
                    title: Text(textoImagen),
                    subtitle: Text(
                      admite
                          ? 'Se descarga de Internet (hace falta conexión).'
                          : 'Solo en Word, LibreOffice Writer, RTF y página web.',
                    ),
                  ),
                ],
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
  _formatoTabla = elegido;
  final ruta = await elegirDestinoInforme(e, nombreArchivo, elegido);
  if (ruta == null || !context.mounted) return;
  ({String ruta, int ancho, int alto})? im;
  try {
    await e.enTarea('Creando el informe…', () async {
      if (conImagen && imagen != null && const {'docx', 'odt', 'rtf', 'html'}.contains(elegido)) {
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
    this.textoImagen = 'Con la imagen',
  });
  final EstadoApp estado;
  final String titulo, nombreArchivo, textoImagen;
  final TablaInforme Function(({String ruta, int ancho, int alto})? imagen) tabla;
  final Future<({String ruta, int ancho, int alto})?> Function()? imagen;

  @override
  Widget build(BuildContext context) => MenuAnchor(
    menuChildren: [
      MenuItemButton(
        leadingIcon: const Icono(Icons.description_outlined),
        onPressed: () =>
            exportarTabla(context, estado, titulo, nombreArchivo, tabla, imagen: imagen, textoImagen: textoImagen),
        child: const Text('Exportar todo (Word, Excel, texto…)…'),
      ),
      MenuItemButton(
        leadingIcon: const Icono(Icons.copy_all_outlined),
        onPressed: () {
          Clipboard.setData(ClipboardData(text: tabla(null).texto));
          ScaffoldMessenger.maybeOf(context)
            ?..hideCurrentSnackBar()
            ..showSnackBar(const SnackBar(content: Text('Copiado todo: pégalo donde quieras (Ctrl+V).')));
        },
        child: const Text('Copiar todo'),
      ),
    ],
    builder: (context, menu, _) => TextButton.icon(
      onPressed: () => menu.isOpen ? menu.close() : menu.open(),
      icon: const Icono(Icons.ios_share),
      label: const Text('Exportar'),
    ),
  );
}
