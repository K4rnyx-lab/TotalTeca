// TotalTeca 2026 – «Juntar» dos unidades: el contenido de una pasa a otra (las carpetas con el
// mismo nombre se juntan y, de un archivo repetido, se queda el más reciente).

import 'package:totalteca/pantallas/dialogo_movible.dart';
import 'package:material_ui/material_ui.dart';

import '../estado.dart';
import '../nucleo/catalogo.dart';
import '../nucleo/modelos.dart';
import '../util/formato.dart';
import 'acciones.dart';
import 'emoji.dart';
import 'iconos.dart';
import '../idioma/idioma.dart';

/// Texto con lo que ha pasado al juntar.
String resumenJuntar(({int anadidos, int sustituidos, int iguales}) r) {
  final partes = [
    cuenta(r.anadidos, 'archivo añadido', 'archivos añadidos'),
    if (r.sustituidos > 0) tr('{x} por uno más reciente', {'x': cuenta(r.sustituidos, 'sustituido', 'sustituidos')}),
    if (r.iguales > 0) cuenta(r.iguales, 'que ya estaba', 'que ya estaban'),
  ];
  return partes.join(', ');
}

/// Explicación común a todas las ventanas de «Juntar».
String get explicacionJuntar => tr(
  'Las carpetas con el mismo nombre se juntan en una; si un archivo está en las dos, se queda el más '
  'reciente; lo demás se añade. Los archivos de tus discos no se tocan.',
);

/// Unidad de [c] llamada [nombre] (sin distinguir mayúsculas) en [grupo] (null = «Sin grupo»).
Unidad? unidadConNombre(Catalogo c, int? grupo, String nombre, {int? salvo}) {
  final us = c.unidades();
  final gs = c.grupos();
  final conGrupo = {for (final g in gs) ...g.unidadesDirectas};
  final ids = grupo == null ? null : gs.where((g) => g.id == grupo).expand((g) => g.unidadesDirectas).toSet();
  for (final u in us) {
    if (u.id == salvo || u.nombre.toLowerCase() != nombre.toLowerCase()) continue;
    if (ids == null ? !conGrupo.contains(u.id) : ids.contains(u.id)) return u;
  }
  return null;
}

/// Dónde se junta: una unidad (o una carpeta suya) de un catálogo abierto.
typedef DestinoJuntar = ({SesionCatalogo sesion, Unidad unidad, Entrada? carpeta, bool quitar});

/// Botón derecho de una unidad: «Juntar con otra unidad…». El destino se elige en un árbol con todos
/// los catálogos abiertos, sus grupos, unidades y carpetas (se puede juntar dentro de una carpeta).
Future<void> juntarConOtra(BuildContext context, EstadoApp e, Unidad u) async {
  final c = e.catalogo;
  final origen = e.sesion;
  if (c == null || e.tarea != null) return;
  final hayOtra = e.sesiones.any((s) => s.unidades.any((x) => !(identical(s, origen) && x.id == u.id)));
  if (!hayOtra) {
    await mostrarError(context, tr('No hay otra unidad en los catálogos abiertos con la que juntarla.'));
    return;
  }
  final r = await mostrarDialogo<DestinoJuntar>(
    context: context,
    builder: (d) => DialogoJuntar(estado: e, origen: origen, unidad: u),
  );
  if (r == null || !context.mounted) return;
  final destino = r.unidad, carpeta = r.carpeta, ses = r.sesion;
  final mismo = identical(ses, origen);
  final donde = carpeta == null ? comillas(destino.nombre) : comillas('${destino.nombre} › ${carpeta.nombre}');
  final paso = tr('Juntar «{nombre}» con {donde}', {'nombre': u.nombre, 'donde': donde});
  ({int anadidos, int sustituidos, int iguales})? res;
  final ok = await intentar(
    context,
    () => e.enTarea(
      tr('Juntando «{nombre}» con {donde}…', {'nombre': u.nombre, 'donde': donde}),
      () => c.agrupar(paso, () async {
        res = await c.juntarEn(ses.catalogo!, u.id, en: destino.id, enCarpeta: carpeta?.id);
        if (r.quitar) await c.eliminarUnidad(u.id);
      }),
    ),
  );
  if (!mismo) e.recargarSesion(ses);
  e.recargar(conservarCarpeta: !r.quitar);
  if (mismo) {
    e.desplegarHasta(e.rutaUnidad(destino.id));
    e.seleccionar(NodoUnidad(destino.id));
  }
  if (!ok || res == null || !context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          tr(
            'Juntada «{nombre}» en {donde}{x}: {x2}'
            '{x3} (sin guardar todavía).',
            {
              'nombre': u.nombre,
              'donde': donde,
              'x': mismo ? '' : ' (${ses.catalogo!.nombre})',
              'x2': resumenJuntar(res!),
              'x3': r.quitar ? tr('; «{nombre}» se ha quitado', {'nombre': u.nombre}) : '',
            },
          ),
        ),
      ),
    );
}

