// TotalTeca 2026 – etiquetas propias («Favoritos», «Revisar»…) y valoración con estrellas
// de unidades, carpetas y archivos: menús del botón derecho (también para varios elementos
// marcados a la vez), gestión de etiquetas, estrellas y etiquetas en la lista y en Propiedades.
// Solo cambian el catálogo (que queda «sin guardar», como con las demás ediciones).
import 'dart:async';

import 'package:totalteca/pantallas/dialogo_movible.dart';
import 'package:material_ui/material_ui.dart';

import '../estado.dart';
import '../nucleo/modelos.dart';
import 'acciones.dart';
import 'emoji.dart';
import 'menus.dart';
import '../idioma/idioma.dart';
import '../util/tactil.dart' show Forma, formaPantalla;

/// Colores para elegir al crear o cambiar una etiqueta (ARGB). El primero es el de TotalTeca.
const coloresEtiqueta = <int>[
  0xFF0F766E, // verde azulado
  0xFFF59E0B, // ámbar
  0xFFB5574E, // rojo teja
  0xFF2563EB, // azul
  0xFF7C3AED, // morado
  0xFFDB2777, // rosa
  0xFF16A34A, // verde
  0xFF64748B, // gris
];

Color colorDeEtiqueta(BuildContext context, Etiqueta t) =>
    t.color == 0 ? Theme.of(context).colorScheme.primary : Color(t.color);

/// Texto blanco o negro, el que mejor se lea sobre [fondo].
Color _tintaSobre(Color fondo) => fondo.computeLuminance() > 0.5 ? Colors.black87 : Colors.white;

/// «★★★» (para ordenar, ajustar columnas e informes en pantalla). Vacío = sin valorar.
String estrellasTexto(int n) => n <= 0 ? '' : '★' * n.clamp(0, 5);

/// Nombres de las etiquetas, separados por comas.
String nombresEtiquetas(SesionCatalogo s, List<int> ids) => [for (final id in ids) ?s.etiqueta(id)?.nombre].join(', ');

// --- a qué se aplica -------------------------------------------------------------

/// Unidades y carpetas o archivos a los que se aplica una orden del menú.
class Objetivos {
  const Objetivos({this.unidades = const [], this.entradas = const []});
  final List<int> unidades, entradas;
  int get total => unidades.length + entradas.length;
  bool get vacio => total == 0;
}

/// Lo que hay bajo el botón derecho ([clave] 'u5', 'c12' o 'f34'), o todo lo marcado si
/// [clave] es una de las filas marcadas (como en el Explorador de Windows). Los grupos y
/// el catálogo no llevan etiquetas ni estrellas.
Objetivos objetivosDe(EstadoApp e, String clave, {bool conMarcados = true}) {
  final claves = conMarcados && e.marcados.contains(clave) ? e.marcados : {clave};
  final u = <int>[], x = <int>[];
  for (final k in claves) {
    final id = int.tryParse(k.substring(1));
    if (id == null) continue;
    if (k[0] == 'u') u.add(id);
    if (k[0] == 'c' || k[0] == 'f') x.add(id);
  }
  return Objetivos(unidades: u, entradas: x);
}

/// Etiquetas y estrellas que tienen ahora los [o] (se leen del catálogo, al día).
({List<List<int>> etiquetas, List<int> estrellas}) _actuales(EstadoApp e, Objetivos o) {
  final c = e.catalogo!;
  final etiquetas = <List<int>>[], estrellas = <int>[];
  for (final id in o.unidades) {
    final u = e.unidad(id);
    if (u == null) continue;
    etiquetas.add(u.etiquetas);
    estrellas.add(u.valoracion);
  }
  for (final id in o.entradas) {
    try {
      final x = c.entrada(id);
      etiquetas.add(x.etiquetas);
      estrellas.add(x.valoracion);
    } catch (_) {}
  }
  return (etiquetas: etiquetas, estrellas: estrellas);
}

