// TotalTeca 2026 – «Comparar con lo catalogado»: lee una unidad conectada (o solo sus carpetas
// elegidas) sin cambiar el catálogo y enseña qué hay nuevo, qué ya no está y qué ha cambiado
// (tamaño o fecha), con filtros. Al final, «Actualizar la unidad» hace la lectura de verdad.
import 'package:totalteca/pantallas/dialogo_movible.dart';
import 'package:material_ui/material_ui.dart';

import '../estado.dart';
import 'iconos.dart' show esObjetoFisico;
import '../nucleo/catalogo.dart';
import '../nucleo/ffi.dart' show ErrorNucleo;
import '../nucleo/modelos.dart';
import '../util/formato.dart';
import 'chip_marca.dart';
import 'acciones.dart';
import 'tabla.dart';
import 'emoji.dart';
import '../idioma/idioma.dart';

/// Compara [unidad] (o la del árbol) con lo que hay ahora en el disco. Con [rutaDada]
/// (la unidad ya localizada, p. ej. desde «Unidades conectadas») no se busca.
Future<void> compararUnidad(BuildContext context, EstadoApp e, {Unidad? unidad, String? rutaDada}) async {
  final c = e.catalogo;
  if (c == null) return;
  final u = unidad ?? (e.ubicacion == null ? null : e.unidad(e.ubicacion!.unidad));
  if (u == null) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(tr('Selecciona primero en el árbol la unidad que quieres comparar.'))));
    return;
  }
  if (esObjetoFisico(u)) return; // juego o libro en papel: no hay nada que comparar
  final ruta = await localizarUnidad(context, e, u, rutaDada: rutaDada, boton: tr('Comparar con esta carpeta'));
  if (ruta == null || !context.mounted) return;
  Comparacion r;
  Catalogo.incluirSistema = e.ajustes.incluirSistema; // como al añadir: si no, saldrían como diferencias
  try {
    r = await e.enTarea(
      tr('Comparando «{nombre}» con lo catalogado…', {'nombre': u.nombre}),
      () => c.comparar(ruta, u.id),
      lectura: true,
    );
  } catch (err) {
    if (!context.mounted) return;
    if (err is ErrorNucleo && err.mensaje == 'Lectura cancelada.') {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Comparación cancelada.'))));
    } else {
      await mostrarError(context, err);
    }
    return;
  }
  if (!context.mounted) return;
  final actualizar = await mostrarDialogo<bool>(
    context: context,
    builder: (_) => DialogoComparacion(estado: e, comparacion: r),
  );
  if (actualizar == true && context.mounted) {
    // La unidad puede haber cambiado de nombre o de lista mientras tanto: se vuelve a tomar.
    final ahora = e.unidad(u.id);
    if (ahora != null) await actualizarUnidad(context, e, unidad: ahora, rutaDada: ruta);
  }
}

/// Resultado de la comparación, con pestañas (Todas, Nuevos, Ya no están, Cambiados, Iguales) y búsqueda
/// por nombre. Las pestañas sin nada salen en gris.
class DialogoComparacion extends StatefulWidget {
  const DialogoComparacion({super.key, required this.estado, required this.comparacion});
  final EstadoApp estado;
  final Comparacion comparacion;
  @override
  State<DialogoComparacion> createState() => _DialogoComparacionState();
}

class _DialogoComparacionState extends State<DialogoComparacion> {
  Comparacion get r => widget.comparacion;

  /// Pestaña elegida: null = Todas.
  Diferencia? _ver;
  bool _carpetas = true;
  String _texto = '';

  List<ElementoComparado> _lista(Diferencia d) => switch (d) {
    Diferencia.nuevo => r.nuevos,
    Diferencia.eliminado => r.eliminados,
    Diferencia.cambiado => r.cambiados,
    Diferencia.igual => r.igualesLista,
  };

  int _cuantos(Diferencia? d) => switch (d) {
    null => r.nNuevos + r.nEliminados + r.nCambiados + r.iguales,
    Diferencia.nuevo => r.nNuevos,
    Diferencia.eliminado => r.nEliminados,
    Diferencia.cambiado => r.nCambiados,
    Diferencia.igual => r.iguales,
  };

