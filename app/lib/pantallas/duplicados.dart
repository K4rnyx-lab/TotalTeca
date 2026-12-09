// TotalTeca 2026 – pantalla Duplicados: archivos y carpetas repetidos en el catálogo, en grupos
// con el espacio que se liberaría dejando una sola copia, y su informe. Opciones a la izquierda,
// resultados en el centro y botones abajo, como en Buscar.
//
// Solo muestra lo repetido: no borra nada ni del catálogo ni de los discos.

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../estado.dart';
import '../nucleo/catalogo.dart';
import '../nucleo/modelos.dart';
import '../util/ayuda_raton.dart';
import '../util/formato.dart';
import 'acciones.dart';
import 'adaptable.dart';
import 'iconos.dart';
import 'informes.dart' show avisarInformeCreado, elegirDestinoInforme, formatosInforme;
import 'menus.dart' show copiarRuta, irAEntrada;
import 'propiedades.dart';
import 'emoji.dart';

/// Una fila de la lista: un grupo o, con [copia], una de sus copias.
class _Fila {
  const _Fila(this.grupo, [this.copia]);
  final GrupoDuplicados grupo;
  final CopiaDuplicada? copia;

  bool es(_Fila? o) => o != null && identical(o.grupo, grupo) && identical(o.copia, copia);
}

/// Anchos de las columnas fijas (Nombre y Ubicación se reparten el resto).
const _anchoTipo = 170.0, _anchoCopias = 70.0, _anchoTamano = 120.0, _anchoAhorro = 110.0;
const _anchoUnidad = 150.0, _anchoFecha = 140.0, _altoFila = 30.0;

class VistaDuplicados extends StatefulWidget {
  const VistaDuplicados({super.key, required this.estado});
  final EstadoApp estado;
  @override
  State<VistaDuplicados> createState() => _VistaDuplicadosState();
}

class _VistaDuplicadosState extends State<VistaDuplicados> {
  EstadoApp get e => widget.estado;
  BusquedaDuplicados get b => e.duplicados;

  late final _minimo = TextEditingController(text: b.minimo);
  late final _minimoSoloTamano = TextEditingController(text: b.minimoSoloTamano);
  final _scroll = ScrollController();
  final _lados = ScrollController();
  final _foco = FocusNode();
  _Fila? _elegida;

  @override
  void dispose() {
    _minimo.dispose();
    _minimoSoloTamano.dispose();
    _scroll.dispose();
    _lados.dispose();
    _foco.dispose();
    super.dispose();
  }

  /// Bytes de lo escrito (unidades decimales, como los tamaños en pantalla). Vacío = null;
  /// un número no válido = -1.
  static int? _bytes(String t, String unidad) {
    if (t.trim().isEmpty) return null;
    final v = double.tryParse(t.trim().replaceAll(',', '.'));
    if (v == null || v < 0) return -1;
    const f = {'KB': 1000, 'MB': 1000 * 1000, 'GB': 1000 * 1000 * 1000};
    return (v * f[unidad]!).round();
  }