/// Tras poner o quitar etiquetas o estrellas: se vuelven a leer unidades, etiquetas y el
/// contenido de las carpetas, y se ponen al día los resultados de la búsqueda (sin perder
/// la fila elegida ni la carpeta abierta).
void refrescarMarcas(EstadoApp e) {
  final c = e.catalogo;
  if (c == null) return;
  e.sesion.leer();
  for (final r in e.resultados ?? const <Entrada>[]) {
    try {
      final n = c.entrada(r.id);
      r
        ..valoracion = n.valoracion
        ..etiquetas = n.etiquetas;
    } catch (_) {}
  }
  final m = e.entradaMarcada;
  if (m != null) {
    try {
      final n = c.entrada(m.id);
      m
        ..valoracion = n.valoracion
        ..etiquetas = n.etiquetas;
    } catch (_) {}
  }
  e.avisar();
}

Future<void> _hacer(BuildContext context, EstadoApp e, void Function() f) async {
  try {
    f();
  } catch (err) {
    if (context.mounted) await mostrarError(context, err);
  } finally {
    refrescarMarcas(e);
  }
}

Future<void> ponerEtiqueta(BuildContext context, EstadoApp e, Objetivos o, int etiqueta, bool poner) => _hacer(
  context,
  e,
  () => e.catalogo!.marcarEtiqueta(etiqueta, unidades: o.unidades, entradas: o.entradas, poner: poner),
);

Future<void> ponerValoracion(BuildContext context, EstadoApp e, Objetivos o, int estrellas) =>
    _hacer(context, e, () => e.catalogo!.valorar(estrellas, unidades: o.unidades, entradas: o.entradas));

// --- menús -------------------------------------------------------------------------

PopupMenuItem<VoidCallback> _item(Widget icono, String texto, VoidCallback? f, {Widget? detras}) =>
    PopupMenuItem<VoidCallback>(
      value: f,
      enabled: f != null,
      height: 30,
      child: Row(
        children: [
          SizedBox(width: 20, child: Center(child: icono)),
          const SizedBox(width: 12),
          Expanded(child: Text(texto)),
          if (detras != null) ...[const SizedBox(width: 16), detras],
        ],
      ),
    );

Future<void> _menu(BuildContext context, Offset pos, List<PopupMenuEntry<VoidCallback>> items) async {
  final caja = Overlay.of(context).context.findRenderObject() as RenderBox;
  final f = await menuUnico<VoidCallback>(
    context: context,
    position: RelativeRect.fromRect(pos & const Size(1, 1), Offset.zero & caja.size),
    items: items,
  );
  f?.call();
}

/// «Etiquetas ▸» y «Valoración ▸» para el menú del botón derecho de [clave] ('u5', 'c12', 'f34').
List<PopupMenuEntry<VoidCallback>> opcionesMarcas(
  BuildContext context,
  EstadoApp e,
  String clave,
  Offset pos, {
  bool libre = true,
  bool conMarcados = true,
}) {
  final o = objetivosDe(e, clave, conMarcados: conMarcados);
  if (o.vacio) return const [];
  final varios = o.total > 1 ? ' (${o.total})' : '';
  const flecha = Icono(Icons.chevron_right, size: 18);
  return [
    const PopupMenuDivider(height: 7),
    _item(
      const Icono(Icons.label_outline, size: 20),
      tr('Etiquetas{varios}', {'varios': varios}),
      libre ? () => menuEtiquetas(context, e, o, pos) : null,
      detras: flecha,
    ),
    _item(
      const Icono(Icons.star_outline, size: 20),
      tr('Valoración{varios}', {'varios': varios}),
      libre ? () => menuValoracion(context, e, o, pos) : null,
      detras: flecha,
    ),
  ];
}

