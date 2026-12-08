// TotalTeca 2026 – módulo Informes: las tres pestañas del cuadro «Informes» de
// CD Bank como plantillas, en 8 formatos.
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../estado.dart';
import 'acciones.dart';

class _Tipo {
  const _Tipo(this.clave, this.titulo, this.texto, this.icono, this.archivo);
  final String clave, titulo, texto, archivo;
  final IconData icono;
}

const _tipos = [
  _Tipo(
    'unidades',
    'Informe por unidades',
    'Una fila por unidad: nombre, soporte, archivos, tamaño, fechas…',
    Icons.storage_outlined,
    'Unidades',
  ),
  _Tipo(
    'lista',
    'Lista de archivos',
    'El contenido de una unidad o carpeta, con o sin subcarpetas.',
    Icons.list_alt_outlined,
    'Lista',
  ),
  _Tipo(
    'espacio',
    'Espacio usado',
    'Cuánto ocupa cada unidad y cuánto queda libre.',
    Icons.pie_chart_outline,
    'Espacio',
  ),
];

const _formatos = <(String, String)>[
  ('xlsx', 'Excel (.xlsx)'),
  ('docx', 'Word (.docx)'),
  ('txt', 'Texto (.txt)'),
  ('csv', 'CSV'),
  ('html', 'Página web (HTML)'),
  ('rtf', 'RTF'),
  ('ods', 'LibreOffice Calc (.ods)'),
  ('odt', 'LibreOffice Writer (.odt)'),
];

class VistaInformes extends StatefulWidget {
  const VistaInformes({super.key, required this.estado});
  final EstadoApp estado;
  @override
  State<VistaInformes> createState() => _VistaInformesState();
}

class _VistaInformesState extends State<VistaInformes> {
  String _tipo = 'unidades';
  String _formato = 'xlsx';
  bool _recursivo = true;
  bool _arbol = true;
  bool _abrirAlTerminar = true;

  EstadoApp get e => widget.estado;

