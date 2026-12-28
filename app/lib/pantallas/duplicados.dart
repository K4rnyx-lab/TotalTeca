// TotalTeca 2026 – pantalla Duplicados: archivos y carpetas repetidos en el catálogo, en grupos
// con el espacio que se liberaría dejando una sola copia, y su informe. Opciones a la izquierda,
// resultados en el centro y botones abajo, como en Buscar.
//
// Solo muestra lo repetido: no borra nada ni del catálogo ni de los discos.

import '../util/tactil.dart';
import 'dart:math' as math;

import 'divisor.dart';

import 'package:flutter/services.dart';
import 'package:totalteca/pantallas/dialogo_movible.dart';
import 'package:material_ui/material_ui.dart';

import '../estado.dart';
import '../nucleo/catalogo.dart';
import '../nucleo/modelos.dart';
import '../util/ayuda_raton.dart';
import '../util/formato.dart';
import 'acciones.dart';
import 'adaptable.dart';
import 'campo_archivos.dart';
import 'iconos.dart';
import 'informes.dart' show FilaFormatos, avisarInformeCreado, elegirDestinoInforme;
import 'propiedades.dart';
import 'emoji.dart';
import 'menus.dart';
import 'menu_columnas.dart';
import 'mover_columna.dart';
import 'borde_columna.dart';
import 'catalogo_vista.dart' show anchoJusto;
import '../idioma/idioma.dart';

/// Una fila de la lista: un grupo o, con [copia], una de sus copias.
class _Fila {
  const _Fila(this.grupo, [this.copia]);
  final GrupoDuplicados grupo;
  final CopiaDuplicada? copia;

  bool es(_Fila? o) => o != null && identical(o.grupo, grupo) && identical(o.copia, copia);
}

/// Una opción de «Dónde buscar» (dentro del RadioGroup), en una sola fila con la otra.
class _Opcion extends StatelessWidget {
  const _Opcion({required this.valor, required this.texto});
  final bool valor;
  final String texto;
  @override
  Widget build(BuildContext context) => InkWell(
    // También vale el clic en el texto, no solo en el círculo.
    onTap: () => RadioGroup.maybeOf<bool>(context)?.onChanged(valor),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Radio<bool>(value: valor, visualDensity: _compacto),
        Padding(padding: const EdgeInsets.only(right: 6), child: Text(texto)),
      ],
    ),
  );
}

/// Una columna de la lista: [ancho] inicial y, si se puede ordenar con un clic en el título, [orden].
class _Col {
  const _Col(this.id, this.titulo, this.ancho, {this.derecha = false, this.orden});
  final String id, titulo;
  final double ancho;
  final bool derecha;
  final String? orden;
}

final _columnasPorIdioma = PorIdioma<List<_Col>>(
  () => [
    _Col('nombre', tr('Nombre'), 320, orden: 'nombre'),
    _Col('tipo', tr('Tipo'), 170, orden: 'tipo'),
    _Col('copias', tr('Copias'), 70, derecha: true, orden: 'copias'),
    _Col('tamano', tr('Tamaño'), 120, derecha: true, orden: 'tamano'),
    _Col('ahorro', tr('Se liberaría'), 110, derecha: true, orden: 'ahorro'),
    _Col('unidad', tr('Unidad'), 150, orden: 'unidad'),
    _Col('ubicacion', tr('Ubicación'), 380, orden: 'ubicacion'),
    _Col('fecha', tr('Fecha'), 140, orden: 'fecha'),
  ],
);

List<_Col> get _columnas => _columnasPorIdioma.valor;