/// Casillas de cada etiqueta (a medias si solo la llevan algunos de los elegidos),
/// «Nueva etiqueta…» y «Gestionar etiquetas…».
Future<void> menuEtiquetas(BuildContext context, EstadoApp e, Objetivos o, Offset pos) async {
  if (e.catalogo == null) return;
  final actuales = _actuales(e, o).etiquetas;
  final items = <PopupMenuEntry<VoidCallback>>[];
  for (final t in e.sesion.etiquetas) {
    final n = actuales.where((l) => l.contains(t.id)).length;
    final todas = actuales.isNotEmpty && n == actuales.length;
    items.add(
      _item(
        Icono(
          todas
              ? Icons.check_box_outlined
              : n > 0
              ? Icons.indeterminate_check_box_outlined
              : Icons.check_box_outline_blank,
          size: 20,
        ),
        t.nombre,
        () => ponerEtiqueta(context, e, o, t.id, !todas),
        detras: Builder(
          builder: (context) => Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(color: colorDeEtiqueta(context, t), shape: BoxShape.circle),
          ),
        ),
      ),
    );
  }
  if (items.isEmpty) {
    items.add(_item(const SizedBox(), tr('Aún no hay etiquetas'), null));
  }
  items.addAll([
    const PopupMenuDivider(height: 7),
    _item(const Icono(Icons.new_label_outlined, size: 20), tr('Nueva etiqueta…'), () async {
      final id = await nuevaEtiqueta(context, e);
      if (id != null && context.mounted) await ponerEtiqueta(context, e, o, id, true);
    }),
    _item(
      const Icono(Icons.settings_outlined, size: 20),
      tr('Gestionar etiquetas…'),
      () => gestionarEtiquetas(context, e),
    ),
  ]);
  await _menu(context, pos, items);
}

/// ★★★★★ a ★ y «Sin valorar»; marcado el valor que tienen todos los elegidos, si es el mismo.
Future<void> menuValoracion(BuildContext context, EstadoApp e, Objetivos o, Offset pos) async {
  if (e.catalogo == null) return;
  final est = _actuales(e, o).estrellas;
  final igual = est.isNotEmpty && est.every((v) => v == est.first) ? est.first : -1;
  Widget marca(int v) => Icono(igual == v ? Icons.check : null, size: 18);
  await _menu(context, pos, [
    for (var n = 5; n >= 1; n--)
      _item(
        marca(n),
        cuantasEstrellas(n),
        () => ponerValoracion(context, e, o, n),
        detras: Estrellas(valor: n, tamano: 16),
      ),
    const PopupMenuDivider(height: 7),
    _item(marca(0), tr('Sin valorar'), () => ponerValoracion(context, e, o, 0)),
  ]);
}

String cuantasEstrellas(int n) => n == 1 ? tr('1 estrella') : tr('{n} estrellas', {'n': n});

// --- crear, cambiar y eliminar etiquetas -------------------------------------------------

/// Pide nombre y color; devuelve el id de la etiqueta creada (null si se cancela).
Future<int?> nuevaEtiqueta(BuildContext context, EstadoApp e) async {
  final c = e.catalogo;
  if (c == null) return null;
  final usados = {for (final t in e.sesion.etiquetas) t.color};
  final color = coloresEtiqueta.firstWhere((x) => !usados.contains(x), orElse: () => coloresEtiqueta.first);
  final r = await _dialogoEtiqueta(context, tr('Nueva etiqueta'), '', color, tr('Crear'));
  if (r == null) return null;
  try {
    final id = c.crearEtiqueta(r.nombre, color: r.color);
    refrescarMarcas(e);
    return id;
  } catch (err) {
    if (context.mounted) await mostrarError(context, err);
    return null;
  }
}

Future<({String nombre, int color})?> _dialogoEtiqueta(
  BuildContext context,
  String titulo,
  String nombre,
  int color,
  String boton,
) {
  final ctl = TextEditingController(text: nombre)
    ..selection = TextSelection(baseOffset: 0, extentOffset: nombre.length);
  var elegido = color;
  return mostrarDialogo<({String nombre, int color})>(
    context: context,
    builder: (d) => StatefulBuilder(
      builder: (d, set) {
        void aceptar() {
          if (ctl.text.trim().isEmpty) return;
          Navigator.pop(d, (nombre: ctl.text.trim(), color: elegido));
        }

        return AlertDialog(
          scrollable: true,
          title: Text(titulo),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: ctl,
                  autofocus: true,
                  decoration: InputDecoration(labelText: tr('Nombre'), hintText: tr('Favoritos, Revisar…')),
                  onChanged: (_) => set(() {}),
                  onSubmitted: (_) => aceptar(),
                ),
                const SizedBox(height: 16),
                Text(tr('Color')),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final x in coloresEtiqueta)
                      Semantics(
                        button: true,
                        selected: x == elegido,
                        label: tr('Color'),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => set(() => elegido = x),
                          child: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: Color(x),
                              shape: BoxShape.circle,
                              border: Border.all(
                                width: 3,
                                color: x == elegido ? Theme.of(d).colorScheme.onSurface : Colors.transparent,
                              ),
                            ),
                            child: x == elegido ? Icono(Icons.check, size: 18, color: _tintaSobre(Color(x))) : null,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('Cancelar'))),
            FilledButton(onPressed: ctl.text.trim().isEmpty ? null : aceptar, child: Text(boton)),
          ],
        );
      },
    ),
  );
}

