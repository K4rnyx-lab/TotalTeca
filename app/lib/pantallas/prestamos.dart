// TotalTeca 2026 – «Préstamos y ubicaciones»: dónde está guardado cada disco, a quién se ha
// prestado y cuándo tiene que volver (como en CD Bank), con pestañas Ubicaciones, Préstamos y
// Personas. También el aviso de préstamos vencidos al abrir un catálogo, los cuadros de «Prestar…»,
// «Devolver» y «Ubicación ▸» del botón derecho de las unidades, y exportar e importar a Excel y CSV.
//
// Todo esto cambia solo el catálogo (se guarda al pulsar Guardar, como lo demás).
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import '../util/elegir_archivo.dart';
import 'package:totalteca/pantallas/dialogo_movible.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../estado.dart';
import '../nucleo/catalogo.dart';
import '../nucleo/modelos.dart';
import '../util/formato.dart';
import 'acciones.dart';
import 'adaptable.dart' show AltoMinimo;
import 'tabla.dart';
import 'emoji.dart';
import 'menus.dart';
import '../idioma/idioma.dart';

// --- fechas ------------------------------------------------------------------------

String _dos(int n) => n.toString().padLeft(2, '0');

/// «aaaa-mm-dd» de una fecha (sin hora).
String isoDe(DateTime d) => '${d.year}-${_dos(d.month)}-${_dos(d.day)}';

/// Hoy, «aaaa-mm-dd» (hora de este equipo).
String hoyIso() => isoDe(DateTime.now());

/// «aaaa-mm-dd…» → «dd/mm/aaaa» («mm/dd/aaaa» en inglés; si no es una fecha, tal cual).
String fechaCorta(String iso) => iso.length >= 10 && iso[4] == '-' && iso[7] == '-'
    ? (enIngles
          ? '${iso.substring(5, 7)}/${iso.substring(8, 10)}/${iso.substring(0, 4)}'
          : '${iso.substring(8, 10)}/${iso.substring(5, 7)}/${iso.substring(0, 4)}')
    : iso;

/// Cómo se escriben las fechas a mano, según el idioma.
String get formatoFechaEscrita => enIngles ? 'mm/dd/yyyy' : 'dd/mm/aaaa';

DateTime? _dia(String iso) => iso.length >= 10 ? DateTime.tryParse(iso.substring(0, 10)) : null;

/// Lee «dd/mm/aaaa» («mm/dd/aaaa» en inglés; también «d/m/aa», con «-» o «.») o «aaaa-mm-dd».
/// Devuelve «aaaa-mm-dd» o null.
String? leerFecha(String texto) {
  final t = texto.trim();
  var m = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})$').firstMatch(t);
  int? a, me, d;
  if (m != null) {
    a = int.parse(m[1]!);
    me = int.parse(m[2]!);
    d = int.parse(m[3]!);
  } else {
    m = RegExp(r'^(\d{1,2})[/.-](\d{1,2})[/.-](\d{2}|\d{4})$').firstMatch(t);
    if (m == null) return null;
    d = int.parse(m[enIngles ? 2 : 1]!);
    me = int.parse(m[enIngles ? 1 : 2]!);
    a = int.parse(m[3]!);
    if (a < 100) a += 2000;
  }
  final f = DateTime(a, me, d);
  if (f.year != a || f.month != me || f.day != d) return null; // 31/02 y similares
  return isoDe(f);
}

/// Días desde [iso] hasta hoy (positivo si ya pasó).
int diasDesde(String iso) {
  final f = _dia(iso);
  if (f == null) return 0;
  final h = DateTime.now();
  return DateTime(h.year, h.month, h.day).difference(f).inDays;
}

/// Sigue prestado y ya pasó la fecha de devolución (con la fecha de este equipo).
bool estaVencido(Prestamo x) => x.activo && diasDesde(x.devolverEl) > 0;

/// «Devuelto», «Vencido hace 3 días», «Vence hoy», «Quedan 12 días».
String estadoPrestamo(Prestamo x) {
  if (!x.activo) return tr('Devuelto');
  final n = diasDesde(x.devolverEl);
  if (n > 0) return tr('Vencido hace {x}', {'x': cuenta(n, 'día', 'días')});
  if (n == 0) return tr('Vence hoy');
  return tr('Quedan {x}', {'x': cuenta(-n, 'día', 'días')});
}

/// «A Ana desde el 07/12/2026; devolver el 06/01/2027».
String textoPrestamo(Prestamo x) => tr(
  '{x} {nombrePersona} desde el {prestadoEl}; devolver el {devolverEl}'
  '{x2}',
  {
    'x': x.meLoPrestaron ? tr('Me la prestó') : (enIngles ? 'Lent to' : 'A'),
    'nombrePersona': x.nombrePersona,
    'prestadoEl': fechaCorta(x.prestadoEl),
    'devolverEl': fechaCorta(x.devolverEl),
    'x2': estaVencido(x) ? tr(' (vencido)') : '',
  },
);

// --- aviso al abrir un catálogo ------------------------------------------------------

/// Si el catálogo activo tiene préstamos vencidos, lo dice con un aviso discreto abajo.
void avisarPrestamosVencidos(BuildContext context, EstadoApp e) {
  final c = e.catalogo;
  if (c == null) return;
  final List<Prestamo> v;
  try {
    v = c.prestamos(ConsultaPrestamos.vencidos, aFecha: hoyIso());
  } catch (_) {
    return;
  }
  if (v.isEmpty) return;
  final s = e.sesion;
  final texto = v.length == 1
      ? tr(
          '«{nombreUnidad}» tenía que volver el {devolverEl} '
          '(prestada a {nombrePersona}).',
          {
            'nombreUnidad': v.first.nombreUnidad,
            'devolverEl': fechaCorta(v.first.devolverEl),
            'nombrePersona': v.first.nombrePersona,
          },
        )
      : tr('Hay {length} préstamos vencidos en «{nombre}».', {'length': v.length, 'nombre': c.nombre});
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      duration: const Duration(seconds: 10),
      persist: false, // con botón se quedaría fijo hasta pulsarlo
      content: Row(
        children: [
          const Icono(Icons.schedule, color: Colors.orange),
          const SizedBox(width: 12),
          Expanded(child: Text(texto)),
        ],
      ),
      action: SnackBarAction(
        label: tr('Ver'),
        onPressed: () {
          e.activar(s);
          e.verPrestamos(pestana: 1);
        },
      ),
    ),
  );
}

// --- órdenes (también desde el botón derecho de una unidad) ---------------------------

void _aviso(BuildContext context, String texto) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(texto)));

/// Hace [f] en el catálogo activo, vuelve a leer las unidades y muestra el error si lo hay.
Future<bool> _cambiar(BuildContext context, EstadoApp e, void Function(Catalogo c) f) async {
  final c = e.catalogo;
  if (c == null) return false;
  try {
    f(c);
    e.recargar(conservarCarpeta: true);
    return true;
  } catch (err) {
    if (context.mounted) await mostrarError(context, err);
    return false;
  }
}