/// Elegir dónde se junta [unidad] (de [origen]): árbol desplegable con los catálogos abiertos.
class DialogoJuntar extends StatefulWidget {
  const DialogoJuntar({super.key, required this.estado, required this.origen, required this.unidad});
  final EstadoApp estado;
  final SesionCatalogo origen;
  final Unidad unidad;
  @override
  State<DialogoJuntar> createState() => _DialogoJuntarState();
}

/// Un elemento elegible del árbol.
class _Eleccion {
  _Eleccion(this.sesion, this.unidad, this.ruta, [this.carpeta]);
  final SesionCatalogo sesion;
  final Unidad unidad;
  final Entrada? carpeta;

  /// «Catálogo › Grupo › Unidad › Carpeta», calculada al elegir (al cerrar, el catálogo está ocupado).
  final String ruta;
  bool es(SesionCatalogo s, Unidad u, [Entrada? c]) =>
      identical(s, sesion) && u.id == unidad.id && c?.id == carpeta?.id;
}

class _DialogoJuntarState extends State<DialogoJuntar> {
  _Eleccion? _elegida;
  bool _quitar = true;
  String _filtro = '';

  /// Ramas desplegadas: `c0` catálogo, `c0/g7` grupo, `c0/s` sin grupo, `c0/u3` unidad y `c0/e9` carpeta.
  final Set<String> _abiertas = {};
  final _scroll = ScrollController();

  List<SesionCatalogo> get _sesiones => widget.estado.sesiones;
  String _c(SesionCatalogo s) => 'c${_sesiones.indexOf(s)}';

