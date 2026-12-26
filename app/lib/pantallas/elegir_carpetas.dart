// TotalTeca 2026 – elegir con casillas qué carpetas y archivos de una unidad se añaden al catálogo.
import 'dart:io';
import 'dart:isolate';

import 'package:totalteca/pantallas/dialogo_movible.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../nucleo/catalogo.dart';
import '../util/ayuda_raton.dart';
import '../util/lectores_usb.dart';
import '../util/formato.dart';
import 'emoji.dart';
import '../idioma/idioma.dart';

/// Lo elegido: carpetas relativas a la ruta (con '/') y si van juntas en una unidad.
typedef SeleccionCarpetas = ({List<String> carpetas, bool juntas});

/// Muestra el árbol de carpetas de [raiz] con casillas. [iniciales]: las ya marcadas.
Future<SeleccionCarpetas?> elegirCarpetas(
  BuildContext context,
  String raiz, {
  List<String> iniciales = const [],
  bool juntasInicial = true,
  bool permitirSeparadas = true,
}) => mostrarDialogo<SeleccionCarpetas>(
  context: context,
  builder: (_) =>
      _DialogoCarpetas(raiz: raiz, iniciales: iniciales, juntas: juntasInicial, permitirSeparadas: permitirSeparadas),
);

class _Nodo {
  _Nodo(this.rel, this.nombre, this.nivel, {this.archivo = false, this.tamano = 0});
  final String rel; // ruta relativa con '/'
  final String nombre;
  final int nivel;
  final bool archivo;
  final int tamano;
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
      // Lector o disco USB que lee TotalTeca (Android no lo monta): lo que hay dentro lo sabe el núcleo.
      // La primera vez lee todo el disco: en segundo plano.
      final ruta = dir.replaceAll(r'\', '/');
      final virtual = LectoresUsb.esRaizLector(widget.raiz)
          ? await Isolate.run(() => Catalogo.listarVirtual(ruta))
          : null;
      for (final e in virtual ?? const <({String nombre, bool carpeta, int tamano})>[]) {
        final rel = n.rel.isEmpty ? e.nombre : '${n.rel}/${e.nombre}';
        hijos.add(_Nodo(rel, e.nombre, n.nivel + 1, archivo: !e.carpeta, tamano: e.tamano));
      }
      if (virtual == null) {
        await for (final e in Directory(dir).list(followLinks: false)) {
          final nombre = p.basename(e.path);
          final rel = n.rel.isEmpty ? nombre : '${n.rel}/$nombre';
          if (e is Directory) {
            hijos.add(_Nodo(rel, nombre, n.nivel + 1));
          } else if (e is File) {
            var tam = 0;
            try {
              tam = e.lengthSync();
            } catch (_) {}
            hijos.add(_Nodo(rel, nombre, n.nivel + 1, archivo: true, tamano: tam));
          }
        }
      }
      // Carpetas primero y luego archivos, cada grupo por nombre (como el Explorador).
      hijos.sort((a, b) {
        if (a.archivo != b.archivo) return a.archivo ? 1 : -1;
        return compararNombres(a.nombre, b.nombre);
      });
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

  /// Con archivos sueltos marcados, todo va en una sola unidad.
  bool get _hayArchivos {
    bool archivo(String rel) {
      final f = File(p.joinAll([widget.raiz, ...rel.split('/')]));
      return f.existsSync();
    }

    return _marcadas.any(archivo);
  }

  bool _tieneMarcadasDentro(String rel) => _marcadas.any((m) => m.startsWith('$rel/'));

  /// Marca de golpe todos los archivos que hay directamente en la carpeta [n] (sin sus subcarpetas).
  Future<void> _marcarArchivos(_Nodo n) async {
    if (n.hijos == null) await _abrir(n);
    if (!mounted) return;
    setState(() {
      n.abierto = true;
      for (final h in n.hijos ?? const <_Nodo>[]) {
        if (h.archivo && _incluidaPor(h.rel) == null) _marcadas.add(h.rel);
      }
    });
  }

  void _cambiar(_Nodo n, bool marcar) => setState(() {
    if (marcar) {
      // Al marcar una carpeta, las de dentro ya van incluidas.
      _marcadas.removeWhere((m) => m.startsWith('${n.rel}/'));
      _marcadas.add(n.rel);
    } else {
      _marcadas.remove(n.rel);
    }
  });

  /// Desmarca [n], que iba incluido con la carpeta [por]: [por] deja de ir entera y se marcan
  /// por separado todo lo demás que tenía dentro (como en las copias de seguridad de Windows).
  void _excluir(_Nodo n, String por) => setState(() {
    _marcadas.remove(por);
    var actual = _raiz;
    while (actual.rel != n.rel) {
      final hijos = actual.hijos ?? const <_Nodo>[];
      final siguiente = hijos.where((h) => n.rel == h.rel || n.rel.startsWith('${h.rel}/')).firstOrNull;
      if (siguiente == null) break;
      // Dentro de la carpeta que iba entera: los hermanos del camino siguen marcados.
      if (actual.rel == por || actual.rel.startsWith('$por/')) {
        for (final h in hijos) {
          if (h != siguiente) _marcadas.add(h.rel);
        }
      }
      actual = siguiente;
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
    final elegidas = _marcadas.toList()..sort(compararNombres);
    return AlertDialog(
      title: Text(tr('Elegir carpetas y archivos')),
      content: SizedBox(
        width: 560,
        height: (MediaQuery.sizeOf(context).height - 280).clamp(160.0, 480.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr(
                'Marca lo que quieres añadir de {raiz}: carpetas (cada una con todo su contenido) o '
                'archivos sueltos. Con el botón de la derecha de una carpeta marcas de golpe todos sus archivos.',
                {'raiz': widget.raiz},
              ),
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
                    ? Center(child: Text(tr('No se puede leer: {error}', {'error': _raiz.error})))
                    : visibles.isEmpty
                    ? Center(child: Text(tr('No hay nada en esta ruta.')))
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
                  ? tr('No hay nada marcado.')
                  : elegidas.length == 1
                  ? tr('Marcado: {first}', {'first': elegidas.first})
                  : tr('{length} elementos marcados: {x}', {'length': elegidas.length, 'x': elegidas.join(', ')}),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
            if (widget.permitirSeparadas && elegidas.length > 1 && !_hayArchivos) ...[
              const SizedBox(height: 4),
              RadioGroup<bool>(
                groupValue: _juntas,
                onChanged: (v) => setState(() => _juntas = v ?? true),
                child: Row(
                  children: [
                    Expanded(
                      child: RadioListTile(
                        dense: true,
                        value: true,
                        title: Text(tr('Una sola unidad con estas carpetas')),
                      ),
                    ),
                    Expanded(
                      child: RadioListTile(
                        dense: true,
                        value: false,
                        title: Text(tr('Cada carpeta como unidad aparte')),
                      ),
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
          child: Text(tr('Desmarcar todas')),
        ),
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancelar'))),
        FilledButton(
          onPressed: elegidas.isEmpty
              ? null
              : () => Navigator.pop(context, (
                  carpetas: elegidas,
                  juntas: _juntas || elegidas.length == 1 || _hayArchivos,
                )),
          child: Text(tr('Aceptar')),
        ),
      ],
    );
  }

  Widget _fila(_Nodo n, ColorScheme cs) {
    final por = _incluidaPor(n.rel);
    final heredada = por != null && por != n.rel; // la incluye una carpeta de más arriba
    final bool? valor = por != null ? true : (_tieneMarcadasDentro(n.rel) ? null : false);
    final sinHijos = n.archivo || (n.hijos != null && n.hijos!.isEmpty);
    return AyudaRaton(
      mensaje: [
        '${n.archivo ? tr('Archivo') : tr('Carpeta')}: ${n.nombre}',
        p.joinAll([widget.raiz, ...n.rel.split('/')]),
        if (n.archivo) tr('Tamaño: {tamano}', {'tamano': tamanoLegible(n.tamano)}),
        if (!n.archivo && n.hijos != null) cuenta(n.hijos!.length, 'elemento', 'elementos'),
        if (heredada) tr('Incluido con «{por}»', {'por': por}),
      ].join('\n'),
      child: Padding(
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
                      tooltip: n.abierto ? tr('Cerrar') : tr('Ver subcarpetas'),
                      icon: Icono(n.abierto ? Icons.expand_more : Icons.chevron_right),
                      onPressed: () => n.abierto ? setState(() => n.abierto = false) : _abrir(n),
                    ),
            ),
            Tooltip(
              message: heredada ? tr('Incluido con «{por}». Quita la marca para dejarlo fuera.', {'por': por}) : '',
              child: Checkbox(
                tristate: true,
                value: valor,
                onChanged: (_) => heredada ? _excluir(n, por) : _cambiar(n, valor != true),
              ),
            ),
            Icono(
              n.archivo ? Icons.insert_drive_file_outlined : Icons.folder,
              size: 18,
              color: n.archivo ? cs.primary : Colors.amber.shade700,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: InkWell(
                onTap: () => heredada ? _excluir(n, por) : _cambiar(n, valor != true),
                onDoubleTap: n.archivo ? null : () => n.abierto ? setState(() => n.abierto = false) : _abrir(n),
                child: Text(
                  n.error != null ? tr('{nombre}  (no se puede leer)', {'nombre': n.nombre}) : n.nombre,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            if (n.archivo)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(tamanoLegible(n.tamano), style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              )
            else if (!heredada)
              IconButton(
                iconSize: 18,
                visualDensity: VisualDensity.compact,
                tooltip: tr('Marcar todos los archivos de esta carpeta (sin sus subcarpetas)'),
                icon: const Icono(Icons.playlist_add_check),
                onPressed: () => _marcarArchivos(n),
              ),
          ],
        ),
      ),
    );
  }
}