/// «Prestar…»: elige a quién (o crea la persona), desde cuándo y por cuántos días.
/// Sin [unidad], se elige también la unidad.
Future<void> prestarUnidad(BuildContext context, EstadoApp e, {Unidad? unidad}) async {
  final c = e.catalogo;
  if (c == null) return;
  final hecho = await mostrarDialogo<bool>(
    context: context,
    builder: (_) => _DialogoPrestar(estado: e, unidad: unidad),
  );
  if (hecho == true && context.mounted) e.recargar(conservarCarpeta: true);
}

/// «Devolver»: marca como devuelto el préstamo de la unidad (pregunta antes, con la fecha).
Future<void> devolverUnidad(BuildContext context, EstadoApp e, Unidad u) async {
  final c = e.catalogo;
  if (c == null) return;
  Prestamo? x;
  try {
    x = c.prestamoActivo(u.id);
  } catch (err) {
    await mostrarError(context, err);
    return;
  }
  if (!context.mounted) return;
  if (x == null) return _aviso(context, tr('«{nombre}» no está prestada.', {'nombre': u.nombre}));
  await devolverPrestamo(context, e, x);
}

/// Marca como devuelto [x], preguntando la fecha (hoy, por defecto).
Future<void> devolverPrestamo(BuildContext context, EstadoApp e, Prestamo x) async {
  final fecha = TextEditingController(text: fechaCorta(hoyIso()));
  final ok = await mostrarDialogo<bool>(
    context: context,
    builder: (d) => AlertDialog(
      scrollable: true,
      icon: const Icono(Icons.assignment_return_outlined),
      title: Text(tr('Devolver «{nombreUnidad}»', {'nombreUnidad': x.nombreUnidad})),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(textoPrestamo(x)),
            const SizedBox(height: 16),
            _CampoFecha(controlador: fecha, etiqueta: tr('Devuelta el')),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr('Cancelar'))),
        FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(tr('Devolver'))),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  final iso = leerFecha(fecha.text);
  if (iso == null) return mostrarError(context, tr('Escribe la fecha como dd/mm/aaaa.'));
  if (await _cambiar(context, e, (c) => c.devolver(x.id, el: iso)) && context.mounted) {
    _aviso(context, tr('«{nombreUnidad}» marcada como devuelta.', {'nombreUnidad': x.nombreUnidad}));
  }
}

/// «Ubicación ▸»: un segundo menú, junto al primero, con las ubicaciones (la actual marcada),
/// «Sin ubicación», «Nueva ubicación…» y «Administrar ubicaciones…».
Future<void> menuUbicacion(BuildContext context, EstadoApp e, Unidad u, Offset pos) async {
  final c = e.catalogo;
  if (c == null) return;
  final List<Ubicacion> lista;
  try {
    lista = c.ubicaciones();
  } catch (err) {
    return mostrarError(context, err);
  }
  final caja = Overlay.of(context).context.findRenderObject() as RenderBox;
  PopupMenuItem<VoidCallback> opcion(IconData? i, String t, VoidCallback f, {bool marcada = false}) =>
      PopupMenuItem<VoidCallback>(
        value: f,
        height: 30,
        child: Row(
          children: [
            Icono(marcada ? Icons.check : i, size: 20),
            const SizedBox(width: 12),
            Flexible(
              child: Text(t, style: marcada ? const TextStyle(fontWeight: FontWeight.w600) : null),
            ),
          ],
        ),
      );
  final f = await menuUnico<VoidCallback>(
    context: context,
    position: RelativeRect.fromRect((pos + const Offset(180, 0)) & const Size(1, 1), Offset.zero & caja.size),
    items: [
      for (final l in lista)
        opcion(
          Icons.place_outlined,
          l.nombre,
          () => _cambiar(context, e, (c) => c.ponerUbicacion(u.id, l.id)),
          marcada: u.ubicacionId == l.id,
        ),
      if (lista.isNotEmpty) const PopupMenuDivider(height: 7),
      opcion(Icons.not_listed_location_outlined, tr('Sin ubicación'), () async {
        if (u.ubicacionId == 0 && u.ubicacion.isEmpty) return;
        if (!await confirmar(
          context,
          tr('Quitar la ubicación'),
          tr('¿Quitar a «{nombre}» de «{ubicacion}»? La ubicación no se borra.', {
            'nombre': u.nombre,
            'ubicacion': u.ubicacion,
          }),
          si: tr('Quitar'),
        )) {
          return;
        }
        if (context.mounted) await _cambiar(context, e, (c) => c.ponerUbicacion(u.id, null));
      }, marcada: u.ubicacionId == 0 && u.ubicacion.isEmpty),
      opcion(Icons.add_location_alt_outlined, tr('Nueva ubicación…'), () async {
        final r = await _pedirUbicacion(context);
        if (r == null || !context.mounted) return;
        await _cambiar(context, e, (c) => c.ponerUbicacion(u.id, c.crearUbicacion(r.$1, descripcion: r.$2)));
      }),
      opcion(Icons.list_alt_outlined, tr('Administrar ubicaciones…'), () => e.verPrestamos(pestana: 0)),
    ],
  );
  f?.call();
}

// --- cuadros de diálogo ---------------------------------------------------------------------

/// Campo de fecha «dd/mm/aaaa» con un botón de calendario.
class _CampoFecha extends StatelessWidget {
  const _CampoFecha({required this.controlador, required this.etiqueta, this.alCambiar});
  final TextEditingController controlador;
  final String etiqueta;
  final VoidCallback? alCambiar;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controlador,
    onChanged: (_) => alCambiar?.call(),
    decoration: InputDecoration(
      labelText: etiqueta,
      hintText: formatoFechaEscrita,
      suffixIcon: IconButton(
        tooltip: tr('Elegir en el calendario'),
        icon: const Icono(Icons.calendar_month_outlined),
        onPressed: () async {
          final actual = DateTime.tryParse(leerFecha(controlador.text) ?? '') ?? DateTime.now();
          final f = await showDatePicker(
            context: context,
            initialDate: actual,
            firstDate: DateTime(1980),
            lastDate: DateTime(2100),
          );
          if (f != null) {
            controlador.text = fechaCorta(isoDe(f));
            alCambiar?.call();
          }
        },
      ),
    ),
  );
}

/// Nombre y descripción de una ubicación (nueva o para cambiarla).
Future<(String, String)?> _pedirUbicacion(BuildContext context, [Ubicacion? actual]) => _pedirDosCampos(
  context,
  actual == null ? tr('Nueva ubicación') : tr('Cambiar la ubicación'),
  Icons.place_outlined,
  (tr('Nombre (p. ej. «Estantería 2», «Caja azul»)'), actual?.nombre ?? ''),
  (tr('Descripción (opcional)'), actual?.descripcion ?? ''),
).then((r) => r == null ? null : (r[0], r[1]));