  @override
  void initState() {
    super.initState();
    // El catálogo de la unidad, desplegado; si hay otra unidad con el mismo nombre, es la candidata
    // más probable: se elige y se despliega su grupo.
    final o = widget.origen;
    _abiertas.add(_c(o));
    final n = widget.unidad.nombre.toLowerCase();
    for (final s in [o, ..._sesiones.where((x) => !identical(x, o))]) {
      final igual = s.unidades.where((x) => x.nombre.toLowerCase() == n && !_esOrigen(s, x)).firstOrNull;
      if (igual == null) continue;
      _elegida = _Eleccion(s, igual, _ruta(s, igual));
      _abiertas.add(_c(s));
      for (final g in s.grupos) {
        if (g.unidadesDirectas.contains(igual.id)) _abrirGrupo(s, g);
      }
      break;
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _abrirGrupo(SesionCatalogo s, Grupo g) {
    _abiertas.add('${_c(s)}/g${g.id}');
    final padre = g.padre == null ? null : s.grupo(g.padre!);
    if (padre != null) _abrirGrupo(s, padre);
  }

  bool _esOrigen(SesionCatalogo s, Unidad u) => identical(s, widget.origen) && u.id == widget.unidad.id;

  /// «Catálogo › Grupo › Unidad › Carpeta».
  String _ruta(SesionCatalogo s, Unidad u, [Entrada? carpeta]) {
    final gs = [
      for (final g in s.grupos)
        if (g.unidadesDirectas.contains(u.id)) g,
    ];
    final grupos = <String>[];
    for (Grupo? g = gs.firstOrNull; g != null; g = g.padre == null ? null : s.grupo(g.padre!)) {
      grupos.insert(0, g.nombre);
    }
    return [
      s.catalogo!.nombre,
      if (gs.isEmpty) tr('Sin grupo') else ...grupos,
      u.nombre,
      // antepasados() ya incluye la propia carpeta.
      if (carpeta != null)
        for (final a in s.catalogo!.antepasados(carpeta.id)) a.nombre,
    ].join(' › ');
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final u = widget.unidad;
    final tam = MediaQuery.sizeOf(context);
    final el = _elegida;
    final filas = _filtro.isEmpty ? _arbol(context) : _encontradas(context);
    return AlertDialog(
      title: Text(tr('Juntar «{nombre}» con otra unidad', {'nombre': u.nombre})),
      content: SizedBox(
        width: (tam.width - 80).clamp(320.0, 620.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr(
                'El contenido de «{nombre}» pasa a la unidad o carpeta que elijas (despliega con ▸; '
                'puede ser de otro catálogo abierto). {explicacionJuntar}',
                {'nombre': u.nombre, 'explicacionJuntar': explicacionJuntar},
              ),
            ),
            const SizedBox(height: 8),
            _linea(context, tr('De:'), _ruta(widget.origen, u)),
            _linea(
              context,
              'A:',
              el == null ? tr('elige abajo una unidad o una carpeta') : el.ruta,
              apagado: el == null,
            ),
            const SizedBox(height: 8),
            TextField(
              decoration: InputDecoration(
                prefixIcon: Icono(Icons.search),
                hintText: tr('Buscar unidad por nombre'),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _filtro = v.trim()),
            ),
            const SizedBox(height: 4),
            Container(
              // Nada fuera de pantalla: el árbol se ajusta al alto de la ventana y se desplaza por dentro.
              height: (tam.height * 0.42).clamp(140.0, 420.0),
              decoration: BoxDecoration(
                border: Border.all(color: cs.outlineVariant),
                borderRadius: BorderRadius.circular(6),
              ),
              child: filas.isEmpty
                  ? Padding(padding: EdgeInsets.all(12), child: Text(tr('Ninguna unidad con ese nombre.')))
                  : Scrollbar(
                      controller: _scroll,
                      thumbVisibility: true,
                      child: ListView(controller: _scroll, children: filas),
                    ),
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _quitar,
              onChanged: (v) => setState(() => _quitar = v ?? true),
              title: Text(tr('Quitar «{nombre}» del catálogo al terminar', {'nombre': u.nombre})),
              subtitle: Text(tr('Así queda una sola unidad con todo. Se puede deshacer con Ctrl+Z.')),
            ),
          ],
        ),
      ),
      scrollable: true,
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancelar'))),
        FilledButton(
          onPressed: el == null
              ? null
              : () => Navigator.pop<DestinoJuntar>(context, (
                  sesion: el.sesion,
                  unidad: el.unidad,
                  carpeta: el.carpeta,
                  quitar: _quitar,
                )),
          child: Text(
            el == null ? tr('Juntar') : tr('Juntar en «{x}»', {'x': (el.carpeta?.nombre ?? el.unidad.nombre)}),
          ),
        ),
      ],
    );
  }

  Widget _linea(BuildContext context, String que, String texto, {bool apagado = false}) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 32,
            child: Text(que, style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          Expanded(
            child: Text(
              texto,
              style: TextStyle(
                color: apagado ? cs.onSurfaceVariant : null,
                fontStyle: apagado ? FontStyle.italic : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Con texto en el buscador: las unidades que lo contienen, de todos los catálogos abiertos.
  List<Widget> _encontradas(BuildContext context) {
    final f = _filtro.toLowerCase();
    return [
      for (final s in _sesiones)
        for (final x in s.unidades)
          if (x.nombre.toLowerCase().contains(f) && !_esOrigen(s, x))
            _fila(
              context,
              nivel: 0,
              icono: iconoSoporte(x.tipoSoporte),
              texto: x.nombre,
              detalle:
                  '${_ruta(s, x).split(' › ').reversed.skip(1).toList().reversed.join(' › ')} · '
                  '${tamanoLegible(x.usado)}',
              elegida: _elegida?.es(s, x) ?? false,
              alElegir: () => setState(() => _elegida = _Eleccion(s, x, _ruta(s, x))),
            ),
    ];
  }

  List<Widget> _arbol(BuildContext context) {
    final filas = <Widget>[];
    for (final s in _sesiones) {
      final k = _c(s);
      final abierto = _abiertas.contains(k);
      filas.add(
        _fila(
          context,
          nivel: 0,
          clave: k,
          desplegable: true,
          icono: Icons.library_books_outlined,
          texto: s.catalogo!.nombre,
          negrita: true,
          detalle: identical(s, widget.origen) ? tr('este catálogo') : null,
        ),
      );
      if (!abierto) continue;
      void grupos(int? padre, int nivel) {
        for (final g in s.gruposHijos(padre)) {
          final kg = '$k/g${g.id}';
          filas.add(
            _fila(
              context,
              nivel: nivel,
              clave: kg,
              desplegable: true,
              icono: Icons.folder_special_outlined,
              texto: g.nombre,
            ),
          );
          if (!_abiertas.contains(kg)) continue;
          grupos(g.id, nivel + 1);
          for (final x in s.unidadesDeGrupo(g.id)) {
            _unidad(context, filas, s, x, nivel + 1);
          }
        }
      }

      grupos(null, 1);
      final sueltas = s.unidadesSinGrupo();
      if (sueltas.isNotEmpty) {
        final ks = '$k/s';
        filas.add(
          _fila(context, nivel: 1, clave: ks, desplegable: true, icono: Icons.inbox_outlined, texto: tr('Sin grupo')),
        );
        if (_abiertas.contains(ks)) {
          for (final x in sueltas) {
            _unidad(context, filas, s, x, 2);
          }
        }
      }
    }
    return filas;
  }

  void _unidad(BuildContext context, List<Widget> filas, SesionCatalogo s, Unidad x, int nivel) {
    final origen = _esOrigen(s, x);
    final ku = '${_c(s)}/u${x.id}';
    final subs = origen ? const <Entrada>[] : s.subcarpetas(x.id, null);
    filas.add(
      _fila(
        context,
        nivel: nivel,
        clave: ku,
        desplegable: subs.isNotEmpty,
        icono: iconoSoporte(x.tipoSoporte),
        texto: x.nombre,
        detalle: origen ? tr('la que se junta') : tamanoLegible(x.usado),
        apagada: origen,
        elegida: _elegida?.es(s, x) ?? false,
        alElegir: origen ? null : () => setState(() => _elegida = _Eleccion(s, x, _ruta(s, x))),
      ),
    );
    if (_abiertas.contains(ku)) _carpetas(context, filas, s, x, subs, nivel + 1);
  }

  void _carpetas(BuildContext context, List<Widget> filas, SesionCatalogo s, Unidad x, List<Entrada> l, int nivel) {
    for (final c in l) {
      final kc = '${_c(s)}/e${c.id}';
      final subs = s.subcarpetas(x.id, c.id);
      filas.add(
        _fila(
          context,
          nivel: nivel,
          clave: kc,
          desplegable: subs.isNotEmpty,
          icono: Icons.folder_outlined,
          texto: c.nombre,
          elegida: _elegida?.es(s, x, c) ?? false,
          alElegir: () => setState(() => _elegida = _Eleccion(s, x, _ruta(s, x, c), c)),
        ),
      );
      if (_abiertas.contains(kc)) _carpetas(context, filas, s, x, subs, nivel + 1);
    }
  }

  /// Una fila del árbol. Las que no se pueden elegir (catálogo, grupo) se despliegan al pulsarlas.
  Widget _fila(
    BuildContext context, {
    required int nivel,
    required IconData icono,
    required String texto,
    String? clave,
    bool desplegable = false,
    String? detalle,
    bool negrita = false,
    bool apagada = false,
    bool elegida = false,
    VoidCallback? alElegir,
  }) {
    final cs = Theme.of(context).colorScheme;
    final abierta = clave != null && _abiertas.contains(clave);
    void alternar() => setState(() => abierta ? _abiertas.remove(clave) : _abiertas.add(clave!));
    final color = apagada ? cs.onSurface.withValues(alpha: 0.38) : (elegida ? cs.onSecondaryContainer : null);
    return Material(
      color: elegida ? cs.secondaryContainer : Colors.transparent,
      child: InkWell(
        onTap: alElegir ?? (desplegable && clave != null ? alternar : null),
        child: Padding(
          padding: EdgeInsets.only(left: 4.0 + nivel * 18, right: 8),
          child: SizedBox(
            height: 30,
            child: Row(
              children: [
                SizedBox(
                  width: 24,
                  child: desplegable
                      ? IconButton(
                          padding: EdgeInsets.zero,
                          iconSize: 18,
                          tooltip: abierta ? tr('Plegar') : tr('Desplegar'),
                          icon: Icono(abierta ? Icons.expand_more : Icons.chevron_right),
                          onPressed: alternar,
                        )
                      : null,
                ),
                Icono(icono, size: 18, color: color),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    texto,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: color, fontWeight: negrita || elegida ? FontWeight.bold : null),
                  ),
                ),
                if (detalle != null) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      detalle,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: apagada ? color : cs.onSurfaceVariant),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