/// Lista de etiquetas del catálogo: crear, cambiar nombre y color, y eliminar (con confirmación;
/// se quita de todo lo que la llevaba).
Future<void> gestionarEtiquetas(BuildContext context, EstadoApp e) async {
  final c = e.catalogo;
  if (c == null) return;
  await mostrarDialogo<void>(
    context: context,
    builder: (d) => StatefulBuilder(
      builder: (d, set) {
        final etiquetas = c.etiquetas();
        final cs = Theme.of(d).colorScheme;
        return AlertDialog(
          title: Text(tr('Etiquetas')),
          content: SizedBox(
            width: 460,
            height: (MediaQuery.sizeOf(context).height - 280).clamp(160.0, 360.0),
            child: etiquetas.isEmpty
                ? Center(
                    child: Text(
                      tr(
                        'Aún no hay etiquetas.\nCon ellas puedes marcar unidades, carpetas y archivos\n'
                        '(«Favoritos», «Revisar», «Copia de seguridad»…).',
                      ),
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView(
                    children: [
                      for (final t in etiquetas)
                        ListTile(
                          dense: true,
                          leading: ChipEtiqueta(etiqueta: t),
                          title: Text(t.nombre),
                          subtitle: Text(
                            t.usos == 0
                                ? tr('Sin usar')
                                : (t.usos == 1 ? tr('En 1 elemento') : tr('En {usos} elementos', {'usos': t.usos})),
                            style: TextStyle(color: cs.onSurfaceVariant),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: tr('Cambiar nombre y color'),
                                icon: const Icono(Icons.edit_outlined),
                                onPressed: () async {
                                  final r = await _dialogoEtiqueta(
                                    d,
                                    tr('Cambiar etiqueta'),
                                    t.nombre,
                                    t.color == 0 ? coloresEtiqueta.first : t.color,
                                    tr('Cambiar'),
                                  );
                                  if (r == null) return;
                                  try {
                                    c.cambiarEtiqueta(t.id, r.nombre, r.color);
                                  } catch (err) {
                                    if (d.mounted) await mostrarError(d, err);
                                  }
                                  refrescarMarcas(e);
                                  set(() {});
                                },
                              ),
                              IconButton(
                                tooltip: tr('Eliminar etiqueta'),
                                icon: Icono(Icons.delete_outline, color: cs.error),
                                onPressed: () async {
                                  final ok = await confirmar(
                                    d,
                                    tr('Eliminar etiqueta'),
                                    tr(
                                      '¿Eliminar la etiqueta «{nombre}»?'
                                      '{x}'
                                      '\n\nSolo cambia el catálogo; los archivos de los discos no se tocan.',
                                      {
                                        'nombre': t.nombre,
                                        'x': t.usos > 0
                                            ? tr('\n\nSe quitará de {x}.', {
                                                'x': t.usos == 1
                                                    ? tr('el elemento que la lleva')
                                                    : tr('los {usos} elementos que la llevan', {'usos': t.usos}),
                                              })
                                            : '',
                                      },
                                    ),
                                    si: tr('Eliminar'),
                                  );
                                  if (!ok) return;
                                  try {
                                    c.eliminarEtiqueta(t.id);
                                  } catch (err) {
                                    if (d.mounted) await mostrarError(d, err);
                                  }
                                  refrescarMarcas(e);
                                  set(() {});
                                },
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
          actions: [
            TextButton.icon(
              onPressed: () async {
                await nuevaEtiqueta(d, e);
                set(() {});
              },
              icon: const Icono(Icons.new_label_outlined),
              label: Text(tr('Nueva etiqueta…')),
            ),
            FilledButton(onPressed: () => Navigator.pop(d), child: Text(tr('Cerrar'))),
          ],
        );
      },
    ),
  );
}

// --- piezas para la lista y Propiedades --------------------------------------------

/// Cinco estrellas; con [alCambiar] se pueden pulsar (pulsar la que ya está quita la valoración).
class Estrellas extends StatelessWidget {
  const Estrellas({super.key, required this.valor, this.tamano = 16, this.alCambiar});
  final int valor;
  final double tamano;
  final void Function(int)? alCambiar;

  @override
  Widget build(BuildContext context) {
    final llena = Theme.of(context).brightness == Brightness.dark ? const Color(0xFFFBBF24) : const Color(0xFFF59E0B);
    final vacia = Theme.of(context).colorScheme.outlineVariant;
    return Semantics(
      label: valor == 0 ? tr('Sin valorar') : cuantasEstrellas(valor),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 1; i <= 5; i++)
            alCambiar == null
                ? Icono(i <= valor ? Icons.star : Icons.star_border, size: tamano, color: i <= valor ? llena : vacia)
                : InkResponse(
                    radius: tamano,
                    onTap: () => alCambiar!(i == valor ? 0 : i),
                    child: Tooltip(
                      message: i == valor ? tr('Quitar la valoración') : cuantasEstrellas(i),
                      child: Icono(
                        i <= valor ? Icons.star : Icons.star_border,
                        size: tamano,
                        color: i <= valor ? llena : vacia,
                      ),
                    ),
                  ),
        ],
      ),
    );
  }
}

/// Etiqueta pequeña con su color.
class ChipEtiqueta extends StatelessWidget {
  const ChipEtiqueta({super.key, required this.etiqueta, this.pequena = false});
  final Etiqueta etiqueta;
  final bool pequena;

  @override
  Widget build(BuildContext context) {
    final fondo = colorDeEtiqueta(context, etiqueta);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: pequena ? 6 : 8, vertical: pequena ? 1 : 3),
      decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(8)),
      child: Text(
        etiqueta.nombre,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: pequena ? 11 : 12, color: _tintaSobre(fondo), height: 1.2),
      ),
    );
  }
}