/// Nombre, contacto y notas de una persona.
Future<List<String>?> _pedirPersona(BuildContext context, [Persona? actual]) => _pedirDosCampos(
  context,
  actual == null ? tr('Nueva persona') : tr('Cambiar los datos de la persona'),
  Icons.person_outline,
  (tr('Nombre'), actual?.nombre ?? ''),
  (tr('Contacto (teléfono, correo…; opcional)'), actual?.contacto ?? ''),
  tercero: (tr('Notas (opcional)'), actual?.notas ?? ''),
);

Future<List<String>?> _pedirDosCampos(
  BuildContext context,
  String titulo,
  IconData icono,
  (String, String) primero,
  (String, String) segundo, {
  (String, String)? tercero,
}) {
  final campos = [primero, segundo, ?tercero];
  final ctl = [for (final c in campos) TextEditingController(text: c.$2)];
  return mostrarDialogo<List<String>>(
    context: context,
    builder: (d) {
      void aceptar() {
        if (ctl[0].text.trim().isEmpty) return;
        Navigator.pop(d, [for (final c in ctl) c.text.trim()]);
      }

      return AlertDialog(
        scrollable: true,
        icon: Icono(icono),
        title: Text(titulo),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < campos.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TextField(
                    controller: ctl[i],
                    autofocus: i == 0,
                    decoration: InputDecoration(labelText: campos[i].$1),
                    onSubmitted: (_) => aceptar(),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('Cancelar'))),
          FilledButton(onPressed: aceptar, child: Text(tr('Aceptar'))),
        ],
      );
    },
  );
}

class _DialogoPrestar extends StatefulWidget {
  const _DialogoPrestar({required this.estado, this.unidad});
  final EstadoApp estado;
  final Unidad? unidad;
  @override
  State<_DialogoPrestar> createState() => _DialogoPrestarState();
}

class _DialogoPrestarState extends State<_DialogoPrestar> {
  Catalogo get c => widget.estado.catalogo!;
  late int? _unidad = widget.unidad?.id;
  int? _persona;
  List<Persona> _personas = [];
  Set<int> _prestadas = {};
  final _desde = TextEditingController(text: fechaCorta(hoyIso()));
  final _dias = TextEditingController(text: '30');
  final _notas = TextEditingController();
  String? _error;

  /// Me lo presta la persona (en CD Bank, préstamo «de»); si no, lo presto yo.
  bool _meLo = false;

  @override
  void initState() {
    super.initState();
    _personas = c.personas();
    _prestadas = {for (final x in c.prestamos(ConsultaPrestamos.activos)) x.unidad};
  }

  @override
  void dispose() {
    _desde.dispose();
    _dias.dispose();
    _notas.dispose();
    super.dispose();
  }

  String get _devolver {
    final d = leerFecha(_desde.text);
    final n = int.tryParse(_dias.text.trim());
    if (d == null || n == null || n < 0) return '—';
    return fechaCorta(isoDe(DateTime.parse(d).add(Duration(days: n))));
  }

  Future<void> _nuevaPersona() async {
    final r = await _pedirPersona(context);
    if (r == null || !mounted) return;
    try {
      final id = c.crearPersona(r[0], contacto: r[1], notas: r[2]);
      setState(() {
        _personas = c.personas();
        _persona = id;
      });
    } catch (err) {
      if (mounted) await mostrarError(context, err);
    }
  }