  Future<void> _crear() async {
    final c = e.catalogo!;
    final tipo = _tipos.firstWhere((t) => t.clave == _tipo);
    final ubic = e.ubicacion;
    if (_tipo == 'lista' && ubic == null) return;
    var base = '${c.nombre} - ${tipo.archivo}';
    if (_tipo == 'lista') {
      final u = e.unidad(ubic!.unidad);
      base = '${u?.nombre ?? 'Unidad'}${ubic.carpeta == null ? '' : ' - ${ubic.carpeta!.nombre}'} - Lista';
    }
    base = base.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final ultima = e.ajustes.carpetaInformes;
    final destino = await getSaveLocation(
      initialDirectory: ultima != null && Directory(ultima).existsSync() ? ultima : carpetaDocumentos(),
      suggestedName: '$base.$_formato',
      acceptedTypeGroups: [
        XTypeGroup(
          label:
              '${_formatos.firstWhere((f) => f.$1 == _formato).$2.replaceAll(RegExp(r' \(.*\)$'), '')} (*.$_formato)',
          extensions: [_formato],
        ),
        tipoTodos,
      ],
      confirmButtonText: 'Crear informe',
    );
    if (destino == null || !mounted) return;
    var ruta = destino.path;
    if (p.extension(ruta).toLowerCase() != '.$_formato') ruta = '$ruta.$_formato';
    try {
      await e.enTarea(
        'Creando ${tipo.titulo.toLowerCase()}…',
        () => c.informe(
          _tipo,
          _formato,
          ruta,
          unidad: ubic?.unidad,
          carpeta: ubic?.carpeta?.id,
          recursivo: _recursivo,
          arbol: _arbol,
        ),
      );
    } catch (err) {
      if (mounted) await mostrarError(context, err);
      return;
    }
    e.ajustes.carpetaInformes = p.dirname(ruta);
    e.ajustes.guardar();
    if (!mounted) return;
    if (_abrirAlTerminar) {
      try {
        await abrirConElSistema(ruta);
      } catch (_) {}
    }
    if (!mounted) return;
    // Se queda a la vista hasta que la cierres (antes era un aviso que se iba solo).
    await showDialog<void>(
      context: context,
      builder: (d) => AlertDialog(
        icon: const Icon(Icons.check_circle_outline, color: Colors.green),
        title: const Text('Informe creado'),
        content: SelectableText(ruta),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.folder_open_outlined),
            onPressed: () => mostrarEnCarpeta(ruta),
            label: const Text('Abrir carpeta'),
          ),
          TextButton.icon(
            icon: const Icon(Icons.open_in_new),
            onPressed: () => abrirConElSistema(ruta),
            label: const Text('Abrir informe'),
          ),
          FilledButton(onPressed: () => Navigator.pop(d), child: const Text('Cerrar')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final ubic = e.ubicacion;
    final faltaUnidad = _tipo == 'lista' && ubic == null;
    final listaDe = ubic == null
        ? null
        : ubic.carpeta == null
        ? e.unidad(ubic.unidad)?.nombre ?? ''
        : e.catalogo!.rutaDe(ubic.carpeta!.id);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 330,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Tipo de informe', style: t.titleSmall),
              const SizedBox(height: 8),
              for (final x in _tipos)
                Card(
                  color: _tipo == x.clave ? cs.secondaryContainer : null,
                  child: ListTile(
                    selected: _tipo == x.clave,
                    leading: Icon(x.icono),
                    title: Text(x.titulo),
                    subtitle: Text(x.texto),
                    onTap: () => setState(() => _tipo = x.clave),
                  ),
                ),
            ],
          ),
        ),
        const VerticalDivider(),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text('Formato', style: t.titleSmall),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final (k, nombre) in _formatos)
                          ChoiceChip(
                            label: Text(nombre),
                            selected: _formato == k,
                            onSelected: (_) => setState(() => _formato = k),
                          ),
                      ],
                    ),
                    if (_tipo == 'lista') ...[
                      const SizedBox(height: 24),
                      Text('Qué listar', style: t.titleSmall),
                      const SizedBox(height: 8),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(faltaUnidad ? Icons.info_outline : Icons.folder_outlined),
                        title: Text(
                          faltaUnidad
                              ? 'Elige una unidad o carpeta en el catálogo'
                              : listaDe!.isEmpty
                              ? 'Unidad'
                              : listaDe,
                        ),
                        subtitle: const Text('Se lista lo que tengas abierto en el módulo Catálogo.'),
                        trailing: OutlinedButton(
                          onPressed: () => e.cambiarModulo(Modulo.catalogo),
                          child: const Text('Cambiar…'),
                        ),
                      ),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _recursivo,
                        onChanged: (v) => setState(() => _recursivo = v ?? true),
                        title: const Text('Incluir subcarpetas'),
                        subtitle: const Text('Sin marcar, solo el nivel de la carpeta, como hacía CD Bank.'),
                      ),
                      if (_recursivo) ...[
                        const SizedBox(height: 8),
                        Text('Cómo mostrar las carpetas', style: t.titleSmall),
                        const SizedBox(height: 8),
                        SegmentedButton<bool>(
                          segments: const [
                            ButtonSegment(
                              value: true,
                              icon: Icon(Icons.account_tree_outlined),
                              label: Text('En árbol'),
                            ),
                            ButtonSegment(
                              value: false,
                              icon: Icon(Icons.view_list_outlined),
                              label: Text('Lista con columna «Carpeta»'),
                            ),
                          ],
                          selected: {_arbol},
                          onSelectionChanged: (v) => setState(() => _arbol = v.first),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _formato == 'csv'
                              ? 'En CSV siempre va como lista, con la carpeta de cada archivo en su columna.'
                              : _arbol
                              ? 'Cada carpeta en negrita con el tamaño de todo su contenido y, debajo y con sangría, sus archivos y subcarpetas, por niveles.'
                              : 'Una fila por archivo, con la carpeta a la que pertenece en su propia columna (cómoda para ordenar y filtrar en Excel).',
                          style: TextStyle(color: cs.onSurfaceVariant),
                        ),
                      ],
                    ],
                    const SizedBox(height: 24),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _abrirAlTerminar,
                      onChanged: (v) => setState(() => _abrirAlTerminar = v ?? true),
                      title: const Text('Abrir el informe al terminar'),
                    ),
                  ],
                ),
              ),
              const Divider(),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Tamaños legibles y caracteres originales (tildes, ñ…) en todos los formatos.',
                        style: TextStyle(color: cs.onSurfaceVariant),
                      ),
                    ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size(200, 48)),
                      onPressed: e.tarea == null && !faltaUnidad ? _crear : null,
                      icon: const Icon(Icons.summarize_outlined),
                      label: const Text('Crear informe'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