/// Las etiquetas de un elemento, en una sola línea (celdas de la lista).
class EtiquetasEnLinea extends StatelessWidget {
  const EtiquetasEnLinea({super.key, required this.sesion, required this.ids});
  final SesionCatalogo sesion;
  final List<int> ids;

  @override
  Widget build(BuildContext context) {
    final ts = [for (final id in ids) ?sesion.etiqueta(id)];
    if (ts.isEmpty) return const SizedBox();
    return ClipRect(
      child: Row(
        children: [
          for (final t in ts)
            Flexible(
              child: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: ChipEtiqueta(etiqueta: t, pequena: true),
              ),
            ),
        ],
      ),
    );
  }
}

/// En Propiedades: valoración (estrellas que se pueden pulsar), etiquetas (con «Cambiar…»)
/// y, en las unidades, las notas (texto libre; se guardan al cerrar o con «Guardar notas»).
class EditorMarcas extends StatefulWidget {
  const EditorMarcas({super.key, required this.estado, this.unidad, this.entrada});
  final EstadoApp estado;
  final int? unidad, entrada;

  @override
  State<EditorMarcas> createState() => _EditorMarcasState();
}

class _EditorMarcasState extends State<EditorMarcas> {
  EstadoApp get e => widget.estado;
  Objetivos get _solo =>
      widget.unidad != null ? Objetivos(unidades: [widget.unidad!]) : Objetivos(entradas: [widget.entrada!]);
  late final TextEditingController _notas = TextEditingController(text: _notasGuardadas);
  String _notasGuardadas = '';

  @override
  void initState() {
    super.initState();
    if (widget.unidad != null) {
      _notasGuardadas = e.unidad(widget.unidad!)?.notas ?? '';
      _notas.text = _notasGuardadas;
    }
  }

  /// Guarda [texto] como notas de la unidad. Devuelve false si no se pudo.
  static bool _guardar(EstadoApp e, int unidad, String texto) {
    final c = e.catalogo;
    if (c == null) return false;
    try {
      c.ponerNotas(unidad, texto);
      e.sesion.leer();
      e.avisar();
      return true;
    } catch (_) {
      return false;
    }
  }