  void _prestar() {
    final desde = leerFecha(_desde.text);
    final dias = int.tryParse(_dias.text.trim());
    setState(() {
      _error = _unidad == null
          ? tr('Elige la unidad.')
          : _persona == null
          ? (_meLo ? tr('Elige quién te lo presta.') : tr('Elige a quién se presta.'))
          : desde == null
          ? tr('Escribe la fecha como dd/mm/aaaa.')
          : dias == null || dias < 0
          ? tr('Escribe el plazo en días.')
          : null;
    });
    if (_error != null) return;
    try {
      final id = c.prestar(_unidad!, _persona!, prestadoEl: desde, dias: dias!, notas: _notas.text.trim());
      if (_meLo) c.tipoPrestamo(id, meLoPrestaron: true);
      Navigator.pop(context, true);
    } catch (err) {
      setState(() => _error = err.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final unidades = [...widget.estado.unidades]..sort((a, b) => compararNombres(a.nombre, b.nombre));
    final u = widget.unidad;
    return AlertDialog(
      scrollable: true,
      icon: const Icono(Icons.handshake_outlined),
      title: Text(u == null ? tr('Prestar una unidad') : tr('Prestar «{nombre}»', {'nombre': u.nombre})),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (u == null) ...[
              DropdownMenu<int>(
                key: const Key('prestar-unidad'),
                width: 480,
                label: Text(tr('Unidad')),
                enableFilter: true,
                requestFocusOnTap: true,
                menuHeight: 320,
                initialSelection: _unidad,
                onSelected: (v) => setState(() => _unidad = v),
                dropdownMenuEntries: [
                  for (final x in unidades)
                    DropdownMenuEntry(
                      value: x.id,
                      label: x.nombre,
                      enabled: !_prestadas.contains(x.id),
                      trailingIcon: _prestadas.contains(x.id) ? Text(tr('Prestada')) : null,
                    ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            SegmentedButton<bool>(
              // Sin la ✓: así no cambia de ancho al elegir; lo elegido se ve por el color.
              showSelectedIcon: false,
              key: const Key('prestar-tipo'),
              segments: [
                ButtonSegment(value: false, icon: Icono(Icons.north_east), label: Text(tr('Lo presto yo'))),
                ButtonSegment(value: true, icon: Icono(Icons.south_west), label: Text(tr('Me lo prestan'))),
              ],
              selected: {_meLo},
              onSelectionChanged: (v) => setState(() => _meLo = v.first),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    key: const Key('prestar-persona'),
                    initialValue: _persona,
                    decoration: InputDecoration(labelText: _meLo ? tr('Quién me lo presta') : tr('A quién')),
                    items: [
                      for (final x in _personas)
                        DropdownMenuItem(
                          value: x.id,
                          child: Text(x.contacto.isEmpty ? x.nombre : '${x.nombre} (${x.contacto})'),
                        ),
                    ],
                    onChanged: (v) => setState(() => _persona = v),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: _nuevaPersona,
                  icon: const Icono(Icons.person_add_alt_outlined),
                  label: Text(tr('Nueva persona…')),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _CampoFecha(
                    controlador: _desde,
                    etiqueta: tr('Prestada el'),
                    alCambiar: () => setState(() {}),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 120,
                  child: TextField(
                    key: const Key('prestar-dias'),
                    controller: _dias,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: tr('Plazo (días)')),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(tr('Devolver el {x}', {'x': _devolver})),
            const SizedBox(height: 12),
            TextField(
              controller: _notas,
              decoration: InputDecoration(labelText: tr('Notas (opcional)')),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Cancelar'))),
        FilledButton(onPressed: _prestar, child: Text(tr('Prestar'))),
      ],
    );
  }
}

/// Cambiar la fecha de devolución prevista y las notas de un préstamo.
Future<void> _editarPrestamo(BuildContext context, EstadoApp e, Prestamo x) async {
  final fecha = TextEditingController(text: fechaCorta(x.devolverEl));
  final notas = TextEditingController(text: x.notas);
  var meLo = x.meLoPrestaron;
  final ok = await mostrarDialogo<bool>(
    context: context,
    builder: (d) => AlertDialog(
      scrollable: true,
      icon: const Icono(Icons.edit_calendar_outlined),
      title: Text(tr('Préstamo de «{nombreUnidad}»', {'nombreUnidad': x.nombreUnidad})),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr('{x} {nombrePersona} desde el {prestadoEl}.', {
                'x': x.meLoPrestaron ? tr('Me la prestó') : (enIngles ? 'Lent to' : 'A'),
                'nombrePersona': x.nombrePersona,
                'prestadoEl': fechaCorta(x.prestadoEl),
              }),
            ),
            const SizedBox(height: 4),
            StatefulBuilder(
              builder: (context, poner) => CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                controlAffinity: ListTileControlAffinity.leading,
                value: meLo,
                onChanged: (v) => poner(() => meLo = v ?? false),
                title: Text(tr('Me lo prestaron (no lo presté yo)')),
              ),
            ),
            const SizedBox(height: 8),
            _CampoFecha(controlador: fecha, etiqueta: tr('Devolver el')),
            const SizedBox(height: 8),
            TextField(
              controller: notas,
              decoration: InputDecoration(labelText: tr('Notas')),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr('Cancelar'))),
        FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(tr('Aceptar'))),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  final iso = leerFecha(fecha.text);
  if (iso == null) return mostrarError(context, tr('Escribe la fecha como dd/mm/aaaa.'));
  await _cambiar(context, e, (c) {
    c.editarPrestamo(x.id, iso, notas.text.trim());
    if (meLo != x.meLoPrestaron) c.tipoPrestamo(x.id, meLoPrestaron: meLo);
  });
}

// --- exportar e importar ------------------------------------------------------------------

XTypeGroup get _tiposHoja => XTypeGroup(label: tr('Hojas de cálculo (*.xlsx; *.csv)'), extensions: ['xlsx', 'csv']);

Future<void> exportarPrestamos(BuildContext context, EstadoApp e, String formato) async {
  final c = e.catalogo;
  if (c == null) return;
  final ultima = e.ajustes.carpetaInformes;
  final destino = await dondeGuardar(
    initialDirectory: ultima != null && Directory(ultima).existsSync() ? ultima : carpetaDocumentos(),
    suggestedName: '${tr('Préstamos y ubicaciones de {x}', {'x': c.nombre})}.$formato'.replaceAll(
      RegExp(r'[\\/:*?"<>|]'),
      '_',
    ),
    acceptedTypeGroups: [
      XTypeGroup(label: formato == 'xlsx' ? tr('Excel (*.xlsx)') : tr('CSV (*.csv)'), extensions: [formato]),
      tipoTodos,
    ],
    confirmButtonText: tr('Exportar'),
  );
  if (destino == null || !context.mounted) return;
  var ruta = destino.path;
  if (p.extension(ruta).toLowerCase() != '.$formato') ruta = '$ruta.$formato';
  try {
    await e.enTarea(tr('Exportando préstamos y ubicaciones…'), () => c.exportarPrestamos(formato, ruta));
    await devolverAlOriginal(ruta);
  } catch (err) {
    if (context.mounted) await mostrarError(context, err);
    return;
  }
  e.ajustes.carpetaInformes = p.dirname(ruta);
  e.ajustes.guardar();
  if (!context.mounted) return;
  await mostrarDialogo<void>(
    context: context,
    builder: (d) => AlertDialog(
      scrollable: true,
      icon: const Icono(Icons.check_circle_outline, color: Colors.green),
      title: Text(tr('Exportado')),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(lugarVisible(ruta)),
            const SizedBox(height: 12),
            Text(
              tr(
                'Puedes cambiarlo en Excel o LibreOffice (una fila por ubicación, persona, unidad o préstamo) '
                'y volver a importarlo aquí, en este catálogo o en otro.',
              ),
            ),
          ],
        ),
      ),
      actions: [
        if (hayCarpetas)
          TextButton.icon(
            icon: const Icono(Icons.folder_open_outlined),
            onPressed: () => mostrarEnCarpeta(ruta),
            label: Text(tr('Abrir carpeta')),
          ),
        TextButton.icon(
          icon: const Icono(Icons.open_in_new),
          onPressed: () => abrirConElSistema(ruta),
          label: Text(tr('Abrir')),
        ),
        FilledButton(onPressed: () => Navigator.pop(d), child: Text(tr('Cerrar'))),
      ],
    ),
  );
}

/// Importar: elige el archivo, enseña lo que se añadirá y actualizará, y lo hace si se confirma.
Future<void> importarPrestamos(BuildContext context, EstadoApp e, [String? archivo]) async {
  final c = e.catalogo;
  if (c == null) return;
  archivo ??= (await abrirUnArchivo(acceptedTypeGroups: [_tiposHoja, tipoTodos]))?.path;
  if (archivo == null || !context.mounted) return;
  final f = archivo;
  ResultadoImportacionPrestamos plan;
  try {
    plan = await e.enTarea(tr('Leyendo {f}…', {'f': p.basename(f)}), () => c.importarPrestamos(f));
  } catch (err) {
    if (context.mounted) await mostrarError(context, err);
    return;
  }
  if (!context.mounted) return;
  final ok = await mostrarDialogo<bool>(
    context: context,
    builder: (_) => DialogoImportarPrestamos(estado: e, archivo: f, plan: plan),
  );
  if (ok != true || !context.mounted) return;
  try {
    final r = await e.enTarea(tr('Importando préstamos y ubicaciones…'), () => c.importarPrestamos(f, aplicar: true));
    e.recargar(conservarCarpeta: true);
    if (context.mounted) {
      _aviso(
        context,
        tr(
          'Importado: {x}, {x2}'
          '{x3}.',
          {
            'x': cuenta(r.anadir, 'añadido', 'añadidos'),
            'x2': cuenta(r.actualizar, 'actualizado', 'actualizados'),
            'x3': r.omitir > 0 ? ', ${cuenta(r.omitir, 'fila no importada', 'filas no importadas')}' : '',
          },
        ),
      );
    }
  } catch (err) {
    if (context.mounted) await mostrarError(context, err);
  }
}

/// Vista previa de la importación: qué se añadirá, qué se actualizará y qué no se puede importar.
class DialogoImportarPrestamos extends StatefulWidget {
  const DialogoImportarPrestamos({super.key, required this.estado, required this.archivo, required this.plan});
  final EstadoApp estado;
  final String archivo;
  final ResultadoImportacionPrestamos plan;
  @override
  State<DialogoImportarPrestamos> createState() => _DialogoImportarPrestamosState();
}

class _DialogoImportarPrestamosState extends State<DialogoImportarPrestamos> {
  bool _iguales = false;

  @override
  Widget build(BuildContext context) {
    final r = widget.plan;
    final cs = Theme.of(context).colorScheme;
    final filas = [
      for (final a in r.acciones)
        if (_iguales || a.accion != 'same') a,
    ];
    Color? color(BuildContext context, AccionImportacion a) => switch (a.accion) {
      'add' => Colors.green.shade700,
      'skip' => cs.error,
      'same' => cs.onSurfaceVariant,
      _ => null,
    };
    final tamano = MediaQuery.sizeOf(context);
    return AlertDialog(
      icon: const Icono(Icons.upload_file_outlined),
      title: Text(tr('Importar «{archivo}»', {'archivo': p.basename(widget.archivo)})),
      content: SizedBox(
        width: (tamano.width - 120).clamp(400, 1000).toDouble(),
        height: (tamano.height - 300).clamp(240, 600).toDouble(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              [
                if (r.anadir > 0) tr('Se añaden {anadir}', {'anadir': miles(r.anadir)}),
                if (r.actualizar > 0) tr('se actualizan {actualizar}', {'actualizar': miles(r.actualizar)}),
                if (r.iguales > 0) tr('{iguales} ya están igual', {'iguales': miles(r.iguales)}),
                if (r.omitir > 0) tr('{omitir} no se pueden importar', {'omitir': miles(r.omitir)}),
              ].join(' · ').replaceFirstMapped(RegExp(r'^.'), (m) => m[0]!.toUpperCase()),
            ),
            const SizedBox(height: 4),
            Text(
              tr(
                'Las unidades se buscan por su nombre (y por su número de serie si hay varias con el mismo nombre). '
                'No se borra nada del catálogo.',
              ),
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _iguales,
              onChanged: (v) => setState(() => _iguales = v ?? false),
              title: Text(tr('Ver también lo que ya está igual')),
            ),
            Expanded(
              child: Tabla<AccionImportacion>(
                estado: widget.estado,
                prefijo: 'pi',
                filas: filas,
                vacia: r.acciones.isEmpty ? tr('El archivo no trae nada que importar.') : tr('Todo está ya igual.'),
                colorTexto: color,
                columnas: [
                  ColumnaTabla(
                    'fila',
                    tr('Fila'),
                    ancho: 60,
                    derecha: true,
                    texto: (a) => a.fila > 0 ? '${a.fila}' : '',
                    orden: (a) => a.fila,
                  ),
                  ColumnaTabla('que', tr('Qué pasará'), ancho: 130, texto: (a) => a.accionLegible),
                  ColumnaTabla('tipo', tr('Tipo'), ancho: 100, texto: (a) => a.tipoLegible),
                  ColumnaTabla('nombre', tr('Nombre'), ancho: 240, texto: (a) => a.nombre),
                  ColumnaTabla('detalle', tr('Detalle'), ancho: 380, texto: (a) => a.detalle),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Cancelar'))),
        FilledButton(onPressed: r.hayCambios ? () => Navigator.pop(context, true) : null, child: Text(tr('Importar'))),
      ],
    );
  }
}

// --- pantalla «Préstamos y ubicaciones» ----------------------------------------------------

/// Qué préstamos se ven en la pestaña Préstamos.
enum FiltroPrestamos { sinDevolver, vencidos, todos }

class VistaPrestamos extends StatefulWidget {
  const VistaPrestamos({super.key, required this.estado});
  final EstadoApp estado;
  @override
  State<VistaPrestamos> createState() => _VistaPrestamosState();
}

class _VistaPrestamosState extends State<VistaPrestamos> with SingleTickerProviderStateMixin {
  EstadoApp get e => widget.estado;
  late final _pestanas = TabController(length: 3, vsync: this, initialIndex: e.pestanaPrestamos.clamp(0, 2));

  FiltroPrestamos _filtro = FiltroPrestamos.sinDevolver;
  List<Ubicacion> _ubicaciones = [];
  List<Persona> _personas = [];
  List<Prestamo> _prestamos = [];
  List<Unidad>? _leidasCon;
  int? _ubicacion, _persona, _prestamo;

  @override
  void initState() {
    super.initState();
    _pestanas.addListener(() => e.pestanaPrestamos = _pestanas.index);
  }

  @override
  void didUpdateWidget(VistaPrestamos old) {
    super.didUpdateWidget(old);
    if (_pestanas.index != e.pestanaPrestamos) _pestanas.index = e.pestanaPrestamos.clamp(0, 2);
  }

  @override
  void dispose() {
    _pestanas.dispose();
    super.dispose();
  }

  /// Vuelve a leer ubicaciones, personas y préstamos (si el catálogo está ocupado, se queda lo de antes).
  void _leer() {
    final c = e.catalogo;
    if (c == null) return;
    try {
      _ubicaciones = c.ubicaciones();
      _personas = c.personas();
      _prestamos = c.prestamos(switch (_filtro) {
        FiltroPrestamos.sinDevolver => ConsultaPrestamos.activos,
        FiltroPrestamos.vencidos => ConsultaPrestamos.vencidos,
        FiltroPrestamos.todos => ConsultaPrestamos.todos,
      }, aFecha: hoyIso());
      _leidasCon = e.unidades;
    } catch (_) {}
  }

  Future<void> _hacer(void Function(Catalogo c) f) async {
    if (await _cambiar(context, e, f)) setState(_leer);
  }

  Future<void> _tras(Future<void> futuro) async {
    await futuro;
    if (mounted) setState(_leer);
  }

  @override
  Widget build(BuildContext context) {
    // Tras cualquier cambio en el catálogo (recargar), se vuelve a leer.
    if (!identical(_leidasCon, e.unidades)) _leer();
    final libre = e.tarea == null;
    final vencidos = _prestamos.where(estaVencido).length;
    // Móvil en horizontal con texto grande: si no queda sitio para las listas, se desplaza toda la pantalla.
    return AltoMinimo(
      minimo: 400,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            // Con poco ancho (móvil en vertical) los botones pasan debajo del título en vez de salirse.
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icono(Icons.handshake_outlined, color: Theme.of(context).colorScheme.primary),
                    const SizedBox(width: 8),
                    Text(tr('Préstamos y ubicaciones'), style: Theme.of(context).textTheme.titleMedium),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PopupMenuButton<String>(
                      tooltip: tr('Exportar a Excel o CSV'),
                      enabled: libre,
                      onSelected: (f) => exportarPrestamos(context, e, f),
                      itemBuilder: (_) => [
                        PopupMenuItem(value: 'xlsx', child: Text(tr('Excel (.xlsx)'))),
                        PopupMenuItem(value: 'csv', child: Text(tr('CSV (.csv)'))),
                      ],
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        child: Row(
                          children: [Icono(Icons.download_outlined), SizedBox(width: 6), Text(tr('Exportar…'))],
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    TextButton.icon(
                      onPressed: libre ? () => _tras(importarPrestamos(context, e)) : null,
                      icon: const Icono(Icons.upload_outlined),
                      label: Text(tr('Importar…')),
                    ),
                  ],
                ),
              ],
            ),
          ),
          TabBar(
            controller: _pestanas,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: tr('Ubicaciones ({length})', {'length': _ubicaciones.length})),
              Tab(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(tr('Préstamos')),
                    if (vencidos > 0) ...[
                      const SizedBox(width: 6),
                      Badge(label: Text('$vencidos'), backgroundColor: Theme.of(context).colorScheme.error),
                    ],
                  ],
                ),
              ),
              Tab(text: tr('Personas ({length})', {'length': _personas.length})),
            ],
          ),
          const Divider(height: 1),
          Expanded(
            child: TabBarView(
              controller: _pestanas,
              children: [_vistaUbicaciones(libre), _vistaPrestamos(libre), _vistaPersonas(libre)],
            ),
          ),
        ],
      ),
    );
  }

  Widget _barra(List<Widget> botones) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
    child: Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: botones),
  );

  // --- Préstamos

  Prestamo? get _prestamoElegido => _prestamos.where((x) => x.id == _prestamo).firstOrNull;

  Future<void> _menuPrestamo(Prestamo x, Offset pos) async {
    setState(() => _prestamo = x.id);
    final caja = Overlay.of(context).context.findRenderObject() as RenderBox;
    PopupMenuItem<VoidCallback> opcion(IconData i, String t, VoidCallback? f, {bool peligro = false}) =>
        PopupMenuItem<VoidCallback>(
          value: f,
          enabled: f != null,
          height: 30,
          child: Row(
            children: [
              Icono(i, size: 20, color: peligro ? Theme.of(context).colorScheme.error : null),
              const SizedBox(width: 12),
              Text(t, style: peligro ? TextStyle(color: Theme.of(context).colorScheme.error) : null),
            ],
          ),
        );
    final f = await menuUnico<VoidCallback>(
      context: context,
      position: RelativeRect.fromRect(pos & const Size(1, 1), Offset.zero & caja.size),
      items: [
        opcion(
          Icons.assignment_return_outlined,
          tr('Devolver…'),
          x.activo ? () => _tras(devolverPrestamo(context, e, x)) : null,
        ),
        opcion(
          Icons.edit_calendar_outlined,
          tr('Cambiar plazo y notas…'),
          x.activo ? () => _tras(_editarPrestamo(context, e, x)) : null,
        ),
        opcion(Icons.open_in_new, tr('Ver la unidad en el catálogo'), () => _verUnidad(x.unidad)),
        const PopupMenuDivider(height: 7),
        opcion(Icons.delete_outline, tr('Eliminar del historial…'), () => _eliminarPrestamo(x), peligro: true),
      ],
    );
    f?.call();
  }

  void _verUnidad(int unidad) {
    if (e.unidad(unidad) == null) return;
    e.verCatalogo();
    e.irA(unidad, null);
  }

  Future<void> _eliminarPrestamo(Prestamo x) async {
    if (!await confirmar(
      context,
      tr('Eliminar el préstamo'),
      tr(
        '¿Eliminar del historial el préstamo de «{nombreUnidad}» a {nombrePersona} '
        '({prestadoEl})?{x}',
        {
          'nombreUnidad': x.nombreUnidad,
          'nombrePersona': x.nombrePersona,
          'prestadoEl': fechaCorta(x.prestadoEl),
          'x': x.activo ? tr('\n\nSigue sin devolver: si ya te la han devuelto, usa «Devolver».') : '',
        },
      ),
      si: tr('Eliminar'),
    )) {
      return;
    }
    await _hacer((c) => c.eliminarPrestamo(x.id));
  }

  Widget _vistaPrestamos(bool libre) {
    final cs = Theme.of(context).colorScheme;
    final elegido = _prestamoElegido;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _barra([
          SegmentedButton<FiltroPrestamos>(
            segments: [
              // En una sola línea (si no cabe, más pequeño) y sin ✓ en táctil: en el A55 «Sin devolver» se partía
              // en dos líneas cortadas por arriba y por abajo (APK 14).
              for (final (valor, texto) in [
                (FiltroPrestamos.sinDevolver, tr('Sin devolver')),
                (FiltroPrestamos.vencidos, tr('Vencidos')),
                (FiltroPrestamos.todos, tr('Todos (historial)')),
              ])
                ButtonSegment(
                  value: valor,
                  label: FittedBox(fit: BoxFit.scaleDown, child: Text(texto, maxLines: 1, softWrap: false)),
                ),
            ],
            showSelectedIcon: false,
            selected: {_filtro},
            onSelectionChanged: (s) => setState(() {
              _filtro = s.first;
              _leer();
            }),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: libre ? () => _tras(prestarUnidad(context, e)) : null,
            icon: const Icono(Icons.handshake_outlined),
            label: Text(tr('Prestar…')),
          ),
          OutlinedButton.icon(
            onPressed: libre && elegido != null && elegido.activo
                ? () => _tras(devolverPrestamo(context, e, elegido))
                : null,
            icon: const Icono(Icons.assignment_return_outlined),
            label: Text(tr('Devolver…')),
          ),
          OutlinedButton.icon(
            onPressed: libre && elegido != null && elegido.activo
                ? () => _tras(_editarPrestamo(context, e, elegido))
                : null,
            icon: const Icono(Icons.edit_calendar_outlined),
            label: Text(tr('Cambiar plazo…')),
          ),
          OutlinedButton.icon(
            onPressed: libre && elegido != null ? () => _eliminarPrestamo(elegido) : null,
            icon: const Icono(Icons.delete_outline),
            label: Text(tr('Eliminar…')),
          ),
        ]),
        Expanded(
          child: Tabla<Prestamo>(
            estado: e,
            prefijo: 'pp',
            filas: _prestamos,
            vacia: switch (_filtro) {
              FiltroPrestamos.sinDevolver => tr('No hay nada prestado.'),
              FiltroPrestamos.vencidos => tr('No hay préstamos vencidos.'),
              FiltroPrestamos.todos => tr('Todavía no se ha prestado nada.'),
            },
            elegida: (x) => x.id == _prestamo,
            alPulsar: (x) => setState(() => _prestamo = x.id),
            alDobleClic: (x) => x.activo && libre ? _tras(devolverPrestamo(context, e, x)) : null,
            alBotonDerecho: libre ? _menuPrestamo : null,
            colorTexto: (context, x) => estaVencido(x)
                ? cs.error
                : x.activo
                ? null
                : cs.onSurfaceVariant,
            ayuda: (x) => [
              '${x.nombreUnidad}: ${textoPrestamo(x)}',
              if (!x.activo) tr('Devuelta el {x}', {'x': fechaCorta(x.devueltoEl!)}),
              if (x.notas.isNotEmpty) tr('Notas: {notas}', {'notas': x.notas}),
            ].join('\n'),
            columnas: [
              ColumnaTabla(
                'unidad',
                tr('Unidad'),
                ancho: 220,
                conIcono: true,
                texto: (x) => x.nombreUnidad,
                celda: (context, x) => Row(
                  children: [
                    Icono(
                      estaVencido(x) ? Icons.warning_amber_rounded : Icons.album_outlined,
                      size: 18,
                      color: estaVencido(x) ? cs.error : null,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        x.nombreUnidad,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: estaVencido(x) ? cs.error : null,
                          fontWeight: estaVencido(x) ? FontWeight.w600 : null,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              ColumnaTabla(
                'tipo',
                tr('Tipo'),
                ancho: 130,
                texto: (x) => x.meLoPrestaron ? tr('Me lo prestaron') : tr('Lo presté'),
              ),
              ColumnaTabla('persona', tr('Persona'), ancho: 160, texto: (x) => x.nombrePersona),
              ColumnaTabla(
                'prestado',
                tr('Prestada el'),
                ancho: 110,
                texto: (x) => fechaCorta(x.prestadoEl),
                orden: (x) => x.prestadoEl,
              ),
              ColumnaTabla(
                'devolver',
                tr('Devolver el'),
                ancho: 110,
                texto: (x) => fechaCorta(x.devolverEl),
                orden: (x) => x.devolverEl,
              ),
              ColumnaTabla(
                'devuelto',
                tr('Devuelta el'),
                ancho: 110,
                texto: (x) => x.devueltoEl == null ? '' : fechaCorta(x.devueltoEl!),
                orden: (x) => x.devueltoEl ?? '',
              ),
              ColumnaTabla(
                'estado',
                tr('Estado'),
                ancho: 170,
                texto: estadoPrestamo,
                orden: (x) => x.activo ? -diasDesde(x.devolverEl) : 1 << 30,
              ),
              ColumnaTabla('notas', tr('Notas'), ancho: 220, texto: (x) => x.notas),
            ],
          ),
        ),
      ],
    );
  }

  // --- Ubicaciones

  Ubicacion? get _ubicacionElegida => _ubicaciones.where((x) => x.id == _ubicacion).firstOrNull;

  Future<void> _nuevaUbicacion() async {
    final r = await _pedirUbicacion(context);
    if (r == null || !mounted) return;
    await _hacer((c) => _ubicacion = c.crearUbicacion(r.$1, descripcion: r.$2));
  }

  Future<void> _cambiarUbicacion(Ubicacion x) async {
    final r = await _pedirUbicacion(context, x);
    if (r == null || !mounted) return;
    await _hacer((c) => c.editarUbicacion(x.id, r.$1, descripcion: r.$2));
  }

  Future<void> _eliminarUbicacion(Ubicacion x) async {
    if (!await confirmar(
      context,
      tr('Eliminar la ubicación'),
      tr(
        '¿Eliminar «{nombre}»?'
        '{x}',
        {
          'nombre': x.nombre,
          'x': x.unidades > 0
              ? tr(
                  '\n\n{x} sin ubicación '
                  '(las unidades no se borran).',
                  {'x': cuenta(x.unidades, 'unidad se quedará', 'unidades se quedarán')},
                )
              : '',
        },
      ),
      si: tr('Eliminar'),
    )) {
      return;
    }
    await _hacer((c) => c.eliminarUbicacion(x.id));
  }

  Future<void> _ponerUnidades(Ubicacion x) async {
    final antes = {
      for (final u in e.unidades)
        if (u.ubicacionId == x.id) u.id,
    };
    final elegidas = await mostrarDialogo<Set<int>>(
      context: context,
      builder: (_) => _DialogoElegirUnidades(estado: e, ubicacion: x, marcadas: antes),
    );
    if (elegidas == null || !mounted) return;
    final quitar = antes.difference(elegidas);
    final poner = elegidas.difference(antes);
    if (quitar.isNotEmpty &&
        !await confirmar(
          context,
          tr('Quitar unidades de «{nombre}»', {'nombre': x.nombre}),
          tr('{x} sin ubicación. ¿Seguir?', {'x': cuenta(quitar.length, 'unidad se quedará', 'unidades se quedarán')}),
          si: tr('Quitar'),
        )) {
      return;
    }
    await _hacer((c) {
      for (final u in poner) {
        c.ponerUbicacion(u, x.id);
      }
      for (final u in quitar) {
        c.ponerUbicacion(u, null);
      }
    });
  }

  Widget _vistaUbicaciones(bool libre) {
    final elegida = _ubicacionElegida;
    final cs = Theme.of(context).colorScheme;
    final unidades = elegida == null
        ? const <Unidad>[]
        : ([
            for (final u in e.unidades)
              if (u.ubicacionId == elegida.id) u,
          ]..sort((a, b) => compararNombres(a.nombre, b.nombre)));
    final sinUbicacion = e.unidades.where((u) => u.ubicacionId == 0 && u.ubicacion.isEmpty).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _barra([
          FilledButton.icon(
            onPressed: libre ? _nuevaUbicacion : null,
            icon: const Icono(Icons.add_location_alt_outlined),
            label: Text(tr('Nueva ubicación…')),
          ),
          OutlinedButton.icon(
            onPressed: libre && elegida != null ? () => _cambiarUbicacion(elegida) : null,
            icon: const Icono(Icons.edit_outlined),
            label: Text(tr('Cambiar…')),
          ),
          OutlinedButton.icon(
            onPressed: libre && elegida != null ? () => _eliminarUbicacion(elegida) : null,
            icon: const Icono(Icons.delete_outline),
            label: Text(tr('Eliminar…')),
          ),
          Text(
            tr('{x} sin ubicación', {'x': cuenta(sinUbicacion, 'unidad', 'unidades')}),
            style: TextStyle(color: cs.onSurfaceVariant),
          ),
        ]),
        Expanded(
          // En el móvil en vertical, la lista de ubicaciones arriba y sus unidades debajo.
          child: Flex(
            direction: MediaQuery.sizeOf(context).width < 600 ? Axis.vertical : Axis.horizontal,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 3,
                child: Tabla<Ubicacion>(
                  estado: e,
                  prefijo: 'pu',
                  filas: _ubicaciones,
                  vacia: tr('No hay ubicaciones. Crea una con «Nueva ubicación…».'),
                  elegida: (x) => x.id == _ubicacion,
                  alPulsar: (x) => setState(() => _ubicacion = x.id),
                  alDobleClic: libre ? _cambiarUbicacion : null,
                  ordenInicial: 'nombre',
                  columnas: [
                    ColumnaTabla(
                      'nombre',
                      tr('Nombre'),
                      ancho: 220,
                      conIcono: true,
                      texto: (x) => x.nombre,
                      celda: (context, x) => Row(
                        children: [
                          const Icono(Icons.place_outlined, size: 18),
                          const SizedBox(width: 6),
                          Expanded(child: Text(x.nombre, maxLines: 1, overflow: TextOverflow.ellipsis)),
                        ],
                      ),
                    ),
                    ColumnaTabla('descripcion', tr('Descripción'), ancho: 260, texto: (x) => x.descripcion),
                    ColumnaTabla(
                      'unidades',
                      tr('Unidades'),
                      ancho: 90,
                      derecha: true,
                      texto: (x) => miles(x.unidades),
                      orden: (x) => x.unidades,
                    ),
                  ],
                ),
              ),
              if (MediaQuery.sizeOf(context).width < 600) const Divider(height: 1) else const VerticalDivider(width: 1),
              Expanded(
                flex: 2,
                child: elegida == null
                    ? Center(child: Text(tr('Elige una ubicación para ver sus unidades.')))
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 8, 8, 4),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    tr('En «{nombre}»: {x}', {
                                      'nombre': elegida.nombre,
                                      'x': cuenta(unidades.length, 'unidad', 'unidades'),
                                    }),
                                    style: Theme.of(context).textTheme.titleSmall,
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: libre ? () => _ponerUnidades(elegida) : null,
                                  icon: const Icono(Icons.checklist),
                                  label: Text(tr('Elegir unidades…')),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: ListView(
                              children: [
                                for (final u in unidades)
                                  ListTile(
                                    dense: true,
                                    leading: const Icono(Icons.album_outlined, size: 20),
                                    title: Text(u.nombre),
                                    onTap: () => _verUnidad(u.id),
                                    trailing: IconButton(
                                      tooltip: tr('Quitar de esta ubicación'),
                                      icon: const Icono(Icons.close, size: 18),
                                      onPressed: !libre
                                          ? null
                                          : () async {
                                              if (await confirmar(
                                                context,
                                                tr('Quitar la ubicación'),
                                                tr('¿Quitar «{nombre}» de «{nombre2}»?', {
                                                  'nombre': u.nombre,
                                                  'nombre2': elegida.nombre,
                                                }),
                                                si: tr('Quitar'),
                                              )) {
                                                await _hacer((c) => c.ponerUbicacion(u.id, null));
                                              }
                                            },
                                    ),
                                  ),
                              ],
                            ),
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

  // --- Personas

  Persona? get _personaElegida => _personas.where((x) => x.id == _persona).firstOrNull;

  Future<void> _nuevaPersona() async {
    final r = await _pedirPersona(context);
    if (r == null || !mounted) return;
    await _hacer((c) => _persona = c.crearPersona(r[0], contacto: r[1], notas: r[2]));
  }

  Future<void> _cambiarPersona(Persona x) async {
    final r = await _pedirPersona(context, x);
    if (r == null || !mounted) return;
    await _hacer((c) => c.editarPersona(x.id, r[0], contacto: r[1], notas: r[2]));
  }

  Future<void> _eliminarPersona(Persona x) async {
    if (x.prestamos > 0) {
      await mostrarError(
        context,
        tr(
          '{nombre} tiene {x} en el historial. '
          'Para eliminarla, elimina antes sus préstamos en la pestaña Préstamos («Todos (historial)»).',
          {'nombre': x.nombre, 'x': cuenta(x.prestamos, 'préstamo', 'préstamos')},
        ),
      );
      return;
    }
    if (!mounted ||
        !await confirmar(
          context,
          tr('Eliminar la persona'),
          tr('¿Eliminar a «{nombre}»?', {'nombre': x.nombre}),
          si: tr('Eliminar'),
        )) {
      return;
    }
    await _hacer((c) => c.eliminarPersona(x.id));
  }

  Widget _vistaPersonas(bool libre) {
    final elegida = _personaElegida;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _barra([
          FilledButton.icon(
            onPressed: libre ? _nuevaPersona : null,
            icon: const Icono(Icons.person_add_alt_outlined),
            label: Text(tr('Nueva persona…')),
          ),
          OutlinedButton.icon(
            onPressed: libre && elegida != null ? () => _cambiarPersona(elegida) : null,
            icon: const Icono(Icons.edit_outlined),
            label: Text(tr('Cambiar…')),
          ),
          OutlinedButton.icon(
            onPressed: libre && elegida != null ? () => _eliminarPersona(elegida) : null,
            icon: const Icono(Icons.delete_outline),
            label: Text(tr('Eliminar…')),
          ),
        ]),
        Expanded(
          child: Tabla<Persona>(
            estado: e,
            prefijo: 'pe',
            filas: _personas,
            vacia: tr('No hay personas. Se crean aquí o al prestar una unidad.'),
            elegida: (x) => x.id == _persona,
            alPulsar: (x) => setState(() => _persona = x.id),
            alDobleClic: libre ? _cambiarPersona : null,
            ordenInicial: 'nombre',
            columnas: [
              ColumnaTabla('nombre', tr('Nombre'), ancho: 200, texto: (x) => x.nombre),
              ColumnaTabla('contacto', tr('Contacto'), ancho: 220, texto: (x) => x.contacto),
              ColumnaTabla(
                'activos',
                tr('Sin devolver'),
                ancho: 110,
                derecha: true,
                texto: (x) => miles(x.activos),
                orden: (x) => x.activos,
              ),
              ColumnaTabla(
                'prestamos',
                tr('Préstamos'),
                ancho: 100,
                derecha: true,
                texto: (x) => miles(x.prestamos),
                orden: (x) => x.prestamos,
              ),
              ColumnaTabla('notas', tr('Notas'), ancho: 260, texto: (x) => x.notas),
            ],
          ),
        ),
      ],
    );
  }
}

/// Marcar qué unidades están en una ubicación (con un filtro por nombre).
class _DialogoElegirUnidades extends StatefulWidget {
  const _DialogoElegirUnidades({required this.estado, required this.ubicacion, required this.marcadas});
  final EstadoApp estado;
  final Ubicacion ubicacion;
  final Set<int> marcadas;
  @override
  State<_DialogoElegirUnidades> createState() => _DialogoElegirUnidadesState();
}

class _DialogoElegirUnidadesState extends State<_DialogoElegirUnidades> {
  late final Set<int> _marcadas = {...widget.marcadas};
  String _filtro = '';

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final f = _filtro.toLowerCase();
    final unidades = [
      for (final u in widget.estado.unidades)
        if (f.isEmpty || u.nombre.toLowerCase().contains(f)) u,
    ]..sort((a, b) => compararNombres(a.nombre, b.nombre));
    return AlertDialog(
      icon: const Icono(Icons.place_outlined),
      title: Text(tr('Unidades en «{nombre}»', {'nombre': widget.ubicacion.nombre})),
      content: SizedBox(
        width: 480,
        height: (MediaQuery.sizeOf(context).height - 280).clamp(160.0, 440.0),
        child: Column(
          children: [
            TextField(
              autofocus: true,
              decoration: InputDecoration(prefixIcon: Icono(Icons.search), hintText: tr('Buscar unidad')),
              onChanged: (t) => setState(() => _filtro = t),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView(
                children: [
                  for (final u in unidades)
                    CheckboxListTile(
                      dense: true,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _marcadas.contains(u.id),
                      onChanged: (v) => setState(() => v == true ? _marcadas.add(u.id) : _marcadas.remove(u.id)),
                      title: Text(u.nombre),
                      subtitle: u.ubicacion.isNotEmpty && u.ubicacionId != widget.ubicacion.id
                          ? Text(
                              tr('Ahora en «{ubicacion}»', {'ubicacion': u.ubicacion}),
                              style: TextStyle(color: cs.onSurfaceVariant),
                            )
                          : null,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancelar'))),
        FilledButton(onPressed: () => Navigator.pop(context, _marcadas), child: Text(tr('Aceptar'))),
      ],
    );
  }
}