  List<ElementoComparado> get _filas {
    final t = _texto.trim().toLowerCase();
    // En «Todas», primero las diferencias y al final los iguales.
    return [
      for (final d in Diferencia.values)
        if (_ver == null || _ver == d) ..._lista(d),
    ].where((x) => (_carpetas || !x.esCarpeta) && (t.isEmpty || x.ruta.toLowerCase().contains(t))).toList();
  }

  static String _que(ElementoComparado x) => switch (x.diferencia) {
    Diferencia.nuevo => tr('Nuevo'),
    Diferencia.eliminado => tr('Ya no está'),
    Diferencia.cambiado =>
      x.cambiaTamano && x.cambiaFecha
          ? tr('Cambiado (tamaño y fecha)')
          : x.cambiaTamano
          ? tr('Cambiado (tamaño)')
          : tr('Cambiado (fecha)'),
    Diferencia.igual => tr('Igual'),
  };

  static IconData _icono(Diferencia d) => switch (d) {
    Diferencia.nuevo => Icons.add_circle_outline,
    Diferencia.eliminado => Icons.remove_circle_outline,
    Diferencia.cambiado => Icons.change_circle_outlined,
    Diferencia.igual => Icons.check_circle_outline,
  };

  Color _color(BuildContext context, Diferencia d) => switch (d) {
    Diferencia.nuevo => Colors.green.shade700,
    Diferencia.eliminado => Theme.of(context).colorScheme.error,
    Diferencia.cambiado => Colors.orange.shade800,
    Diferencia.igual => Theme.of(context).colorScheme.onSurface,
  };

