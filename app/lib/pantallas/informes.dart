// TotalTeca 2026 – módulo Informes: las tres pestañas del cuadro «Informes» de
// CD Bank como plantillas, en 8 formatos.
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../estado.dart';
import '../nucleo/catalogo.dart';
import '../nucleo/modelos.dart';
import '../util/formato.dart';
import 'acciones.dart';
import 'iconos.dart';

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
  _Tipo(
    'seleccion',
    'Lo que elijas',
    'Uno o varios catálogos, grupos, unidades, carpetas o archivos, marcados con casillas.',
    Icons.checklist,
    'Seleccion',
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

  /// Otros catálogos que se añaden enteros al informe de lo seleccionado.
  final List<String> _otros = [];

  EstadoApp get e => widget.estado;

  @override
  void initState() {
    super.initState();
    if (e.informeSeleccionPedido) {
      e.informeSeleccionPedido = false;
      _tipo = 'seleccion';
    }
  }

  Future<void> _anadirOtro() async {
    final f = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'Catálogos de TotalTeca (*.tteca; *.ttecadb)', extensions: extensionesCatalogo),
        tipoTodos,
      ],
      confirmButtonText: 'Añadir',
    );
    if (f == null || !mounted) return;
    final actual = e.catalogo?.ruta;
    if (actual != null && p.equals(p.canonicalize(f.path), p.canonicalize(actual))) {
      await mostrarError(context, 'Ese catálogo es el que tienes abierto: márcalo en la lista.');
      return;
    }
    if (_otros.any((x) => p.equals(p.canonicalize(x), p.canonicalize(f.path)))) return;
    setState(() => _otros.add(f.path));
  }

  Future<void> _crearSeleccion() async {
    final elementos = e.elementosMarcados();
    if (elementos.isEmpty && _otros.isEmpty) return;
    final ultima = e.ajustes.carpetaInformes;
    final base = '${e.catalogo!.nombre} - Seleccion'.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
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
    final abiertos = <Catalogo>[];
    try {
      await e.enTarea('Creando el informe de lo seleccionado…', () async {
        for (final o in _otros) {
          abiertos.add(await Catalogo.abrir(o));
        }
        await Catalogo.informeSeleccion(
          [e.catalogo!, ...abiertos],
          [...elementos, for (var i = 0; i < abiertos.length; i++) '${i + 1} catalog 0'],
          _formato,
          ruta,
          arbol: _arbol,
        );
      });
    } catch (err) {
      if (mounted) await mostrarError(context, err);
      return;
    } finally {
      for (final c in abiertos) {
        c.cerrar();
      }
    }
    await _terminado(ruta);
  }

  Future<void> _crear() async {
    if (_tipo == 'seleccion') return _crearSeleccion();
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
    await _terminado(ruta);
  }

  Future<void> _terminado(String ruta) async {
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
    final faltaUnidad =
        (_tipo == 'lista' && ubic == null) || (_tipo == 'seleccion' && e.marcados.isEmpty && _otros.isEmpty);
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
                    if (_tipo == 'seleccion') ...[
                      const SizedBox(height: 24),
                      Text('Qué incluir', style: t.titleSmall),
                      const SizedBox(height: 4),
                      Text(
                        'Marca lo que quieras. También puedes marcar en el catálogo con el botón «Seleccionar», '
                        'con Ctrl+clic o con el botón derecho.',
                        style: TextStyle(color: cs.onSurfaceVariant),
                      ),
                      const SizedBox(height: 8),
                      _ListaMarcas(estado: e),
                      const SizedBox(height: 8),
                      for (final o in _otros)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.library_books_outlined),
                          title: Text('Catálogo: ${p.basenameWithoutExtension(o)} (entero)'),
                          subtitle: Text(o, maxLines: 1, overflow: TextOverflow.ellipsis),
                          trailing: IconButton(
                            tooltip: 'Quitar del informe',
                            icon: const Icon(Icons.close),
                            onPressed: () => setState(() => _otros.remove(o)),
                          ),
                        ),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: e.tarea == null ? _anadirOtro : null,
                            icon: const Icon(Icons.library_add_outlined),
                            label: const Text('Añadir otro catálogo…'),
                          ),
                          const SizedBox(width: 8),
                          if (e.marcados.isNotEmpty)
                            TextButton.icon(
                              onPressed: e.quitarMarcas,
                              icon: const Icon(Icons.deselect),
                              label: const Text('Desmarcar todo'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text('Cómo mostrarlo', style: t.titleSmall),
                      const SizedBox(height: 8),
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(value: true, icon: Icon(Icons.account_tree_outlined), label: Text('En árbol')),
                          ButtonSegment(
                            value: false,
                            icon: Icon(Icons.view_list_outlined),
                            label: Text('Lista con columna «Ruta»'),
                          ),
                        ],
                        selected: {_arbol},
                        onSelectionChanged: (v) => setState(() => _arbol = v.first),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Cada catálogo, grupo, unidad y carpeta sale en negrita, con su tipo delante '
                        '(«Catálogo:», «Grupo:», «Unidad:», «Carpeta:») y, en árbol, con sangría por niveles.',
                        style: TextStyle(color: cs.onSurfaceVariant),
                      ),
                    ],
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

