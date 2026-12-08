// TotalTeca 2026 – módulo Buscar: opciones a la izquierda, resultados en el
// centro y botón de acción grande debajo.
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../estado.dart';
import '../nucleo/modelos.dart';
import '../util/formato.dart';
import 'acciones.dart';
import 'catalogo_vista.dart' show ayudaEntrada;
import 'iconos.dart';
import 'menus.dart';
import 'propiedades.dart';
import 'tabla.dart';

enum _Ambito { todo, unidad, carpeta }

class VistaBuscar extends StatefulWidget {
  const VistaBuscar({super.key, required this.estado});
  final EstadoApp estado;
  @override
  State<VistaBuscar> createState() => _VistaBuscarState();
}

class _VistaBuscarState extends State<VistaBuscar> {
  late final TextEditingController _consulta = TextEditingController(text: widget.estado.consulta);
  final _extensiones = TextEditingController();
  final _min = TextEditingController();
  final _max = TextEditingController();
  final _focoConsulta = FocusNode();
  final _historial = OverlayPortalController();
  final _enlace = LayerLink();
  _Ambito _ambito = _Ambito.todo;
  int? _unidad;
  int _que = 0;
  int _limite = 1000;
  String _unidadTamano = 'MB';
  final Set<String> _categorias = {};
  int _elegido = -1;
  final _scroll = ScrollController();

  EstadoApp get e => widget.estado;

  @override
  void initState() {
    super.initState();
    final u = e.ubicacion;
    _unidad = u?.unidad;
    WidgetsBinding.instance.addPostFrameCallback((_) => _focoConsulta.requestFocus());
    // La lista de últimas búsquedas sale al entrar en la barra y se va al salir de ella.
    _focoConsulta.addListener(() {
      if (_focoConsulta.hasFocus) {
        _mostrarHistorial();
      } else {
        _historial.hide();
      }
    });
  }

  /// Últimas búsquedas que encajan con lo escrito (todas si no hay nada escrito).
  List<String> get _sugeridas {
    final t = _consulta.text.trim().toLowerCase();
    return [
      for (final b in e.ajustes.busquedas)
        if (t.isEmpty || (b.toLowerCase().contains(t) && b.toLowerCase() != t)) b,
    ];
  }

  void _mostrarHistorial() {
    if (_sugeridas.isEmpty) {
      _historial.hide();
    } else if (_focoConsulta.hasFocus) {
      _historial.show();
    }
  }

