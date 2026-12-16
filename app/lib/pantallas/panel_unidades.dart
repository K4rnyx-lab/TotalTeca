// TotalTeca 2026 – panel «Unidades conectadas» (debajo del árbol y en Inicio): lo que hay
// conectado ahora, si ya está en el catálogo, y los botones Añadir, Actualizar y Expulsar.
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../estado.dart';
import '../nucleo/modelos.dart';
import '../util/conectadas.dart';
import '../util/ayuda_raton.dart';
import '../util/formato.dart';
import 'acciones.dart';
import 'comparar.dart';
import 'iconos.dart';
import 'emoji.dart';
import 'menus.dart';
import 'propiedades.dart' show mostrarPropiedadesNodo;
import 'pelicula_tmdb.dart' show buscarPeliculaTmdb;
import 'rapida.dart' show datosDiscoDelLector, leerVariasRapido;

/// Unidad elegida en el panel: un clic la elige (como en el Explorador) y el botón derecho la elige y abre su
/// menú (pedido por el usuario el 16/12/2026; antes el clic abría el menú). Sigue elegida al cerrar el menú.
final _elegida = ValueNotifier<String?>(null);

/// Dónde se estaba cuando se eligió (pantalla y elemento del árbol): al cambiar de sitio se quita
/// el resaltado, para que no se quede marcada una unidad que ya no tiene que ver con lo que se ve.
String? _sitioElegida;
String _sitio(EstadoApp e) =>
    '${e.enInicio}|${e.modulo.name}|${identityHashCode(e.catalogo)}|${e.catalogo == null ? '' : e.seleccion.clave}';

void _elegir(EstadoApp e, String raiz) {
  _sitioElegida = _sitio(e);
  _elegida.value = raiz;
}

/// Tiene sentido mostrar su espacio libre: las que se pueden escribir y dicen su capacidad
/// (no los discos de los lectores de CD/DVD, que siempre están «llenos»).
bool conEspacio(UnidadConectada u) => !u.esLector && (u.volumen?.capacidad ?? 0) > 0;

/// Queda menos del 10 % libre o, en unidades de más de 10 GB, menos de 1 GB (unidades decimales).
/// Así un pendrive pequeño vacío no sale como «casi lleno».
bool casiLleno(int libre, int capacidad) =>
    capacidad > 0 && (libre * 10 < capacidad || (capacidad > 10000000000 && libre < 1000000000));

/// «23 %» o, por debajo del 1 %, «0,4 %».
String porcentajeLibre(int libre, int capacidad) {
  if (capacidad <= 0) return '';
  final p = libre * 100 / capacidad;
  return p >= 1 || p == 0 ? '${p.round()} %' : '${p.toStringAsFixed(1).replaceAll('.', ',')} %';
}

/// De más espacio libre a menos; las que no lo dicen (lectores, discos de solo lectura,
/// unidades sin capacidad) van al final, en el orden de antes (por letra o ruta).
List<UnidadConectada> ordenarPorEspacioLibre(List<UnidadConectada> lista) {
  final orden = {for (final (i, u) in lista.indexed) u.raiz: i};
  int libre(UnidadConectada u) => conEspacio(u) ? u.volumen!.libre : -1;
  return [...lista]..sort((a, b) {
    final c = libre(b).compareTo(libre(a));
    return c != 0 ? c : orden[a.raiz]!.compareTo(orden[b.raiz]!);
  });
}

/// Identifica una unidad conectada para recordar su posición: su número de serie o, si no tiene, su letra.
String claveConectada(UnidadConectada u) {
  final serie = u.volumen?.serie ?? '';
  return serie.isNotEmpty ? 'S:$serie' : 'R:${u.raiz}';
}

/// En el orden puesto arrastrando; las que no estaban en él van al final, en el orden de antes.
List<UnidadConectada> ordenarManual(List<UnidadConectada> lista, List<String> orden) {
  final pos = {for (final (i, k) in orden.indexed) k: i};
  final antes = {for (final (i, u) in lista.indexed) u.raiz: i};
  int p(UnidadConectada u) => pos[claveConectada(u)] ?? orden.length + antes[u.raiz]!;
  return [...lista]..sort((a, b) => p(a).compareTo(p(b)));
}