/// Lista con casillas del catálogo abierto: el catálogo, sus grupos (con sangría),
/// «Sin grupo» y sus unidades. Está unida a lo marcado en el módulo Catálogo.
class _ListaMarcas extends StatelessWidget {
  const _ListaMarcas({required this.estado});
  final EstadoApp estado;

  @override
  Widget build(BuildContext context) {
    final e = estado;
    final cs = Theme.of(context).colorScheme;
    final filas = <(String, int, IconData, String, Color?)>[];
    filas.add(('r', 0, Icons.library_books_outlined, 'Catálogo: ${e.catalogo?.nombre ?? ''} (entero)', null));
    void unidad(Unidad u, int nivel) => filas.add((
      'u${u.id}',
      nivel,
      iconoSoporte(u.tipoSoporte),
      'Unidad: ${u.nombre}',
      colorSoporte(context, u.tipoSoporte),
    ));
    void grupo(Grupo g, int nivel) {
      filas.add(('g${g.id}', nivel, Icons.folder_special_outlined, 'Grupo: ${g.nombre}', null));
      for (final h in e.gruposHijos(g.id)) {
        grupo(h, nivel + 1);
      }
      for (final u in e.unidadesDeGrupo(g.id)) {
        unidad(u, nivel + 1);
      }
    }

    for (final g in e.gruposHijos(null)) {
      grupo(g, 1);
    }
    final sueltas = e.unidadesSinGrupo();
    if (sueltas.isNotEmpty) {
      filas.add(('s', 1, Icons.inventory_2_outlined, 'Sin grupo', null));
      for (final u in sueltas) {
        unidad(u, 2);
      }
    }
    // Carpetas y archivos marcados en el catálogo (no se listan todos: serían demasiados).
    final sueltos = [
      for (final k in e.marcados)
        if (k.startsWith('c') || k.startsWith('f')) k,
    ];
    for (final k in sueltos) {
      Entrada? x;
      try {
        x = e.catalogo?.entrada(int.parse(k.substring(1)));
      } catch (_) {}
      filas.add((
        k,
        0,
        k.startsWith('c') ? Icons.folder_outlined : Icons.insert_drive_file_outlined,
        '${k.startsWith('c') ? 'Carpeta' : 'Archivo'}: ${x == null ? '?' : e.catalogo!.rutaDe(x.id)}',
        null,
      ));
    }
    return Container(
      height: (filas.length * 34.0 + 8).clamp(80, 320),
      decoration: BoxDecoration(
        border: Border.all(color: cs.outlineVariant),
        borderRadius: BorderRadius.circular(6),
      ),
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 4),
        itemExtent: 34,
        itemCount: filas.length,
        itemBuilder: (context, i) {
          final (clave, nivel, icono, texto, color) = filas[i];
          final marcada = e.marcados.contains(clave);
          return InkWell(
            onTap: () => e.alternarMarca(clave),
            child: Padding(
              padding: EdgeInsets.only(left: 4.0 + nivel * 20, right: 8),
              child: Row(
                children: [
                  Checkbox(value: marcada, onChanged: (_) => e.alternarMarca(clave)),
                  Icon(icono, size: 18, color: color ?? cs.primary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      texto,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: clave.startsWith('f') ? null : FontWeight.w600),
                    ),
                  ),
                  if (clave.startsWith('u'))
                    Text(
                      tamanoLegible(e.unidad(int.parse(clave.substring(1)))?.usado ?? 0),
                      style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
