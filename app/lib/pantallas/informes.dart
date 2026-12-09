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
import '../util/ayuda_raton.dart';
import 'acciones.dart';
import 'adaptable.dart';
import 'catalogo_vista.dart' show ayudaNodo, ayudaEntrada;
import 'iconos.dart';
import 'emoji.dart';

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

/// Formatos de informe (extensión y nombre), en el orden en que se ofrecen.
const formatosInforme = <(String, String)>[
  ('xlsx', 'Excel (.xlsx)'),
  ('docx', 'Word (.docx)'),
  ('txt', 'Texto (.txt)'),
  ('csv', 'CSV'),
  ('html', 'Página web (HTML)'),
  ('rtf', 'RTF'),
  ('ods', 'LibreOffice Calc (.ods)'),
  ('odt', 'LibreOffice Writer (.odt)'),
];

/// Pide dónde guardar un informe (en la última carpeta usada) con el nombre [base] y la extensión
/// de [formato]. Devuelve la ruta (con la extensión puesta) o null si se cancela.
Future<String?> elegirDestinoInforme(EstadoApp e, String base, String formato) async {
  final ultima = e.ajustes.carpetaInformes;
  final destino = await getSaveLocation(
    initialDirectory: ultima != null && Directory(ultima).existsSync() ? ultima : carpetaDocumentos(),
    suggestedName: '${base.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')}.$formato',
    acceptedTypeGroups: [
      XTypeGroup(
        label:
            '${formatosInforme.firstWhere((f) => f.$1 == formato).$2.replaceAll(RegExp(r' \(.*\)$'), '')} (*.$formato)',
        extensions: [formato],
      ),
      tipoTodos,
    ],
    confirmButtonText: 'Crear informe',
  );
  if (destino == null) return null;
  var ruta = destino.path;
  if (p.extension(ruta).toLowerCase() != '.$formato') ruta = '$ruta.$formato';
  return ruta;
}