class PanelUnidades extends StatelessWidget {
  const PanelUnidades({super.key, required this.estado, this.altoMaximo = 220, this.claveLista});
  final EstadoApp estado;
  final double altoMaximo;

  /// Para medir el alto que ocupa de verdad la lista (al arrastrar su separador).
  final Key? claveLista;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([estado, estado.conectadas, _elegida]),
      builder: (context, _) {
        if (_elegida.value != null && _sitio(estado) != _sitioElegida) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _elegida.value = null);
        }
        final cs = Theme.of(context).colorScheme;
        final manual = estado.ajustes.conectadasManual;
        final porLibre = !manual && estado.ajustes.unidadesPorEspacioLibre;
        final lista = manual
            ? ordenarManual(estado.conectadas.lista, estado.ajustes.ordenConectadas)
            : porLibre
            ? ordenarPorEspacioLibre(estado.conectadas.lista)
            : estado.conectadas.lista;
        final abierto = estado.ajustes.panelUnidades;
        return Material(
          color: cs.surfaceContainerLow,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                onTap: () => estado.cambiarPanelUnidades(!abierto),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                  child: Row(
                    children: [
                      Icono(abierto ? Icons.expand_more : Icons.chevron_right, size: 18),
                      const SizedBox(width: 4),
                      Icono(Icons.usb_outlined, size: 18, color: cs.primary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Unidades conectadas (${lista.length})',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      PopupMenuButton<int>(
                        tooltip: manual
                            ? 'En el orden puesto arrastrando'
                            : porLibre
                            ? 'Ordenadas por espacio libre'
                            : 'Ordenadas por letra o ruta',
                        iconSize: 18,
                        icon: const Icono(Icons.sort),
                        style: const ButtonStyle(visualDensity: VisualDensity.compact),
                        onSelected: (v) => v == 2
                            ? estado.ordenarConectadas([for (final u in lista) claveConectada(u)])
                            : estado.cambiarOrdenUnidades(v == 1),
                        itemBuilder: (_) => [
                          CheckedPopupMenuItem(
                            value: 0,
                            checked: !manual && !porLibre,
                            child: const Text('Letra o ruta'),
                          ),
                          CheckedPopupMenuItem(
                            value: 1,
                            checked: porLibre,
                            child: const Text('Espacio libre (de más a menos)'),
                          ),
                          CheckedPopupMenuItem(
                            value: 2,
                            checked: manual,
                            child: const Text('Manual (abre el candado y arrastra con ⠿)'),
                          ),
                        ],
                      ),
                      if (manual)
                        IconButton(
                          tooltip: estado.ajustes.arrastrar
                              ? 'Desbloqueado: arrastra con ⠿ para subir o bajar. Pulsa para fijar.'
                              : 'Fijado: pulsa para poder subir o bajar las unidades arrastrando.',
                          visualDensity: VisualDensity.compact,
                          iconSize: 18,
                          isSelected: estado.ajustes.arrastrar,
                          icon: const Icono(Icons.lock_outline),
                          selectedIcon: Icono(Icons.lock_open, color: cs.tertiary),
                          onPressed: () => estado.cambiarArrastrar(!estado.ajustes.arrastrar),
                        ),
                      IconButton(
                        tooltip: 'Volver a mirar',
                        visualDensity: VisualDensity.compact,
                        iconSize: 18,
                        icon: const Icono(Icons.refresh),
                        onPressed: estado.conectadas.refrescar,
                      ),
                    ],
                  ),
                ),
              ),
              if (abierto)
                ConstrainedBox(
                  key: claveLista,
                  constraints: BoxConstraints(maxHeight: altoMaximo),
                  child: lista.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.fromLTRB(16, 4, 16, 10),
                          child: Text('No hay ninguna unidad conectada.'),
                        )
                      : ReorderableListView(
                          shrinkWrap: true,
                          buildDefaultDragHandles: false,
                          padding: const EdgeInsets.only(bottom: 6),
                          onReorderItem: (de, a) {
                            final claves = [for (final u in lista) claveConectada(u)];
                            final k = claves.removeAt(de);
                            claves.insert(a, k);
                            estado.ordenarConectadas(claves);
                          },
                          children: [
                            for (final (i, u) in lista.indexed)
                              Row(
                                key: ValueKey(u.raiz),
                                children: [
                                  if (estado.ajustes.arrastrar)
                                    ReorderableDragStartListener(
                                      index: i,
                                      child: AyudaRaton(
                                        mensaje: 'Arrastra para subirla o bajarla',
                                        child: MouseRegion(
                                          cursor: SystemMouseCursors.grab,
                                          child: Padding(
                                            padding: const EdgeInsets.only(left: 2),
                                            child: Icono(Icons.drag_indicator, size: 16, color: cs.outline),
                                          ),
                                        ),
                                      ),
                                    ),
                                  Expanded(child: _fila(context, u)),
                                ],
                              ),
                          ],
                        ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _fila(BuildContext context, UnidadConectada u) {
    final cs = Theme.of(context).colorScheme;
    final o = opcionesUnidadConectada(context, estado, u);
    final (v, nombre, detalle, icono, color, espacio, lleno, antigua, acciones, ayuda, principal, ya) = (
      o.v,
      o.nombre,
      o.detalle,
      o.icono,
      o.color,
      o.espacio,
      o.lleno,
      o.antigua,
      o.acciones,
      o.ayuda,
      o.principal,
      o.ya,
    );
    void mostrarMenu(Offset pos) => mostrarMenuUnidadConectada(context, estado, u, pos);

    return AyudaRaton(
      mensaje:
          '$ayuda\nClic: elegirla · Botón derecho: opciones'
          '${principal != null ? ' · Doble clic: ${ya.isNotEmpty ? 'verla en el catálogo' : 'añadirla'}' : ''}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onSecondaryTapDown: (d) => mostrarMenu(d.globalPosition),
        onLongPressStart: (d) => mostrarMenu(d.globalPosition),
        onTap: () => _elegir(estado, u.raiz),
        onDoubleTapDown: principal == null ? null : (_) {},
        onDoubleTap: principal,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
          decoration: _elegida.value == u.raiz
              ? BoxDecoration(
                  color: cs.secondaryContainer,
                  borderRadius: BorderRadius.circular(6),
                  border: Border(left: BorderSide(color: cs.secondary, width: 4)),
                )
              : null,
          padding: const EdgeInsets.fromLTRB(6, 2, 0, 2),
          child: Row(
            children: [
              Icono(icono, size: 20, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${u.letra}  $nombre', maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(
                      detalle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                    ),
                    if (lleno)
                      Text(
                        'Casi lleno: quedan ${tamanoLegible(v!.libre)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: cs.error),
                      ),
                    if (antigua != null)
                      Row(
                        children: [
                          Icono(Icons.update, size: 14, color: cs.error),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              antigua,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: cs.error),
                            ),
                          ),
                        ],
                      ),
                    if (espacio)
                      Padding(
                        padding: const EdgeInsets.only(top: 3, bottom: 2, right: 4),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: LinearProgressIndicator(
                            // Parte llena = espacio usado.
                            value: (1 - v!.libre / v.capacidad).clamp(0.0, 1.0),
                            minHeight: 4,
                            color: lleno ? cs.error : cs.primary,
                            backgroundColor: cs.surfaceContainerHighest,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              for (final (i, t, f) in acciones)
                IconButton(
                  tooltip: t.replaceAll('…', ''),
                  visualDensity: VisualDensity.compact,
                  icon: Icono(i, size: 20),
                  onPressed: f,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lo que se ve y se puede hacer con una unidad conectada: nombre, detalle, icono, los botones de su fila
/// ([acciones]) y su menú del botón derecho ([menu], con «Propiedades del disco» al final). Lo usan el panel
/// «Unidades conectadas» (Inicio y ventana principal) y los avisos de arriba al conectar una unidad.
typedef OpcionesUnidad = ({
  Volumen? v,
  String nombre,
  String detalle,
  IconData icono,
  Color color,
  bool espacio,
  bool lleno,
  String? antigua,
  List<(IconData, String, VoidCallback?)> acciones,
  List<(IconData, String, VoidCallback?)> menu,
  String ayuda,
  VoidCallback? principal,
  List<({SesionCatalogo s, Unidad u})> ya,
});

OpcionesUnidad opcionesUnidadConectada(BuildContext context, EstadoApp estado, UnidadConectada u) {
  final v = u.volumen, l = u.lector;
  final soporte = soporteVisible(
    v?.tipoSoporte ?? (l != null ? 1 : 0),
    v?.capacidad ?? 0,
    tipoDisco: l?.tipoDisco ?? '',
  );
  final cs = Theme.of(context).colorScheme;
  final libre = estado.tarea == null;
  final hay = estado.catalogo != null;
  final ya = v == null || !hay ? const <({SesionCatalogo s, Unidad u})>[] : estado.unidadesConSerie(v.serie);

  final String nombre;
  final String detalle;
  if (u.sinDisco) {
    nombre = 'Lector de CD/DVD';
    detalle = 'Sin disco';
  } else if (u.enBlanco) {
    nombre = 'Disco en blanco';
    detalle = [
      if (l!.tipoDisco.isNotEmpty) l.tipoDisco,
      if (l.capacidadEnBlanco > 0) 'unos ${tamanoLegible(l.capacidadEnBlanco)}',
    ].join(' · ');
  } else {
    nombre = v == null || v.etiqueta.isEmpty || v.etiqueta == '/' ? 'Sin etiqueta' : v.etiqueta;
    final tipo = l != null && l.pistasAudio > 0 && !l.conDatos
        ? 'Audio CD · ${cuenta(l.pistasAudio, 'pista', 'pistas')} · ${duracionLegible(l.duracionAudio)}'
        : [
            nombreSoporte(soporte),
            if (l != null && l.tipoDisco.isNotEmpty) l.tipoDisco,
            if (v != null && v.capacidad > 0) tamanoLegible(v.capacidad),
          ].join(' · ');
    final estadoCatalogo = !hay
        ? ''
        : ya.isEmpty
        ? 'No está en el catálogo'
        : 'En el catálogo: ${estado.nombreConCatalogo(ya.first)}${ya.length > 1 ? ' y ${ya.length - 1} más' : ''}';
    detalle = [tipo, if (u.enLaNube) 'En la nube', if (estadoCatalogo.isNotEmpty) estadoCatalogo].join(' · ');
  }

  final icono = u.sinDisco || u.enBlanco ? Icons.album_outlined : iconoSoporte(soporte);
  final color = u.sinDisco ? cs.outline : colorSoporte(context, soporte) ?? cs.primary;
  final quitar = !u.esLector;
  final espacio = conEspacio(u);
  final lleno = espacio && casiLleno(v!.libre, v.capacidad);
  // «Sin actualizar desde hace 7 meses» (según el ajuste del menú de tema y avisos).
  final antigua = u.legible && ya.isNotEmpty ? estado.avisoSinActualizar(ya.first.u) : null;

  // Lo mismo sirve para los botones de la fila y para su menú del botón derecho.
  final acciones = <(IconData, String, VoidCallback?)>[
    if (u.legible && hay && ya.isEmpty)
      (Icons.add_to_drive_outlined, 'Añadir al catálogo…', libre ? () => anadirUnidad(context, estado, u.raiz) : null),
    if (u.legible && ya.isNotEmpty)
      (
        Icons.sync,
        'Actualizar «${ya.first.u.nombre}»…',
        libre
            ? () {
                estado.activar(ya.first.s);
                estado.verCatalogo();
                estado.irA(ya.first.u.id, null);
                actualizarUnidad(context, estado, unidad: ya.first.u);
              }
            : null,
      ),
    if (u.legible && ya.isNotEmpty)
      (
        Icons.visibility_outlined,
        'Ver en el catálogo',
        () {
          estado.activar(ya.first.s);
          estado.verCatalogo();
          estado.desplegarHasta(estado.rutaUnidad(ya.first.u.id));
          estado.irA(ya.first.u.id, null);
        },
      ),
    if (u.expulsable)
      (
        Icons.eject_outlined,
        quitar ? 'Quitar con seguridad' : 'Expulsar',
        () => expulsarUnidad(context, estado, u.raiz),
      ),
  ];
  // CD de audio (o mixto) en el lector: sus datos en MusicBrainz (pedido por el usuario).
  final esCdAudio = l != null && !u.sinDisco && !u.enBlanco && l.pistasAudio > 0;
  // DVD o Blu-ray de película en el lector: sus datos en TMDb.
  final esVideo = !esCdAudio && esDiscoVideoConectado(u);
  final menu = <(IconData, String, VoidCallback?)>[
    ...acciones,
    if (esCdAudio)
      (
        Icons.album_outlined,
        'Datos del disco en MusicBrainz…',
        libre ? () => datosDiscoDelLector(context, estado, u.raiz) : null,
      ),
    if (esVideo)
      (
        Icons.local_movies_outlined,
        'Datos de la película en TMDb…',
        libre ? () => buscarPeliculaTmdb(context, estado, raiz: u.raiz, etiqueta: u.volumen?.etiqueta ?? '') : null,
      ),
    // Leerla al momento sin añadirla a ningún catálogo.
    if (u.legible)
      (
        Icons.bolt,
        'Consulta rápida: leerla sin añadirla…',
        libre ? () => leerVariasRapido(context, estado, discos: u.esLector, marcar: u.raiz) : null,
      ),
    if (u.legible && ya.isNotEmpty)
      (
        Icons.compare_arrows,
        'Comparar con lo catalogado…',
        libre
            ? () {
                estado.activar(ya.first.s);
                compararUnidad(context, estado, unidad: ya.first.u);
              }
            : null,
      ),
    if (u.legible && hay && ya.isNotEmpty)
      (
        Icons.add_to_drive_outlined,
        'Añadirla otra vez como unidad nueva…',
        libre ? () => anadirUnidad(context, estado, u.raiz) : null,
      ),
    // Sin ningún catálogo abierto (por ejemplo en Inicio): añadirla a uno nuevo o a uno que ya tengas.
    if (u.legible && !hay)
      (
        Icons.add_to_drive_outlined,
        'Añadir a un catálogo nuevo…',
        libre ? () => _anadirEnCatalogo(context, estado, u.raiz, nuevo: true) : null,
      ),
    if (u.legible && !hay)
      (
        Icons.folder_open_outlined,
        'Añadir a un catálogo que ya tengo…',
        libre ? () => _anadirEnCatalogo(context, estado, u.raiz, nuevo: false) : null,
      ),
    if (u.legible && ya.isNotEmpty)
      (
        Icons.summarize_outlined,
        'Crear informe de esta unidad…',
        () {
          estado.activar(ya.first.s);
          estado.verCatalogo();
          estado.desplegarHasta(estado.rutaUnidad(ya.first.u.id));
          estado.irA(ya.first.u.id, null);
          estado.cambiarModulo(Modulo.informes);
        },
      ),
    if (!u.sinDisco && !u.enBlanco)
      (Icons.folder_open_outlined, 'Abrir en el Explorador', () => abrirConElSistema(u.raiz)),
    if (u.legible && ya.isNotEmpty)
      (
        Icons.info_outlined,
        'Propiedades en el catálogo',
        () {
          estado.activar(ya.first.s);
          mostrarPropiedadesNodo(Navigator.of(context, rootNavigator: true).context, estado, NodoUnidad(ya.first.u.id));
        },
      ),
  ];

  final ayuda = [
    '${u.letra}  $nombre',
    if (detalle.isNotEmpty) detalle,
    if (v != null && v.sistemaArchivos.isNotEmpty) 'Sistema de archivos: ${v.sistemaArchivos}',
    if (v != null && v.serie.isNotEmpty) 'Número de serie: ${v.serie}',
    if (v != null && v.capacidad > 0)
      'Libre: ${tamanoLegible(v.libre)} de ${tamanoLegible(v.capacidad)} (${porcentajeLibre(v.libre, v.capacidad)})',
    if (lleno) 'Casi lleno: quedan ${tamanoLegible(v.libre)}',
    if (antigua != null) '$antigua: conviene actualizarla',
    if (u.expulsable) (quitar ? 'Se puede quitar con seguridad' : 'Se puede expulsar'),
  ].join('\n');
  menu.add((
    Icons.info_outline,
    'Propiedades del disco',
    () => _propiedades(context, '${u.letra}  $nombre', ayuda.split('\n').skip(1).toList()),
  ));

  // Doble clic: lo principal. Ver si ya está catalogada; si no, añadirla (si no hay catálogo, el menú).
  VoidCallback? principal;
  if (u.legible && ya.isNotEmpty) {
    principal = menu.firstWhere((m) => m.$2 == 'Ver en el catálogo').$3;
  } else if (u.legible && hay && libre) {
    principal = () => anadirUnidad(context, estado, u.raiz);
  }

  return (
    v: v,
    nombre: nombre,
    detalle: detalle,
    icono: icono,
    color: color,
    espacio: espacio,
    lleno: lleno,
    antigua: antigua,
    acciones: acciones,
    menu: menu,
    ayuda: ayuda,
    principal: principal,
    ya: ya,
  );
}

/// Menú del botón derecho de una unidad conectada en [pos] (pantalla).
Future<void> mostrarMenuUnidadConectada(BuildContext context, EstadoApp estado, UnidadConectada u, Offset pos) async {
  final menu = opcionesUnidadConectada(context, estado, u).menu;
  _elegir(estado, u.raiz);
  final raiz = Navigator.of(context, rootNavigator: true).context;
  final caja = Overlay.of(context).context.findRenderObject() as RenderBox;
  final f = await menuUnico<VoidCallback>(
    context: context,
    position: RelativeRect.fromRect(pos & const Size(1, 1), Offset.zero & caja.size),
    constraints: const BoxConstraints(minWidth: 112, maxWidth: 380),
    items: [
      for (final (i, t, f) in menu)
        PopupMenuItem<VoidCallback>(
          value: f,
          enabled: f != null,
          child: Row(
            children: [
              Icono(i, size: 20),
              const SizedBox(width: 12),
              Flexible(child: Text(t)),
            ],
          ),
        ),
    ],
  );
  // Lo elegido se hace con el contexto de la ventana: la fila puede desaparecer (p. ej. al abrir un catálogo
  // desde Inicio) y aun así hay que seguir con los diálogos.
  if (f != null && raiz.mounted) f();
}

/// «Propiedades del disco»: lo mismo que sale al pasar el ratón, en una ventana.
Future<void> _propiedades(BuildContext context, String titulo, List<String> lineas) => showDialog<void>(
  context: Navigator.of(context, rootNavigator: true).context,
  builder: (d) => AlertDialog(
    scrollable: true,
    icon: const Icono(Icons.info_outline),
    title: Text(titulo),
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [for (final l in lineas) Padding(padding: const EdgeInsets.only(bottom: 6), child: SelectableText(l))],
    ),
    actions: [FilledButton(onPressed: () => Navigator.pop(d), child: const Text('Cerrar'))],
  ),
);

/// Sin catálogo abierto: crea uno nuevo o abre uno que ya tengas y, si se abre, añade la unidad.
Future<void> _anadirEnCatalogo(BuildContext context, EstadoApp estado, String raiz, {required bool nuevo}) async {
  final ctx = Navigator.of(context, rootNavigator: true).context;
  if (nuevo) {
    await nuevoCatalogo(ctx, estado);
  } else {
    final recientes = estado.ajustes.recientes.where((r) => File(r).existsSync()).toList();
    String? elegido;
    if (recientes.isNotEmpty) {
      elegido = await showDialog<String>(
        context: ctx,
        builder: (d) => SimpleDialog(
          title: const Text('¿En qué catálogo la añado?'),
          children: [
            for (final r in recientes.take(10))
              SimpleDialogOption(
                onPressed: () => Navigator.pop(d, r),
                child: ListTile(
                  leading: const Icono(Icons.history),
                  title: Text(p.basenameWithoutExtension(r)),
                  subtitle: Text(r, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(d, ''),
              child: const ListTile(leading: Icono(Icons.folder_open_outlined), title: Text('Elegir otro archivo…')),
            ),
          ],
        ),
      );
      if (elegido == null) return;
    }
    if (!ctx.mounted) return;
    await abrirCatalogo(ctx, estado, elegido == null || elegido.isEmpty ? null : elegido);
  }
  if (estado.catalogo == null || !ctx.mounted) return;
  await anadirUnidad(ctx, estado, raiz);
}

/// Discos de vídeo ya mirados (raíz y número de serie → sí o no): el menú se hace al dibujar cada fila y no hay
/// que leer el disco cada vez.
final _discosVideo = <String, bool>{};

/// ¿Hay en el lector un DVD-Vídeo, Blu-ray o Video CD (por sus carpetas VIDEO_TS, BDMV…)?
bool esDiscoVideoConectado(UnidadConectada u) {
  if (!u.esLector || !u.legible) return false;
  final clave = '${u.raiz}|${u.volumen?.serie ?? ''}|${u.volumen?.etiqueta ?? ''}';
  return _discosVideo.putIfAbsent(clave, () => esDiscoVideo(u.raiz));
}