  void _aviso(String texto) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(texto)));

  Future<void> _buscar() async {
    final c = e.catalogo;
    if (c == null) return;
    final que =
        (b.nombreYTamano ? Catalogo.dupNombreYTamano : 0) |
        (b.soloTamano ? Catalogo.dupSoloTamano : 0) |
        (b.carpetas ? Catalogo.dupCarpetas : 0);
    if (que == 0) return _aviso('Elige qué duplicados buscar.');
    b.minimo = _minimo.text;
    b.minimoSoloTamano = _minimoSoloTamano.text;
    final minimo = _bytes(_minimo.text, b.unidadTamano);
    final minimoSoloTamano = _bytes(_minimoSoloTamano.text, 'MB');
    if (minimo == -1 || minimoSoloTamano == -1) return _aviso('Escribe los tamaños con números (por ejemplo, 1,5).');
    final unidades = b.soloAlgunasUnidades
        ? [
            for (final u in e.unidades)
              if (b.unidades.contains(u.id)) u.id,
          ]
        : <int>[];
    if (b.soloAlgunasUnidades && unidades.isEmpty) return _aviso('Marca al menos una unidad, o elige «Todas».');
    try {
      final r = await e.enTarea(
        'Buscando duplicados…',
        () => c.duplicados(
          que: que,
          tamanoMin: minimo,
          tamanoMinSoloTamano: minimoSoloTamano,
          unidades: unidades,
          limite: b.limite,
        ),
      );
      if (!mounted) return;
      setState(() {
        b.resultado = r;
        b.buscado = (que: que, minimo: minimo, minimoSoloTamano: minimoSoloTamano, unidades: unidades);
        b.plegados.clear();
        final grupos = _ordenados(r.grupos);
        _elegida = grupos.isEmpty ? null : _Fila(grupos.first);
      });
      if (_scroll.hasClients) _scroll.jumpTo(0);
      _foco.requestFocus();
    } catch (err) {
      if (mounted) await mostrarError(context, err);
    }
  }

  void _limpiar() => setState(() {
    b.limpiar();
    _minimo.text = b.minimo;
    _minimoSoloTamano.text = b.minimoSoloTamano;
    _elegida = null;
  });

  /// La copia en el catálogo (archivo o carpeta), o un error si ya no está.
  Entrada _entrada(CopiaDuplicada x) => e.catalogo!.entrada(x.entrada);

  Future<void> _mostrar(CopiaDuplicada x) async {
    try {
      await irAEntrada(context, e, _entrada(x));
    } catch (err) {
      if (mounted) await mostrarError(context, 'Esa copia ya no está en el catálogo.\n\n$err');
    }
  }

  Future<void> _conEntrada(CopiaDuplicada x, Future<void> Function(Entrada) f) async {
    try {
      await f(_entrada(x));
    } catch (err) {
      if (mounted) await mostrarError(context, err);
    }
  }

  /// Menú del botón derecho de una copia (sin opciones de borrar: esta pantalla no quita nada).
  Future<void> _menu(CopiaDuplicada x, Offset pos) async {
    PopupMenuItem<VoidCallback> opcion(IconData i, String t, VoidCallback f, [String? atajo]) =>
        PopupMenuItem<VoidCallback>(
          value: f,
          height: 38,
          child: Row(
            children: [
              Icono(i, size: 20),
              const SizedBox(width: 12),
              Expanded(child: Text(t)),
              if (atajo != null) ...[
                const SizedBox(width: 24),
                Text(atajo, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ],
            ],
          ),
        );
    final caja = Overlay.of(context).context.findRenderObject() as RenderBox;
    final f = await showMenu<VoidCallback>(
      context: context,
      position: RelativeRect.fromRect(pos & const Size(1, 1), Offset.zero & caja.size),
      items: [
        opcion(Icons.open_in_new, 'Mostrar en el catálogo', () => _mostrar(x), 'Intro'),
        opcion(Icons.content_copy, 'Copiar ruta', () => _conEntrada(x, (en) async => copiarRuta(context, e, en))),
        const PopupMenuDivider(),
        opcion(
          Icons.info_outline,
          'Propiedades',
          () => _conEntrada(x, (en) => mostrarPropiedadesEntrada(context, e, en)),
          'Alt+Intro',
        ),
      ],
    );
    f?.call();
  }

  Future<void> _crearInforme() async {
    final c = e.catalogo;
    final r = b.resultado;
    final o = b.buscado;
    if (c == null || r == null || o == null) return;
    final crear = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, ponerEstado) {
          final t = Theme.of(d).textTheme;
          final cs = Theme.of(d).colorScheme;
          return AlertDialog(
            scrollable: true,
            icon: const Icono(Icons.summarize_outlined),
            title: const Text('Informe de duplicados'),
            content: SizedBox(
              width: 560,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Con las mismas opciones de la búsqueda: ${cuenta(r.encontrados, 'grupo', 'grupos')}'
                    '${r.encontrados > r.grupos.length ? ' (todos, también los que no se ven en la lista)' : ''}.',
                  ),
                  const SizedBox(height: 16),
                  Text('Formato', style: t.titleSmall),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (k, nombre) in formatosInforme)
                        ChoiceChip(
                          label: Text(nombre),
                          selected: b.formatoInforme == k,
                          onSelected: (_) => ponerEstado(() => b.formatoInforme = k),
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
                        label: Text('Una fila por copia'),
                      ),
                    ],
                    selected: {b.arbolInforme},
                    onSelectionChanged: (v) => ponerEstado(() => b.arbolInforme = v.first),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    b.formatoInforme == 'csv'
                        ? 'En CSV siempre va una fila por copia, con los datos de su grupo en cada fila.'
                        : b.arbolInforme
                        ? 'Cada grupo en negrita (nombre, copias, tamaño y espacio que se liberaría) y, debajo y con '
                              'sangría, cada copia con su unidad, ruta y fecha.'
                        : 'Una fila por copia con los datos de su grupo (cómoda para ordenar y filtrar en Excel).',
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: b.abrirInforme,
                    onChanged: (v) => ponerEstado(() => b.abrirInforme = v ?? true),
                    title: const Text('Abrir el informe al terminar'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancelar')),
              FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Crear informe…')),
            ],
          );
        },
      ),
    );
    if (crear != true || !mounted) return;
    final formato = b.formatoInforme;
    final ruta = await elegirDestinoInforme(e, '${c.nombre} - Duplicados', formato);
    if (ruta == null || !mounted) return;
    try {
      await e.enTarea(
        'Creando el informe de duplicados…',
        () => c.informeDuplicados(
          formato,
          ruta,
          que: o.que,
          tamanoMin: o.minimo,
          tamanoMinSoloTamano: o.minimoSoloTamano,
          unidades: o.unidades,
          arbol: b.arbolInforme,
        ),
      );
    } catch (err) {
      if (mounted) await mostrarError(context, err);
      return;
    }
    if (mounted) await avisarInformeCreado(context, e, ruta, abrir: b.abrirInforme);
  }

  // --- resultados -------------------------------------------------------------

  List<GrupoDuplicados> _ordenados(List<GrupoDuplicados> grupos) {
    final l = [...grupos];
    switch (b.orden) {
      case 'nombre':
        l.sort((a, z) => a.nombre.toLowerCase().compareTo(z.nombre.toLowerCase()));
      case 'copias':
        l.sort((a, z) => z.copias.length.compareTo(a.copias.length));
      case 'tamano':
        l.sort((a, z) => z.tamano.compareTo(a.tamano));
      default:
        break; // el núcleo ya los da de más a menos espacio liberable
    }
    return l;
  }

  List<_Fila> _filas() => [
    for (final g in _ordenados(b.resultado?.grupos ?? const []))
      if (b.plegados.contains(g)) _Fila(g) else ...[_Fila(g), for (final c in g.copias) _Fila(g, c)],
  ];

  void _alternar(GrupoDuplicados g) => setState(() {
    if (!b.plegados.remove(g)) b.plegados.add(g);
    // Si la fila elegida era una copia de un grupo que se pliega, pasa al grupo.
    if (b.plegados.contains(g) && _elegida != null && identical(_elegida!.grupo, g)) _elegida = _Fila(g);
  });

  void _activar(_Fila f) {
    final c = f.copia;
    if (c == null) {
      _alternar(f.grupo);
    } else {
      _mostrar(c);
    }
  }

  void _asegurarVisible(int i) {
    if (!_scroll.hasClients) return;
    final arriba = i * _altoFila;
    final pos = _scroll.position;
    if (arriba < pos.pixels) {
      _scroll.jumpTo(arriba);
    } else if (arriba + _altoFila > pos.pixels + pos.viewportDimension) {
      _scroll.jumpTo((arriba + _altoFila - pos.viewportDimension).clamp(0, pos.maxScrollExtent));
    }
  }

  KeyEventResult _tecla(FocusNode _, KeyEvent ev) {
    if (ev is! KeyDownEvent && ev is! KeyRepeatEvent) return KeyEventResult.ignored;
    final filas = _filas();
    if (filas.isEmpty) return KeyEventResult.ignored;
    final i = filas.indexWhere((f) => f.es(_elegida));
    void ir(int n) {
      final k = n.clamp(0, filas.length - 1);
      setState(() => _elegida = filas[k]);
      _asegurarVisible(k);
    }

    final k = ev.logicalKey;
    final actual = i < 0 ? null : filas[i];
    if (k == LogicalKeyboardKey.arrowDown) {
      ir(i + 1);
    } else if (k == LogicalKeyboardKey.arrowUp) {
      ir(i < 0 ? 0 : i - 1);
    } else if (k == LogicalKeyboardKey.home) {
      ir(0);
    } else if (k == LogicalKeyboardKey.end) {
      ir(filas.length - 1);
    } else if (actual == null) {
      return KeyEventResult.ignored;
    } else if (k == LogicalKeyboardKey.arrowLeft) {
      if (actual.copia != null) {
        ir(filas.indexWhere((f) => identical(f.grupo, actual.grupo) && f.copia == null));
      } else if (!b.plegados.contains(actual.grupo)) {
        _alternar(actual.grupo);
      }
    } else if (k == LogicalKeyboardKey.arrowRight) {
      if (actual.copia == null && b.plegados.contains(actual.grupo)) _alternar(actual.grupo);
    } else if (k == LogicalKeyboardKey.enter && HardwareKeyboard.instance.isAltPressed && actual.copia != null) {
      _conEntrada(actual.copia!, (en) => mostrarPropiedadesEntrada(context, e, en));
    } else if (k == LogicalKeyboardKey.enter) {
      _activar(actual);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  Widget _celda(String texto, double? ancho, {bool derecha = false, TextStyle? estilo}) {
    final t = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Text(
        texto,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        textAlign: derecha ? TextAlign.right : TextAlign.left,
        style: estilo,
      ),
    );
    return ancho == null ? Expanded(child: t) : SizedBox(width: ancho, child: t);
  }

  Widget _encabezado(BuildContext context) {
    const negrita = TextStyle(fontWeight: FontWeight.w600);
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainer,
      child: SizedBox(
        height: 30,
        child: Row(
          children: [
            const SizedBox(width: 8),
            _celda('Nombre', null, estilo: negrita),
            _celda('Tipo', _anchoTipo, estilo: negrita),
            _celda('Copias', _anchoCopias, derecha: true, estilo: negrita),
            _celda('Tamaño', _anchoTamano, derecha: true, estilo: negrita),
            _celda('Se liberaría', _anchoAhorro, derecha: true, estilo: negrita),
            _celda('Unidad', _anchoUnidad, estilo: negrita),
            _celda('Ubicación', null, estilo: negrita),
            _celda('Fecha', _anchoFecha, estilo: negrita),
            const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }

  Widget _fila(BuildContext context, _Fila f) {
    final cs = Theme.of(context).colorScheme;
    final brillo = Theme.of(context).brightness;
    final g = f.grupo;
    final x = f.copia;
    final elegida = f.es(_elegida);
    final carpeta = g.tipo == TipoDuplicado.carpeta;
    final tipo = tipoPorNombre(x?.nombre ?? g.nombre, carpeta: carpeta);
    final tamano = carpeta
        ? '${tamanoLegible(g.tamano)} · ${cuenta(g.archivos, 'archivo', 'archivos')}'
        : tamanoLegible(g.tamano);
    final Widget contenido;
    if (x == null) {
      final plegado = b.plegados.contains(g);
      const negrita = TextStyle(fontWeight: FontWeight.w600);
      contenido = Row(
        children: [
          const SizedBox(width: 8),
          Expanded(
            child: Row(
              children: [
                InkWell(
                  onTap: () => _alternar(g),
                  child: Icono(plegado ? Icons.chevron_right : Icons.expand_more, size: 20),
                ),
                Icono(carpeta ? Icons.folder_copy_outlined : Icons.file_copy_outlined, size: 18, color: cs.primary),
                _celda(g.nombre, null, estilo: negrita),
              ],
            ),
          ),
          _celda(g.tipo.nombre, _anchoTipo),
          _celda(miles(g.copias.length), _anchoCopias, derecha: true, estilo: negrita),
          _celda(tamano, _anchoTamano, derecha: true),
          _celda(tamanoLegible(g.ahorro), _anchoAhorro, derecha: true, estilo: negrita),
          const SizedBox(width: _anchoUnidad),
          const Spacer(),
          const SizedBox(width: _anchoFecha + 8),
        ],
      );
    } else {
      final color = carpeta ? null : tipo.color(brillo);
      contenido = Row(
        children: [
          const SizedBox(width: 8),
          Expanded(
            child: Row(
              children: [
                const SizedBox(width: 38), // sangría: debajo de su grupo
                Icono(tipo.icono, size: 18, color: tipo.color(brillo)),
                _celda(x.nombre, null, estilo: TextStyle(color: color)),
              ],
            ),
          ),
          const SizedBox(width: _anchoTipo + _anchoCopias),
          _celda(tamanoLegible(x.tamano), _anchoTamano, derecha: true),
          const SizedBox(width: _anchoAhorro),
          _celda(x.nombreUnidad, _anchoUnidad),
          _celda(x.ubicacion, null),
          _celda(x.fecha == 0 ? '' : fechaLegible(x.fecha), _anchoFecha),
          const SizedBox(width: 8),
        ],
      );
    }
    Widget fila = Material(
      color: elegida ? cs.secondaryContainer : Colors.transparent,
      child: InkWell(
        onTap: () {
          _foco.requestFocus();
          setState(() => _elegida = f);
        },
        onDoubleTap: () => _activar(f),
        onSecondaryTapDown: x == null
            ? null
            : (d) {
                setState(() => _elegida = f);
                _menu(x, d.globalPosition);
              },
        child: contenido,
      ),
    );
    final ayuda = x != null
        ? '${x.ruta}\nDoble clic para verlo en el catálogo.'
        : [
            '${cuenta(g.copias.length, 'copia', 'copias')} de ${tamanoLegible(g.tamano)}: '
                'se liberarían ${tamanoLegible(g.ahorro)} dejando una sola.',
            if (g.tipo == TipoDuplicado.tamano)
              'Mismo tamaño pero distinto nombre: puede que no sean el mismo archivo; compruébalo.',
          ].join('\n');
    fila = AyudaRaton(mensaje: ayuda, child: fila);
    return fila;
  }

  Widget _resultados(BuildContext context) {
    final r = b.resultado;
    if (r == null) {
      return const Center(
        child: Text('Elige qué buscar y pulsa «Buscar duplicados». Doble clic en una copia para verla en el catálogo.'),
      );
    }
    if (r.grupos.isEmpty) return const Center(child: Text('No hay duplicados con estas opciones.'));
    final filas = _filas();
    return Focus(
      focusNode: _foco,
      onKeyEvent: _tecla,
      child: LayoutBuilder(
        builder: (context, caja) {
          // Nombre y Ubicación necesitan algo de sitio: si la ventana es estrecha, se desplaza a los lados.
          const fijo = 16 + _anchoTipo + _anchoCopias + _anchoTamano + _anchoAhorro + _anchoUnidad + _anchoFecha;
          final ancho = caja.maxWidth < fijo + 400 ? fijo + 400 : caja.maxWidth;
          final lista = SizedBox(
            width: ancho,
            child: Column(
              children: [
                _encabezado(context),
                Expanded(
                  child: ListView.builder(
                    controller: _scroll,
                    itemExtent: _altoFila,
                    itemCount: filas.length,
                    itemBuilder: (context, i) => _fila(context, filas[i]),
                  ),
                ),
              ],
            ),
          );
          if (ancho <= caja.maxWidth) return lista;
          return Scrollbar(
            controller: _lados,
            thumbVisibility: true,
            child: SingleChildScrollView(controller: _lados, scrollDirection: Axis.horizontal, child: lista),
          );
        },
      ),
    );
  }

  // --- pantalla ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final libre = e.tarea == null;
    final r = b.resultado;
    final unidades = [...e.unidades]..sort((a, z) => a.nombre.toLowerCase().compareTo(z.nombre.toLowerCase()));
    final tamanos = [
      for (final u in const ['KB', 'MB', 'GB']) DropdownMenuItem(value: u, child: Text(u)),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 330,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Qué buscar', style: t.titleSmall),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: b.nombreYTamano,
                onChanged: (v) => setState(() => b.nombreYTamano = v ?? false),
                title: const Text('Mismo nombre y tamaño'),
                subtitle: const Text('Sin distinguir mayúsculas ni tildes.'),
              ),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: b.soloTamano,
                onChanged: (v) => setState(() => b.soloTamano = v ?? false),
                title: const Text('Solo mismo tamaño (archivos grandes)'),
                subtitle: const Text('Aunque se llamen distinto: compruébalos antes de borrar nada.'),
              ),
              if (b.soloTamano)
                Padding(
                  padding: const EdgeInsets.only(left: 16, bottom: 8),
                  child: Row(
                    children: [
                      const Text('A partir de'),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 80,
                        child: TextField(
                          controller: _minimoSoloTamano,
                          keyboardType: TextInputType.number,
                          onSubmitted: (_) => _buscar(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text('MB'),
                    ],
                  ),
                ),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: b.carpetas,
                onChanged: (v) => setState(() => b.carpetas = v ?? false),
                title: const Text('Carpetas duplicadas'),
                subtitle: const Text(
                  'Mismo nombre, número de archivos y tamaño total. Sus archivos no se repiten uno a uno.',
                ),
              ),
              const SizedBox(height: 12),
              Text('Tamaño mínimo', style: t.titleSmall),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _minimo,
                      decoration: const InputDecoration(hintText: 'Cualquiera'),
                      keyboardType: TextInputType.number,
                      onSubmitted: (_) => _buscar(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  DropdownButton<String>(
                    value: b.unidadTamano,
                    items: tamanos,
                    onChanged: (v) => setState(() => b.unidadTamano = v ?? 'MB'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Los archivos vacíos (0 bytes) no se cuentan nunca.',
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
              ),
              const SizedBox(height: 16),
              Text('Dónde buscar', style: t.titleSmall),
              RadioGroup<bool>(
                groupValue: b.soloAlgunasUnidades,
                onChanged: (v) => setState(() => b.soloAlgunasUnidades = v ?? false),
                child: const Column(
                  children: [
                    RadioListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: false,
                      title: Text('En todas las unidades'),
                    ),
                    RadioListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: true,
                      title: Text('Solo en estas unidades:'),
                    ),
                  ],
                ),
              ),
              if (b.soloAlgunasUnidades) ...[
                Row(
                  children: [
                    TextButton(
                      onPressed: () => setState(() => b.unidades.addAll(unidades.map((u) => u.id))),
                      child: const Text('Marcar todas'),
                    ),
                    TextButton(onPressed: () => setState(b.unidades.clear), child: const Text('Ninguna')),
                  ],
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280),
                  child: Material(
                    shape: RoundedRectangleBorder(
                      side: BorderSide(color: cs.outlineVariant),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: unidades.isEmpty
                        ? const Padding(padding: EdgeInsets.all(12), child: Text('El catálogo no tiene unidades.'))
                        : ListView(
                            shrinkWrap: true,
                            children: [
                              for (final u in unidades)
                                CheckboxListTile(
                                  dense: true,
                                  controlAffinity: ListTileControlAffinity.leading,
                                  value: b.unidades.contains(u.id),
                                  onChanged: (v) =>
                                      setState(() => v == true ? b.unidades.add(u.id) : b.unidades.remove(u.id)),
                                  secondary: Icono(iconoSoporte(u.tipoSoporte), size: 18),
                                  title: Text(u.nombre, maxLines: 1, overflow: TextOverflow.ellipsis),
                                ),
                            ],
                          ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('Mostrar como máximo'),
                  const SizedBox(width: 8),
                  DropdownButton<int>(
                    value: b.limite,
                    items: const [
                      DropdownMenuItem(value: 1000, child: Text('1.000')),
                      DropdownMenuItem(value: 5000, child: Text('5.000')),
                      DropdownMenuItem(value: 20000, child: Text('20.000')),
                    ],
                    onChanged: (v) => setState(() => b.limite = v ?? 5000),
                  ),
                  const Text(' grupos'),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: cs.surfaceContainer, borderRadius: BorderRadius.circular(8)),
                child: Row(
                  children: [
                    Icono(Icons.info_outline, size: 18, color: cs.onSurfaceVariant),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Esta pantalla solo muestra lo repetido: no borra nada, ni del catálogo ni de los discos.',
                        style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const VerticalDivider(),
        Expanded(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: BarraAdaptable(
                  principal: Text(
                    r == null
                        ? 'Duplicados de ${e.catalogo?.nombre ?? 'el catálogo'}'
                        : r.grupos.isEmpty
                        ? 'Sin duplicados'
                        : '${cuenta(r.grupos.length, 'grupo', 'grupos')} · '
                              '${cuenta(r.copiasDeMas, 'copia de más', 'copias de más')} · '
                              'se liberarían ${tamanoLegible(r.ahorroTotal)}',
                    style: t.titleMedium,
                    overflow: TextOverflow.ellipsis,
                  ),
                  acciones: [
                    if (r != null && r.grupos.isNotEmpty) ...[
                      const Text('Ordenar por '),
                      DropdownButton<String>(
                        value: b.orden,
                        items: const [
                          DropdownMenuItem(value: 'ahorro', child: Text('Espacio que se liberaría')),
                          DropdownMenuItem(value: 'tamano', child: Text('Tamaño')),
                          DropdownMenuItem(value: 'copias', child: Text('Número de copias')),
                          DropdownMenuItem(value: 'nombre', child: Text('Nombre')),
                        ],
                        onChanged: (v) => setState(() => b.orden = v ?? 'ahorro'),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'Desplegar todo',
                        icon: const Icono(Icons.unfold_more),
                        onPressed: () => setState(b.plegados.clear),
                      ),
                      IconButton(
                        tooltip: 'Plegar todo',
                        icon: const Icono(Icons.unfold_less),
                        onPressed: () => setState(() {
                          b.plegados.addAll(r.grupos);
                          if (_elegida != null) _elegida = _Fila(_elegida!.grupo);
                        }),
                      ),
                    ],
                  ],
                  anchoMinimo: 600,
                ),
              ),
              Expanded(child: _resultados(context)),
              const Divider(),
              Padding(
                padding: const EdgeInsets.all(12),
                child: BarraAdaptable(
                  ocultable: r == null || r.encontrados <= r.grupos.length,
                  principal: Text(
                    r == null
                        ? 'Busca archivos y carpetas repetidos en varias unidades o carpetas.'
                        : r.encontrados > r.grupos.length
                        ? 'Se muestran los ${miles(r.grupos.length)} grupos que más espacio liberan de '
                              '${miles(r.encontrados)}; el informe los incluye todos.'
                        : 'Doble clic en una copia para verla en el catálogo.',
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                  acciones: [
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(120, 48)),
                      onPressed: libre && r != null && r.grupos.isNotEmpty ? _crearInforme : null,
                      icon: const Icono(Icons.summarize_outlined),
                      label: const Text('Crear informe…'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(120, 48)),
                      onPressed: _limpiar,
                      icon: const Icono(Icons.clear_all),
                      label: const Text('Limpiar'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(120, 48)),
                      onPressed: e.verCatalogo,
                      icon: const Icono(Icons.close),
                      label: const Text('Cerrar'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size(180, 48)),
                      onPressed: libre ? _buscar : null,
                      icon: const Icono(Icons.find_replace),
                      label: const Text('Buscar duplicados'),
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
