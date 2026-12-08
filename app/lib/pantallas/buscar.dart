// TotalTeca 2026 – módulo Buscar: opciones a la izquierda, resultados en el
// centro y botón de acción grande debajo.
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../estado.dart';
import '../nucleo/modelos.dart';
import '../util/formato.dart';
import 'acciones.dart';
import 'iconos.dart';
import 'menus.dart';
import 'propiedades.dart';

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
    const f = {'KB': 1024, 'MB': 1024 * 1024, 'GB': 1024 * 1024 * 1024};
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
                child: TextField(
                  controller: _consulta,
                  focusNode: _focoConsulta,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _buscar(),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    border: const OutlineInputBorder(),
                    labelText: 'Buscar',
                    hintText: '"frase exacta"  palabra -excluir  una O otra  comodín*',
                    suffixIcon: IconButton(
                      tooltip: 'Ayuda de búsqueda (F1)',
                      icon: const Icon(Icons.help_outline),
                      onPressed: () => mostrarAyuda(context),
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

  Widget _resultados(BuildContext context) {
    final r = e.resultados;
    if (r == null) {
      return const Center(child: Text('Los resultados aparecerán aquí. Doble clic en uno para verlo en el catálogo.'));
    }
    if (r.isEmpty) return const Center(child: Text('No se ha encontrado nada.'));
    final cs = Theme.of(context).colorScheme;
    // Copias: el mismo archivo (nombre y tamaño) en varios sitios de los resultados.
    String claveCopia(Entrada x) => '${x.nombre.toLowerCase()}|${x.tamano}';
    final copias = <String, int>{};
    for (final x in r) {
      if (!x.esCarpeta) copias.update(claveCopia(x), (n) => n + 1, ifAbsent: () => 1);
    }
    return Focus(
      onKeyEvent: (_, ev) {
        if (ev is! KeyDownEvent && ev is! KeyRepeatEvent) return KeyEventResult.ignored;
        final k = ev.logicalKey;
        if (k == LogicalKeyboardKey.arrowDown) {
          setState(() => _elegido = (_elegido + 1).clamp(0, r.length - 1));
        } else if (k == LogicalKeyboardKey.arrowUp) {
          setState(() => _elegido = (_elegido - 1).clamp(0, r.length - 1));
        } else if (k == LogicalKeyboardKey.enter &&
            HardwareKeyboard.instance.isAltPressed &&
            _elegido >= 0 &&
            _elegido < r.length) {
          mostrarPropiedadesEntrada(context, e, r[_elegido]);
        } else if (k == LogicalKeyboardKey.enter && _elegido >= 0 && _elegido < r.length) {
          _irA(r[_elegido]);
        } else if (k == LogicalKeyboardKey.delete && _elegido >= 0 && _elegido < r.length) {
          eliminarEntrada(context, e, r[_elegido]);
        } else if (k == LogicalKeyboardKey.f2 && _elegido >= 0 && _elegido < r.length) {
          renombrarEntrada(context, e, r[_elegido]);
        } else {
          return KeyEventResult.ignored;
        }
        return KeyEventResult.handled;
      },
      child: ListView.builder(
        controller: _scroll,
        itemCount: r.length,
        itemExtent: 46,
        itemBuilder: (context, i) {
          final x = r[i];
          return Semantics(
            selected: i == _elegido,
            label: '${x.nombre}, en ${x.ruta}',
            child: Material(
              color: i == _elegido ? cs.secondaryContainer : Colors.transparent,
              child: InkWell(
                onTap: () => setState(() => _elegido = i),
                onDoubleTap: () => _irA(x),
                onSecondaryTapDown: (d) {
                  setState(() => _elegido = i);
                  menuEntrada(context, e, x, d.globalPosition, enBusqueda: true);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Icon(iconoEntrada(x), color: colorIcono(context, x)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              x.nombre,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: colorTexto(context, x)),
                            ),
                            Text(
                              x.ruta,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      if (!x.esCarpeta && (copias[claveCopia(x)] ?? 0) > 1)
                        Tooltip(
                          message: 'El mismo archivo (nombre y tamaño) está en varios sitios: mira sus rutas.',
                          child: Container(
                            margin: const EdgeInsets.only(left: 8),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: cs.tertiaryContainer,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${copias[claveCopia(x)]} copias',
                              style: TextStyle(fontSize: 12, color: cs.onTertiaryContainer),
                            ),
                          ),
                        ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 90,
                        child: Text(
                          x.esCarpeta && x.tamano == 0 ? '' : tamanoLegible(x.tamano),
                          textAlign: TextAlign.right,
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(width: 150, child: Text(fechaLegible(x.fecha), maxLines: 1, softWrap: false)),
                      IconButton(
                        tooltip: 'Ver en el catálogo',
                        icon: const Icon(Icons.open_in_new, size: 18),
                        onPressed: () => _irA(x),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