  void _guardarNotas() {
    final u = widget.unidad;
    if (u == null || _notas.text == _notasGuardadas) return;
    if (_guardar(e, u, _notas.text)) _notasGuardadas = _notas.text;
  }

  @override
  void dispose() {
    // Al cerrar Propiedades se guardan las notas cambiadas (justo después, fuera del cierre del cuadro).
    final u = widget.unidad, texto = _notas.text, estado = e;
    if (u != null && texto != _notasGuardadas) scheduleMicrotask(() => _guardar(estado, u, texto));
    _notas.dispose();
    super.dispose();
  }

  ({int estrellas, List<int> etiquetas}) _ahora() {
    final a = _actuales(e, _solo);
    return (
      estrellas: a.estrellas.isEmpty ? 0 : a.estrellas.first,
      etiquetas: a.etiquetas.isEmpty ? const <int>[] : a.etiquetas.first,
    );
  }

  /// Con [arribaSiEstrecho], en poco ancho (móvil en vertical) el título va encima y el valor a todo el ancho (las
  /// notas se leían a trozos en un recuadro estrecho: A55 con la APK 29).
  Widget _fila(String titulo, Widget valor, {bool arribaSiEstrecho = false}) {
    final cs = Theme.of(context).colorScheme;
    if (arribaSiEstrecho) {
      return LayoutBuilder(
        builder: (context, c) {
          if (c.maxWidth >= 480) return _fila(titulo, valor);
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(titulo, style: TextStyle(color: cs.onSurfaceVariant)),
                const SizedBox(height: 6),
                valor,
              ],
            ),
          );
        },
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 170,
            child: Text(titulo, style: TextStyle(color: cs.onSurfaceVariant)),
          ),
          Expanded(child: valor),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (e.catalogo == null) return const SizedBox();
    final a = _ahora();
    final libre = e.tarea == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fila(
          tr('Valoración'),
          Row(
            children: [
              Estrellas(
                valor: a.estrellas,
                tamano: 22,
                alCambiar: libre
                    ? (n) async {
                        await ponerValoracion(context, e, _solo, n);
                        if (mounted) setState(() {});
                      }
                    : null,
              ),
              const SizedBox(width: 8),
              Text(a.estrellas == 0 ? tr('Sin valorar') : cuantasEstrellas(a.estrellas)),
            ],
          ),
        ),
        _fila(
          tr('Etiquetas'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final id in a.etiquetas)
                if (e.sesion.etiqueta(id) case final t?) ChipEtiqueta(etiqueta: t),
              if (a.etiquetas.isEmpty) Text(tr('Ninguna')),
              Builder(
                builder: (bc) => TextButton.icon(
                  onPressed: libre
                      ? () async {
                          final caja = bc.findRenderObject() as RenderBox;
                          final pos = caja.localToGlobal(Offset(0, caja.size.height));
                          await menuEtiquetas(context, e, _solo, pos);
                          if (mounted) setState(() {});
                        }
                      : null,
                  icon: const Icono(Icons.label_outline, size: 18),
                  label: Text(tr('Cambiar…')),
                ),
              ),
            ],
          ),
        ),
        if (widget.unidad != null)
          _fila(
            tr('Notas'),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                TextField(
                  controller: _notas,
                  minLines: 3,
                  // En el móvil, enteras: la ventana ya se desplaza (A55 con la APK 30: se cortaban a las 8 líneas
                  // con mucho hueco libre debajo).
                  maxLines: formaPantalla(context) == Forma.movil ? null : 8,
                  enabled: libre,
                  decoration: InputDecoration(
                    border: OutlineInputBorder(),
                    isDense: true,
                    hintText: tr('Lo que quieras apuntar de esta unidad: dónde está, qué contiene, estado…'),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                if (_notas.text != _notasGuardadas)
                  TextButton(onPressed: () => setState(_guardarNotas), child: Text(tr('Guardar notas'))),
              ],
            ),
            arribaSiEstrecho: true,
          ),
      ],
    );
  }
}