/// Tras crear un informe: recuerda la carpeta, lo abre (si [abrir]) y muestra «Informe creado».
Future<void> avisarInformeCreado(BuildContext context, EstadoApp e, String ruta, {required bool abrir}) async {
  e.ajustes.carpetaInformes = p.dirname(ruta);
  e.ajustes.guardar();
  if (!context.mounted) return;
  if (abrir) {
    try {
      await abrirConElSistema(ruta);
    } catch (_) {}
  }
  if (!context.mounted) return;
  // Se queda a la vista hasta que la cierres (antes era un aviso que se iba solo).
  await showDialog<void>(
    context: context,
    builder: (d) => AlertDialog(
      scrollable: true,
      icon: const Icono(Icons.check_circle_outline, color: Colors.green),
      title: const Text('Informe creado'),
      content: SelectableText(ruta),
      actions: [
        TextButton.icon(
          icon: const Icono(Icons.folder_open_outlined),
          onPressed: () => mostrarEnCarpeta(ruta),
          label: const Text('Abrir carpeta'),
        ),
        TextButton.icon(
          icon: const Icono(Icons.open_in_new),
          onPressed: () => abrirConElSistema(ruta),
          label: const Text('Abrir informe'),
        ),
        FilledButton(onPressed: () => Navigator.pop(d), child: const Text('Cerrar')),
      ],
    ),
  );
}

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
        XTypeGroup(label: 'Catálogos de TotalTeca (*.tteca)', extensions: extensionesCatalogo),
        tipoTodos,
      ],
      confirmButtonText: 'Añadir',
    );
    if (f == null || !mounted) return;
    if (e.sesionDe(f.path) != null) {
      await mostrarError(context, 'Ese catálogo ya está abierto: márcalo en la lista.');
      return;
    }
    if (_otros.any((x) => p.equals(p.canonicalize(x), p.canonicalize(f.path)))) return;
    setState(() => _otros.add(f.path));
  }

  /// Un catálogo de CD Bank se convierte a TotalTeca (se guarda junto al .cba, o donde elijas)
  /// y se añade entero al informe.
  Future<void> _anadirCba() async {
    final cba = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'Catálogos de CD Bank (*.cba)', extensions: ['cba']),
        tipoTodos,
      ],
      confirmButtonText: 'Convertir y añadir',
    );
    if (cba == null || !mounted) return;
    final ruta = await elegirDestinoCatalogo(
      cba.path,
      carpeta: p.dirname(cba.path),
      boton: 'Guardar el catálogo convertido',
    );
    if (ruta == null || !mounted) return;
    if (File(ruta).existsSync()) {
      await mostrarError(context, '«${p.basename(ruta)}» ya existe. Elige otro nombre.');
      return;
    }
    try {
      await e.enTarea('Convirtiendo ${cba.name}…', () async {
        final c = await Catalogo.abrir(ruta);
        try {
          await c.importarCdBank(cba.path);
          await c.guardar();
          c.cerrar();
        } catch (_) {
          c.cerrar();
          // No se deja a medias un catálogo vacío.
          try {
            File(ruta).deleteSync();
          } catch (_) {}
          rethrow;
        }
      });
    } catch (err) {
      if (mounted) await mostrarError(context, err);
      return;
    }
    if (mounted) setState(() => _otros.add(ruta));
  }

  Future<void> _crearSeleccion() async {
    final elementos = e.elementosMarcados();
    if (elementos.isEmpty && _otros.isEmpty) return;
    final ruta = await elegirDestinoInforme(e, '${e.catalogo!.nombre} - Seleccion', _formato);
    if (ruta == null || !mounted) return;
    final abiertos = <Catalogo>[];
    try {
      await e.enTarea('Creando el informe de lo seleccionado…', () async {
        for (final o in _otros) {
          abiertos.add(await Catalogo.abrir(o));
        }
        await Catalogo.informeSeleccion(
          [for (final s in e.sesiones) s.catalogo!, ...abiertos],
          [...elementos, for (var i = 0; i < abiertos.length; i++) '${e.sesiones.length + i} catalog 0'],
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
    final ruta = await elegirDestinoInforme(e, base, _formato);
    if (ruta == null || !mounted) return;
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

  Future<void> _terminado(String ruta) => avisarInformeCreado(context, e, ruta, abrir: _abrirAlTerminar);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final ubic = e.ubicacion;
    final faltaUnidad = (_tipo == 'lista' && ubic == null) || (_tipo == 'seleccion' && !e.hayMarcas && _otros.isEmpty);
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
                    leading: Icono(x.icono),
                    title: Text(x.titulo),
                    subtitle: Text(x.texto),
                    onTap: () => setState(() => _tipo = x.clave),
                  ),
                ),
              // Los duplicados se buscan y revisan en su propia pantalla; el informe se crea desde allí.
              Card(
                child: ListTile(
                  leading: const Icono(Icons.file_copy_outlined),
                  title: const Text('Duplicados'),
                  subtitle: const Text(
                    'Archivos y carpetas repetidos y el espacio que ocupan de más. '
                    'Se abre la pantalla Duplicados: busca y crea el informe desde allí.',
                  ),
                  trailing: const Icono(Icons.chevron_right),
                  onTap: () => e.verDuplicados(),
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
                        for (final (k, nombre) in formatosInforme)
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
                      // Con varios catálogos abiertos, se elige cuál se ve en la lista (se marcan en todos).
                      if (e.sesiones.length > 1) ...[
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            for (final s in e.sesiones)
                              ChoiceChip(
                                avatar: const Icono(Icons.library_books_outlined, size: 18),
                                label: Text(
                                  '${s.catalogo!.nombre}'
                                  '${s.marcados.isEmpty ? '' : ' (${cuenta(s.marcados.length, 'marcado', 'marcados')})'}',
                                ),
                                selected: identical(s, e.sesion),
                                onSelected: (_) => e.activar(s),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                      ],
                      _ListaMarcas(
                        // Al cambiar de catálogo, la lista empieza de nuevo (sus claves son de cada catálogo).
                        key: ObjectKey(e.sesion),
                        estado: e,
                        alAnadirCatalogo: _anadirOtro,
                        alAnadirCba: _anadirCba,
                      ),
                      const SizedBox(height: 8),
                      for (final o in _otros)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icono(Icons.library_books_outlined),
                          title: Text('Catálogo: ${p.basenameWithoutExtension(o)} (entero)'),
                          subtitle: Text(o, maxLines: 1, overflow: TextOverflow.ellipsis),
                          trailing: IconButton(
                            tooltip: 'Quitar del informe',
                            icon: const Icono(Icons.close),
                            onPressed: () => setState(() => _otros.remove(o)),
                          ),
                        ),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: e.tarea == null ? _anadirOtro : null,
                            icon: const Icono(Icons.library_add_outlined),
                            label: const Text('Añadir otro catálogo…'),
                          ),
                          const SizedBox(width: 8),
                          if (e.hayMarcas)
                            TextButton.icon(
                              onPressed: e.quitarMarcas,
                              icon: const Icono(Icons.deselect),
                              label: const Text('Desmarcar todo'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text('Cómo mostrarlo', style: t.titleSmall),
                      const SizedBox(height: 8),
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(value: true, icon: Icono(Icons.account_tree_outlined), label: Text('En árbol')),
                          ButtonSegment(
                            value: false,
                            icon: Icono(Icons.view_list_outlined),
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
                        leading: Icono(faltaUnidad ? Icons.info_outline : Icons.folder_outlined),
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
                              icon: Icono(Icons.account_tree_outlined),
                              label: Text('En árbol'),
                            ),
                            ButtonSegment(
                              value: false,
                              icon: Icono(Icons.view_list_outlined),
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
                child: BarraAdaptable(
                  ocultable: true,
                  principal: Text(
                    'Tamaños legibles y caracteres originales (tildes, ñ…) en todos los formatos.',
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                  acciones: [
                    if (_tipo == 'seleccion') ...[
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(minimumSize: const Size(120, 48)),
                        onPressed: !e.hayMarcas && _otros.isEmpty
                            ? null
                            : () => setState(() {
                                e.quitarMarcas();
                                _otros.clear();
                              }),
                        icon: const Icono(Icons.clear_all),
                        label: const Text('Limpiar'),
                      ),
                      const SizedBox(width: 8),
                    ],
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(120, 48)),
                      onPressed: e.verCatalogo,
                      icon: const Icono(Icons.close),
                      label: const Text('Cerrar'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size(200, 48)),
                      onPressed: e.tarea == null && !faltaUnidad ? _crear : null,
                      icon: const Icono(Icons.summarize_outlined),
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
/// Marcar algo marca (o desmarca) también todo lo que lleva dentro; doble clic pliega o
/// despliega; el botón derecho en la lista ofrece añadir otros catálogos.
class _ListaMarcas extends StatefulWidget {
  const _ListaMarcas({super.key, required this.estado, required this.alAnadirCatalogo, required this.alAnadirCba});
  final EstadoApp estado;
  final VoidCallback alAnadirCatalogo, alAnadirCba;
  @override
  State<_ListaMarcas> createState() => _ListaMarcasState();
}

class _Marca {
  const _Marca(
    this.clave,
    this.nivel,
    this.icono,
    this.texto,
    this.color, {
    this.tamano,
    this.tipo = '',
    this.desplegable = false,
    this.suelta = false,
    this.negrita = true,
  });
  final String clave;
  final int nivel;
  final IconData icono;
  final String texto;
  final Color? color;
  final int? tamano;
  final String tipo;

  /// Unidad o carpeta: se despliega para ver (y marcar) lo que tiene dentro.
  final bool desplegable;

  /// Carpeta o archivo marcado en el catálogo que no está a la vista en el árbol.
  final bool suelta;
  final bool negrita;
}

class _ListaMarcasState extends State<_ListaMarcas> {
  /// Grupos plegados (empiezan desplegados) y unidades o carpetas desplegadas (empiezan plegadas).
  final _plegados = <String>{};
  final _abiertos = <String>{};
  final _lados = ScrollController();
  EstadoApp get e => widget.estado;

  static const _alto = 30.0;
  static const _altoLista = 360.0;

  @override
  void dispose() {
    _lados.dispose();
    super.dispose();
  }

  bool _desplegada(_Marca x) => x.desplegable ? _abiertos.contains(x.clave) : !_plegados.contains(x.clave);

  List<_Marca> _todas(BuildContext context) {
    final filas = <_Marca>[_Marca('r', 0, Icons.library_books_outlined, 'Catálogo: ${e.catalogo?.nombre ?? ''}', null)];
    final enArbol = <String>{};
    void entradas(int unidad, int? carpeta, int nivel) {
      for (final x in e.contenido(unidad, carpeta)) {
        final m = _Marca(
          x.esCarpeta ? 'c${x.id}' : 'f${x.id}',
          nivel,
          iconoEntrada(x),
          x.nombre,
          colorIcono(context, x),
          tamano: x.esCarpeta && x.tamano == 0 ? null : x.tamano,
          tipo: x.esCarpeta ? 'Carpeta' : (x.tipo.isEmpty ? tipoDe(x).nombre : x.tipo),
          desplegable: x.esCarpeta,
          negrita: x.esCarpeta,
        );
        filas.add(m);
        enArbol.add(m.clave);
        if (x.esCarpeta && _abiertos.contains(m.clave)) entradas(unidad, x.id, nivel + 1);
      }
    }

    void unidad(Unidad u, int nivel) {
      final m = _Marca(
        'u${u.id}',
        nivel,
        iconoSoporte(u.soporteMostrado),
        'Unidad: ${u.nombre}',
        colorSoporte(context, u.soporteMostrado),
        tamano: u.usado,
        tipo: nombreSoporte(u.soporteMostrado),
        desplegable: true,
      );
      filas.add(m);
      if (_abiertos.contains(m.clave)) entradas(u.id, null, nivel + 1);
    }

    void grupo(Grupo g, int nivel) {
      filas.add(_Marca('g${g.id}', nivel, Icons.folder_special_outlined, 'Grupo: ${g.nombre}', null, tipo: 'Grupo'));
      if (_plegados.contains('g${g.id}')) return;
      for (final h in e.gruposHijos(g.id)) {
        grupo(h, nivel + 1);
      }
      for (final u in e.unidadesDeGrupo(g.id)) {
        unidad(u, nivel + 1);
      }
    }

    if (!_plegados.contains('r')) {
      for (final g in e.gruposHijos(null)) {
        grupo(g, 1);
      }
      final sueltas = e.unidadesSinGrupo();
      if (sueltas.isNotEmpty) {
        filas.add(const _Marca('s', 1, Icons.inventory_2_outlined, 'Sin grupo', null, tipo: 'Grupo'));
        if (!_plegados.contains('s')) {
          for (final u in sueltas) {
            unidad(u, 2);
          }
        }
      }
    }
    // Carpetas y archivos marcados en el catálogo que no están a la vista en el árbol.
    for (final k in e.marcados) {
      if ((!k.startsWith('c') && !k.startsWith('f')) || enArbol.contains(k)) continue;
      String ruta = '?';
      try {
        ruta = e.catalogo!.rutaDe(int.parse(k.substring(1)));
      } catch (_) {}
      filas.add(
        _Marca(
          k,
          0,
          k.startsWith('c') ? Icons.folder_outlined : Icons.insert_drive_file_outlined,
          '${k.startsWith('c') ? 'Carpeta' : 'Archivo'}: $ruta',
          null,
          suelta: true,
          negrita: k.startsWith('c'),
        ),
      );
    }
    return filas;
  }

  /// Índices de lo que hay dentro de la fila [i] y está a la vista (las filas siguientes con más sangría).
  Iterable<int> _dentro(List<_Marca> filas, int i) sync* {
    if (filas[i].suelta) return;
    for (var j = i + 1; j < filas.length && filas[j].nivel > filas[i].nivel && !filas[j].suelta; j++) {
      yield j;
    }
  }

  /// Índices de las filas que contienen a la [i], de la más cercana a la más lejana.
  List<int> _ancestros(List<_Marca> filas, int i) {
    final out = <int>[];
    if (filas[i].suelta) return out;
    var nivel = filas[i].nivel;
    for (var j = i - 1; j >= 0 && nivel > 0; j--) {
      if (filas[j].nivel < nivel) {
        out.add(j);
        nivel = filas[j].nivel;
      }
    }
    return out;
  }

  /// Marcada ella o algo que la contiene (entonces va incluida entera).
  int? _incluidaPor(List<_Marca> filas, int i) {
    if (e.marcados.contains(filas[i].clave)) return i;
    for (final j in _ancestros(filas, i)) {
      if (e.marcados.contains(filas[j].clave)) return j;
    }
    return null;
  }

  void _alternar(List<_Marca> filas, int i) {
    final dentro = [for (final j in _dentro(filas, i)) filas[j].clave];
    if (_incluidaPor(filas, i) == null) {
      // Marcar: basta con ella (lo de dentro va incluido); se quitan las marcas sueltas de dentro.
      e.ponerMarcas(dentro, false);
      e.ponerMarcas([filas[i].clave], true);
      return;
    }
    e.ponerMarcas([filas[i].clave, ...dentro], false);
    final por = _ancestros(filas, i).where((j) => e.marcados.contains(filas[j].clave)).firstOrNull;
    if (por == null) return;
    // Desmarcar algo que iba dentro de una marcada: esa deja de ir entera y se marca por
    // separado todo lo demás que tenía dentro (como con las casillas de Windows).
    final camino = [i, ..._ancestros(filas, i).takeWhile((j) => j != por), por].reversed.toList();
    final poner = <String>[];
    for (var k = 0; k < camino.length - 1; k++) {
      final padre = camino[k], siguiente = camino[k + 1];
      for (final j in _dentro(filas, padre)) {
        if (filas[j].nivel == filas[padre].nivel + 1 && j != siguiente) poner.add(filas[j].clave);
      }
    }
    e.ponerMarcas([filas[por].clave], false);
    e.ponerMarcas(poner, true);
  }

  Future<void> _menu(Offset pos, List<_Marca> filas) async {
    final caja = Overlay.of(context).context.findRenderObject() as RenderBox;
    PopupMenuItem<VoidCallback> item(IconData i, String t, VoidCallback f) => PopupMenuItem(
      value: f,
      child: Row(
        children: [
          Icono(i, size: 20),
          const SizedBox(width: 12),
          Flexible(child: Text(t)),
        ],
      ),
    );
    final f = await showMenu<VoidCallback>(
      context: context,
      // Ancho suficiente para que ningún texto se salga del menú.
      constraints: const BoxConstraints(minWidth: 280, maxWidth: 440),
      position: RelativeRect.fromRect(pos & const Size(1, 1), Offset.zero & caja.size),
      items: [
        item(Icons.library_add_outlined, 'Añadir otro catálogo…', widget.alAnadirCatalogo),
        item(Icons.download_outlined, 'Añadir un catálogo de CD Bank (.cba)…', widget.alAnadirCba),
        const PopupMenuDivider(),
        item(Icons.select_all, 'Marcar todo', () => e.ponerMarcas(['r'], true)),
        item(Icons.deselect, 'Desmarcar todo', e.quitarMarcas),
        item(
          Icons.unfold_less,
          'Plegar todo',
          () => setState(() {
            _abiertos.clear();
            for (final x in filas) {
              if (!x.desplegable && x.clave != 'r' && !x.suelta) _plegados.add(x.clave);
            }
          }),
        ),
        item(Icons.unfold_more, 'Desplegar todos los grupos', () => setState(_plegados.clear)),
      ],
    );
    f?.call();
  }

  /// Lo que se sabe de cada fila (lo mismo que en el catálogo).
  String _ayuda(_Marca x) {
    final id = int.tryParse(x.clave.substring(1));
    try {
      return switch (x.clave[0]) {
        'r' => ayudaNodo(e.sesion, NodoRaiz()),
        's' => ayudaNodo(e.sesion, NodoSinGrupo()),
        'g' => ayudaNodo(e.sesion, NodoGrupo(id!)),
        'u' => ayudaNodo(e.sesion, NodoUnidad(id!)),
        'c' || 'f' => ayudaEntrada(e.sesion, e.catalogo!.entrada(id!)),
        _ => '',
      };
    } catch (_) {
      return '';
    }
  }

  double _ancho(String id, double inicial) => e.ajustes.anchosColumnas['m.$id'] ?? inicial;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final filas = _todas(context);
    final columnas = [('nombre', 'Nombre', 380.0), ('tamano', 'Tamaño', 100.0), ('tipo', 'Tipo', 150.0)];
    final anchoTotal = 8 + columnas.fold<double>(0, (s, c) => s + _ancho(c.$1, c.$3));

    void ajustar(String id) {
      final estilo = DefaultTextStyle.of(context).style.copyWith(fontWeight: FontWeight.w600);
      final escala = MediaQuery.textScalerOf(context);
      double medir(String t) => (TextPainter(
        text: TextSpan(text: t, style: estilo),
        textDirection: TextDirection.ltr,
        textScaler: escala,
        maxLines: 1,
      )..layout()).width;
      var w = 30.0;
      for (final x in filas) {
        final m = switch (id) {
          'nombre' => medir(x.texto) + 4 + x.nivel * 20 + 22 + 40 + 24,
          'tamano' => x.tamano == null ? 0.0 : medir(tamanoLegible(x.tamano!)),
          _ => medir(x.tipo),
        };
        if (m > w) w = m;
      }
      setState(() => e.ajustes.anchosColumnas['m.$id'] = (w + 16).clamp(50, 1200).toDouble());
      e.ajustes.guardar();
    }

    final encabezado = Material(
      color: cs.surfaceContainer,
      child: SizedBox(
        height: 28,
        child: Row(
          children: [
            for (final (id, titulo, inicial) in columnas)
              SizedBox(
                width: _ancho(id, inicial),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Align(
                          alignment: id == 'tamano' ? Alignment.centerRight : Alignment.centerLeft,
                          child: Text(titulo, style: const TextStyle(fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 0,
                      top: 4,
                      bottom: 4,
                      width: 8,
                      child: MouseRegion(
                        cursor: SystemMouseCursors.resizeColumn,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onHorizontalDragUpdate: (d) => setState(
                            () =>
                                e.ajustes.anchosColumnas['m.$id'] = (_ancho(id, inicial) + d.delta.dx).clamp(50, 1200),
                          ),
                          onHorizontalDragEnd: (_) => e.ajustes.guardar(),
                          onDoubleTap: () => ajustar(id),
                          child: Center(child: Container(width: 1, color: cs.outlineVariant)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );

    final lista = Column(
      children: [
        encabezado,
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 2),
            itemExtent: _alto,
            itemCount: filas.length,
            itemBuilder: (context, i) {
              final x = filas[i];
              final por = _incluidaPor(filas, i);
              final heredada = por != null && por != i;
              // Plegada, no se ven sus filas, pero sigue teniendo dentro: se puede volver a desplegar
              // (y lo que estaba desplegado más abajo se recuerda).
              final tieneDentro =
                  !x.suelta && (x.desplegable || _plegados.contains(x.clave) || _dentro(filas, i).isNotEmpty);
              final abierta = _desplegada(x);
              void plegar() => setState(() {
                if (x.desplegable) {
                  abierta ? _abiertos.remove(x.clave) : _abiertos.add(x.clave);
                } else {
                  abierta ? _plegados.add(x.clave) : _plegados.remove(x.clave);
                }
              });
              return AyudaRaton(
                mensaje: _ayuda(x),
                child: InkWell(
                  onTap: () => _alternar(filas, i),
                  onDoubleTap: tieneDentro ? plegar : null,
                  child: Row(
                    children: [
                      SizedBox(
                        width: _ancho('nombre', 380),
                        child: Padding(
                          padding: EdgeInsets.only(left: 4.0 + x.nivel * 20),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 22,
                                child: tieneDentro
                                    ? InkResponse(
                                        radius: 14,
                                        onTap: plegar,
                                        child: Icono(abierta ? Icons.expand_more : Icons.chevron_right, size: 18),
                                      )
                                    : null,
                              ),
                              Tooltip(
                                message: heredada
                                    ? 'Incluido con «${filas[por].texto}». Quita la marca para dejarlo fuera.'
                                    : '',
                                child: Checkbox(
                                  visualDensity: VisualDensity.compact,
                                  tristate: true,
                                  // A medias si no va entera pero hay algo marcado dentro.
                                  value: por != null
                                      ? true
                                      : _dentro(filas, i).any((j) => e.marcados.contains(filas[j].clave))
                                      ? null
                                      : false,
                                  onChanged: (_) => _alternar(filas, i),
                                ),
                              ),
                              Icono(x.icono, size: 18, color: x.color ?? cs.primary),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  x.texto,
                                  maxLines: 1,
                                  softWrap: false,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontWeight: x.negrita ? FontWeight.w600 : null),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(
                        width: _ancho('tamano', 100),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Text(
                            x.tamano == null ? '' : tamanoLegible(x.tamano!),
                            textAlign: TextAlign.right,
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: _ancho('tipo', 150),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Text(
                            x.tipo,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );

    // Alto fijo, como en cualquier lista de Windows: si hay pocas filas, queda espacio en blanco.
    return GestureDetector(
      onSecondaryTapDown: (d) => _menu(d.globalPosition, filas),
      child: Container(
        height: _altoLista,
        decoration: BoxDecoration(
          border: Border.all(color: cs.outlineVariant),
          borderRadius: BorderRadius.circular(6),
        ),
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(
          builder: (context, caja) {
            if (anchoTotal <= caja.maxWidth) return lista;
            return Scrollbar(
              controller: _lados,
              thumbVisibility: true,
              child: SingleChildScrollView(
                controller: _lados,
                scrollDirection: Axis.horizontal,
                child: SizedBox(width: anchoTotal, child: lista),
              ),
            );
          },
        ),
      ),
    );
  }
}