  /// Barra de búsqueda con la lista desplegable de últimas búsquedas debajo, como en los
  /// navegadores, el Explorador de Windows o Spotify: cada búsqueda se repite con un clic,
  /// se quita con su X y, al final, una línea de texto «Borrar el historial de búsquedas».
  Widget _conHistorial(Widget campo) {
    final c = Theme.of(context).colorScheme;
    return CompositedTransformTarget(
      link: _enlace,
      child: OverlayPortal(
        controller: _historial,
        child: campo,
        overlayChildBuilder: (context) {
          final lista = _sugeridas;
          if (lista.isEmpty) return const SizedBox.shrink();
          final ancho = (_enlace.leaderSize?.width ?? 400);
          return Positioned(
            width: ancho,
            child: CompositedTransformFollower(
              link: _enlace,
              showWhenUnlinked: false,
              targetAnchor: Alignment.bottomLeft,
              offset: const Offset(0, 2),
              child: TextFieldTapRegion(
                child: Material(
                  elevation: 6,
                  borderRadius: BorderRadius.circular(6),
                  clipBehavior: Clip.antiAlias,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 420),
                    child: ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
                          child: Text(
                            'Búsquedas recientes (${lista.length})',
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                        ),
                        for (final b in lista)
                          ListTile(
                            dense: true,
                            leading: const Icon(Icons.history, size: 18),
                            title: Text(b, overflow: TextOverflow.ellipsis),
                            onTap: () {
                              _historial.hide();
                              _consulta.text = b;
                              _buscar();
                            },
                            trailing: IconButton(
                              tooltip: 'Quitar esta búsqueda de la lista',
                              iconSize: 18,
                              visualDensity: VisualDensity.compact,
                              color: c.onSurfaceVariant,
                              icon: const Icon(Icons.close),
                              onPressed: () => setState(() {
                                e.ajustes.busquedas = [...e.ajustes.busquedas]..remove(b);
                                e.ajustes.guardar();
                                _mostrarHistorial();
                              }),
                            ),
                          ),
                        const Divider(height: 8),
                        InkWell(
                          onTap: () async {
                            _historial.hide();
                            final ok = await confirmar(
                              context,
                              'Borrar el historial de búsquedas',
                              '¿Borrar las ${e.ajustes.busquedas.length} búsquedas recientes?\n\n'
                                  'Solo se borra la lista; los catálogos no cambian.',
                              si: 'Borrar',
                            );
                            if (ok) setState(() => e.ajustes.busquedas = []);
                            if (ok) e.ajustes.guardar();
                          },
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                            child: Text(
                              'Borrar el historial de búsquedas',
                              style: TextStyle(color: c.primary, decoration: TextDecoration.underline),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    for (final c in [_consulta, _extensiones, _min, _max]) {
      c.dispose();
    }
    _focoConsulta.dispose();
    _scroll.dispose();
    super.dispose();
  }

  int? _bytes(String t) {
    final v = double.tryParse(t.trim().replaceAll(',', '.'));
    if (v == null || v < 0) return null;
    const f = {'KB': 1000, 'MB': 1000000, 'GB': 1000000000}; // decimales, como en pantalla e informes
    return (v * f[_unidadTamano]!).round();
  }

  Future<void> _buscar() async {
    final c = e.catalogo;
    final texto = _consulta.text.trim();
    if (c == null) return;
    final exts = {
      for (final cat in _categorias) ...categorias[cat]!,
      for (final x in _extensiones.text.split(RegExp(r'[,;\s]+')))
        if (x.trim().isNotEmpty) x.trim().replaceFirst('.', '').toLowerCase(),
    };
    if (texto.isEmpty && exts.isEmpty && _min.text.trim().isEmpty && _max.text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Escribe qué buscar, o elige una categoría, extensiones o un tamaño.')),
        );
      return;
    }
    final ubic = e.ubicacion;
    try {
      final r = await e.enTarea(
        'Buscando…',
        () => c.buscar(
          texto,
          unidad: _ambito == _Ambito.unidad ? _unidad : null,
          dentroDe: _ambito == _Ambito.carpeta ? ubic?.carpeta?.id : null,
          extensiones: exts.isEmpty ? null : exts.join(','),
          que: _que,
          limite: _limite,
          tamanoMin: _bytes(_min.text),
          tamanoMax: _bytes(_max.text),
        ),
      );
      e.ajustes.anotarBusqueda(texto);
      _historial.hide();
      setState(() {
        e.consulta = texto;
        e.resultados = r;
        _elegido = r.isEmpty ? -1 : 0;
      });
      if (_scroll.hasClients) _scroll.jumpTo(0);
    } catch (err) {
      if (mounted) await mostrarError(context, err);
    }
  }

  Future<void> _irA(Entrada x) async {
    final c = e.catalogo!;
    try {
      if (x.esCarpeta) {
        e.irA(x.unidad, x);
      } else {
        e.irA(x.unidad, x.padre == null ? null : c.entrada(x.padre!), marcar: x);
      }
    } catch (err) {
      if (mounted) await mostrarError(context, err);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ubic = e.ubicacion;
    final carpetaActual = ubic?.carpeta;
    final libre = e.tarea == null;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 330,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Dónde buscar', style: Theme.of(context).textTheme.titleSmall),
              RadioGroup<_Ambito>(
                groupValue: _ambito,
                onChanged: (v) => setState(() => _ambito = v ?? _Ambito.todo),
                child: Column(
                  children: [
                    const RadioListTile(dense: true, value: _Ambito.todo, title: Text('Todo el catálogo')),
                    RadioListTile(
                      dense: true,
                      value: _Ambito.unidad,
                      enabled: e.unidades.isNotEmpty,
                      title: DropdownButton<int>(
                        isExpanded: true,
                        value: e.unidad(_unidad ?? -1) == null ? null : _unidad,
                        hint: const Text('Una unidad'),
                        items: [for (final u in e.unidades) DropdownMenuItem(value: u.id, child: Text(u.nombre))],
                        onChanged: (v) => setState(() {
                          _unidad = v;
                          _ambito = _Ambito.unidad;
                        }),
                      ),
                    ),
                    RadioListTile(
                      dense: true,
                      value: _Ambito.carpeta,
                      enabled: carpetaActual != null,
                      title: const Text('Dentro de la carpeta abierta'),
                      subtitle: Text(
                        carpetaActual == null
                            ? 'Abre una carpeta en el catálogo para usar esta opción'
                            : e.catalogo!.rutaDe(carpetaActual.id),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text('Qué buscar', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 6),
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('Todo')),
                  ButtonSegment(value: 1, label: Text('Archivos')),
                  ButtonSegment(value: 2, label: Text('Carpetas')),
                ],
                selected: {_que},
                onSelectionChanged: (s) => setState(() => _que = s.first),
              ),
              const SizedBox(height: 16),
              Text('Categorías', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final cat in categorias.keys)
                    FilterChip(
                      label: Text(cat),
                      selected: _categorias.contains(cat),
                      onSelected: (s) => setState(() => s ? _categorias.add(cat) : _categorias.remove(cat)),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _extensiones,
                decoration: const InputDecoration(labelText: 'Extensiones', hintText: 'flac, mp3, zip'),
                onSubmitted: (_) => _buscar(),
              ),
              const SizedBox(height: 16),
              Text('Tamaño', style: Theme.of(context).textTheme.titleSmall),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _min,
                      decoration: const InputDecoration(labelText: 'Desde'),
                      keyboardType: TextInputType.number,
                      onSubmitted: (_) => _buscar(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _max,
                      decoration: const InputDecoration(labelText: 'Hasta'),
                      keyboardType: TextInputType.number,
                      onSubmitted: (_) => _buscar(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  DropdownButton<String>(
                    value: _unidadTamano,
                    items: const [
                      DropdownMenuItem(value: 'KB', child: Text('KB')),
                      DropdownMenuItem(value: 'MB', child: Text('MB')),
                      DropdownMenuItem(value: 'GB', child: Text('GB')),
                    ],
                    onChanged: (v) => setState(() => _unidadTamano = v ?? 'MB'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Text('Mostrar como máximo'),
                  const SizedBox(width: 8),
                  DropdownButton<int>(
                    value: _limite,
                    items: const [
                      DropdownMenuItem(value: 200, child: Text('200')),
                      DropdownMenuItem(value: 1000, child: Text('1.000')),
                      DropdownMenuItem(value: 5000, child: Text('5.000')),
                      DropdownMenuItem(value: 20000, child: Text('20.000')),
                    ],
                    onChanged: (v) => setState(() => _limite = v ?? 1000),
                  ),
                  const Text(' resultados'),
                ],
              ),
            ],
          ),
        ),
        const VerticalDivider(),
        Expanded(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: _conHistorial(
                  TextField(
                    controller: _consulta,
                    onTap: _mostrarHistorial,
                    onChanged: (_) => setState(_mostrarHistorial),
                    focusNode: _focoConsulta,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _buscar(),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      border: const OutlineInputBorder(),
                      labelText: 'Buscar',
                      hintText: '"frase exacta"  palabra -excluir  una O otra  comodín*',
                      suffixIcon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Últimas búsquedas',
                            icon: const Icon(Icons.history),
                            onPressed: e.ajustes.busquedas.isEmpty
                                ? null
                                : () {
                                    _focoConsulta.requestFocus();
                                    _historial.isShowing ? _historial.hide() : _historial.show();
                                  },
                          ),
                          // X para limpiar, como en la barra de búsqueda de otros programas.
                          if (_consulta.text.isNotEmpty || e.resultados != null)
                            IconButton(
                              tooltip: 'Limpiar la búsqueda',
                              icon: const Icon(Icons.close),
                              onPressed: _limpiar,
                            ),
                          IconButton(
                            tooltip: 'Ayuda de búsqueda (F1)',
                            icon: const Icon(Icons.help_outline),
                            onPressed: () => mostrarAyuda(context),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(child: _resultados(context)),
              const Divider(),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        e.resultados == null
                            ? 'Sin tildes ni mayúsculas: «cancion» encuentra «Canción».'
                            : e.resultados!.length >= _limite
                            ? 'Se muestran los ${miles(_limite)} primeros resultados; afina la búsqueda para ver otros.'
                            : cuenta(e.resultados!.length, 'resultado', 'resultados'),
                        style: TextStyle(color: cs.onSurfaceVariant),
                      ),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(120, 48)),
                      onPressed: _limpiar,
                      icon: const Icon(Icons.clear_all),
                      label: const Text('Limpiar'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(120, 48)),
                      onPressed: e.verCatalogo,
                      icon: const Icon(Icons.close),
                      label: const Text('Cerrar'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size(180, 48)),
                      onPressed: libre ? _buscar : null,
                      icon: const Icon(Icons.search),
                      label: const Text('Buscar'),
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

  /// Resultados en el orden en que se ven (cambia al pulsar el título de una columna).
  List<Entrada> _vista = const [];

  Widget _resultados(BuildContext context) {
    final r = e.resultados;
    if (r == null) {
      return const Center(child: Text('Los resultados aparecerán aquí. Doble clic en uno para verlo en el catálogo.'));
    }
    if (r.isEmpty) return const Center(child: Text('No se ha encontrado nada.'));
    if (!identical(_vistaDe, r)) {
      _vista = r;
      _vistaDe = r;
    }
    final cs = Theme.of(context).colorScheme;
    // Copias: el mismo archivo (nombre y tamaño) en varios sitios de los resultados.
    String claveCopia(Entrada x) => '${x.nombre.toLowerCase()}|${x.tamano}';
    final copias = <String, int>{};
    for (final x in r) {
      if (!x.esCarpeta) copias.update(claveCopia(x), (n) => n + 1, ifAbsent: () => 1);
    }
    int nCopias(Entrada x) => x.esCarpeta ? 0 : copias[claveCopia(x)] ?? 0;
    String ubicacion(Entrada x) {
      final k = x.ruta.lastIndexOf('\\');
      return k <= 0 ? x.ruta : x.ruta.substring(0, k);
    }

    final elegida = _elegido >= 0 && _elegido < _vista.length ? _vista[_elegido] : null;
    return Focus(
      onKeyEvent: (_, ev) {
        if (ev is! KeyDownEvent && ev is! KeyRepeatEvent) return KeyEventResult.ignored;
        final k = ev.logicalKey;
        final v = _vista;
        if (k == LogicalKeyboardKey.arrowDown) {
          setState(() => _elegido = (_elegido + 1).clamp(0, v.length - 1));
        } else if (k == LogicalKeyboardKey.arrowUp) {
          setState(() => _elegido = (_elegido - 1).clamp(0, v.length - 1));
        } else if (k == LogicalKeyboardKey.enter &&
            HardwareKeyboard.instance.isAltPressed &&
            _elegido >= 0 &&
            _elegido < v.length) {
          mostrarPropiedadesEntrada(context, e, v[_elegido]);
        } else if (k == LogicalKeyboardKey.enter && _elegido >= 0 && _elegido < v.length) {
          _irA(v[_elegido]);
        } else if (k == LogicalKeyboardKey.delete && _elegido >= 0 && _elegido < v.length) {
          eliminarEntrada(context, e, v[_elegido]);
        } else if (k == LogicalKeyboardKey.f2 && _elegido >= 0 && _elegido < v.length) {
          renombrarEntrada(context, e, v[_elegido]);
        } else {
          return KeyEventResult.ignored;
        }
        return KeyEventResult.handled;
      },
      child: Tabla<Entrada>(
        estado: e,
        prefijo: 'b',
        filas: r,
        elegida: (x) => identical(x, elegida),
        alOrdenar: (v) => setState(() {
          _vista = v;
          _vistaDe = r;
          _elegido = elegida == null ? -1 : v.indexOf(elegida);
        }),
        alPulsar: (x) => setState(() => _elegido = _vista.indexOf(x)),
        alDobleClic: _irA,
        alBotonDerecho: (x, pos) {
          setState(() => _elegido = _vista.indexOf(x));
          menuEntrada(context, e, x, pos, enBusqueda: true);
        },
        colorTexto: (context, x) => colorTexto(context, x),
        ayuda: (x) => [
          ayudaEntrada(e.sesion, x),
          if (nCopias(x) > 1) 'Hay ${nCopias(x)} copias de este archivo en los resultados.',
        ].join('\n'),
        columnas: [
          ColumnaTabla(
            'nombre',
            'Nombre',
            ancho: 300,
            conIcono: true,
            texto: (x) => x.nombre,
            celda: (context, x) => Row(
              children: [
                Icon(iconoEntrada(x), size: 18, color: colorIcono(context, x)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    x.nombre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: colorTexto(context, x)),
                  ),
                ),
              ],
            ),
          ),
          ColumnaTabla(
            'copias',
            'Copias',
            ancho: 80,
            texto: (x) => nCopias(x) > 1 ? '${nCopias(x)} copias' : '',
            orden: (x) => nCopias(x),
            celda: (context, x) => nCopias(x) <= 1
                ? const SizedBox()
                : Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(color: cs.tertiaryContainer, borderRadius: BorderRadius.circular(10)),
                      child: Text(
                        '${nCopias(x)} copias',
                        style: TextStyle(fontSize: 12, color: cs.onTertiaryContainer),
                      ),
                    ),
                  ),
          ),
          ColumnaTabla('ubicacion', 'Ubicación', ancho: 300, texto: ubicacion),
          ColumnaTabla('unidad', 'Unidad', ancho: 150, texto: (x) => x.nombreUnidad),
          ColumnaTabla(
            'tamano',
            'Tamaño',
            ancho: 100,
            derecha: true,
            texto: (x) => x.esCarpeta && x.tamano == 0 ? '' : tamanoLegible(x.tamano),
            orden: (x) => x.tamano,
          ),
          ColumnaTabla(
            'tipo',
            'Tipo',
            ancho: 150,
            texto: (x) => x.esCarpeta ? 'Carpeta' : (x.tipo.isEmpty ? tipoDe(x).nombre : x.tipo),
          ),
          ColumnaTabla('ext', 'Extensión', ancho: 80, texto: (x) => x.extension),
          ColumnaTabla(
            'fecha',
            'Fecha de modificación',
            ancho: 150,
            texto: (x) => fechaLegible(x.fecha),
            orden: (x) => x.fecha,
          ),
        ],
      ),
    );
  }

  List<Entrada>? _vistaDe;

  /// Deja la búsqueda en blanco: texto, opciones y resultados.
  void _limpiar() => setState(() {
    _consulta.clear();
    _extensiones.clear();
    _min.clear();
    _max.clear();
    _categorias.clear();
    _ambito = _Ambito.todo;
    _que = 0;
    _elegido = -1;
    _vista = const [];
    e.consulta = '';
    e.resultados = null;
    _focoConsulta.requestFocus();
  });
}
