// TotalTeca 2026 – módulo Informes: las tres pestañas del cuadro «Informes» de
// CD Bank como plantillas, en 8 formatos.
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
  ('html', 'Página web (HTML)'),
  ('xlsx', 'Excel (.xlsx)'),
  ('docx', 'Word (.docx)'),
  ('ods', 'LibreOffice Calc (.ods)'),
  ('odt', 'LibreOffice Writer (.odt)'),
  ('csv', 'CSV'),
  ('rtf', 'RTF'),
  ('txt', 'Texto'),
];

class VistaInformes extends StatefulWidget {
  const VistaInformes({super.key, required this.estado});
  final EstadoApp estado;
  @override
  State<VistaInformes> createState() => _VistaInformesState();
}

class _VistaInformesState extends State<VistaInformes> {
  String _tipo = 'unidades';
  String _formato = 'html';
  bool _recursivo = true;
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
    final destino = await getSaveLocation(
      suggestedName: '$base.$_formato',
      acceptedTypeGroups: [
        XTypeGroup(label: _formatos.firstWhere((f) => f.$1 == _formato).$2, extensions: [_formato]),
      ],
      confirmButtonText: 'Crear informe',
    );
    if (destino == null || !mounted) return;
    var ruta = destino.path;
    if (p.extension(ruta).toLowerCase() != '.$_formato') ruta = '$ruta.$_formato';
    try {
      await e.enTarea(
        'Creando ${tipo.titulo.toLowerCase()}…',
        () => c.informe(_tipo, _formato, ruta, unidad: ubic?.unidad, carpeta: ubic?.carpeta?.id, recursivo: _recursivo),
      );
    } catch (err) {
      if (mounted) await mostrarError(context, err);
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Informe guardado en $ruta'),
          action: SnackBarAction(label: 'Abrir', onPressed: () => abrirConElSistema(ruta)),
        ),
      );
    if (_abrirAlTerminar) {
      try {
        await abrirConElSistema(ruta);
      } catch (_) {}
    }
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