  /// Pestaña: la elegida, rellena y con borde de color; las que no tienen nada, en gris (y no se eligen).
  Widget _pestana(Diferencia? d, String texto) {
    final cs = Theme.of(context).colorScheme;
    final n = _cuantos(d);
    final elegida = _ver == d;
    final vacia = n == 0;
    final color = vacia ? cs.outline : (d == null ? cs.primary : _color(context, d));
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: Material(
        color: elegida ? cs.secondaryContainer : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
          side: BorderSide(color: elegida ? color : cs.outlineVariant, width: elegida ? 2 : 1),
        ),
        child: InkWell(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
          onTap: vacia || elegida ? null : () => setState(() => _ver = d),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icono(d == null ? Icons.list_alt : _icono(d), size: 18, color: color),
                const SizedBox(width: 6),
                Text(
                  '$texto (${miles(n)})',
                  style: TextStyle(
                    color: vacia ? cs.outline : cs.onSurface,
                    fontWeight: elegida ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tamano = MediaQuery.sizeOf(context);
    String bytes(int b, bool hay) => hay ? tamanoLegible(b) : '';
    return AlertDialog(
      icon: const Icono(Icons.compare_arrows),
      title: Text(tr('«{nombreUnidad}» comparada con lo catalogado', {'nombreUnidad': r.nombreUnidad})),
      content: SizedBox(
        width: (tamano.width - 120).clamp(480, 1200).toDouble(),
        height: (tamano.height - 280).clamp(260, 760).toDouble(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              r.sinCambios
                  ? tr(
                      'No hay diferencias: lo que hay en {ruta} es igual que lo catalogado '
                      '({x}).',
                      {'ruta': r.ruta, 'x': cuenta(r.iguales, 'elemento', 'elementos')},
                    )
                  : tr('Leído en {ruta}. El catálogo no ha cambiado: esto es solo una comparación.', {'ruta': r.ruta}),
            ),
            if (r.otroOrigen || r.errores > 0 || r.recortada) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: cs.errorContainer.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  [
                    if (r.otroOrigen) r.aviso,
                    if (r.errores > 0)
                      tr('No se ha podido leer {x}.', {'x': cuenta(r.errores, 'elemento', 'elementos')}),
                    if (r.recortada) tr('Hay demasiados elementos: se ven los 100.000 primeros de cada pestaña.'),
                  ].join(' '),
                ),
              ),
            ],
            const SizedBox(height: 8),
            // Pestañas: si no caben en una línea, pasan a la siguiente.
            Wrap(
              runSpacing: 4,
              children: [
                _pestana(null, tr('Todas')),
                _pestana(Diferencia.nuevo, tr('Nuevos')),
                _pestana(Diferencia.eliminado, tr('Ya no están')),
                _pestana(Diferencia.cambiado, tr('Cambiados')),
                _pestana(Diferencia.igual, tr('Iguales')),
              ],
            ),
            const Divider(height: 1),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (_ver == Diferencia.igual)
                  Text(
                    '${cuenta(r.iguales, 'elemento igual', 'elementos iguales')}, ${tamanoLegible(r.bytesIguales)}.',
                  ),
                ChipMarca(
                  label: Text(tr('Mostrar carpetas')),
                  selected: _carpetas,
                  onSelected: (v) => setState(() => _carpetas = v),
                ),
                SizedBox(
                  width: 240,
                  child: TextField(
                    decoration: InputDecoration(
                      isDense: true,
                      prefixIcon: Icono(Icons.search, size: 20),
                      hintText: tr('Filtrar por nombre o carpeta'),
                    ),
                    onChanged: (t) => setState(() => _texto = t),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Tabla<ElementoComparado>(
                estado: widget.estado,
                prefijo: 'cmp',
                filas: _filas,
                vacia: tr('Nada con estos filtros.'),
                colorTexto: (context, x) => _color(context, x.diferencia),
                ayuda: (x) => [
                  '${_que(x)}: ${x.ruta.replaceAll('/', '\\')}',
                  if (x.diferencia != Diferencia.nuevo && !x.esCarpeta)
                    tr('En el catálogo: {tamanoAntes}, {fechaAntes}', {
                      'tamanoAntes': tamanoLegible(x.tamanoAntes),
                      'fechaAntes': fechaLegible(x.fechaAntes),
                    }),
                  if (x.diferencia != Diferencia.eliminado && !x.esCarpeta)
                    tr('En el disco: {tamanoAhora}, {fechaAhora}', {
                      'tamanoAhora': tamanoLegible(x.tamanoAhora),
                      'fechaAhora': fechaLegible(x.fechaAhora),
                    }),
                ].join('\n'),
                columnas: [
                  ColumnaTabla(
                    'que',
                    tr('Diferencia'),
                    ancho: 200,
                    conIcono: true,
                    texto: _que,
                    orden: (x) => x.diferencia.index,
                    celda: (context, x) => Row(
                      children: [
                        Icono(_icono(x.diferencia), size: 18, color: _color(context, x.diferencia)),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _que(x),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: _color(context, x.diferencia)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  ColumnaTabla(
                    'nombre',
                    tr('Nombre'),
                    ancho: 260,
                    conIcono: true,
                    texto: (x) => x.nombre,
                    celda: (context, x) => Row(
                      children: [
                        Icono(x.esCarpeta ? Icons.folder_outlined : Icons.insert_drive_file_outlined, size: 18),
                        const SizedBox(width: 6),
                        Expanded(child: Text(x.nombre, maxLines: 1, overflow: TextOverflow.ellipsis)),
                      ],
                    ),
                  ),
                  ColumnaTabla('carpeta', tr('Carpeta'), ancho: 260, texto: (x) => x.carpeta),
                  ColumnaTabla(
                    'antes',
                    tr('Tamaño en el catálogo'),
                    ancho: 150,
                    derecha: true,
                    texto: (x) => bytes(x.tamanoAntes, x.diferencia != Diferencia.nuevo && !x.esCarpeta),
                    orden: (x) => x.tamanoAntes,
                  ),
                  ColumnaTabla(
                    'ahora',
                    tr('Tamaño ahora'),
                    ancho: 120,
                    derecha: true,
                    texto: (x) => bytes(x.tamanoAhora, x.diferencia != Diferencia.eliminado && !x.esCarpeta),
                    orden: (x) => x.tamanoAhora,
                  ),
                  ColumnaTabla(
                    'fantes',
                    tr('Fecha en el catálogo'),
                    ancho: 150,
                    texto: (x) => x.diferencia == Diferencia.nuevo ? '' : fechaLegible(x.fechaAntes),
                    orden: (x) => x.fechaAntes,
                  ),
                  ColumnaTabla(
                    'fahora',
                    tr('Fecha ahora'),
                    ancho: 150,
                    texto: (x) => x.diferencia == Diferencia.eliminado ? '' : fechaLegible(x.fechaAhora),
                    orden: (x) => x.fechaAhora,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Cerrar'))),
        FilledButton.icon(
          onPressed: r.sinCambios ? null : () => Navigator.pop(context, true),
          icon: const Icono(Icons.sync),
          label: Text(tr('Actualizar la unidad…')),
        ),
      ],
    );
  }
}