/// Alto de cada fila: en táctil, 40 px para el dedo.
double _altoFila(BuildContext context) => esTactil(context) ? 40.0 : 30.0;
const _compacto = VisualDensity(vertical: -4);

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
  late final _archivos = TextEditingController(text: b.archivos);
  final _scroll = ScrollController();
  final _lados = ScrollController();
  final _foco = FocusNode();
  _Fila? _elegida;

  @override
  void dispose() {
    _minimo.dispose();
    _minimoSoloTamano.dispose();
    _archivos.dispose();
    _scroll.dispose();
    _lados.dispose();
    _foco.dispose();
    _plegarOpciones.dispose();
    super.dispose();
  }

  /// Bytes de lo escrito (unidades decimales, como los tamaños en pantalla). Vacío = null;
  /// un número no válido = -1.
  static int? _bytes(String t, String unidad) {
    if (t.trim().isEmpty) return null;
    final v = double.tryParse(enIngles ? t.trim().replaceAll(',', '') : t.trim().replaceAll(',', '.'));
    if (v == null || v < 0) return -1;
    const f = {'KB': 1000, 'MB': 1000 * 1000, 'GB': 1000 * 1000 * 1000};
    return (v * f[unidad]!).round();
  }

  void _aviso(String texto) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(texto)));

  /// Pliega las opciones del móvil al buscar (para ver los resultados).
  final _plegarOpciones = ValueNotifier<int>(0);

  Future<void> _buscar() async {
    _plegarOpciones.value++;
    final c = e.catalogo;
    if (c == null) return;
    final que =
        (b.nombreYTamano ? Catalogo.dupNombreYTamano : 0) |
        (b.soloTamano ? Catalogo.dupSoloTamano : 0) |
        (b.carpetas ? Catalogo.dupCarpetas : 0);
    if (que == 0) return _aviso(tr('Elige qué duplicados buscar.'));
    b.minimo = _minimo.text;
    b.minimoSoloTamano = _minimoSoloTamano.text;
    b.archivos = _archivos.text.trim();
    final minimo = _bytes(_minimo.text, b.unidadTamano);
    final minimoSoloTamano = _bytes(_minimoSoloTamano.text, 'MB');
    if (minimo == -1 || minimoSoloTamano == -1) {
      return _aviso(tr('Escribe los tamaños con números (por ejemplo, 1,5).'));
    }
    final unidades = b.soloAlgunasUnidades
        ? [
            for (final u in e.unidades)
              if (b.unidades.contains(u.id)) u.id,
          ]
        : <int>[];
    if (b.soloAlgunasUnidades && unidades.isEmpty) return _aviso(tr('Marca al menos una unidad, o elige «Todas».'));
    try {
      final r = await e.enTarea(
        tr('Buscando duplicados…'),
        () => c.duplicados(
          que: que,
          tamanoMin: minimo,
          tamanoMinSoloTamano: minimoSoloTamano,
          unidades: unidades,
          limite: b.limite,
          archivos: b.archivos,
        ),
      );
      if (!mounted) return;
      setState(() {
        b.resultado = r;
        b.buscado = (
          que: que,
          minimo: minimo,
          minimoSoloTamano: minimoSoloTamano,
          unidades: unidades,
          archivos: b.archivos,
        );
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
    _archivos.text = b.archivos;
    _elegida = null;
  });

  /// La copia en el catálogo (archivo o carpeta), o un error si ya no está.
  Entrada _entrada(CopiaDuplicada x) => e.catalogo!.entrada(x.entrada);

  Future<void> _mostrar(CopiaDuplicada x) async {
    try {
      await irAEntrada(context, e, _entrada(x));
    } catch (err) {
      if (mounted) await mostrarError(context, tr('Esa copia ya no está en el catálogo.\n\n{err}', {'err': err}));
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
          height: 30,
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
    final f = await menuUnico<VoidCallback>(
      context: context,
      position: RelativeRect.fromRect(pos & const Size(1, 1), Offset.zero & caja.size),
      items: [
        opcion(Icons.open_in_new, tr('Mostrar en el catálogo'), () => _mostrar(x), tr('Intro')),
        opcion(Icons.content_copy, tr('Copiar ruta'), () => _conEntrada(x, (en) async => copiarRuta(context, e, en))),
        const PopupMenuDivider(height: 7),
        opcion(
          Icons.info_outline,
          tr('Propiedades'),
          () => _conEntrada(x, (en) => mostrarPropiedadesEntrada(context, e, en)),
          tr('Alt+Intro'),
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
    final crear = await mostrarDialogo<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, ponerEstado) {
          final t = Theme.of(d).textTheme;
          final cs = Theme.of(d).colorScheme;
          return AlertDialog(
            scrollable: true,
            icon: const Icono(Icons.summarize_outlined),
            title: Text(tr('Informe de duplicados')),
            content: SizedBox(
              width: 560,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr(
                      'Con las mismas opciones de la búsqueda: {x}'
                      '{x2}.',
                      {
                        'x': cuenta(r.encontrados, 'grupo', 'grupos'),
                        'x2': r.encontrados > r.grupos.length
                            ? tr(' (todos, también los que no se ven en la lista)')
                            : '',
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(tr('Formato'), style: t.titleSmall),
                  const SizedBox(height: 8),
                  FilaFormatos(formato: b.formatoInforme, alCambiar: (k) => ponerEstado(() => b.formatoInforme = k)),
                  const SizedBox(height: 16),
                  Text(tr('Cómo mostrarlo'), style: t.titleSmall),
                  const SizedBox(height: 8),
                  SegmentedButton<bool>(
                    // Sin la ✓: así no cambia de ancho al elegir; lo elegido se ve por el color.
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(value: true, icon: Icono(Icons.account_tree_outlined), label: Text(tr('En árbol'))),
                      ButtonSegment(
                        value: false,
                        icon: Icono(Icons.view_list_outlined),
                        label: Text(tr('Una fila por copia')),
                      ),
                    ],
                    selected: {b.arbolInforme},
                    onSelectionChanged: (v) => ponerEstado(() => b.arbolInforme = v.first),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    b.formatoInforme == 'csv'
                        ? tr('En CSV siempre va una fila por copia, con los datos de su grupo en cada fila.')
                        : b.arbolInforme
                        ? tr(
                            'Cada grupo en negrita (nombre, copias, tamaño y espacio que se liberaría) y, debajo y con '
                            'sangría, cada copia con su unidad, ruta y fecha.',
                          )
                        : tr('Una fila por copia con los datos de su grupo (cómoda para ordenar y filtrar en Excel).'),
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: e.ajustes.abrirInforme,
                    onChanged: (v) => ponerEstado(
                      () => e.ajustes
                        ..abrirInforme = v ?? true
                        ..guardar(),
                    ),
                    title: Text(tr('Abrir el informe al terminar')),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr('Cancelar'))),
              FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(tr('Crear informe…'))),
            ],
          );
        },
      ),
    );
    if (crear != true || !mounted) return;
    final formato = b.formatoInforme;
    final ruta = await elegirDestinoInforme(e, tr('{nombre} - Duplicados', {'nombre': c.nombre}), formato);
    if (ruta == null || !mounted) return;
    try {
      await e.enTarea(
        tr('Creando el informe de duplicados…'),
        () => c.informeDuplicados(
          formato,
          ruta,
          que: o.que,
          tamanoMin: o.minimo,
          tamanoMinSoloTamano: o.minimoSoloTamano,
          unidades: o.unidades,
          arbol: b.arbolInforme,
          archivos: o.archivos,
        ),
      );
    } catch (err) {
      if (mounted) await mostrarError(context, err);
      return;
    }
    if (mounted) await avisarInformeCreado(context, e, ruta, abrir: e.ajustes.abrirInforme);
  }

  // --- resultados -------------------------------------------------------------

  /// Órdenes que de entrada van de la A a la Z (los demás, de más a menos o de lo más nuevo a lo más viejo).
  static const _ordenAscendente = {'nombre', 'tipo', 'unidad', 'ubicacion'};

  /// Último orden calculado (con 90.000 grupos no se reordena en cada redibujo).
  Object? _claveOrden;
  List<GrupoDuplicados> _gruposOrdenados = const [];

  /// Copias de cada grupo en el orden de la columna elegida (Unidad, Ubicación, Fecha); si no está, como vienen.
  final Map<GrupoDuplicados, List<CopiaDuplicada>> _copiasOrdenadas = Map.identity();

  List<CopiaDuplicada> _copias(GrupoDuplicados g) => _copiasOrdenadas[g] ?? g.copias;

  void _ordenarPor(String orden) => setState(() {
    b.ordenInverso = b.orden == orden && !b.ordenInverso;
    b.orden = orden;
  });

  List<GrupoDuplicados> _ordenados(List<GrupoDuplicados> grupos) {
    final clave = (grupos, b.orden, b.ordenInverso);
    if (_claveOrden == clave) return _gruposOrdenados;
    final signo = b.ordenInverso ? -1 : 1;
    // Columnas de cada copia: se ordenan las copias de cada grupo y los grupos por su primera copia.
    final int Function(CopiaDuplicada, CopiaDuplicada)? porCopia = switch (b.orden) {
      'unidad' => (a, z) => compararNombres(a.nombreUnidad, z.nombreUnidad),
      'ubicacion' => (a, z) => compararNombres(a.ubicacion, z.ubicacion),
      'fecha' => (a, z) => z.fecha.compareTo(a.fecha),
      _ => null,
    };
    _copiasOrdenadas.clear();
    if (porCopia != null) {
      for (final g in grupos) {
        _copiasOrdenadas[g] = [...g.copias]..sort((a, z) => signo * porCopia(a, z));
      }
    }
    final int Function(GrupoDuplicados, GrupoDuplicados) porGrupo = switch (b.orden) {
      'nombre' => (a, z) => compararNombres(a.nombre, z.nombre),
      'tipo' => (a, z) => compararNombres(a.tipo.nombre, z.tipo.nombre),
      'copias' => (a, z) => z.copias.length.compareTo(a.copias.length),
      'tamano' => (a, z) => z.tamano.compareTo(a.tamano),
      _ when porCopia != null => (a, z) => porCopia(_copias(a).first, _copias(z).first),
      _ => (a, z) => z.ahorro.compareTo(a.ahorro),
    };
    // A igualdad, de más a menos espacio liberable (como los da el núcleo).
    final l = [...grupos]
      ..sort((a, z) {
        final r = signo * porGrupo(a, z);
        return r != 0 ? r : z.ahorro.compareTo(a.ahorro);
      });
    _claveOrden = clave;
    return _gruposOrdenados = l;
  }

  List<_Fila> _filas() => [
    for (final g in _ordenados(b.resultado?.grupos ?? const []))
      if (b.plegados.contains(g)) _Fila(g) else ...[_Fila(g), for (final c in _copias(g)) _Fila(g, c)],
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
    final alto = _altoFila(context);
    final arriba = i * alto;
    final pos = _scroll.position;
    if (arriba < pos.pixels) {
      _scroll.jumpTo(arriba);
    } else if (arriba + alto > pos.pixels + pos.viewportDimension) {
      _scroll.jumpTo((arriba + alto - pos.viewportDimension).clamp(0, pos.maxScrollExtent));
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

  // --- columnas (como en las demás listas: arrastrar la raya, doble clic para ajustar, botón derecho en los
  // títulos para quitar o poner columnas; n265) ---------------------------------------------------------------

  static const _prefijo = 'dup';
  Map<String, double> get _anchos => e.ajustes.anchosColumnas;
  double _ancho(_Col c) => _anchos['$_prefijo.${c.id}'] ?? c.ancho;
  Set<String> get _ocultas => {...?e.ajustes.columnasOcultas[_prefijo]};
  List<_Col> get _visibles {
    final o = _ocultas;
    return [
      for (final (i, c) in _enOrden.indexed)
        if (i == 0 || !o.contains(c.id)) c,
    ];
  }

  /// Las columnas en el orden elegido arrastrando los títulos (pedido por el usuario el 28/12/2026); «Nombre», con
  /// la flecha de plegar, siempre la primera.
  List<_Col> get _enOrden {
    final porId = {for (final c in _columnas) c.id: c};
    final ids = ordenSegun([for (final c in _columnas) c.id], e.ajustes.ordenColumnas[_prefijo]);
    final r = [for (final id in ids) porId[id]!];
    final nombre = r.firstWhere((c) => c.id == 'nombre', orElse: () => r.first);
    return [nombre, ...r.where((c) => !identical(c, nombre))];
  }

  void _guardarOrden(List<String> ids) {
    setState(() => e.ajustes.ordenColumnas[_prefijo] = ids);
    e.ajustes.guardar();
  }

  void _mover(String movida, String junto, bool antes) {
    if (movida == 'nombre') return;
    final ids = [for (final c in _enOrden) c.id];
    _guardarOrden(
      junto == 'nombre'
          ? moverEnLista(ids, movida, junto, antes: false)
          : moverEnLista(ids, movida, junto, antes: antes),
    );
  }

  void _guardarOcultas(Set<String> o) {
    setState(
      () => o.isEmpty ? e.ajustes.columnasOcultas.remove(_prefijo) : e.ajustes.columnasOcultas[_prefijo] = [...o],
    );
    e.ajustes.guardar();
  }

  /// Texto de la columna [id] en la fila [f] (también para ajustar el ancho a lo escrito).
  String _texto(String id, _Fila f) {
    final g = f.grupo;
    final x = f.copia;
    final carpeta = g.tipo == TipoDuplicado.carpeta;
    if (x == null) {
      return switch (id) {
        'nombre' => g.nombre,
        'tipo' => g.tipo.nombre,
        'copias' => miles(g.copias.length),
        'tamano' =>
          carpeta
              ? '${tamanoLegible(g.tamano)} · ${cuenta(g.archivos, 'archivo', 'archivos')}'
              : tamanoLegible(g.tamano),
        'ahorro' => tamanoLegible(g.ahorro),
        _ => '',
      };
    }
    return switch (id) {
      'nombre' => x.nombre,
      'tamano' => tamanoLegible(x.tamano),
      'unidad' => x.nombreUnidad,
      'ubicacion' => x.ubicacion,
      'fecha' => x.fecha == 0 ? '' : fechaLegible(x.fecha),
      _ => '',
    };
  }

  void _ajustar(_Col c) {
    // Con muchísimos grupos se mide lo que hay arriba (las primeras 3.000 filas), para que sea al momento.
    final filas = _filas();
    final w = anchoJusto(context, c.titulo, [for (final f in filas.take(3000)) _texto(c.id, f)], negrita: true);
    // El nombre lleva delante la flecha de plegar y el icono, y las copias van con sangría.
    setState(() => _anchos['$_prefijo.${c.id}'] = (w + (c.id == 'nombre' ? 64 : 0)).clamp(40, 1200).toDouble());
    e.ajustes.guardar();
  }

  void _menuColumnas(Offset pos) => menuColumnas(
    context,
    pos,
    columnas: [for (final c in _enOrden) (c.id, c.titulo)],
    ocultas: _ocultas,
    alCambiar: (id, v) => _guardarOcultas(v ? (_ocultas..remove(id)) : (_ocultas..add(id))),
    alAjustarTodas: () {
      for (final c in _visibles) {
        _ajustar(c);
      }
    },
    alAnchosIniciales: () {
      setState(() => _anchos.removeWhere((k, _) => k.startsWith('$_prefijo.')));
      e.ajustes.guardar();
    },
    alMostrarTodas: () => _guardarOcultas({}),
    alCambiarOrden: () async {
      final r = await ordenarColumnas(
        context,
        columnas: [for (final c in _enOrden.skip(1)) (c.id, c.titulo)],
        inicial: [for (final c in _columnas.skip(1)) c.id],
      );
      if (r != null && mounted) _guardarOrden([_enOrden.first.id, ...r]);
    },
  );

  Widget _borde(_Col c, {bool conRaya = true}) => BordeColumna(
    conRaya: conRaya,
    ancho: _ancho(c),
    alCambiar: (w) => setState(() => _anchos['$_prefijo.${c.id}'] = w.clamp(40, 1200)),
    alSoltar: e.ajustes.guardar,
    alAjustar: () => _ajustar(c),
  );

  Widget _texto1(String texto, {bool derecha = false, TextStyle? estilo}) => Padding(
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

  Widget _arrastrable(_Col c, Widget w) => c.id == 'nombre'
      ? w
      : MoverColumna(
          grupo: _prefijo,
          id: c.id,
          titulo: c.titulo,
          ancho: _ancho(c),
          alMover: _mover,
          alMenu: _menuColumnas,
          child: w,
        );

  Widget _encabezado(BuildContext context, List<_Col> columnas) {
    const negrita = TextStyle(fontWeight: FontWeight.w600);
    return GestureDetector(
      key: const ValueKey('titulos-duplicados'),
      onSecondaryTapDown: (d) => _menuColumnas(d.globalPosition),
      onLongPressStart: esTactil(context) ? (d) => _menuColumnas(d.globalPosition) : null,
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainer,
        child: SizedBox(
          height: 30,
          child: Row(
            children: [
              const SizedBox(width: 8),
              for (final (i, c) in columnas.indexed)
                SizedBox(
                  width: _ancho(c),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: _arrastrable(
                          c,
                          InkWell(
                            // Las columnas que se pueden ordenar lo hacen con un clic, como «Ordenar por».
                            // Otro clic en la misma: al revés.
                            onTap: c.orden == null ? null : () => _ordenarPor(c.orden!),
                            child: Row(
                              mainAxisAlignment: c.derecha ? MainAxisAlignment.end : MainAxisAlignment.start,
                              children: [
                                Flexible(
                                  child: _texto1(c.titulo, derecha: c.derecha, estilo: negrita),
                                ),
                                if (c.orden != null && b.orden == c.orden)
                                  Icono(
                                    _ordenAscendente.contains(c.orden) != b.ordenInverso
                                        ? Icons.arrow_drop_up
                                        : Icons.arrow_drop_down,
                                    size: 18,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(right: 0, top: 0, bottom: 0, width: BordeColumna.zonaDerecha, child: _borde(c)),
                      if (i > 0)
                        Positioned(
                          left: 0,
                          top: 0,
                          bottom: 0,
                          width: BordeColumna.zonaIzquierda,
                          child: _borde(columnas[i - 1], conRaya: false),
                        ),
                    ],
                  ),
                ),
              const SizedBox(width: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fila(BuildContext context, _Fila f, List<_Col> columnas) {
    final cs = Theme.of(context).colorScheme;
    final brillo = Theme.of(context).brightness;
    final g = f.grupo;
    final x = f.copia;
    final elegida = f.es(_elegida);
    final carpeta = g.tipo == TipoDuplicado.carpeta;
    final tipo = tipoPorNombre(x?.nombre ?? g.nombre, carpeta: carpeta);
    const negrita = TextStyle(fontWeight: FontWeight.w600);
    final tactil = esTactil(context);
    Widget celda(_Col c) {
      final t = _texto(c.id, f);
      if (c.id == 'nombre') {
        return Row(
          children: [
            if (x == null) ...[
              // En táctil, hueco de 36 px a todo el alto de la fila (P605, APK 15: la flecha de 20 px no se
              // acertaba siempre con el dedo).
              SizedBox(
                width: tactil ? 36 : 20,
                height: double.infinity,
                child: InkResponse(
                  key: ValueKey('flecha-duplicados ${g.nombre}'),
                  radius: tactil ? 20 : 14,
                  onTap: () => _alternar(g),
                  child: Center(
                    child: Icono(
                      b.plegados.contains(g) ? Icons.chevron_right : Icons.expand_more,
                      size: tactil ? 24 : 20,
                    ),
                  ),
                ),
              ),
              Icono(carpeta ? Icons.folder_copy_outlined : Icons.file_copy_outlined, size: 18, color: cs.primary),
            ] else ...[
              SizedBox(width: tactil ? 54 : 38), // sangría: debajo de su grupo
              Icono(tipo.icono, size: 18, color: tipo.color(brillo)),
            ],
            Expanded(
              child: _texto1(t, estilo: x == null ? negrita : TextStyle(color: carpeta ? null : tipo.color(brillo))),
            ),
          ],
        );
      }
      return _texto1(
        t,
        derecha: c.derecha,
        estilo: x == null && (c.id == 'copias' || c.id == 'ahorro') ? negrita : null,
      );
    }

    Widget fila = Material(
      color: elegida ? cs.secondaryContainer : Colors.transparent,
      child: InkWell(
        onTap: () {
          _foco.requestFocus();
          setState(() => _elegida = f);
          // En táctil, tocar un grupo lo pliega o despliega al momento (sin esperar a ver si es doble toque).
          if (tactil && x == null) _alternar(g);
          // En táctil, tocar una copia la enseña en el catálogo («Toca una copia para verla en el catálogo»).
          if (tactil && x != null) _activar(f);
        },
        onDoubleTap: tactil && x == null ? null : () => _activar(f),
        onSecondaryTapDown: x == null
            ? null
            : (d) {
                setState(() => _elegida = f);
                _menu(x, d.globalPosition);
              },
        onLongPress: x == null
            ? null
            : pulsacionLarga(context, (d) {
                setState(() => _elegida = f);
                _menu(x, d.globalPosition);
              }),
        child: Row(
          children: [
            const SizedBox(width: 8),
            for (final c in columnas) SizedBox(width: _ancho(c), child: celda(c)),
          ],
        ),
      ),
    );
    final ayuda = x != null
        ? tr('{ruta}\nDoble clic para verlo en el catálogo.', {'ruta': x.ruta})
        : [
            tr(
              '{x} de {tamano}: '
              'se liberarían {ahorro} dejando una sola.',
              {
                'x': cuenta(g.copias.length, 'copia', 'copias'),
                'tamano': tamanoLegible(g.tamano),
                'ahorro': tamanoLegible(g.ahorro),
              },
            ),
            if (g.tipo == TipoDuplicado.tamano)
              tr('Mismo tamaño pero distinto nombre: puede que no sean el mismo archivo; compruébalo.'),
          ].join('\n');
    fila = AyudaRaton(mensaje: ayuda, child: fila);
    return fila;
  }

  Widget _resultados(BuildContext context) {
    final r = b.resultado;
    if (r == null) {
      // Con margen y centrado: en el móvil el texto quedaba pegado al borde de la pantalla.
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            esTactil(context)
                ? tr('Elige qué buscar y pulsa «Buscar duplicados». Toca una copia para verla en el catálogo.')
                : tr(
                    'Elige qué buscar y pulsa «Buscar duplicados». Doble clic en una copia para verla en el catálogo.',
                  ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    if (r.grupos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(tr('No hay duplicados con estas opciones.'), textAlign: TextAlign.center),
        ),
      );
    }
    final filas = _filas();
    final columnas = _visibles;
    final anchoTotal = columnas.fold<double>(16, (s, c) => s + _ancho(c));
    return Focus(
      focusNode: _foco,
      onKeyEvent: _tecla,
      child: LayoutBuilder(
        builder: (context, caja) {
          final sinBarras = ScrollConfiguration.of(context).copyWith(scrollbars: false);
          final lista = SizedBox(
            width: math.max(anchoTotal, caja.maxWidth),
            child: Column(
              children: [
                _encabezado(context, columnas),
                Expanded(
                  child: ScrollConfiguration(
                    behavior: sinBarras,
                    child: ListView.builder(
                      controller: _scroll,
                      itemExtent: _altoFila(context),
                      itemCount: filas.length,
                      itemBuilder: (context, i) => _fila(context, filas[i], columnas),
                    ),
                  ),
                ),
              ],
            ),
          );
          // Barras siempre a la vista: la vertical, fuera de lo que se desplaza a los lados (n265).
          Widget dentro = lista;
          if (anchoTotal > caja.maxWidth + 0.5) {
            dentro = Scrollbar(
              controller: _lados,
              thumbVisibility: true,
              notificationPredicate: (n) => n.depth == 0 && n.metrics.axis == Axis.horizontal,
              child: ScrollConfiguration(
                behavior: sinBarras,
                child: SingleChildScrollView(controller: _lados, scrollDirection: Axis.horizontal, child: lista),
              ),
            );
          }
          return Scrollbar(
            controller: _scroll,
            thumbVisibility: true,
            notificationPredicate: (n) => n.metrics.axis == Axis.vertical,
            child: dentro,
          );
        },
      ),
    );
  }

  Widget _casilla(String titulo, String ayuda, bool valor, void Function(bool) poner) => AyudaRaton(
    mensaje: ayuda,
    child: CheckboxListTile(
      dense: true,
      visualDensity: _compacto,
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      value: valor,
      onChanged: (v) => setState(() => poner(v ?? false)),
      title: Text(titulo),
    ),
  );

  // --- pantalla ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final libre = e.tarea == null;
    final r = b.resultado;
    final unidades = [...e.unidades]..sort((a, z) => compararNombres(a.nombre, z.nombre));
    final tamanos = [
      for (final u in const ['KB', 'MB', 'GB']) DropdownMenuItem(value: u, child: Text(u)),
    ];
    return DosPaneles(
      ajustes: e.ajustes,
      clave: 'duplicados_opciones',
      plegableEnMovil: tr('Opciones'),
      plegar: _plegarOpciones,
      abiertoEnMovil: b.resultado == null,
      tamano: 330,
      minimo: 220,
      minimoResto: 300,
      // Compacto, para que quepa sin barra (n265); con la ventana pequeña sí se desplaza.
      primero: ListView(
        key: const ValueKey('opciones-duplicados'),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        children: [
          Text(tr('Qué buscar'), style: t.titleSmall),
          // Las explicaciones salen al pasar el ratón (n265: que todo quepa sin barra de desplazamiento).
          _casilla(
            tr('Mismo nombre y tamaño'),
            tr('Sin distinguir mayúsculas ni tildes.'),
            b.nombreYTamano,
            (v) => b.nombreYTamano = v,
          ),
          _casilla(
            tr('Solo mismo tamaño (archivos grandes)'),
            tr('Aunque se llamen distinto: compruébalos antes de borrar nada.'),
            b.soloTamano,
            (v) => b.soloTamano = v,
          ),
          if (b.soloTamano)
            Padding(
              padding: const EdgeInsets.only(left: 36, bottom: 4),
              child: Row(
                children: [
                  Text(tr('A partir de')),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 70,
                    child: TextField(
                      decoration: const InputDecoration(isDense: true),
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
          _casilla(
            tr('Carpetas duplicadas'),
            tr('Mismo nombre, número de archivos y tamaño total. Sus archivos no se repiten uno a uno.'),
            b.carpetas,
            (v) => b.carpetas = v,
          ),
          const SizedBox(height: 8),
          AyudaRaton(
            mensaje: tr(
              'Solo se cuentan los archivos de este tamaño o más. Vacío = cualquiera.\n'
              'Los archivos vacíos (0 bytes) no se cuentan nunca.',
            ),
            // En una fila si cabe; con el panel estrecho, el título encima.
            child: LayoutBuilder(
              builder: (context, caja) {
                final campo = Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _minimo,
                        decoration: InputDecoration(hintText: tr('Cualquiera'), isDense: true),
                        keyboardType: TextInputType.number,
                        onSubmitted: (_) => _buscar(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    DropdownButton<String>(
                      value: b.unidadTamano,
                      isDense: true,
                      items: tamanos,
                      onChanged: (v) => setState(() => b.unidadTamano = v ?? 'MB'),
                    ),
                  ],
                );
                final titulo = Text(tr('Tamaño mínimo'), style: t.titleSmall);
                if (caja.maxWidth < 280) {
                  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [titulo, campo]);
                }
                return Row(
                  children: [
                    titulo,
                    const SizedBox(width: 12),
                    Expanded(child: campo),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          Text(tr('Qué archivos'), style: t.titleSmall),
          CampoArchivos(
            controlador: _archivos,
            alPulsarIntro: _buscar,
            ejemplo: tr('*.jpg *.png -*.tmp'),
            compacto: true,
          ),
          const SizedBox(height: 10),
          Text(tr('Dónde buscar'), style: t.titleSmall),
          RadioGroup<bool>(
            groupValue: b.soloAlgunasUnidades,
            onChanged: (v) => setState(() => b.soloAlgunasUnidades = v ?? false),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _Opcion(valor: false, texto: tr('En todas')),
                SizedBox(width: 12),
                _Opcion(valor: true, texto: tr('Solo en estas:')),
              ],
            ),
          ),
          if (b.soloAlgunasUnidades) ...[
            Row(
              children: [
                TextButton(
                  onPressed: () => setState(() => b.unidades.addAll(unidades.map((u) => u.id))),
                  child: Text(tr('Marcar todas')),
                ),
                TextButton(onPressed: () => setState(b.unidades.clear), child: Text(tr('Ninguna'))),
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
                    ? Padding(padding: EdgeInsets.all(12), child: Text(tr('El catálogo no tiene unidades.')))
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
          const SizedBox(height: 10),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(tr('Mostrar como máximo')),
              const SizedBox(width: 8),
              DropdownButton<int>(
                value: b.limite,
                isDense: true,
                items: [
                  DropdownMenuItem(value: 1000, child: Text(miles(1000))),
                  DropdownMenuItem(value: 5000, child: Text(miles(5000))),
                  DropdownMenuItem(value: 20000, child: Text(miles(20000))),
                  DropdownMenuItem(value: 100000, child: Text(miles(100000))),
                  // 0 = sin límite en el núcleo (n265: como en Buscar, verlos todos).
                  DropdownMenuItem(value: 0, child: Text(tr('Todos'))),
                ],
                onChanged: (v) => setState(() => b.limite = v ?? 5000),
              ),
              Text(' ${tr('grupos')}'),
            ],
          ),
          const SizedBox(height: 10),
          // Buscar también desde aquí, tras elegir las opciones (pedido por el usuario en la n265).
          FilledButton.icon(
            key: const ValueKey('buscar-duplicados-izquierda'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(40)),
            onPressed: libre ? _buscar : null,
            icon: const Icono(Icons.find_replace),
            label: Text(tr('Buscar duplicados')),
          ),
          const SizedBox(height: 10),
        ],
      ),
      segundo: AltoMinimo(
        minimo: 320,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: BarraAdaptable(
                principal: Text(
                  r == null
                      ? tr('Duplicados de {x}', {'x': e.catalogo?.nombre ?? tr('el catálogo')})
                      : r.grupos.isEmpty
                      ? tr('Sin duplicados')
                      : tr(
                          '{x} · '
                          '{x2} · '
                          'se liberarían {ahorroTotal}',
                          {
                            'x': cuenta(r.grupos.length, 'grupo', 'grupos'),
                            'x2': cuenta(r.copiasDeMas, 'copia de más', 'copias de más'),
                            'ahorroTotal': tamanoLegible(r.ahorroTotal),
                          },
                        ),
                  style: t.titleMedium,
                  overflow: TextOverflow.ellipsis,
                ),
                acciones: [
                  if (r != null && r.grupos.isNotEmpty) ...[
                    Text(tr('Ordenar por ')),
                    DropdownButton<String>(
                      value: b.orden,
                      items: [
                        DropdownMenuItem(value: 'ahorro', child: Text(tr('Espacio que se liberaría'))),
                        DropdownMenuItem(value: 'tamano', child: Text(tr('Tamaño'))),
                        DropdownMenuItem(value: 'copias', child: Text(tr('Número de copias'))),
                        DropdownMenuItem(value: 'nombre', child: Text(tr('Nombre'))),
                        DropdownMenuItem(value: 'tipo', child: Text(tr('Tipo'))),
                        DropdownMenuItem(value: 'unidad', child: Text(tr('Unidad'))),
                        DropdownMenuItem(value: 'ubicacion', child: Text(tr('Ubicación'))),
                        DropdownMenuItem(value: 'fecha', child: Text(tr('Fecha'))),
                      ],
                      onChanged: (v) => setState(() {
                        b.orden = v ?? 'ahorro';
                        b.ordenInverso = false;
                      }),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: tr('Desplegar todo'),
                      icon: const Icono(Icons.unfold_more),
                      onPressed: () => setState(b.plegados.clear),
                    ),
                    IconButton(
                      tooltip: tr('Plegar todo'),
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
                      ? tr('Busca archivos y carpetas repetidos (solo los muestra: no borra nada).')
                      : r.encontrados > r.grupos.length
                      ? tr(
                          'Se muestran los {length} grupos que más espacio liberan de '
                          '{encontrados}; el informe los incluye todos.',
                          {'length': miles(r.grupos.length), 'encontrados': miles(r.encontrados)},
                        )
                      : esTactil(context)
                      ? tr('Toca una copia para verla en el catálogo.')
                      : tr('Doble clic en una copia para verla en el catálogo.'),
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
                acciones: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(120, 48)),
                    onPressed: libre && r != null && r.grupos.isNotEmpty ? _crearInforme : null,
                    icon: const Icono(Icons.summarize_outlined),
                    label: Text(tr('Crear informe…')),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(120, 48)),
                    onPressed: _limpiar,
                    icon: const Icono(Icons.clear_all),
                    label: Text(tr('Limpiar')),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(120, 48)),
                    onPressed: e.verCatalogo,
                    icon: const Icono(Icons.close),
                    label: Text(tr('Cerrar')),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size(180, 48)),
                    onPressed: libre ? _buscar : null,
                    icon: const Icono(Icons.find_replace),
                    label: Text(tr('Buscar duplicados')),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
