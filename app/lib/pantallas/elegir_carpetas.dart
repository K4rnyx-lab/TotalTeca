// TotalTeca 2026 – elegir con casillas qué carpetas de una unidad se añaden al catálogo.
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// Lo elegido: carpetas relativas a la ruta (con '/') y si van juntas en una unidad.
typedef SeleccionCarpetas = ({List<String> carpetas, bool juntas});

/// Muestra el árbol de carpetas de [raiz] con casillas. [iniciales]: las ya marcadas.
Future<SeleccionCarpetas?> elegirCarpetas(
  BuildContext context,
  String raiz, {
  List<String> iniciales = const [],
  bool juntasInicial = true,
  bool permitirSeparadas = true,
}) => showDialog<SeleccionCarpetas>(
  context: context,
  builder: (_) =>
      _DialogoCarpetas(raiz: raiz, iniciales: iniciales, juntas: juntasInicial, permitirSeparadas: permitirSeparadas),
);

class _Nodo {
  _Nodo(this.rel, this.nombre, this.nivel);
  final String rel; // ruta relativa con '/'
  final String nombre;
  final int nivel;
  bool abierto = false;
  bool cargando = false;
  List<_Nodo>? hijos; // null = sin leer
  String? error;
}

class _DialogoCarpetas extends StatefulWidget {
  const _DialogoCarpetas({
    required this.raiz,
    required this.iniciales,
    required this.juntas,
    required this.permitirSeparadas,
  });
  final String raiz;
  final List<String> iniciales;
  final bool juntas;
  final bool permitirSeparadas;

  @override
  State<_DialogoCarpetas> createState() => _DialogoCarpetasState();
}

class _DialogoCarpetasState extends State<_DialogoCarpetas> {
  final _raiz = _Nodo('', '', -1);
  final Set<String> _marcadas = {};
  late bool _juntas = widget.juntas;

  @override
  void initState() {
    super.initState();
    _marcadas.addAll(widget.iniciales);
    _abrir(_raiz);
  }

  Future<void> _abrir(_Nodo n) async {
    n.abierto = true;
    if (n.hijos != null) {
      setState(() {});
      return;
    }
    setState(() => n.cargando = true);
    final dir = n.rel.isEmpty ? widget.raiz : p.joinAll([widget.raiz, ...n.rel.split('/')]);
    final hijos = <_Nodo>[];
    try {
      await for (final e in Directory(dir).list(followLinks: false)) {
        if (e is Directory) {
          final nombre = p.basename(e.path);
          hijos.add(_Nodo(n.rel.isEmpty ? nombre : '${n.rel}/$nombre', nombre, n.nivel + 1));
        }
      }
      hijos.sort((a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()));
    } on FileSystemException catch (e) {
      n.error = e.osError?.message ?? e.message;
    }
    if (!mounted) return;
    setState(() {
      n.hijos = hijos;
      n.cargando = false;
    });
  }

  /// Marcada ella o una carpeta que la contiene (entonces va incluida entera).
  String? _incluidaPor(String rel) {
    for (final m in _marcadas) {
      if (rel == m || rel.startsWith('$m/')) return m;
    }
    return null;
  }

  bool _tieneMarcadasDentro(String rel) => _marcadas.any((m) => m.startsWith('$rel/'));

  void _cambiar(_Nodo n, bool marcar) => setState(() {
    if (marcar) {
      // Al marcar una carpeta, las de dentro ya van incluidas.
      _marcadas.removeWhere((m) => m.startsWith('${n.rel}/'));
      _marcadas.add(n.rel);
    } else {
      _marcadas.remove(n.rel);
    }
  });

  List<_Nodo> _visibles() {
    final out = <_Nodo>[];
    void rec(_Nodo n) {
      for (final h in n.hijos ?? const <_Nodo>[]) {
        out.add(h);
        if (h.abierto) rec(h);
      }
    }

    rec(_raiz);
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final visibles = _visibles();
    final elegidas = _marcadas.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return AlertDialog(
      title: const Text('Elegir carpetas'),
      content: SizedBox(
        width: 560,
        height: 480,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Marca las carpetas de ${widget.raiz} que quieres añadir. Cada una se añade con todo su contenido '
              '(subcarpetas y archivos).',
            ),
            const SizedBox(height: 8),
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: cs.outlineVariant),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: _raiz.cargando
                    ? const Center(child: CircularProgressIndicator())
                    : _raiz.error != null
                    ? Center(child: Text('No se puede leer: ${_raiz.error}'))
                    : visibles.isEmpty
                    ? const Center(child: Text('No hay carpetas en esta ruta.'))
                    : ListView.builder(
                        itemCount: visibles.length,
                        itemExtent: 32,
                        itemBuilder: (context, i) => _fila(visibles[i], cs),
                      ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              elegidas.isEmpty
                  ? 'Ninguna carpeta marcada.'
                  : elegidas.length == 1
                  ? 'Marcada: ${elegidas.first}'
                  : '${elegidas.length} carpetas marcadas: ${elegidas.join(', ')}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
            if (widget.permitirSeparadas && elegidas.length > 1) ...[
              const SizedBox(height: 4),
              RadioGroup<bool>(
                groupValue: _juntas,
                onChanged: (v) => setState(() => _juntas = v ?? true),
                child: const Row(
                  children: [
                    Expanded(
                      child: RadioListTile(dense: true, value: true, title: Text('Una sola unidad con estas carpetas')),
                    ),
                    Expanded(
                      child: RadioListTile(dense: true, value: false, title: Text('Cada carpeta como unidad aparte')),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _marcadas.isEmpty ? null : () => setState(_marcadas.clear),
          child: const Text('Desmarcar todas'),
        ),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: elegidas.isEmpty
              ? null
              : () => Navigator.pop(context, (carpetas: elegidas, juntas: _juntas || elegidas.length == 1)),
          child: const Text('Aceptar'),
        ),
      ],
    );
  }

  Widget _fila(_Nodo n, ColorScheme cs) {
    final por = _incluidaPor(n.rel);
    final heredada = por != null && por != n.rel; // la incluye una carpeta de más arriba
    final bool? valor = por != null ? true : (_tieneMarcadasDentro(n.rel) ? null : false);
    final sinHijos = n.hijos != null && n.hijos!.isEmpty;
    return Padding(
      padding: EdgeInsets.only(left: 4.0 + n.nivel * 20),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: sinHijos
                ? null
                : n.cargando
                ? const Padding(padding: EdgeInsets.all(6), child: CircularProgressIndicator(strokeWidth: 2))
                : IconButton(
                    iconSize: 18,
                    padding: EdgeInsets.zero,
                    tooltip: n.abierto ? 'Cerrar' : 'Ver subcarpetas',
                    icon: Icon(n.abierto ? Icons.expand_more : Icons.chevron_right),
                    onPressed: () => n.abierto ? setState(() => n.abierto = false) : _abrir(n),
                  ),
          ),
          Tooltip(
            message: heredada ? 'Incluida con «$por»' : '',
            child: Checkbox(
              tristate: true,
              value: valor,
              onChanged: heredada ? null : (_) => _cambiar(n, valor != true),
            ),
          ),
          Icon(Icons.folder, size: 18, color: heredada ? cs.onSurfaceVariant : Colors.amber.shade700),
          const SizedBox(width: 6),
          Expanded(
            child: InkWell(
              onTap: heredada ? null : () => _cambiar(n, valor != true),
              onDoubleTap: () => n.abierto ? setState(() => n.abierto = false) : _abrir(n),
              child: Text(
                n.error != null ? '${n.nombre}  (no se puede leer)' : n.nombre,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: heredada ? cs.onSurfaceVariant : null),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
