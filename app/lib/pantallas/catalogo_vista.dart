// TotalTeca 2026 – módulo Catálogo: árbol de grupos, unidades y carpetas a la
// izquierda; contenido a la derecha; ficha rápida abajo.
import '../util/tactil.dart';
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';

import '../estado.dart';
import 'rapida.dart' show colorRapida, iconoRapida;
import '../nucleo/modelos.dart';
import '../util/ayuda_raton.dart';
import '../util/formato.dart';
import '../util/orden_arbol.dart';
import 'arrastrar.dart';
import 'casilla_menu.dart';
import 'divisor.dart';
import 'iconos.dart';
import '../util/columnas.dart';
import 'panel_unidades.dart';
import 'marcas.dart';
import 'menus.dart';
import 'mover_columna.dart';
import 'nombre_en_linea.dart';
import 'propiedades.dart';
import 'emoji.dart';
import 'tutorial.dart';
import 'borde_columna.dart';
import '../idioma/idioma.dart';

class VistaCatalogo extends StatefulWidget {
  const VistaCatalogo({super.key, required this.estado});
  final EstadoApp estado;
  @override
  State<VistaCatalogo> createState() => _VistaCatalogoState();
}

class _VistaCatalogoState extends State<VistaCatalogo> {
  /// Alto de la lista de «Unidades conectadas» y de la ficha rápida mientras se arrastra su separador.
  double? _altoUnidades, _altoFicha;
  final _claveListaUnidades = GlobalKey();

  Ajustes get _ajustes => widget.estado.ajustes;

  void _guardarPanel(String clave, double? v) {
    if (v == null) return;
    _ajustes.paneles[clave] = v;
    _ajustes.guardar();
  }

  @override
  Widget build(BuildContext context) {
    if (formaPantalla(context) == Forma.movil) return _VistaMovil(estado: widget.estado);
    return LayoutBuilder(
      builder: (context, caja) {
        // Con poco alto (ventana pequeña o muchos avisos), el panel de unidades y la ficha
        // encogen para que el árbol y la lista sigan viéndose; ambos se desplazan por dentro.
        // Sus separadores se arrastran (↕) y el tamaño elegido se recuerda.
        final alto = caja.maxHeight;
        final escala = MediaQuery.textScalerOf(context).scale(1);
        // Como mucho la mitad de la columna (pedido por el usuario: que suba, «pero no mucho»): el árbol siempre manda.
        // En Android, un tercio (P600, APK 8: subía demasiado).
        final tope = esTactil(context) ? 1 / 3 : 0.5;
        final maxUnidades = math.max(40.0, math.min(alto * tope, alto - 30 - 120 - 40 * escala));
        final altoUnidades =
            (_altoUnidades ?? _ajustes.paneles['catalogo_unidades'] ?? (alto * 0.4 - 60 * escala).clamp(40.0, 220.0))
                .clamp(0.0, maxUnidades);
        final maxFicha = math.max(0.0, alto - 150);
        final altoFicha = (_altoFicha ?? _ajustes.paneles['catalogo_ficha'] ?? (alto * 0.3).clamp(0.0, 170.0)).clamp(
          0.0,
          maxFicha,
        );
        final arbol = Column(
          children: [
            _BarraArbol(estado: widget.estado),
            Expanded(child: zonaVisita('arbol', ArbolCatalogo(estado: widget.estado))),
            Divisor(
              horizontal: false,
              // Se parte del alto que ocupa de verdad la lista (puede ser menor que el máximo).
              alEmpezar: () => _altoUnidades = math.min(
                altoUnidades,
                _claveListaUnidades.currentContext?.size?.height ?? altoUnidades,
              ),
              alArrastrar: (d) =>
                  setState(() => _altoUnidades = ((_altoUnidades ?? altoUnidades) - d).clamp(0.0, maxUnidades)),
              alSoltar: () => _guardarPanel('catalogo_unidades', _altoUnidades),
            ),
            PanelUnidades(
              estado: widget.estado,
              altoMaximo: altoUnidades,
              claveLista: _claveListaUnidades,
              altoElegido: _altoUnidades != null || _ajustes.paneles['catalogo_unidades'] != null,
            ),
          ],
        );
        final lista = zonaVisita(
          'lista',
          Column(
            children: [
              _Cabecera(estado: widget.estado),
              const Divider(),
              Expanded(child: ListaContenido(estado: widget.estado)),
              Divisor(
                horizontal: false,
                alEmpezar: () => _altoFicha = altoFicha,
                alArrastrar: (d) => setState(() => _altoFicha = ((_altoFicha ?? altoFicha) - d).clamp(0.0, maxFicha)),
                alSoltar: () => _guardarPanel('catalogo_ficha', _altoFicha),
              ),
              // Muy baja no cabe nada útil: se oculta, pero el separador sigue para volver a subirla.
              if (altoFicha >= 50)
                SizedBox(
                  height: altoFicha,
                  child: FichaRapida(estado: widget.estado),
                ),
            ],
          ),
        );
        return DosPaneles(
          ajustes: _ajustes,
          clave: 'catalogo_arbol',
          tamano: 360,
          minimo: 200,
          minimoResto: 300,
          primero: arbol,
          segundo: lista,
        );
      },
    );
  }
}

/// El catálogo en el móvil: un panel cada vez (árbol, contenido o unidades conectadas), elegido con las pestañas
/// de arriba. Tocar una fila del árbol pasa al contenido; Atrás sube de carpeta y, arriba del todo, vuelve al
/// árbol. La ficha rápida sale desde abajo con «Ficha».
class _VistaMovil extends StatelessWidget {
  const _VistaMovil({required this.estado});
  final EstadoApp estado;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<PanelMovil>(
      valueListenable: estado.panelMovil,
      builder: (context, panel, _) {
        final n = estado.conectadas.lista.length;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
              child: SegmentedButton<PanelMovil>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: PanelMovil.arbol,
                    icon: const Icono(Icons.account_tree_outlined, size: 18),
                    label: FittedBox(fit: BoxFit.scaleDown, child: Text(tr('Árbol'), maxLines: 1, softWrap: false)),
                  ),
                  ButtonSegment(
                    value: PanelMovil.contenido,
                    icon: const Icono(Icons.list_alt, size: 18),
                    label: FittedBox(fit: BoxFit.scaleDown, child: Text(tr('Contenido'), maxLines: 1, softWrap: false)),
                  ),
                  ButtonSegment(
                    value: PanelMovil.unidades,
                    icon: const Icono(Icons.usb, size: 18),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(n == 0 ? tr('Unidades') : '${tr('Unidades')} ($n)', maxLines: 1, softWrap: false),
                    ),
                  ),
                ],
                selected: {panel},
                onSelectionChanged: (v) => estado.panelMovil.value = v.first,
              ),
            ),
            Expanded(
              child: switch (panel) {
                PanelMovil.arbol => Column(
                  children: [
                    _BarraArbol(estado: estado),
                    Expanded(child: zonaVisita('arbol', ArbolCatalogo(estado: estado))),
                  ],
                ),
                PanelMovil.contenido => zonaVisita(
                  'lista',
                  Column(
                    children: [
                      _Cabecera(estado: estado),
                      const Divider(),
                      Expanded(child: ListaContenido(estado: estado)),
                      const Divider(),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          icon: const Icono(Icons.info_outline, size: 18),
                          label: Text(tr('Ficha')),
                          onPressed: () => verFichaMovil(context, estado),
                        ),
                      ),
                    ],
                  ),
                ),
                PanelMovil.unidades => LayoutBuilder(
                  builder: (context, caja) => SingleChildScrollView(
                    child: PanelUnidades(estado: estado, altoMaximo: math.max(120.0, caja.maxHeight - 60)),
                  ),
                ),
              },
            ),
          ],
        );
      },
    );
  }
}

/// La ficha rápida de lo elegido, desde abajo (móvil).
Future<void> verFichaMovil(BuildContext context, EstadoApp estado) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) => SizedBox(
    height: MediaQuery.sizeOf(context).height * 0.6,
    child: ListenableBuilder(
      listenable: estado,
      builder: (context, _) => FichaRapida(estado: estado),
    ),
  ),
);

/// Encima del árbol: cómo se ordenan grupos y unidades.
class _BarraArbol extends StatelessWidget {
  const _BarraArbol({required this.estado});
  final EstadoApp estado;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final actual = estado.ajustes.ordenArbol;
    return SizedBox(
      height: 30,
      child: Row(
        children: [
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              estado.sesiones.length > 1 ? tr('Catálogos abiertos') : tr('Catálogo'),
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
          ),
          IconButton(
            tooltip: esTactil(context)
                ? (estado.ajustes.arrastrar
                      ? tr(
                          'Desbloqueado: arrastra por el asa ⠿ al borde de otra fila para cambiar el orden, o '
                          'encima de un grupo o catálogo para mover o copiar. Toca para fijar.',
                        )
                      : tr('Fijado: toca para poder arrastrar (ordenar, o mover o copiar a otro grupo o catálogo).'))
                : estado.ajustes.arrastrar
                ? tr(
                    'Desbloqueado: arrastra por el asa ⠿ para cambiar el orden; con Mayús, para mover o copiar '
                    'a otro sitio. Pulsa para fijar.',
                  )
                : tr(
                    'Fijado: pulsa para poder arrastrar (ordenar catálogos, grupos y unidades; con Mayús, mover o '
                    'copiar a otro grupo o catálogo).',
                  ),
            visualDensity: VisualDensity.compact,
            iconSize: 18,
            isSelected: estado.ajustes.arrastrar,
            icon: const Icono(Icons.lock_outline),
            selectedIcon: Icono(Icons.lock_open, color: cs.tertiary),
            onPressed: () => estado.cambiarArrastrar(!estado.ajustes.arrastrar),
          ),
          PopupMenuButton<OrdenArbol>(
            tooltip: tr('Ordenar grupos y unidades'),
            initialValue: actual,
            onSelected: estado.cambiarOrdenArbol,
            itemBuilder: (_) => [
              for (final o in OrdenArbol.values)
                CheckedPopupMenuItem(value: o, checked: o == actual, child: Text(o.texto)),
              const PopupMenuDivider(height: 7),
              PopupMenuItem(
                enabled: false,
                child: Text(
                  tr(
                    'Para ordenar a mano, abre el candado y arrastra grupos\ny unidades al borde de otra fila: el orden pasa a «Manual».',
                  ),
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icono(Icons.sort, size: 18, color: cs.primary),
                  const SizedBox(width: 4),
                  Text(tr('Ordenar'), style: TextStyle(fontSize: 12, color: cs.primary)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Cabecera extends StatelessWidget {
  const _Cabecera({required this.estado});
  final EstadoApp estado;
  @override
  Widget build(BuildContext context) {
    final ubic = estado.ubicacion;
    // Con la lista muy estrecha (separador ↔ llevado a la derecha), se quitan la etiqueta de la clase y los
    // textos de los botones, que se quedan con su icono: nada se sale por el borde.
    return LayoutBuilder(
      builder: (context, caja) {
        final estrecho = caja.maxWidth < 520;
        // Sin nada elegido en el árbol (tras varios Esc), la cabecera queda en blanco: sin flecha ni nombre.
        final nada = estado.sinSeleccion;
        return Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
          child: Row(
            children: [
              IconButton(
                tooltip: tr('Subir un nivel (Retroceso)'),
                icon: const Icono(Icons.arrow_upward),
                onPressed: nada || (ubic?.carpeta == null && ubic == null && estado.seleccion is NodoRaiz)
                    ? null
                    : () => subirNivel(estado),
              ),
              const SizedBox(width: 4),
              // Qué es lo que se está viendo: catálogo, grupo, unidad o carpeta.
              if (!estrecho && !nada)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    clase(estado.seleccion, estado.sesion),
                    style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSecondaryContainer),
                  ),
                ),
              const SizedBox(width: 10),
              // Si no cabe, termina en «…» y el nombre entero sale al pasar el ratón.
              Expanded(
                child: Tooltip(
                  message: nada ? '' : estado.tituloSeleccion(),
                  child: Text(
                    nada ? '' : estado.tituloSeleccion(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ),
              if (estado.marcados.isNotEmpty) ...[
                if (!estrecho)
                  Text(
                    cuenta(estado.marcados.length, 'marcado', 'marcados'),
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                const SizedBox(width: 4),
                if (estrecho)
                  IconButton(
                    tooltip: tr('Crear informe de lo marcado ({length})', {'length': estado.marcados.length}),
                    icon: const Icono(Icons.summarize_outlined, size: 18),
                    onPressed: estado.tarea == null ? () => estado.pedirInformeSeleccion() : null,
                  )
                else
                  TextButton.icon(
                    icon: const Icono(Icons.summarize_outlined, size: 18),
                    label: Text(tr('Crear informe')),
                    onPressed: estado.tarea == null ? () => estado.pedirInformeSeleccion() : null,
                  ),
                IconButton(
                  tooltip: tr('Desmarcar todo'),
                  icon: const Icono(Icons.deselect),
                  onPressed: estado.quitarMarcas,
                ),
              ],
              const SizedBox(width: 4),
              Tooltip(
                message: tr(
                  'Muestra casillas para marcar varios elementos con el ratón '
                  '(también Ctrl+clic y, en la lista, Mayús+clic). Para que la casilla salga solo al '
                  'pasar el ratón por la lista: menú del tema, «Casillas al pasar el ratón por la lista».',
                ),
                child: estrecho
                    ? IconButton(
                        icon: const Icono(Icons.checklist),
                        isSelected: estado.modoSeleccion,
                        style: IconButton.styleFrom(
                          backgroundColor: estado.modoSeleccion
                              ? Theme.of(context).colorScheme.secondaryContainer
                              : null,
                        ),
                        onPressed: estado.alternarModoSeleccion,
                      )
                    : FilterChip(
                        avatar: const Icono(Icons.checklist, size: 18),
                        label: Text(tr('Seleccionar')),
                        selected: estado.modoSeleccion,
                        showCheckmark: false,
                        onSelected: (_) => estado.alternarModoSeleccion(),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

void subirNivel(EstadoApp estado) {
  final s = estado.seleccion;
  switch (s) {
    case NodoCarpeta(:final carpeta):
      if (carpeta.padre == null) {
        estado.seleccionar(NodoUnidad(carpeta.unidad), marcar: carpeta);
      } else {
        final padre = estado.catalogo!.entrada(carpeta.padre!);
        estado.seleccionar(NodoCarpeta(padre), marcar: carpeta);
      }
    case NodoUnidad(:final id):
      final ruta = estado.rutaUnidad(id).split('/');
      final g = ruta.length >= 3 ? ruta[ruta.length - 2] : 'r';
      estado.seleccionar(
        g.startsWith('g')
            ? NodoGrupo(int.parse(g.substring(1)))
            : g == 's'
            ? const NodoSinGrupo()
            : const NodoRaiz(),
      );
    case NodoGrupo(:final id):
      final padre = estado.grupo(id)?.padre;
      estado.seleccionar(padre == null ? const NodoRaiz() : NodoGrupo(padre));
    case NodoSinGrupo():
      estado.seleccionar(const NodoRaiz());
    case NodoRaiz():
      break;
  }
}

// --- árbol --------------------------------------------------------------------

class _FilaArbol {
  _FilaArbol(
    this.sesion,
    this.ruta,
    this.nodo,
    this.nivel,
    this.texto,
    this.icono,
    this.tieneHijos, {
    this.datos = const {},
    this.soporte = 0,
    this.enGrupo,
  });

  /// Grupo en el que se ve la fila (padre de un grupo o grupo de una unidad); null = primer nivel.
  final int? enGrupo;

  /// Catálogo abierto al que pertenece la fila.
  final SesionCatalogo sesion;
  final String ruta;

  /// Identifica la fila entre todos los catálogos abiertos (la [ruta] se repite en cada uno).
  String get id => '${identityHashCode(sesion)}|$ruta';
  final Nodo nodo;
  final int nivel;
  final String texto;
  final IconData icono;
  final bool tieneHijos;

  /// Lo que se ve en las columnas del árbol (Tamaño, Unidades, Fecha, Tipo de soporte, Estado), por su id.
  final Map<String, String> datos;

  /// Tipo de soporte de una unidad (para el color de su icono).
  final int soporte;
}

class ArbolCatalogo extends StatefulWidget {
  const ArbolCatalogo({super.key, required this.estado});
  final EstadoApp estado;
  @override
  State<ArbolCatalogo> createState() => _ArbolCatalogoState();
}

class _ArbolCatalogoState extends State<ArbolCatalogo> {
  /// Fila cuyo nombre se está cambiando en línea (su ruta en el árbol).
  String? _editando;

  void _editar(_FilaArbol f) {
    if (nombreDeNodo(e, f.nodo) == null) return;
    // La sesión rápida no se cambia de nombre (no tiene archivo).
    if (f.nodo is NodoRaiz && f.sesion.rapida) return;
    setState(() => _editando = f.id);
  }

  void _finEdicion(Nodo n, String? nombre) {
    if (!mounted) return;
    setState(() => _editando = null);
    _foco.requestFocus();
    if (nombre != null) aplicarNombreNodo(context, e, n, nombre);
  }

  /// Alto de cada fila: más alto con el dedo (Android), para acertar sin esfuerzo.
  double get _alto => _tactil ? 40.0 : 28.0;
  bool _tactil = false;
  final _scroll = ScrollController();
  final _scrollLados = ScrollController();
  final _foco = FocusNode(debugLabel: 'árbol');
  String? _rutaSeleccionada;

  /// Última fila elegida que se ha visto (para desplazar el árbol cuando la elección viene de fuera).
  String? _ultimaVista;

  EstadoApp get e => widget.estado;

  @override
  void initState() {
    super.initState();
    // Como en Windows: lo elegido se ve en gris cuando se trabaja en otro sitio.
    _foco.addListener(_alCambiarFoco);
  }

  void _alCambiarFoco() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _desplegar?.cancel();
    _sobreAviso.dispose();
    _scroll.dispose();
    _scrollLados.dispose();
    _foco.dispose();
    super.dispose();
  }

  /// Las filas de todos los catálogos abiertos, uno debajo de otro.
  List<_FilaArbol> _filas() => [for (final s in e.sesiones) ..._filasDe(s)];

  /// Unidades y tamaño de un grupo, de «Sin grupo» o de todo el catálogo.
  static Map<String, String> _resumen(List<Unidad> us) {
    final total = us.fold<int>(0, (s, u) => s + u.usado);
    return {
      'unidades': us.isEmpty ? '' : cuenta(us.length, 'unid.', 'unid.'),
      'tamano': total > 0 ? tamanoLegible(total) : '',
    };
  }

  List<_FilaArbol> _filasDe(SesionCatalogo e) {
    final filas = <_FilaArbol>[];
    final abiertos = e.desplegados;

    void carpetas(String ruta, int unidad, int? carpeta, int nivel) {
      for (final c in e.subcarpetas(unidad, carpeta)) {
        final r = '$ruta/c${c.id}';
        filas.add(
          _FilaArbol(
            e,
            r,
            NodoCarpeta(c),
            nivel,
            c.nombre,
            Icons.folder_outlined,
            e.subcarpetas(unidad, c.id).isNotEmpty,
          ),
        );
        if (abiertos.contains(r)) carpetas(r, unidad, c.id, nivel + 1);
      }
    }

    void unidad(String ruta, Unidad u, int nivel, int? enGrupo) {
      final r = '$ruta/u${u.id}';
      filas.add(
        _FilaArbol(
          e,
          r,
          NodoUnidad(u.id),
          nivel,
          u.nombre,
          u.icono,
          u.carpetas > 0,
          datos: {
            'tamano': u.usado > 0 ? tamanoLegible(u.usado) : '',
            'fecha': fechaUnidad(u).isEmpty ? '' : fechaIsoLegible(fechaUnidad(u)).split(' ').first,
            'tipo': u.clase,
          },
          soporte: u.soporteMostrado,
          enGrupo: enGrupo,
        ),
      );
      if (abiertos.contains(r)) carpetas(r, u.id, null, nivel + 1);
    }

    void grupo(String ruta, Grupo g, int nivel) {
      final r = '$ruta/g${g.id}';
      final hijos = e.gruposHijos(g.id);
      final us = e.unidadesDeGrupo(g.id);
      filas.add(
        _FilaArbol(
          e,
          r,
          NodoGrupo(g.id),
          nivel,
          g.nombre,
          Icons.folder_special_outlined,
          hijos.isNotEmpty || us.isNotEmpty,
          datos: {
            ..._resumen(e.unidadesDeGrupo(g.id, conSubgrupos: true)),
            'fecha': fechaGrupo(g).isEmpty ? '' : fechaIsoLegible(fechaGrupo(g)).split(' ').first,
          },
          enGrupo: g.padre,
        ),
      );
      if (!abiertos.contains(r)) return;
      for (final h in hijos) {
        grupo(r, h, nivel + 1);
      }
      for (final u in us) {
        unidad(r, u, nivel + 1, g.id);
      }
    }

    filas.add(
      _FilaArbol(
        e,
        'r',
        const NodoRaiz(),
        0,
        e.catalogo?.nombre ?? tr('Catálogo'),
        e.rapida ? iconoRapida : Icons.library_books_outlined,
        true,
        // Tamaño de todo el catálogo y, con varios abiertos, cuál tiene cambios sin guardar.
        datos: {
          ..._resumen(e.unidades),
          'estado': [
            if (e.esConsulta) tr('consulta'),
            if (e.catalogo?.cambiosSinGuardar ?? false) tr('sin guardar'),
          ].join(' · '),
        },
      ),
    );
    if (abiertos.contains('r')) {
      for (final g in e.gruposHijos(null)) {
        grupo('r', g, 1);
      }
      final sueltas = e.unidadesSinGrupo();
      if (sueltas.isNotEmpty) {
        filas.add(
          _FilaArbol(
            e,
            'r/s',
            const NodoSinGrupo(),
            1,
            tr('Sin grupo'),
            Icons.inventory_2_outlined,
            true,
            datos: _resumen(sueltas),
          ),
        );
        if (abiertos.contains('r/s')) {
          for (final u in sueltas) {
            unidad('r/s', u, 2, null);
          }
        }
      }
    }
    return filas;
  }

  int _indiceSeleccion(List<_FilaArbol> filas) {
    if (e.sinSeleccion) return -1;
    final clave = e.seleccion.clave;
    final activa = e.sesion;
    final porRuta = filas.indexWhere(
      (f) => identical(f.sesion, activa) && f.id == _rutaSeleccionada && f.nodo.clave == clave,
    );
    if (porRuta >= 0) return porRuta;
    // La selección vino de fuera (lista o búsqueda): la fila desplegada más profunda con esa clave.
    var mejor = -1;
    for (var i = 0; i < filas.length; i++) {
      if (identical(filas[i].sesion, activa) &&
          filas[i].nodo.clave == clave &&
          (mejor < 0 || filas[i].ruta.length > filas[mejor].ruta.length)) {
        mejor = i;
      }
    }
    return mejor;
  }

  /// Fila elegida que no se ve resaltada (tras un clic en el hueco del árbol); null = se ve.
  String? _filaSinResaltar;

  void _elegir(_FilaArbol f) {
    _rutaSeleccionada = f.id;
    if (_filaSinResaltar != null) setState(() => _filaSinResaltar = null);
    // Una fila de otro catálogo abierto lo hace el activo.
    e.activar(f.sesion);
    e.seleccionar(f.nodo);
  }

  /// Menú con la tecla de menú contextual: junto a la fila elegida.
  void _menuTeclado(int i, _FilaArbol f) {
    final caja = context.findRenderObject() as RenderBox?;
    if (caja == null) return;
    final y = i * _alto - (_scroll.hasClients ? _scroll.offset : 0) + _alto;
    menuNodo(context, e, f.nodo, caja.localToGlobal(Offset(40.0 + f.nivel * 16, y.clamp(0, caja.size.height))));
  }

  void _verFila(int i) {
    if (!_scroll.hasClients) return;
    final arriba = i * _alto;
    final pos = _scroll.position;
    if (arriba < pos.pixels) {
      _scroll.jumpTo(arriba);
    } else if (arriba + _alto > pos.pixels + pos.viewportDimension) {
      _scroll.jumpTo((arriba + _alto - pos.viewportDimension).clamp(0, pos.maxScrollExtent));
    }
  }

  KeyEventResult _tecla(FocusNode _, KeyEvent ev, List<_FilaArbol> filas) {
    if (ev is! KeyDownEvent && ev is! KeyRepeatEvent) return KeyEventResult.ignored;
    if (filas.isEmpty || _editando != null) return KeyEventResult.ignored;
    var i = _indiceSeleccion(filas);
    final k = ev.logicalKey;
    void ir(int j) {
      j = j.clamp(0, filas.length - 1);
      _elegir(filas[j]);
      WidgetsBinding.instance.addPostFrameCallback((_) => _verFila(j));
    }

    if (k == LogicalKeyboardKey.arrowDown) {
      ir(i + 1);
    } else if (k == LogicalKeyboardKey.arrowUp) {
      ir(i < 0 ? 0 : i - 1);
    } else if (k == LogicalKeyboardKey.home) {
      ir(0);
    } else if (k == LogicalKeyboardKey.end) {
      ir(filas.length - 1);
    } else if (k == LogicalKeyboardKey.pageDown) {
      ir(i + 15);
    } else if (k == LogicalKeyboardKey.pageUp) {
      ir(i - 15);
    } else if (k == LogicalKeyboardKey.arrowRight && i >= 0) {
      final f = filas[i];
      if (f.tieneHijos && !f.sesion.desplegados.contains(f.ruta)) {
        e.alternar(f.ruta, f.sesion);
      } else {
        ir(i + 1);
      }
    } else if (k == LogicalKeyboardKey.enter && HardwareKeyboard.instance.isAltPressed && i >= 0) {
      mostrarPropiedadesNodo(context, e, filas[i].nodo);
    } else if (k == LogicalKeyboardKey.delete && i >= 0) {
      eliminarNodo(context, e, filas[i].nodo);
    } else if (k == LogicalKeyboardKey.f2 && i >= 0) {
      _editar(filas[i]);
    } else if (k == LogicalKeyboardKey.contextMenu && i >= 0) {
      _menuTeclado(i, filas[i]);
    } else if (k == LogicalKeyboardKey.arrowLeft && i >= 0) {
      final f = filas[i];
      if (f.sesion.desplegados.contains(f.ruta) && f.ruta != 'r') {
        e.alternar(f.ruta, f.sesion);
      } else {
        final padre = f.ruta.contains('/') ? f.ruta.substring(0, f.ruta.lastIndexOf('/')) : null;
        final j = filas.indexWhere((x) => identical(x.sesion, f.sesion) && x.ruta == padre);
        if (j >= 0) ir(j);
      }
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  /// Nombre de una fila y, junto al de un catálogo y en pequeño, «consulta» o «sin guardar».
  Widget _nombreFila(_FilaArbol f, ColorScheme cs) {
    final nombre = Text(
      f.texto,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: f.nodo is NodoRaiz
          ? TextStyle(fontWeight: FontWeight.bold, fontStyle: f.sesion.rapida ? FontStyle.italic : null)
          : null,
    );
    final estado = f.datos['estado'] ?? '';
    if (estado.isEmpty) return nombre;
    final estiloEstado = TextStyle(fontSize: 11, color: cs.onSurfaceVariant);
    // El nombre tiene preferencia: «sin guardar» ocupa lo suyo y, si no cabe junto al nombre, no se ve
    // (con dos Flexible, cada uno se quedaba con la mitad y el nombre se cortaba aunque hubiera sitio).
    return LayoutBuilder(
      builder: (context, caja) {
        final anchoEstado =
            8 +
            (TextPainter(
              text: TextSpan(text: estado, style: DefaultTextStyle.of(context).style.merge(estiloEstado)),
              textDirection: TextDirection.ltr,
              textScaler: MediaQuery.textScalerOf(context),
              maxLines: 1,
            )..layout()).width;
        return Row(
          children: [
            Flexible(child: nombre),
            if (caja.maxWidth >= anchoEstado + 40)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(estado, maxLines: 1, softWrap: false, style: estiloEstado),
              ),
          ],
        );
      },
    );
  }

  /// Lo que ocupa una fila además del nombre: sangría, asa, flecha, casilla, icono y el margen derecho.
  double _sangria(_FilaArbol f) =>
      4.0 +
      f.nivel * 16 +
      (e.ajustes.arrastrar && f.nodo is! NodoSinGrupo ? (esTactil(context) ? 28 : 16) : 0) +
      (esTactil(context) ? 36 : 24) +
      (e.modoSeleccion ? 26 : 0) +
      18 +
      6 +
      6;

  /// Ancho justo de una columna del árbol para lo más largo que hay en ella (doble clic en su borde).
  double _anchoJustoArbol(BuildContext context, String id, List<_FilaArbol> filas) {
    // El mismo estilo que el de las filas (van dentro de un Material, que pone el bodyMedium del tema).
    final estilo = Theme.of(context).textTheme.bodyMedium ?? DefaultTextStyle.of(context).style;
    final escala = MediaQuery.textScalerOf(context);
    double medir(String t, TextStyle st) => (TextPainter(
      text: TextSpan(text: t, style: st),
      textDirection: TextDirection.ltr,
      textScaler: escala,
      maxLines: 1,
    )..layout()).width;
    // Lo más largo entre el título (con su margen y la flecha del orden) y lo escrito en las filas.
    final col = columnaArbol(id);
    var w =
        medir(
          id == 'nombre' ? tr('Nombre') : col?.titulo ?? '',
          estilo.copyWith(fontSize: 12, fontWeight: FontWeight.w600),
        ) +
        32;
    for (final f in filas) {
      final m = id == 'nombre'
          ? _sangria(f) +
                medir(
                  f.texto,
                  f.nodo is NodoRaiz
                      ? estilo.copyWith(
                          fontWeight: FontWeight.bold,
                          fontStyle: f.sesion.rapida ? FontStyle.italic : null,
                        )
                      : estilo,
                ) +
                ((f.datos['estado'] ?? '').isEmpty
                    ? 0
                    : 8 + medir(f.datos['estado']!, estilo.copyWith(fontSize: 11)) + 2)
          : (f.datos[id] ?? '').isEmpty
          ? 0.0
          : medir(f.datos[id]!, estilo.copyWith(fontSize: 11)) + 12;
      if (m > w) w = m;
    }
    // Un poco de holgura: con la letra de Windows, medir y dibujar pueden diferir en una fracción de píxel y
    // el nombre salía con «…» (n265: el doble clic dejaba cortado el nombre del catálogo).
    return (w + 8).clamp(40.0, 1200.0);
  }

  /// Anchos justos ya medidos de las columnas sin ancho elegido, con la huella de lo que había escrito.
  final _anchosMedidos = <String, (int, double)>{};

  /// [_anchoJustoArbol] sin volver a medir fila a fila si lo escrito en la columna no ha cambiado (se pedía
  /// en cada redibujo, y con miles de unidades se notaba).
  double _anchoAuto(BuildContext context, String id, List<_FilaArbol> filas) {
    final huella = Object.hash(
      Object.hashAll([for (final f in filas) f.datos[id]]),
      DefaultTextStyle.of(context).style,
      MediaQuery.textScalerOf(context),
    );
    final ya = _anchosMedidos[id];
    if (ya != null && ya.$1 == huella) return ya.$2;
    final w = _anchoJustoArbol(context, id, filas);
    _anchosMedidos[id] = (huella, w);
    return w;
  }

  void _anchoColumna(String id, double? w) {
    setState(() {
      if (w == null) {
        e.ajustes.anchosColumnas.remove('a.$id');
      } else {
        e.ajustes.anchosColumnas['a.$id'] = w.clamp(id == 'nombre' ? 60.0 : 30.0, 1200.0);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    _tactil = esTactil(context);
    return LayoutBuilder(builder: (context, caja) => _arbol(context, caja.maxWidth));
  }

  Widget _arbol(BuildContext context, double anchoPanel) {
    final cs = Theme.of(context).colorScheme;
    final filas = _filas();
    final sel = _indiceSeleccion(filas);
    // Si lo elegido cambia desde fuera (Buscar, Duplicados…), el árbol se desplaza para que se vea.
    final claveSel = sel < 0 ? null : '${identityHashCode(filas[sel].sesion)}|${filas[sel].id}';
    if (claveSel != _ultimaVista) {
      final deFuera = claveSel != null && filas[sel].id != _rutaSeleccionada;
      _ultimaVista = claveSel;
      if (deFuera) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _verFila(sel) : null);
    }
    // Columnas: «Nombre» y las que se elijan con el botón derecho en los títulos, con el ancho que se elija
    // arrastrando su borde (doble clic: el justo). Sin ancho elegido, cada columna de datos mide lo justo
    // para lo que lleva (hasta 170) y «Nombre» ocupa lo que queda del panel.
    final a = e.ajustes;
    // En el orden elegido arrastrando sus títulos (pedido por el usuario el 28/12/2026).
    final cols = [for (final id in a.columnasArbol.toSet()) ?columnaArbol(id)];
    final anchos = {
      for (final c in cols) c.id: a.anchosColumnas['a.${c.id}'] ?? math.min(170.0, _anchoAuto(context, c.id, filas)),
    };
    final datos = anchos.values.fold<double>(0, (s, w) => s + w);
    final anchoNombre = a.anchosColumnas['a.nombre'] ?? math.max(150.0, anchoPanel - datos - 8);
    final aLosLados = anchoNombre + datos + 8 > anchoPanel + 0.5;
    // Con barra a los lados, la vertical va encima de todo a la derecha: se deja sitio para que no tape la
    // raya de la última columna (su doble clic no llegaba).
    final margen = aLosLados ? 22.0 : 8.0;
    final anchoTotal = anchoNombre + datos + margen;
    final encabezado = _EncabezadoArbol(
      anchoNombre: anchoNombre,
      columnas: cols,
      anchos: anchos,
      elegidas: a.columnasArbol,
      orden: a.ordenArbol,
      inverso: a.ordenArbolInverso,
      // Clic en el título por el que ya está ordenado: al revés (como en el Explorador).
      alOrdenar: (o) => e.cambiarOrdenArbol(o, inverso: o == a.ordenArbol && !a.ordenArbolInverso),
      alRedimensionar: _anchoColumna,
      alSoltar: a.guardar,
      alAjustar: (id) {
        _anchoColumna(id, _anchoJustoArbol(context, id, filas));
        a.guardar();
      },
      alAjustarTodas: () {
        for (final id in ['nombre', for (final c in cols) c.id]) {
          _anchoColumna(id, _anchoJustoArbol(context, id, filas));
        }
        a.guardar();
      },
      alRestaurar: () {
        a.anchosColumnas.removeWhere((k, _) => k.startsWith('a.'));
        a.guardar();
        setState(() {});
      },
      alElegir: (id, ver) {
        setState(() => ver ? a.columnasArbol.add(id) : a.columnasArbol.remove(id));
        a.guardar();
      },
      alNuevoOrden: (ids) {
        setState(() => a.columnasArbol = ids);
        a.guardar();
      },
      alRestablecer: () {
        setState(() => a.columnasArbol = [...columnasArbolPorDefecto]);
        a.guardar();
      },
    );
    final cuerpo = Focus(
      focusNode: _foco,
      onKeyEvent: (n, ev) => _tecla(n, ev, filas),
      child: Semantics(
        label: tr('Árbol del catálogo'),
        // Botón derecho en el hueco (las filas tienen su propio menú): nuevo, abrir, importar, guardar todos.
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          // Al soltar (no al pulsar): si el botón derecho fue sobre una fila, solo sale el menú de la fila.
          onSecondaryTapUp: (d) => menuHuecoArbol(context, e, d.globalPosition),
          // Clic en el hueco (debajo de las filas): deja de verse resaltada la fila elegida, como en Windows.
          // Lo que se ve a la derecha no cambia.
          onTap: () {
            if (sel >= 0) setState(() => _filaSinResaltar = filas[sel].id);
          },
          child: ListView.builder(
            controller: _scroll,
            itemExtent: _alto,
            // Con desplazamiento a los lados, la barra vertical se pone fuera (siempre a la vista).
            primary: false,
            itemCount: filas.length,
            itemBuilder: (context, i) {
              final f = filas[i];
              final abierto = f.sesion.desplegados.contains(f.ruta);
              final marcada = f.sesion.marcados.contains(f.nodo.clave);
              final elegido = i == sel && f.id != _filaSinResaltar;
              return _conArrastre(
                f,
                _filaArrastrable(
                  f,
                  Semantics(
                    selected: elegido,
                    expanded: f.tieneHijos ? abierto : null,
                    label: '${clase(f.nodo, f.sesion)}: ${f.texto}',
                    child: AyudaRaton(
                      mensajeDe: () => ayudaNodo(f.sesion, f.nodo),
                      child: Material(
                        color: marcada
                            ? cs.tertiaryContainer
                            : elegido
                            ? (_foco.hasFocus ? cs.secondaryContainer : cs.surfaceContainerHighest)
                            : Colors.transparent,
                        shape: marcada ? Border(left: BorderSide(color: cs.tertiary, width: 4)) : null,
                        child: InkWell(
                          onTap: () {
                            // Ctrl+clic marca o desmarca (para informes de varios elementos).
                            if (HardwareKeyboard.instance.isControlPressed) {
                              e.activar(f.sesion);
                              e.alternarMarca(f.nodo.clave);
                              return;
                            }
                            // Un clic sobre lo que ya estaba seleccionado cambia el nombre (como en Windows).
                            final yaElegido = elegido;
                            _foco.requestFocus();
                            _elegir(f);
                            // En el móvil (un panel cada vez), tocar una fila del árbol enseña su contenido.
                            if (formaPantalla(context) == Forma.movil) e.panelMovil.value = PanelMovil.contenido;
                            // Con el dedo no: tocar dos veces es lo normal y cambiaría el nombre sin querer.
                            if (yaElegido && !esTactil(context)) _editar(f);
                          },
                          // Siempre con doble clic, para que el clic no se confunda con el primero de un doble clic.
                          // Con el dedo no hay doble toque (el toque responde al momento; se pliega con la flecha).
                          onDoubleTap: _tactil
                              ? null
                              : () {
                                  if (f.tieneHijos) e.alternar(f.ruta, f.sesion);
                                },
                          onSecondaryTapDown: (d) {
                            _foco.requestFocus();
                            _elegir(f);
                            menuNodo(context, e, f.nodo, d.globalPosition);
                          },
                          onLongPress: _moverConDedo(f)
                              ? null
                              : pulsacionLarga(context, (d) {
                                  _foco.requestFocus();
                                  _elegir(f);
                                  menuNodo(context, e, f.nodo, d.globalPosition);
                                }),
                          child: Row(
                            children: [
                              SizedBox(
                                width: anchoNombre,
                                child: Padding(
                                  padding: EdgeInsets.only(left: 4.0 + f.nivel * 16, right: 6),
                                  child: Row(
                                    children: [
                                      ?_asa(f),
                                      // La flecha responde en todo su hueco, a todo el alto de la fila (antes solo
                                      // el dibujo de 18 px: con el dedo casi no se acertaba, A55 con la APK 15).
                                      SizedBox(
                                        width: esTactil(context) ? 36 : 24,
                                        height: double.infinity,
                                        child: f.tieneHijos
                                            ? InkResponse(
                                                key: ValueKey('flecha ${f.ruta}'),
                                                radius: esTactil(context) ? 20 : 14,
                                                onTap: () => e.alternar(f.ruta, f.sesion),
                                                child: Center(
                                                  child: Icono(
                                                    abierto ? Icons.expand_more : Icons.chevron_right,
                                                    size: esTactil(context) ? 24 : 18,
                                                  ),
                                                ),
                                              )
                                            : null,
                                      ),
                                      if (e.modoSeleccion)
                                        _Casilla(
                                          marcada: marcada,
                                          alCambiar: () {
                                            e.activar(f.sesion);
                                            e.alternarMarca(f.nodo.clave);
                                          },
                                        ),
                                      Icono(
                                        f.icono == Icons.folder_outlined && abierto
                                            ? Icons.folder_open_outlined
                                            : f.icono,
                                        size: 18,
                                        color: f.nodo is NodoCarpeta
                                            ? colorCarpeta
                                            : f.nodo is NodoRaiz && f.sesion.rapida
                                            ? colorRapida
                                            : (colorSoporte(context, f.soporte) ?? cs.primary),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: _editando == f.id
                                            ? NombreEnLinea(
                                                inicial: nombreDeNodo(e, f.nodo) ?? f.texto,
                                                alTerminar: (n) => _finEdicion(f.nodo, n),
                                              )
                                            : _nombreFila(f, cs),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              // Si no cabe en su columna, el dato se recorta («…»).
                              for (final c in cols)
                                SizedBox(
                                  width: anchos[c.id],
                                  child: (f.datos[c.id] ?? '').isEmpty || _editando == f.id
                                      ? null
                                      : Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 6),
                                          child: Text(
                                            f.datos[c.id]!,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            textAlign: c.derecha ? TextAlign.right : TextAlign.left,
                                            style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                                          ),
                                        ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    final arbol = Column(
      children: [
        encabezado,
        Expanded(child: cuerpo),
      ],
    );
    if (!aLosLados) return arbol;
    // Las columnas no caben: barra de desplazamiento a los lados abajo (también con la rueda + Mayús)
    // y la barra vertical, fuera de lo que se desplaza, sigue a la vista a la derecha.
    return Scrollbar(
      controller: _scroll,
      thumbVisibility: true,
      notificationPredicate: (n) => n.depth == 1 && n.metrics.axis == Axis.vertical,
      child: Scrollbar(
        controller: _scrollLados,
        thumbVisibility: true,
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
          child: SingleChildScrollView(
            controller: _scrollLados,
            scrollDirection: Axis.horizontal,
            child: SizedBox(width: anchoTotal, child: arbol),
          ),
        ),
      ),
    );
  }

  /// Fila sobre la que se está arrastrando algo y dónde se soltaría. Al cambiar solo se redibujan las filas
  /// que lo miran, no el árbol entero (con miles de unidades, arrastrar iba a tirones; n257, punto 5).
  final _sobreAviso = ValueNotifier<(String, Zona)?>(null);
  (String, Zona)? get _sobre => _sobreAviso.value;
  set _sobre((String, Zona)? v) => _sobreAviso.value = v;

  /// Altura del ratón dentro de la última fila por la que pasó lo arrastrado.
  double? _ultimaY;

  /// Zona de la fila según la altura del ratón: al ordenar, mitad de arriba o de abajo; al mover (Mayús),
  /// el centro de la fila es «dentro».
  /// Con el dedo no hay Mayús: el borde de otra fila del mismo nivel coloca (como sin Mayús) y el centro de
  /// un grupo mueve o copia ahí (como con Mayús), siempre con la confirmación al soltar (pedido por el
  /// usuario tras la APK 9).
  Zona? _zonaSoltar(Arrastre o, _FilaArbol f, double y, bool mover) {
    if (!_tactil) return zonaPermitida(o, f.sesion, f.nodo, f.enGrupo, _zonaDe(y, mover), mover: mover);
    final z = _zonaDe(y, true);
    if (z != Zona.dentro) {
      final colocar = zonaPermitida(o, f.sesion, f.nodo, f.enGrupo, z, mover: false);
      if (colocar != null) return colocar;
    }
    return zonaPermitida(o, f.sesion, f.nodo, f.enGrupo, z);
  }

  Zona _zonaDe(double y, bool mover) => !mover
      ? (y < _alto / 2 ? Zona.antes : Zona.despues)
      : (y < _alto * 0.3 ? Zona.antes : (y > _alto * 0.7 ? Zona.despues : Zona.dentro));

  /// Al pasar con algo arrastrado por una rama cerrada, se despliega al poco (como en el Explorador).
  Timer? _desplegar;
  String? _desplegarFila;

  void _cancelarDespliegue() {
    _desplegar?.cancel();
    _desplegar = null;
    _desplegarFila = null;
  }

  /// Asa ⠿ para arrastrar (solo con el candado abierto), como en «Unidades conectadas».
  /// Con el dedo y el candado abierto, mantener pulsada la fila entera (el asa o el nombre) la coge para moverla, y el
  /// menú no sale (idea del usuario tras la APK 11: en la P605 el menú se quedaba la pulsación del asa).
  bool _moverConDedo(_FilaArbol f) => _tactil && e.ajustes.arrastrar && f.nodo is! NodoSinGrupo;

  Widget _filaArrastrable(_FilaArbol f, Widget fila) {
    if (!_moverConDedo(f)) return fila;
    return LongPressDraggable<Arrastre>(
      data: Arrastre(f.sesion, f.nodo, f.enGrupo, f.texto),
      delay: const Duration(milliseconds: 300),
      hapticFeedbackOnStart: true,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      onDragStarted: () => _elegir(f),
      onDragEnd: (_) => _cancelarDespliegue(),
      feedback: _figuraArrastre(f),
      child: fila,
    );
  }

  Widget? _asa(_FilaArbol f) {
    if (!e.ajustes.arrastrar || f.nodo is NodoSinGrupo) return null;
    final cs = Theme.of(context).colorScheme;
    // Con el dedo el asa solo indica que se puede mover: la fila entera es la que se coge.
    if (_tactil) {
      return SizedBox(width: 28, child: Icono(Icons.drag_indicator, size: 22, color: cs.outline));
    }
    return Draggable<Arrastre>(
      data: Arrastre(f.sesion, f.nodo, f.enGrupo, f.texto),
      dragAnchorStrategy: pointerDragAnchorStrategy,
      onDragEnd: (_) => _cancelarDespliegue(),
      feedback: _figuraArrastre(f),
      child: MouseRegion(
        cursor: SystemMouseCursors.grab,
        child: Tooltip(
          message: tr(
            'Arrastra «{texto}» al borde de otra fila del mismo nivel para colocarlo ahí.\n'
            'Con Mayús pulsada al soltar, se mueve a otro grupo o se copia a otro catálogo.',
            {'texto': f.texto},
          ),
          child: SizedBox(width: 16, child: Icono(Icons.drag_indicator, size: 16, color: cs.outline)),
        ),
      ),
    );
  }

  Widget _figuraArrastre(_FilaArbol f) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      elevation: 4,
      borderRadius: BorderRadius.circular(6),
      color: cs.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icono(f.icono, size: 18, color: cs.primary),
                const SizedBox(width: 6),
                Text(f.texto),
              ],
            ),
            // Recordatorio mientras se arrastra.
            Text(
              f.nodo is NodoRaiz
                  ? tr('Suéltalo encima o debajo de otro catálogo')
                  : _tactil
                  ? tr('Borde de otra fila: colocarlo · Encima de un grupo: moverlo ahí')
                  : tr('Borde de otra fila: colocarlo · Mayús: mover a otro sitio'),
              style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  Widget _conArrastre(_FilaArbol f, Widget fila) {
    final cs = Theme.of(context).colorScheme;
    final destino = Builder(
      builder: (ctx) => DragTarget<Arrastre>(
        onWillAcceptWithDetails: (_) => true,
        onMove: (d) {
          final box = ctx.findRenderObject() as RenderBox?;
          if (box == null) return;
          final y = box.globalToLocal(d.offset).dy;
          _ultimaY = y;
          final mover = _tactil || HardwareKeyboard.instance.isShiftPressed;
          final ok = _zonaSoltar(d.data, f, y, mover);
          final nuevo = ok == null ? null : (f.id, ok);
          // Solo al mover (Mayús) se despliega la rama cerrada que se pasa por encima.
          if (!mover) {
            if (_desplegarFila == f.id) _cancelarDespliegue();
          } else if (f.tieneHijos && !f.sesion.desplegados.contains(f.ruta) && _desplegarFila != f.id) {
            _cancelarDespliegue();
            _desplegarFila = f.id;
            _desplegar = Timer(const Duration(milliseconds: 700), () {
              if (mounted && _desplegarFila == f.id && !f.sesion.desplegados.contains(f.ruta)) {
                e.alternar(f.ruta, f.sesion);
              }
            });
          }
          if (nuevo != _sobre && (nuevo != null || _sobre?.$1 == f.id)) _sobre = nuevo;
        },
        onLeave: (_) {
          if (_desplegarFila == f.id) _cancelarDespliegue();
          if (_sobre?.$1 == f.id) _sobre = null;
        },
        onAcceptWithDetails: (d) {
          // Mayús se mira al soltar (pudo pulsarse o soltarse sin mover el ratón).
          final mover = _tactil || HardwareKeyboard.instance.isShiftPressed;
          final y = _ultimaY;
          final z = y == null ? null : _zonaSoltar(d.data, f, y, mover);
          _cancelarDespliegue();
          _sobre = null;
          _ultimaY = null;
          if (z != null) soltar(context, e, d.data, f.sesion, f.nodo, f.enGrupo, z);
        },
        builder: (_, _, _) => ValueListenableBuilder(
          valueListenable: _sobreAviso,
          child: fila,
          builder: (_, sobre, fila) {
            final z = sobre?.$1 == f.id ? sobre!.$2 : null;
            if (z == null) return fila!;
            final linea = BorderSide(color: cs.primary, width: 2.5);
            return Container(
              foregroundDecoration: switch (z) {
                Zona.dentro => BoxDecoration(
                  color: cs.primary.withValues(alpha: 0.12),
                  border: Border.all(color: cs.primary, width: 1.5),
                  borderRadius: BorderRadius.circular(4),
                ),
                Zona.antes => BoxDecoration(border: Border(top: linea)),
                Zona.despues => BoxDecoration(border: Border(bottom: linea)),
              },
              child: fila,
            );
          },
        ),
      ),
    );
    return destino;
  }
}

/// Encabezado de las columnas del árbol: «Nombre» y las elegidas. Un clic en el título ordena (si esa columna
/// tiene orden); el borde derecho de cada título se arrastra para cambiar el ancho y con doble clic se ajusta
/// a lo escrito. Con el botón derecho se eligen las columnas que se ven.
class _EncabezadoArbol extends StatelessWidget {
  const _EncabezadoArbol({
    required this.anchoNombre,
    required this.columnas,
    required this.anchos,
    required this.elegidas,
    required this.orden,
    required this.alOrdenar,
    this.inverso = false,
    required this.alRedimensionar,
    required this.alSoltar,
    required this.alAjustar,
    required this.alAjustarTodas,
    required this.alRestaurar,
    required this.alElegir,
    required this.alRestablecer,
    required this.alNuevoOrden,
  });
  final void Function(List<String>) alNuevoOrden;
  final double anchoNombre;
  final List<ColumnaArbol> columnas;
  final Map<String, double> anchos;
  final List<String> elegidas;
  final OrdenArbol orden;
  final void Function(OrdenArbol) alOrdenar;
  final bool inverso;
  final void Function(String, double) alRedimensionar;
  final VoidCallback alSoltar, alAjustarTodas, alRestaurar, alRestablecer;
  final void Function(String) alAjustar;
  final void Function(String, bool) alElegir;

  Future<void> _menu(BuildContext context, Offset pos) async {
    final cs = Theme.of(context).colorScheme;
    final r = await menuUnico<int>(
      context: context,
      position: RelativeRect.fromLTRB(pos.dx, pos.dy, pos.dx, pos.dy),
      items: [
        PopupMenuItem(
          enabled: false,
          height: 28,
          child: Text(
            tr('Columnas del árbol'),
            style: TextStyle(fontWeight: FontWeight.w600, color: cs.primary),
          ),
        ),
        CasillaMenu(height: 34, marcada: true, enabled: false, alCambiar: (_) => false, child: Text(tr('Nombre'))),
        for (final c in columnasArbolDisponibles)
          CasillaMenu(
            height: 34,
            marcada: elegidas.contains(c.id),
            alCambiar: (v) {
              alElegir(c.id, v);
              return true;
            },
            child: Text(c.titulo),
          ),
        const PopupMenuDivider(height: 7),
        PopupMenuItem(value: 1, child: Text(tr('Ajustar las columnas a lo escrito'))),
        PopupMenuItem(value: 2, child: Text(tr('Anchos iniciales'))),
        PopupMenuItem(value: 3, child: Text(tr('Restablecer columnas'))),
        if (columnas.length > 1) PopupMenuItem(value: 4, child: Text(tr('Cambiar el orden de las columnas…'))),
      ],
    );
    if (r == 1) alAjustarTodas();
    if (r == 2) alRestaurar();
    if (r == 3) alRestablecer();
    if (r == 4 && context.mounted) {
      final ids = await ordenarColumnas(
        context,
        columnas: [for (final c in columnas) (c.id, c.titulo)],
        inicial: [
          for (final c in columnasArbolDisponibles)
            if (elegidas.contains(c.id)) c.id,
        ],
      );
      if (ids != null) alNuevoOrden(ids);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    // Arrastrar el título de una columna (no «Nombre», que va siempre primera) la cambia de sitio.
    Widget moverSiSePuede(String id, String titulo, double ancho, Widget w) => id == 'nombre'
        ? w
        : MoverColumna(
            grupo: 'arbol',
            id: id,
            titulo: titulo,
            ancho: ancho,
            alMover: (m, j, antes) => alNuevoOrden(moverEnLista([for (final c in columnas) c.id], m, j, antes: antes)),
            alMenu: (pos) => _menu(context, pos),
            child: w,
          );
    Widget columna(
      String id,
      String titulo,
      double ancho,
      OrdenArbol? ordenDe,
      bool derecha, {
      (String, double)? anterior,
    }) => SizedBox(
      width: ancho,
      child: Stack(
        children: [
          Positioned.fill(
            child: moverSiSePuede(
              id,
              titulo,
              ancho,
              Tooltip(
                // En táctil sin globo: mantener pulsado es para el menú de columnas.
                triggerMode: esTactil(context) ? TooltipTriggerMode.manual : null,
                message: ordenDe == null
                    ? tr('{titulo}: arrastra el borde para cambiar el ancho; doble clic en el borde lo ajusta', {
                        'titulo': titulo,
                      })
                    : tr(
                        'Clic: ordenar {x}'
                        '; otro clic: al revés',
                        {
                          'x': ordenDe == OrdenArbol.tipo
                              ? tr('por tipo de soporte')
                              : tr('por {x}', {'x': titulo.toLowerCase()}),
                        },
                      ),
                child: InkWell(
                  onTap: ordenDe == null ? null : () => alOrdenar(ordenDe),
                  // Con el dedo, mantener pulsado abre el menú de columnas (el globo de ayuda se lo quedaba: P605, APK 10).
                  onLongPress: pulsacionLarga(context, (d) => _menu(context, d.globalPosition)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Row(
                      mainAxisAlignment: derecha ? MainAxisAlignment.end : MainAxisAlignment.start,
                      children: [
                        Flexible(
                          child: Text(
                            titulo,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            // La columna por la que está ordenado el árbol, en color y con la flecha.
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: ordenDe != null && orden == ordenDe ? cs.primary : null,
                            ),
                          ),
                        ),
                        if (ordenDe != null && orden == ordenDe)
                          Icono(inverso ? Icons.arrow_drop_up : Icons.arrow_drop_down, size: 18, color: cs.primary),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Borde derecho: arrastrar para cambiar el ancho; doble clic, el ancho justo.
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: BordeColumna.zonaDerecha,
            child: BordeColumna(
              ancho: ancho,
              alCambiar: (w) => alRedimensionar(id, w),
              alSoltar: alSoltar,
              alAjustar: () => alAjustar(id),
            ),
          ),
          // El principio de esta columna también sirve para la raya de la anterior.
          if (anterior != null)
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: BordeColumna.zonaIzquierda,
              child: BordeColumna(
                conRaya: false,
                ancho: anterior.$2,
                alCambiar: (w) => alRedimensionar(anterior.$1, w),
                alSoltar: alSoltar,
                alAjustar: () => alAjustar(anterior.$1),
              ),
            ),
        ],
      ),
    );
    return Material(
      color: cs.surfaceContainer,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onSecondaryTapUp: (d) => _menu(context, d.globalPosition),
        // Con el dedo, mantener pulsado en los títulos del árbol abre el mismo menú de columnas.
        onLongPressStart: esTactil(context) ? (d) => _menu(context, d.globalPosition) : null,
        child: SizedBox(
          height: 26,
          child: Row(
            children: [
              columna('nombre', tr('Nombre'), anchoNombre, OrdenArbol.nombre, false),
              for (final (i, c) in columnas.indexed)
                columna(
                  c.id,
                  c.titulo,
                  anchos[c.id]!,
                  c.orden,
                  c.derecha,
                  anterior: i == 0 ? ('nombre', anchoNombre) : (columnas[i - 1].id, anchos[columnas[i - 1].id]!),
                ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}

// --- lista de contenido ---------------------------------------------------------

class ListaContenido extends StatefulWidget {
  const ListaContenido({super.key, required this.estado});
  final EstadoApp estado;
  @override
  State<ListaContenido> createState() => _ListaContenidoState();
}

class _ListaContenidoState extends State<ListaContenido> {
  /// Archivo o carpeta cuyo nombre se está cambiando en línea.
  int? _editando;

  /// Grupo o unidad elegido en la lista (un clic elige; doble clic entra). Su clave de nodo.
  String? _unidadMarcada;

  /// Fila desde la que cuenta Mayús+clic.
  int? _ancla;

  /// Ctrl+clic alterna la marca; Mayús+clic marca desde la última fila pulsada.
  /// Devuelve true si el clic era para marcar.
  /// Con las casillas al pasar el ratón, un clic normal suma o quita la fila (como su casilla) y
  /// [alElegir] la deja además como fila elegida.
  bool _clicDeMarca(int i, List<String> claves, {String? elegida, VoidCallback? alElegir}) {
    final teclado = HardwareKeyboard.instance;
    if (teclado.isShiftPressed && _ancla != null && _ancla! < claves.length) {
      final a = _ancla! < i ? _ancla! : i, b = _ancla! < i ? i : _ancla!;
      // Mayús: de la fila de partida a esta (con Ctrl además, se suma a lo que ya había).
      final rango = claves.sublist(a, b + 1);
      if (teclado.isControlPressed || e.modoSeleccion || _casillaRaton) {
        e.ponerMarcas(rango, true);
      } else {
        e.fijarMarcas(rango.toSet());
      }
      return true;
    }
    _ancla = i;
    if (teclado.isControlPressed) {
      // Como en Windows: la fila que ya estaba elegida con un clic normal cuenta como seleccionada.
      if (e.marcados.isEmpty && elegida != null && elegida != claves[i]) e.ponerMarcas([elegida], true);
      e.alternarMarca(claves[i]);
      return true;
    }
    if (_clicSuma) {
      // Pedido por el usuario (12/12/2026): con las casillas (al pasar el ratón o con «Seleccionar»), el clic
      // en el nombre también suma o quita esa fila.
      _marcarConCasilla(claves[i]);
      alElegir?.call();
      return true;
    }
    // Un clic normal deja solo esa fila elegida, como en Windows: se quitan las demás marcas
    // (en el modo «Seleccionar», las casillas se cambian con su propia casilla).
    if (!e.modoSeleccion && e.marcados.isNotEmpty) e.quitarMarcas();
    return false;
  }

  /// Botón derecho: sobre una fila marcada se mantiene la selección (el menú actúa sobre todo lo
  /// marcado); sobre otra, se quitan las marcas y queda solo esa, como en Windows.
  void _derechoSobre(String clave) {
    // Con las casillas a la vista o al pasar el ratón, lo marcado se mantiene (como con el clic).
    if (!e.modoSeleccion && !_casillaRaton && e.marcados.isNotEmpty && !e.marcados.contains(clave)) e.quitarMarcas();
  }

  /// Casillas al pasar el ratón (ajuste del menú del tema), si no están ya todas a la vista.
  bool get _casillaRaton => e.ajustes.casillasRaton && !e.modoSeleccion;

  /// El clic en el nombre suma o quita la fila, como su casilla (con cualquier modo de casillas).
  bool get _clicSuma => e.modoSeleccion || e.ajustes.casillasRaton;

  /// La lista reserva la columna de las casillas (todas a la vista o al pasar el ratón).
  bool get _columnaCasilla => e.modoSeleccion || e.ajustes.casillasRaton;

  /// La casilla de una fila (o el clic en su nombre): suma o quita esa fila de lo marcado, y nada más. (Antes
  /// se sumaba también la última fila pulsada aunque se hubiera desmarcado: parecía que se marcaban dos.)
  void _marcarConCasilla(String clave) => e.alternarMarca(clave);

  /// Casilla de la cabecera: marca o desmarca todas las filas a la vista.
  Widget _casillaTodas(List<String> claves) {
    final n = claves.where(e.marcados.contains).length;
    return SizedBox(
      width: 30,
      child: Checkbox(
        tristate: true,
        value: n == 0 ? false : (n == claves.length ? true : null),
        onChanged: (_) => e.ponerMarcas(claves, n != claves.length),
      ),
    );
  }

  void _finEdicion(Entrada x, String? nombre) {
    if (!mounted) return;
    setState(() => _editando = null);
    _foco.requestFocus();
    if (nombre != null) aplicarNombreEntrada(context, e, x, nombre);
  }

  /// Alto de cada fila: más alto con el dedo (Android), para acertar sin esfuerzo.
  double get _alto => _tactil ? 40.0 : 26.0;
  bool _tactil = false;

  /// Columna por la que se ordena la lista de un grupo (id de [columnasUnidadesDisponibles]).
  String _orden = 'nombre';
  bool _asc = true;
  final _scroll = ScrollController();
  final _scrollLados = ScrollController();
  final _foco = FocusNode(debugLabel: 'contenido');
  Object? _ultimaVista;

  EstadoApp get e => widget.estado;

  @override
  void initState() {
    super.initState();
    // Como en Windows: lo elegido se ve en gris cuando se trabaja en otro sitio.
    _foco.addListener(_alCambiarFoco);
  }

  void _alCambiarFoco() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _scroll.dispose();
    _scrollLados.dispose();
    _foco.dispose();
    super.dispose();
  }

  void _ordenar(String o) => setState(() {
    if (_orden == o) {
      _asc = !_asc;
    } else {
      _orden = o;
      _asc = true;
    }
  });

  int _cmpTexto(String a, String b) => compararNombres(a, b);

  List<Entrada> _entradas(int unidad, Entrada? carpeta) {
    final l = [...e.contenido(unidad, carpeta?.id)];
    final id = e.ajustes.ordenArchivos, asc = e.ajustes.ordenAscendente;
    final ctx = _ContextoCeldas(e, unidad, carpeta);
    int cmp(Entrada a, Entrada b) {
      // Carpetas primero; al revés, todo al revés: archivos primero y carpetas al final (como el Explorador de
      // Windows, decidido por el usuario el 18/12/2026).
      if (a.esCarpeta != b.esCarpeta) return (a.esCarpeta ? -1 : 1) * (asc ? 1 : -1);
      var r = switch (id) {
        'tamano' => a.tamano.compareTo(b.tamano),
        'fecha' => a.fecha.compareTo(b.fecha),
        'duracion' => a.duracion.compareTo(b.duracion),
        'bitrate' => a.multimedia.bitrate.compareTo(b.multimedia.bitrate),
        'frecuencia' => a.multimedia.frecuencia.compareTo(b.multimedia.frecuencia),
        'canales' => a.multimedia.canales.compareTo(b.multimedia.canales),
        'resolucion' => (a.multimedia.ancho * a.multimedia.alto).compareTo(b.multimedia.ancho * b.multimedia.alto),
        'atributos' => a.atributos.compareTo(b.atributos),
        'valoracion' => a.valoracion.compareTo(b.valoracion),
        _ => _cmpTexto(ctx.texto(id, a), ctx.texto(id, b)),
      };
      if (r == 0 && id != 'nombre') r = _cmpTexto(a.nombre, b.nombre);
      return asc ? r : -r;
    }

    l.sort(cmp);
    return l;
  }

  void _ordenarPor(String id) {
    final a = e.ajustes;
    if (a.ordenArchivos == id) {
      a.ordenAscendente = !a.ordenAscendente;
    } else {
      a.ordenArchivos = id;
      a.ordenAscendente = true;
    }
    a.guardar();
    setState(() {});
  }

  /// ¿Se está dentro de un CD de audio o mixto? Sus pistas tienen sus propias columnas.
  bool get _enCd => const {5, 6}.contains(e.ubicacion == null ? -1 : e.unidad(e.ubicacion!.unidad)?.tipoSoporte);

  List<String> get _columnas => _enCd ? e.ajustes.columnasCd : e.ajustes.columnasArchivos;

  /// Botón derecho sobre los títulos: casillas para mostrar u ocultar columnas y moverlas.
  Future<void> _menuColumnas(Offset pos, String? sobre) async {
    final a = e.ajustes;
    final cs = Theme.of(context).colorScheme;
    final items = <PopupMenuEntry<String>>[];
    if (sobre != null && sobre != 'nombre') {
      final t = columnaArchivos(sobre)!.titulo;
      final i = _columnas.indexOf(sobre);
      items.addAll([
        PopupMenuItem(value: '<$sobre', enabled: i > 1, child: Text(tr('Mover «{t}» a la izquierda', {'t': t}))),
        PopupMenuItem(
          value: '>$sobre',
          enabled: i < _columnas.length - 1,
          child: Text(tr('Mover «{t}» a la derecha', {'t': t})),
        ),
        PopupMenuItem(value: '-$sobre', child: Text(tr('Ocultar «{t}»', {'t': t}))),
        const PopupMenuDivider(height: 7),
      ]);
    }
    String? grupo;
    for (final c in columnasDisponibles) {
      if (c.grupo != grupo) {
        grupo = c.grupo;
        items.add(
          PopupMenuItem(
            enabled: false,
            height: 28,
            child: Text(
              grupo,
              style: TextStyle(fontWeight: FontWeight.w600, color: cs.primary),
            ),
          ),
        );
      }
      items.add(
        CasillaMenu(
          height: 34,
          marcada: _columnas.contains(c.id),
          enabled: c.id != 'nombre',
          // Se ve al momento y el menú sigue abierto para marcar más.
          alCambiar: (v) {
            final cols = _columnas;
            v ? cols.add(c.id) : cols.remove(c.id);
            if (!cols.contains(a.ordenArchivos)) a.ordenArchivos = 'nombre';
            a.guardar();
            setState(() {});
            return true;
          },
          child: Text.rich(
            TextSpan(
              text: c.titulo,
              children: [
                if (c.pendiente != null)
                  TextSpan(
                    text: '  (${c.pendiente})',
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    items.addAll([
      const PopupMenuDivider(height: 7),
      PopupMenuItem(value: '*', child: Text(tr('Restablecer columnas'))),
      PopupMenuItem(value: '=', child: Text(tr('Cambiar el orden de las columnas…'))),
    ]);
    final r = await menuUnico<String>(
      context: context,
      position: RelativeRect.fromLTRB(pos.dx, pos.dy, pos.dx, pos.dy),
      items: items,
    );
    if (r == null || !mounted) return;
    final cols = _columnas;
    if (r == '=') {
      return _ordenarColumnasLista(cols, columnaArchivos, _enCd ? columnasPorDefectoCd : columnasPorDefecto);
    }
    if (r == '*') {
      if (_enCd) {
        a.columnasCd = [...columnasPorDefectoCd];
      } else {
        a.columnasArchivos = [...columnasPorDefecto];
      }
      a.anchosColumnas = {};
    } else if (r.startsWith('<') || r.startsWith('>')) {
      final id = r.substring(1), i = cols.indexOf(id), j = r.startsWith('<') ? i - 1 : i + 1;
      cols[i] = cols[j];
      cols[j] = id;
    } else if (r.startsWith('-')) {
      cols.remove(r.substring(1));
    }
    if (!cols.contains(a.ordenArchivos)) a.ordenArchivos = 'nombre';
    a.guardar();
    setState(() {});
  }

  /// Ventana «Orden de las columnas» (sobre todo para el dedo): «Nombre» se queda la primera.
  Future<void> _ordenarColumnasLista(
    List<String> cols,
    ColumnaArchivos? Function(String) col,
    List<String> defecto,
  ) async {
    final resto = cols.where((id) => id != 'nombre').toList();
    final r = await ordenarColumnas(
      context,
      columnas: [for (final id in resto) (id, col(id)?.titulo ?? id)],
      inicial: {
        for (final c in [
          ...defecto,
          ...columnasDisponibles.map((c) => c.id),
          ...columnasUnidadesDisponibles.map((c) => c.id),
        ])
          if (resto.contains(c)) c,
      }.toList(),
    );
    if (r == null || !mounted) return;
    cols
      ..clear()
      ..addAll(['nombre', ...r]);
    e.ajustes.guardar();
    setState(() {});
  }

  /// Texto de la columna [id] de la lista de un grupo para la fila [x] (también para ajustar el ancho).
  String _textoElemento(String id, _Elemento x) {
    final u = x.unidad;
    String tam(int? n) => n == null || n <= 0 ? '' : tamanoLegible(n);
    return switch (id) {
      'nombre' => x.nombre,
      'tamano' => tamanoLegible(x.usado),
      'tipo' => x.tipo,
      'fecha' => x.fecha.isEmpty ? '' : fechaIsoLegible(x.fecha),
      'archivos' => miles(x.archivos),
      'carpetas' => u == null ? '' : miles(u.carpetas),
      'capacidad' => tam(u?.capacidad),
      'libre' => tam(u?.libre),
      'etiqueta' => u?.etiqueta ?? '',
      'serie' => u?.serie ?? '',
      'sistema' => u?.sistemaArchivos ?? '',
      'codigo_barras' => u?.codigoBarras ?? '',
      'codigo' => u?.codigo ?? '',
      'precio' => u?.precioTexto ?? '',
      // Para ajustar el ancho: en pantalla siempre se ven las cinco estrellas.
      'valoracion' => '★★★★★',
      'etiquetas' => u == null ? '' : nombresEtiquetas(e.sesion, u.etiquetas),
      'ubicacion' => u?.ubicacion ?? '',
      'notas' => u?.notas.replaceAll('\n', ' ') ?? '',
      _ => '',
    };
  }

  /// Botón derecho sobre los títulos de la lista de un grupo: casillas para mostrar u ocultar
  /// columnas (el menú sigue abierto para marcar varias) y moverlas.
  Future<void> _menuColumnasUnidades(Offset pos, String? sobre) async {
    final a = e.ajustes;
    final cs = Theme.of(context).colorScheme;
    final items = <PopupMenuEntry<String>>[];
    if (sobre != null && sobre != 'nombre') {
      final t = columnaUnidades(sobre)!.titulo;
      final i = a.columnasUnidades.indexOf(sobre);
      items.addAll([
        PopupMenuItem(value: '<$sobre', enabled: i > 1, child: Text(tr('Mover «{t}» a la izquierda', {'t': t}))),
        PopupMenuItem(
          value: '>$sobre',
          enabled: i < a.columnasUnidades.length - 1,
          child: Text(tr('Mover «{t}» a la derecha', {'t': t})),
        ),
        PopupMenuItem(value: '-$sobre', child: Text(tr('Ocultar «{t}»', {'t': t}))),
        const PopupMenuDivider(height: 7),
      ]);
    }
    String? grupo;
    for (final c in columnasUnidadesDisponibles) {
      if (c.grupo != grupo) {
        grupo = c.grupo;
        items.add(
          PopupMenuItem(
            enabled: false,
            height: 28,
            child: Text(
              grupo,
              style: TextStyle(fontWeight: FontWeight.w600, color: cs.primary),
            ),
          ),
        );
      }
      items.add(
        CasillaMenu(
          height: 34,
          marcada: a.columnasUnidades.contains(c.id),
          enabled: c.id != 'nombre',
          alCambiar: (v) {
            final cols = a.columnasUnidades;
            v ? cols.add(c.id) : cols.remove(c.id);
            if (!cols.contains(_orden)) _orden = 'nombre';
            a.guardar();
            setState(() {});
            return true;
          },
          child: Text(c.titulo),
        ),
      );
    }
    items.addAll([
      const PopupMenuDivider(height: 7),
      PopupMenuItem(value: '*', child: Text(tr('Restablecer columnas'))),
      PopupMenuItem(value: '=', child: Text(tr('Cambiar el orden de las columnas…'))),
    ]);
    final r = await menuUnico<String>(
      context: context,
      position: RelativeRect.fromLTRB(pos.dx, pos.dy, pos.dx, pos.dy),
      items: items,
    );
    if (r == null || !mounted) return;
    final cols = a.columnasUnidades;
    if (r == '=') return _ordenarColumnasLista(cols, columnaUnidades, columnasUnidadesPorDefecto);
    if (r == '*') {
      a.columnasUnidades = [...columnasUnidadesPorDefecto];
      a.anchosColumnas.removeWhere((k, _) => k.startsWith('u.'));
    } else if (r.startsWith('<') || r.startsWith('>')) {
      final id = r.substring(1), i = cols.indexOf(id), j = r.startsWith('<') ? i - 1 : i + 1;
      cols[i] = cols[j];
      cols[j] = id;
    } else if (r.startsWith('-')) {
      cols.remove(r.substring(1));
    }
    if (!a.columnasUnidades.contains(_orden)) _orden = 'nombre';
    a.guardar();
    setState(() {});
  }

  /// Lo que hay en el nivel elegido del árbol, como en el Explorador: en el catálogo, sus
  /// grupos y «Sin grupo»; en un grupo, sus subgrupos y sus unidades; en «Sin grupo», sus unidades.
  List<_Elemento> _elementos(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    _Elemento deGrupo(Grupo g) {
      final us = e.unidadesDeGrupo(g.id, conSubgrupos: true);
      final hijos = e.gruposHijos(g.id).length;
      return _Elemento(
        NodoGrupo(g.id),
        g.nombre,
        us.fold(0, (s, u) => s + u.usado),
        us.fold(0, (s, u) => s + u.archivos),
        hijos > 0
            ? tr('Grupo · {x}, {x2}', {
                'x': cuenta(hijos, 'grupo', 'grupos'),
                'x2': cuenta(us.length, 'unidad', 'unidades'),
              })
            : tr('Grupo · {x}', {'x': cuenta(us.length, 'unidad', 'unidades')}),
        g.modificado.isNotEmpty ? g.modificado : g.creado,
        Icons.folder_special_outlined,
        cs.primary,
        e.rutaGrupo(g.id),
      );
    }

    _Elemento deUnidad(Unidad u) => _Elemento(
      NodoUnidad(u.id),
      u.nombre,
      u.usado,
      u.archivos,
      u.clase,
      u.catalogada,
      u.icono,
      colorSoporte(context, u.soporteMostrado) ?? cs.primary,
      null,
      unidad: u,
    );

    final contenedores = <_Elemento>[];
    final unidades = <_Elemento>[];
    switch (e.seleccion) {
      case NodoRaiz():
        contenedores.addAll(e.gruposHijos(null).map(deGrupo));
        final sueltas = e.unidadesSinGrupo();
        if (sueltas.isNotEmpty) {
          contenedores.add(
            _Elemento(
              const NodoSinGrupo(),
              tr('Sin grupo'),
              sueltas.fold(0, (s, u) => s + u.usado),
              sueltas.fold(0, (s, u) => s + u.archivos),
              tr('Grupo · {x}', {'x': cuenta(sueltas.length, 'unidad', 'unidades')}),
              '',
              Icons.inventory_2_outlined,
              cs.primary,
              'r/s',
            ),
          );
        }
      case NodoGrupo(:final id):
        contenedores.addAll(e.gruposHijos(id).map(deGrupo));
        unidades.addAll(e.unidadesDeGrupo(id).map(deUnidad));
      case NodoSinGrupo():
        unidades.addAll(e.unidadesSinGrupo().map(deUnidad));
      default:
        break;
    }
    int cmp(_Elemento a, _Elemento b) {
      final r = switch (_orden) {
        'tamano' => a.usado.compareTo(b.usado),
        'fecha' => a.fecha.compareTo(b.fecha),
        'archivos' => a.archivos.compareTo(b.archivos),
        'carpetas' => (a.unidad?.carpetas ?? -1).compareTo(b.unidad?.carpetas ?? -1),
        'capacidad' => (a.unidad?.capacidad ?? -1).compareTo(b.unidad?.capacidad ?? -1),
        'libre' => (a.unidad?.libre ?? -1).compareTo(b.unidad?.libre ?? -1),
        'valoracion' => (a.unidad?.valoracion ?? -1).compareTo(b.unidad?.valoracion ?? -1),
        'nombre' => _cmpTexto(a.nombre, b.nombre),
        final id => _cmpTexto(_textoElemento(id, a), _textoElemento(id, b)),
      };
      return _asc ? r : -r;
    }

    // Los grupos delante (como las carpetas en el Explorador) y «Sin grupo» el último de ellos; al revés, todo al
    // revés: primero las unidades y al final los grupos (como el Explorador de Windows; usuario, 18/12/2026).
    contenedores.sort((a, b) {
      if ((a.nodo is NodoSinGrupo) != (b.nodo is NodoSinGrupo)) {
        return (a.nodo is NodoSinGrupo ? 1 : -1) * (_asc ? 1 : -1);
      }
      return cmp(a, b);
    });
    unidades.sort(cmp);
    return _asc ? [...contenedores, ...unidades] : [...unidades, ...contenedores];
  }

  /// Entrar en un elemento de la lista (doble clic o Intro).
  void _entrar(_Elemento x) {
    switch (x.nodo) {
      case NodoUnidad(:final id):
        e.irA(id, null);
      default:
        e.desplegarHasta('${x.rutaArbol}/x');
        e.seleccionar(x.nodo);
    }
  }

  void _abrir(Entrada x) {
    if (x.esCarpeta) e.irA(x.unidad, x);
  }

  @override
  Widget build(BuildContext context) {
    _tactil = esTactil(context);
    // Esc varias veces: nada elegido en el árbol, la lista en blanco.
    if (e.sinSeleccion) return const SizedBox.expand();
    final ubic = e.ubicacion;
    final vista = ubic == null ? e.seleccion.clave : '${ubic.unidad}/${ubic.carpeta?.id}';
    if (vista != _ultimaVista) {
      _ultimaVista = vista;
      if (_scroll.hasClients) _scroll.jumpTo(0);
    }
    if (ubic == null) return _listaUnidades(context);
    final entradas = _entradas(ubic.unidad, ubic.carpeta);
    final marcada = e.entradaMarcada;
    final iMarcada = marcada == null ? -1 : entradas.indexWhere((x) => x.id == marcada.id);
    if (iMarcada >= 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_scroll.hasClients) return;
        final pos = _scroll.position;
        final arriba = iMarcada * _alto;
        if (arriba < pos.pixels || arriba + _alto > pos.pixels + pos.viewportDimension) {
          _scroll.jumpTo((arriba - pos.viewportDimension / 3).clamp(0, pos.maxScrollExtent));
        }
      });
    }
    final ids = _columnas;
    final claves = [for (final x in entradas) EstadoApp.claveEntrada(x)];
    final ctx = _ContextoCeldas(e, ubic.unidad, ubic.carpeta);
    final total = entradas.fold<int>(0, (s, x) => s + x.tamano);
    return LayoutBuilder(
      builder: (context, caja) {
        // Anchos: los guardados o los iniciales (también «Nombre», que se puede estrechar y ajustar
        // como las demás; si sobra sitio queda en blanco a la derecha, como en el Explorador).
        double ancho(String id) => e.ajustes.anchosColumnas[id] ?? columnaArchivos(id)!.ancho;
        final columnas = [
          for (final id in ids)
            _Col(columnaArchivos(id)!.titulo, id, ancho: ancho(id), derecha: columnaArchivos(id)!.derecha),
        ];
        final anchoTotal = columnas.fold<double>(16 + (_columnaCasilla ? 30 : 0), (s, c) => s + c.ancho!);
        final lista = Column(
          children: [
            _encabezado(
              context,
              columnas,
              actual: e.ajustes.ordenArchivos,
              asc: e.ajustes.ordenAscendente,
              alPulsar: (c) => _ordenarPor(c.clave as String),
              alMenu: (c, pos) => _menuColumnas(pos, c?.clave as String?),
              grupoMover: 'a',
              alRedimensionar: (c, w) {
                final id = c.clave as String;
                setState(() => e.ajustes.anchosColumnas[id] = w.clamp(50, 900).toDouble());
              },
              alSoltar: e.ajustes.guardar,
              alAjustar: (c) {
                final id = c.clave as String;
                final w = anchoJusto(context, c.titulo, [
                  for (final x in entradas) id == 'nombre' ? x.nombre : ctx.texto(id, x),
                ], icono: id == 'nombre');
                setState(() => e.ajustes.anchosColumnas[id] = w);
                e.ajustes.guardar();
              },
              delante: _columnaCasilla ? _casillaTodas(claves) : null,
            ),
            Expanded(
              child: entradas.isEmpty
                  ? Center(child: Text(tr('Esta carpeta está vacía.')))
                  : Focus(
                      focusNode: _foco,
                      onKeyEvent: (_, ev) {
                        if (ev is! KeyDownEvent && ev is! KeyRepeatEvent) return KeyEventResult.ignored;
                        if (_editando != null) return KeyEventResult.ignored;
                        final k = ev.logicalKey;
                        var i = iMarcada;
                        if (k == LogicalKeyboardKey.arrowDown) {
                          i = (i + 1).clamp(0, entradas.length - 1);
                        } else if (k == LogicalKeyboardKey.arrowUp) {
                          i = (i - 1).clamp(0, entradas.length - 1);
                        } else if (k == LogicalKeyboardKey.home) {
                          i = 0;
                        } else if (k == LogicalKeyboardKey.end) {
                          i = entradas.length - 1;
                        } else if (k == LogicalKeyboardKey.enter && HardwareKeyboard.instance.isAltPressed && i >= 0) {
                          mostrarPropiedadesEntrada(context, e, entradas[i]);
                          return KeyEventResult.handled;
                        } else if (k == LogicalKeyboardKey.enter && i >= 0) {
                          _abrir(entradas[i]);
                          return KeyEventResult.handled;
                        } else if (k == LogicalKeyboardKey.backspace) {
                          subirNivel(e);
                          return KeyEventResult.handled;
                        } else if (k == LogicalKeyboardKey.delete && i >= 0) {
                          eliminarEntrada(context, e, entradas[i]);
                          return KeyEventResult.handled;
                        } else if (k == LogicalKeyboardKey.f2 && i >= 0) {
                          setState(() => _editando = entradas[i].id);
                          return KeyEventResult.handled;
                        } else {
                          return KeyEventResult.ignored;
                        }
                        e.marcar(entradas[i]);
                        return KeyEventResult.handled;
                      },
                      child: _RecuadroSeleccion(
                        estado: e,
                        claves: claves,
                        alto: _alto,
                        scroll: _scroll,
                        child: ListView.builder(
                          controller: _scroll,
                          itemExtent: _alto,
                          itemCount: entradas.length,
                          itemBuilder: (context, i) {
                            final x = entradas[i];
                            return _Fila(
                              activa: _foco.hasFocus,
                              hayMarcas: e.marcados.isNotEmpty,
                              elegida: i == iMarcada,
                              marcada: e.marcados.contains(claves[i]),
                              conCasilla: e.modoSeleccion,
                              casillaRaton: _casillaRaton,
                              alMarcar: () => _marcarConCasilla(claves[i]),
                              semantica: '${x.esCarpeta ? tr('Carpeta') : tr('Archivo')} ${x.nombre}',
                              ayuda: ayudaEntrada(e.sesion, x),
                              onTap: () {
                                if (_clicDeMarca(
                                  i,
                                  claves,
                                  elegida: iMarcada >= 0 && iMarcada < claves.length ? claves[iMarcada] : null,
                                  alElegir: () {
                                    _foco.requestFocus();
                                    e.marcar(x);
                                  },
                                )) {
                                  return;
                                }
                                // Con el dedo, tocar una carpeta entra en ella (como en los móviles).
                                if (_tactil && x.esCarpeta && !e.modoSeleccion) return _abrir(x);
                                // Un clic sobre lo que ya estaba seleccionado cambia el nombre (como en Windows).
                                final yaElegida = i == iMarcada;
                                _foco.requestFocus();
                                e.marcar(x);
                                if (yaElegida && !_tactil) setState(() => _editando = x.id);
                              },
                              onDoubleTap: _tactil ? null : () => _abrir(x),
                              onSecondaryTapDown: (d) {
                                _foco.requestFocus();
                                _derechoSobre(claves[i]);
                                e.marcar(x);
                                menuEntrada(context, e, x, d.globalPosition);
                              },
                              color: colorTexto(context, x),
                              celdas: [
                                for (final c in columnas)
                                  if (c.clave == 'nombre')
                                    Row(
                                      children: [
                                        Icono(iconoEntrada(x), size: 18, color: colorIcono(context, x)),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: _editando == x.id
                                              ? NombreEnLinea(
                                                  inicial: x.nombre,
                                                  sinExtension: !x.esCarpeta,
                                                  alTerminar: (n) => _finEdicion(x, n),
                                                )
                                              : Text(x.nombre, maxLines: 1, overflow: TextOverflow.ellipsis),
                                        ),
                                      ],
                                    )
                                  else if (c.clave == 'valoracion')
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: Estrellas(valor: x.valoracion, tamano: 14),
                                    )
                                  else if (c.clave == 'etiquetas')
                                    EtiquetasEnLinea(sesion: e.sesion, ids: x.etiquetas)
                                  else
                                    Text(
                                      ctx.texto(c.clave as String, x),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      softWrap: false,
                                      textAlign: c.derecha ? TextAlign.right : TextAlign.left,
                                    ),
                              ],
                              columnas: columnas,
                            );
                          },
                        ),
                      ),
                    ),
            ),
            _pie(context, () {
              final nCarpetas = entradas.where((x) => x.esCarpeta).length;
              final nArchivos = entradas.length - nCarpetas;
              return [
                if (nCarpetas > 0) cuenta(nCarpetas, 'carpeta', 'carpetas'),
                if (nArchivos > 0) '${cuenta(nArchivos, 'archivo', 'archivos')} · ${tamanoLegible(total)}',
              ].join(', ');
            }()),
          ],
        );
        // Si las columnas no caben, la lista se desplaza también a los lados.
        if (anchoTotal <= caja.maxWidth + 0.5) return lista;
        return Scrollbar(
          controller: _scrollLados,
          thumbVisibility: true,
          child: SingleChildScrollView(
            controller: _scrollLados,
            scrollDirection: Axis.horizontal,
            child: SizedBox(width: anchoTotal, child: lista),
          ),
        );
      },
    );
  }

  Widget _listaUnidades(BuildContext context) {
    final us = _elementos(context);
    double ancho(String id, double inicial) => e.ajustes.anchosColumnas['u.$id'] ?? inicial;
    final ids = e.ajustes.columnasUnidades;
    final columnas = [
      for (final id in ids)
        if (columnaUnidades(id) case final c?) _Col(c.titulo, id, ancho: ancho(id, c.ancho), derecha: c.derecha),
    ];
    String idCol(_Col c) => c.clave as String;
    List<String> textos(_Col c) => [for (final u in us) _textoElemento(idCol(c), u)];
    final total = us.fold<int>(0, (s, u) => s + u.usado);
    final archivos = us.fold<int>(0, (s, u) => s + u.archivos);
    final claves = [for (final u in us) u.nodo.clave];
    final nGrupos = us.where((x) => x.nodo is! NodoUnidad).length;
    final nUnidades = us.length - nGrupos;
    final anchoTotal = columnas.fold<double>(16 + (_columnaCasilla ? 30 : 0), (s, c) => s + c.ancho!);
    final lista = Column(
      children: [
        _encabezado(
          context,
          columnas,
          actual: _orden,
          asc: _asc,
          alPulsar: (c) => _ordenar(c.clave as String),
          alMenu: (c, pos) => _menuColumnasUnidades(pos, c?.clave as String?),
          grupoMover: 'u',
          alRedimensionar: (c, w) => setState(() => e.ajustes.anchosColumnas['u.${idCol(c)}'] = w.clamp(50, 900)),
          alSoltar: e.ajustes.guardar,
          alAjustar: (c) {
            setState(
              () => e.ajustes.anchosColumnas['u.${idCol(c)}'] = anchoJusto(
                context,
                c.titulo,
                textos(c),
                icono: c.clave == 'nombre',
                negrita: c.clave == 'nombre',
              ),
            );
            e.ajustes.guardar();
          },
          delante: _columnaCasilla ? _casillaTodas(claves) : null,
        ),
        Expanded(
          child: us.isEmpty
              ? Center(
                  child: Text(
                    e.unidades.isEmpty
                        ? tr('El catálogo está vacío. Usa «Añadir unidad» o «Importar CD Bank» para empezar.')
                        : tr('Este grupo está vacío.'),
                  ),
                )
              : _RecuadroSeleccion(
                  estado: e,
                  claves: claves,
                  alto: _alto,
                  scroll: _scroll,
                  child: ListView.builder(
                    controller: _scroll,
                    itemExtent: _alto,
                    itemCount: us.length,
                    itemBuilder: (context, i) {
                      final u = us[i];
                      return _Fila(
                        activa: _foco.hasFocus,
                        hayMarcas: e.marcados.isNotEmpty,
                        elegida: _unidadMarcada == u.nodo.clave,
                        marcada: e.marcados.contains(claves[i]),
                        conCasilla: e.modoSeleccion,
                        casillaRaton: _casillaRaton,
                        alMarcar: () => _marcarConCasilla(claves[i]),
                        semantica: '${u.nodo is NodoUnidad ? tr('Unidad') : tr('Grupo')} ${u.nombre}',
                        ayuda: ayudaNodo(e.sesion, u.nodo),
                        onTap: () {
                          if (_clicDeMarca(
                            i,
                            claves,
                            elegida: _unidadMarcada,
                            alElegir: () => setState(() => _unidadMarcada = u.nodo.clave),
                          )) {
                            return;
                          }
                          // Con el dedo, tocar un grupo o una unidad entra (como en los móviles).
                          if (_tactil && !e.modoSeleccion) return _entrar(u);
                          setState(() => _unidadMarcada = u.nodo.clave);
                        },
                        onDoubleTap: _tactil ? null : () => _entrar(u),
                        onSecondaryTapDown: (d) {
                          _derechoSobre(claves[i]);
                          setState(() => _unidadMarcada = u.nodo.clave);
                          menuNodo(context, e, u.nodo, d.globalPosition);
                        },
                        celdas: [
                          for (final c in columnas)
                            switch (idCol(c)) {
                              'nombre' => Row(
                                children: [
                                  Icono(u.icono, size: 18, color: u.color),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      u.nombre,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: u.nodo is NodoUnidad ? null : const TextStyle(fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                ],
                              ),
                              'valoracion' => Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: u.unidad == null
                                    ? const SizedBox.shrink()
                                    : Estrellas(valor: u.unidad!.valoracion, tamano: 14),
                              ),
                              final id => Text(
                                _textoElemento(id, u),
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.ellipsis,
                                textAlign: c.derecha ? TextAlign.right : null,
                              ),
                            },
                        ],
                        columnas: columnas,
                      );
                    },
                  ),
                ),
        ),
        _pie(
          context,
          [
            if (nGrupos > 0) cuenta(nGrupos, 'grupo', 'grupos'),
            if (nUnidades > 0) cuenta(nUnidades, 'unidad', 'unidades'),
            '${cuenta(archivos, 'archivo', 'archivos')} · ${tamanoLegible(total)}',
          ].join(' · '),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, caja) {
        if (anchoTotal <= caja.maxWidth + 0.5) return lista;
        return Scrollbar(
          controller: _scrollLados,
          thumbVisibility: true,
          child: SingleChildScrollView(
            controller: _scrollLados,
            scrollDirection: Axis.horizontal,
            child: SizedBox(width: anchoTotal, child: lista),
          ),
        );
      },
    );
  }

  Widget _pie(BuildContext context, String texto) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    color: Theme.of(context).colorScheme.surfaceContainerLow,
    child: Text(texto, style: Theme.of(context).textTheme.bodySmall),
  );

  Widget _encabezado(
    BuildContext context,
    List<_Col> columnas, {
    required Object actual,
    required bool asc,
    required void Function(_Col) alPulsar,
    void Function(_Col?, Offset)? alMenu,
    void Function(_Col, double)? alRedimensionar,
    VoidCallback? alSoltar,
    void Function(_Col)? alAjustar,
    Widget? delante,
    String? grupoMover,
  }) {
    final cs = Theme.of(context).colorScheme;
    // Arrastrar un título lo cambia de sitio (pedido por el usuario el 28/12/2026); «Nombre» se queda la primera.
    void mover(String movida, String junto, bool antes) {
      if (grupoMover == null || movida == 'nombre') return;
      final lista = grupoMover == 'u' ? e.ajustes.columnasUnidades : _columnas;
      // Soltado delante de «Nombre»: queda justo detrás de ella.
      final nueva = junto == 'nombre'
          ? moverEnLista(lista, movida, junto, antes: false)
          : moverEnLista(lista, movida, junto, antes: antes);
      if (nueva.first != 'nombre') return;
      lista
        ..clear()
        ..addAll(nueva);
      e.ajustes.guardar();
      setState(() {});
    }

    Widget titulo(_Col c, Widget w) => grupoMover == null || c.clave == 'nombre'
        ? w
        : MoverColumna(
            grupo: 'catalogo-$grupoMover',
            id: c.clave as String,
            titulo: c.titulo,
            ancho: c.ancho ?? 100,
            alMover: mover,
            alMenu: alMenu == null ? null : (pos) => alMenu(c, pos),
            child: w,
          );
    return Material(
      color: cs.surfaceContainer,
      child: GestureDetector(
        // También en el hueco sin columnas, a la derecha (antes solo salía sobre los títulos).
        behavior: HitTestBehavior.opaque,
        // Al soltar: sobre una columna, solo sale el menú de la columna.
        onSecondaryTapUp: alMenu == null ? null : (d) => alMenu(null, d.globalPosition),
        onLongPressStart: alMenu == null || !esTactil(context) ? null : (d) => alMenu(null, d.globalPosition),
        child: SizedBox(
          height: 30,
          child: Row(
            children: [
              const SizedBox(width: 8),
              ?delante,
              for (final (i, c) in columnas.indexed)
                _envolver(
                  c,
                  Stack(
                    children: [
                      Positioned.fill(
                        child: titulo(
                          c,
                          InkWell(
                            onTap: () => alPulsar(c),
                            onSecondaryTapDown: alMenu == null ? null : (d) => alMenu(c, d.globalPosition),
                            onLongPress: alMenu == null
                                ? null
                                : pulsacionLarga(context, (d) => alMenu(c, d.globalPosition)),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: Row(
                                mainAxisAlignment: c.derecha ? MainAxisAlignment.end : MainAxisAlignment.start,
                                children: [
                                  Flexible(
                                    child: Text(
                                      c.titulo,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                  if (actual == c.clave)
                                    Icono(asc ? Icons.arrow_drop_up : Icons.arrow_drop_down, size: 18),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      // Borde derecho: arrastrar para cambiar el ancho de la columna.
                      if (alRedimensionar != null)
                        Positioned(
                          right: 0,
                          top: 0,
                          bottom: 0,
                          width: BordeColumna.zonaDerecha,
                          // Doble clic en la separación: el ancho justo para lo más largo de la columna.
                          child: BordeColumna(
                            ancho: c.ancho ?? 100,
                            alCambiar: (w) => alRedimensionar(c, w),
                            alSoltar: alSoltar,
                            alAjustar: alAjustar == null ? null : () => alAjustar(c),
                          ),
                        ),
                      // El principio de esta columna también sirve para la raya de la anterior.
                      if (alRedimensionar != null && i > 0)
                        Positioned(
                          left: 0,
                          top: 0,
                          bottom: 0,
                          width: BordeColumna.zonaIzquierda,
                          child: BordeColumna(
                            conRaya: false,
                            ancho: columnas[i - 1].ancho ?? 100,
                            alCambiar: (w) => alRedimensionar(columnas[i - 1], w),
                            alSoltar: alSoltar,
                            alAjustar: alAjustar == null ? null : () => alAjustar(columnas[i - 1]),
                          ),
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
}

/// Lo que hace falta para rellenar las columnas de una carpeta (se calcula una vez por carpeta).
class _ContextoCeldas {
  _ContextoCeldas(this.e, int unidad, Entrada? carpeta) : u = e.unidad(unidad) {
    final c = e.catalogo;
    rutaCarpeta = carpeta == null || c == null
        ? '\\'
        : '\\${c.rutaDe(carpeta.id).split(RegExp(r'[\\/]')).skip(1).join('\\')}';
    grupos = u == null
        ? ''
        : [
            for (final g in e.grupos)
              if (g.unidadesDirectas.contains(u!.id)) g.nombre,
          ].join(', ');
  }
  final EstadoApp e;
  final Unidad? u;
  late final String rutaCarpeta, grupos;

  String texto(String id, Entrada x) => switch (id) {
    'nombre' => x.nombre,
    'ext' => x.esCarpeta ? '' : x.extension,
    'tipo' => x.tipo,
    'tamano' => x.esCarpeta && x.tamano == 0 ? '' : tamanoLegible(x.tamano),
    'fecha' => fechaLegible(x.fecha),
    'atributos' => atributosLegibles(x.atributos),
    'carpeta' => rutaCarpeta,
    'unidad' => u?.nombre ?? '',
    'grupo' => grupos.isEmpty ? tr('Sin grupo') : grupos,
    'duracion' => x.duracion > 0 ? duracionLegible(x.duracion) : '',
    'titulo' => x.multimedia.titulo,
    'artista' => x.multimedia.artista,
    'album' => x.multimedia.album,
    'anio' => x.multimedia.anio,
    'genero' => x.multimedia.genero,
    'resolucion' => x.multimedia.resolucion,
    'video' => x.multimedia.codecVideo,
    'audio' => x.multimedia.codecAudio,
    'bitrate' => x.multimedia.bitrateLegible,
    'frecuencia' => x.multimedia.frecuenciaLegible,
    'canales' => x.multimedia.canalesLegible,
    'anadido' => u == null || u!.catalogada.isEmpty ? '' : fechaIsoLegible(u!.catalogada),
    'alias' => x.nombresAlternativos,
    'comentario' => x.comentario,
    // Para ajustar el ancho: en pantalla siempre se ven las cinco estrellas.
    'valoracion' => '★★★★★',
    'etiquetas' => nombresEtiquetas(e.sesion, x.etiquetas),
    _ => '',
  };
}

class _Col {
  _Col(this.titulo, this.clave, {this.ancho, this.derecha = false});
  final String titulo;

  /// Por qué se ordena al pulsar el título (_Orden en la lista de unidades; id de columna en la de archivos).
  final Object clave;
  final double? ancho;
  final bool derecha;
}

/// Ancho justo de una columna para que quepan su título y el texto más largo (doble clic en la
/// separación del encabezado, como en Windows).
double anchoJusto(
  BuildContext context,
  String titulo,
  Iterable<String> textos, {
  bool icono = false,
  bool negrita = false,
}) {
  final estilo = DefaultTextStyle.of(context).style;
  final escala = MediaQuery.textScalerOf(context);
  double medir(String t, FontWeight? peso) {
    final tp = TextPainter(
      text: TextSpan(
        text: t,
        style: estilo.copyWith(fontWeight: peso),
      ),
      textDirection: TextDirection.ltr,
      textScaler: escala,
      maxLines: 1,
    )..layout();
    return tp.width;
  }

  // Lo más largo entre el título de la columna (con sitio para la flecha del orden) y lo escrito en las
  // filas (pedido por el usuario el 16/12/2026: antes el título se quedaba cortado).
  var w = medir(titulo, FontWeight.w600) + 18;
  for (final t in textos) {
    if (t.isEmpty) continue;
    final m = medir(t, negrita ? FontWeight.w600 : null) + (icono ? 24 : 0);
    if (m > w) w = m;
  }
  return (w + 14).clamp(50, 900).toDouble();
}

Widget _envolver(_Col c, Widget w) => SizedBox(width: c.ancho, child: w);

class _Fila extends StatefulWidget {
  const _Fila({
    required this.elegida,
    required this.semantica,
    required this.onTap,
    required this.onDoubleTap,
    required this.celdas,
    required this.columnas,
    this.onSecondaryTapDown,
    this.color,
    this.marcada = false,
    this.conCasilla = false,
    this.alMarcar,
    this.ayuda,
    this.activa = true,
    this.hayMarcas = false,
    this.casillaRaton = false,
  });

  /// Casilla solo en la fila bajo el ratón, en la elegida y en las marcadas (como el Explorador).
  final bool casillaRaton;

  /// La lista tiene el foco (si no, la fila elegida se ve en gris, como en Windows).
  final bool activa;

  /// Hay filas marcadas: la elegida que no lo está solo lleva un contorno (no parece marcada).
  final bool hayMarcas;

  /// Lo que se muestra al dejar el ratón encima (tipo, tamaño, fechas…), como en Windows.
  final String? ayuda;
  final GestureTapDownCallback? onSecondaryTapDown;
  final bool elegida;

  /// Marcada para un informe; con [conCasilla] se ve su casilla.
  final bool marcada, conCasilla;
  final VoidCallback? alMarcar;

  /// Color del texto de toda la fila (el del tipo de archivo); null = el normal.
  final Color? color;
  final String semantica;
  final VoidCallback onTap;
  final VoidCallback? onDoubleTap;
  final List<Widget> celdas;
  final List<_Col> columnas;

  @override
  State<_Fila> createState() => _FilaState();
}

class _FilaState extends State<_Fila> {
  bool _encima = false;

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final marcada = w.marcada, elegida = w.elegida, hayMarcas = w.hayMarcas, activa = w.activa;
    final cs = Theme.of(context).colorScheme;
    final casillaVisible = w.conCasilla || (w.casillaRaton && (_encima || marcada || elegida));
    final fila = Semantics(
      selected: elegida,
      checked: casillaVisible ? marcada : null,
      label: w.semantica,
      child: Material(
        color: marcada
            ? cs.tertiaryContainer
            : !elegida || hayMarcas
            ? Colors.transparent
            : activa
            ? cs.secondaryContainer
            : cs.surfaceContainerHighest,
        shape: marcada
            ? Border(left: BorderSide(color: cs.tertiary, width: 4))
            : elegida && hayMarcas
            ? Border.all(color: cs.outline)
            : null,
        child: InkWell(
          onTap: w.onTap,
          onDoubleTap: w.onDoubleTap,
          onSecondaryTapDown: w.onSecondaryTapDown,
          onLongPress: pulsacionLarga(context, w.onSecondaryTapDown),
          onHover: w.casillaRaton ? (v) => setState(() => _encima = v) : null,
          child: DefaultTextStyle.merge(
            style: TextStyle(color: w.color),
            child: Row(
              children: [
                const SizedBox(width: 8),
                if (w.conCasilla || w.casillaRaton)
                  SizedBox(
                    width: 30,
                    child: casillaVisible ? _Casilla(marcada: marcada, alCambiar: w.alMarcar) : null,
                  ),
                for (var i = 0; i < w.celdas.length; i++)
                  _envolver(
                    w.columnas[i],
                    Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: w.celdas[i]),
                  ),
                const SizedBox(width: 8),
              ],
            ),
          ),
        ),
      ),
    );
    final ayuda = w.ayuda;
    if (ayuda == null || ayuda.isEmpty) return fila;
    return AyudaRaton(mensaje: ayuda, child: fila);
  }
}

/// Lo que se ve al dejar el ratón sobre un catálogo, grupo, unidad o carpeta (árbol y lista).
/// Información de un grupo, unidad, carpeta… para el recuadro al pasar el ratón: todo lo que
/// haya guardado en el catálogo (lo que está vacío no se muestra).
String ayudaNodo(SesionCatalogo e, Nodo n) {
  String tam(List<Unidad> us) => tamanoLegible(us.fold<int>(0, (s, u) => s + u.usado));
  String archivos(List<Unidad> us) => cuenta(us.fold<int>(0, (s, u) => s + u.archivos), 'archivo', 'archivos');
  String carpetas(List<Unidad> us) => cuenta(us.fold<int>(0, (s, u) => s + u.carpetas), 'carpeta', 'carpetas');
  switch (n) {
    case NodoRaiz():
      final c = e.catalogo;
      var enDisco = '';
      var guardado = '';
      try {
        final f = File(c!.ruta);
        if (f.existsSync()) {
          enDisco = tamanoLegible(f.lengthSync());
          guardado = fechaLegible(f.lastModifiedSync().millisecondsSinceEpoch ~/ 1000);
        }
      } catch (_) {}
      return [
        tr('Catálogo: {x}', {'x': c?.nombre ?? ''}),
        rutaVisible(c?.ruta ?? ''),
        '${cuenta(e.gruposHijos(null).length, 'grupo', 'grupos')} · ${cuenta(e.unidades.length, 'unidad', 'unidades')}',
        '${carpetas(e.unidades)} · ${archivos(e.unidades)} · ${tam(e.unidades)}',
        if (enDisco.isNotEmpty) tr('Ocupa en disco: {enDisco}', {'enDisco': enDisco}),
        if (guardado.isNotEmpty) tr('Guardado: {guardado}', {'guardado': guardado}),
        if (c != null && c.cambiosSinGuardar) tr('Hay cambios sin guardar'),
      ].join('\n');
    case NodoGrupo(:final id):
      final g = e.grupo(id);
      final us = e.unidadesDeGrupo(id, conSubgrupos: true);
      final sub = e.gruposHijos(id).length;
      final padre = g?.padre == null ? null : e.grupo(g!.padre!);
      return [
        tr('Grupo: {x}', {'x': g?.nombre ?? ''}),
        if (padre != null) tr('Dentro de: {nombre}', {'nombre': padre.nombre}),
        [if (sub > 0) cuenta(sub, 'subgrupo', 'subgrupos'), cuenta(us.length, 'unidad', 'unidades')].join(' · '),
        '${carpetas(us)} · ${archivos(us)} · ${tam(us)}',
        if (g != null && g.creado.isNotEmpty) tr('Creado: {creado}', {'creado': fechaIsoLegible(g.creado)}),
        if (g != null && g.modificado.isNotEmpty && g.modificado != g.creado)
          tr('Último cambio: {modificado}', {'modificado': fechaIsoLegible(g.modificado)}),
        if (g != null && g.descripcion.isNotEmpty) tr('Descripción: {descripcion}', {'descripcion': g.descripcion}),
      ].join('\n');
    case NodoSinGrupo():
      final us = e.unidadesSinGrupo();
      return [
        tr('Sin grupo: unidades que no están en ningún grupo'),
        cuenta(us.length, 'unidad', 'unidades'),
        '${carpetas(us)} · ${archivos(us)} · ${tam(us)}',
      ].join('\n');
    case NodoUnidad(:final id):
      final u = e.unidad(id);
      if (u == null) return '';
      final grupos = [
        for (final g in e.grupos)
          if (g.unidadesDirectas.contains(u.id)) g.nombre,
      ];
      return [
        '${u.clase}: ${u.nombre}',
        if (u.etiqueta.isNotEmpty && u.etiqueta != u.nombre) tr('Etiqueta: {etiqueta}', {'etiqueta': u.etiqueta}),
        if (u.alias.isNotEmpty) tr('Otros nombres: {alias}', {'alias': u.alias}),
        if (grupos.isNotEmpty) tr('Grupo: {x}', {'x': grupos.join(', ')}),
        tr(
          'Usado: {usado}{x}'
          '{x2}',
          {
            'usado': tamanoLegible(u.usado),
            'x': u.capacidad > 0 ? tr(' de {x}', {'x': tamanoLegible(u.capacidad)}) : '',
            'x2': u.libre > 0 ? tr(' · libre: {libre}', {'libre': tamanoLegible(u.libre)}) : '',
          },
        ),
        '${cuenta(u.carpetas, 'carpeta', 'carpetas')} · ${cuenta(u.archivos, 'archivo', 'archivos')}',
        if (u.sistemaArchivos.isNotEmpty)
          tr('Sistema de archivos: {sistemaArchivos}', {'sistemaArchivos': u.sistemaArchivos}),
        if (u.serie.isNotEmpty) tr('Número de serie: {serie}', {'serie': u.serie}),
        if (u.rutaOrigen.isNotEmpty) tr('Leída de: {rutaOrigen}', {'rutaOrigen': u.rutaOrigen}),
        if (u.soloCarpetas.isNotEmpty)
          tr('Solo: {x}{x2}', {
            'x': u.soloCarpetas.take(5).join(', '),
            'x2': u.soloCarpetas.length > 5 ? tr(' y {x} más', {'x': u.soloCarpetas.length - 5}) : '',
          }),
        if (u.catalogada.isNotEmpty) tr('Catalogada: {catalogada}', {'catalogada': fechaIsoLegible(u.catalogada)}),
        if (u.modificada.isNotEmpty && u.modificada != u.catalogada)
          tr('Actualizada: {modificada}', {'modificada': fechaIsoLegible(u.modificada)}),
        if (u.ubicacion.isNotEmpty) tr('Ubicación: {ubicacion}', {'ubicacion': u.ubicacion}),
        if (u.codigo.isNotEmpty) tr('Código: {codigo}', {'codigo': u.codigo}),
        if (u.codigoBarras.isNotEmpty) tr('Código de barras: {codigoBarras}', {'codigoBarras': u.codigoBarras}),
        if (u.valoracion > 0) tr('Valoración: {valoracion}', {'valoracion': estrellasTexto(u.valoracion)}),
        if (u.etiquetas.isNotEmpty) tr('Etiquetas: {x}', {'x': nombresEtiquetas(e, u.etiquetas)}),
        if (u.notas.isNotEmpty) tr('Notas: {notas}', {'notas': u.notas}),
      ].join('\n');
    case NodoCarpeta(:final carpeta):
      return ayudaEntrada(e, carpeta);
  }
}

/// Información de un archivo o carpeta del catálogo para el recuadro al pasar el ratón.
String ayudaEntrada(SesionCatalogo e, Entrada x) {
  var ruta = x.ruta;
  if (ruta.isEmpty) {
    try {
      ruta = e.catalogo?.rutaDe(x.id) ?? '';
    } catch (_) {}
  }
  final unidad = x.nombreUnidad.isNotEmpty ? x.nombreUnidad : (e.unidad(x.unidad)?.nombre ?? '');
  final k = ruta.lastIndexOf('\\');
  final dentro = k > 0 ? ruta.substring(0, k) : ruta;
  final atributos = atributosLegibles(x.atributos);
  return [
    '${x.esCarpeta ? tr('Carpeta') : tr('Archivo')}: ${x.nombre}',
    if (!x.esCarpeta) tr('Tipo: {x}', {'x': x.tipo.isNotEmpty ? x.tipo : tipoDe(x).nombre}),
    if (!x.esCarpeta || x.tamano > 0) tr('Tamaño: {tamano}', {'tamano': tamanoLegible(x.tamano)}),
    if (x.fecha > 0) tr('Modificado: {fecha}', {'fecha': fechaLegible(x.fecha)}),
    if (x.duracion > 0) tr('Duración: {duracion}', {'duracion': duracionLegible(x.duracion)}),
    ...lineasMultimedia(x.multimedia),
    if (atributos.isNotEmpty) tr('Atributos: {atributos}', {'atributos': atributos}),
    if (x.nombresAlternativos.isNotEmpty)
      tr('Otros nombres: {nombresAlternativos}', {'nombresAlternativos': x.nombresAlternativos}),
    if (x.comentario.isNotEmpty) tr('Comentario: {comentario}', {'comentario': x.comentario}),
    if (x.valoracion > 0) tr('Valoración: {valoracion}', {'valoracion': estrellasTexto(x.valoracion)}),
    if (x.etiquetas.isNotEmpty) tr('Etiquetas: {x}', {'x': nombresEtiquetas(e, x.etiquetas)}),
    if (unidad.isNotEmpty) tr('Unidad: {unidad}', {'unidad': unidad}),
    if (dentro.isNotEmpty) tr('En: {dentro}', {'dentro': dentro}),
  ].join('\n');
}

/// Un grupo, «Sin grupo» o una unidad en la lista de la derecha.
class _Elemento {
  const _Elemento(
    this.nodo,
    this.nombre,
    this.usado,
    this.archivos,
    this.tipo,
    this.fecha,
    this.icono,
    this.color,
    this.rutaArbol, {
    this.unidad,
  });
  final Nodo nodo;

  /// La unidad, si la fila es de una unidad (null en los grupos).
  final Unidad? unidad;
  final String nombre, tipo, fecha;
  final int usado, archivos;
  final IconData icono;
  final Color? color;

  /// Ruta en el árbol de los grupos (para desplegarlo al entrar).
  final String? rutaArbol;
}

/// En el árbol, junto a un catálogo o grupo: «3 unid. · 786 GB» (null si no tiene unidades).
String? resumenUnidades(List<Unidad> us) {
  if (us.isEmpty) return null;
  final total = us.fold<int>(0, (s, u) => s + u.usado);
  return [cuenta(us.length, 'unid.', 'unid.'), if (total > 0) tamanoLegible(total)].join(' · ');
}

/// Ancho de la franja de la derecha donde está la barra de desplazamiento vertical.
const anchoFranjaBarra = 18.0;

/// Marcar arrastrando el ratón: un recuadro, como en las ventanas de Windows. Las filas que
/// toca el recuadro se marcan; las que deja de tocar vuelven a como estaban.
class _RecuadroSeleccion extends StatefulWidget {
  const _RecuadroSeleccion({
    required this.estado,
    required this.claves,
    required this.alto,
    required this.scroll,
    required this.child,
  });
  final EstadoApp estado;
  final List<String> claves;
  final double alto;
  final ScrollController scroll;
  final Widget child;
  @override
  State<_RecuadroSeleccion> createState() => _RecuadroSeleccionState();
}

class _RecuadroSeleccionState extends State<_RecuadroSeleccion> {
  /// Para que Esc quite las marcas (pedido por el usuario): la lista toma el foco al pulsar en ella.
  final _foco = FocusNode(debugLabel: 'lista con marcas');

  @override
  void dispose() {
    _foco.dispose();
    super.dispose();
  }

  double? _inicioY; // en coordenadas del contenido (con el desplazamiento incluido)
  Offset? _inicio, _actual; // en coordenadas de la vista
  bool _activo = false;
  Set<String> _antes = {};

  double get _desp => widget.scroll.hasClients ? widget.scroll.offset : 0;

  void _abajo(PointerDownEvent ev) {
    // Si lo que tiene el foco está dentro (la lista de archivos, un nombre que se está cambiando), se deja.
    if (!_foco.hasFocus) _foco.requestFocus();
    if (ev.kind != PointerDeviceKind.mouse || ev.buttons != kPrimaryMouseButton) return;
    // En la franja de la barra de desplazamiento (a la derecha) se arrastra la barra, no un recuadro.
    final ancho = context.size?.width;
    if (ancho != null && ancho - ev.localPosition.dx <= anchoFranjaBarra) return;
    final teclado = HardwareKeyboard.instance;
    // Clic en el hueco que queda debajo de las filas: se quita la selección (como en Windows).
    if (ev.localPosition.dy + _desp >= widget.claves.length * widget.alto &&
        !teclado.isControlPressed &&
        !teclado.isShiftPressed &&
        !widget.estado.modoSeleccion) {
      if (widget.estado.marcados.isNotEmpty) widget.estado.quitarMarcas();
      if (widget.estado.entradaMarcada != null) widget.estado.marcar(null);
    }
    _inicioY = ev.localPosition.dy + _desp;
    _inicio = ev.localPosition;
    _actual = ev.localPosition;
    _activo = false;
  }

  void _mueve(PointerMoveEvent ev) {
    final y0 = _inicioY;
    if (y0 == null) return;
    _actual = ev.localPosition;
    if (!_activo) {
      if ((ev.localPosition.dy + _desp - y0).abs() < 8) return;
      _activo = true;
      // Arrastrar sin Ctrl empieza una selección nueva; con Ctrl se añade a la que había.
      final sumar =
          HardwareKeyboard.instance.isControlPressed ||
          widget.estado.modoSeleccion ||
          widget.estado.ajustes.casillasRaton;
      _antes = sumar ? {...widget.estado.marcados} : {};
    }
    // Si el ratón sale por arriba o por abajo, la lista se desplaza.
    final caja = context.size;
    if (caja != null && widget.scroll.hasClients) {
      final pos = widget.scroll.position;
      if (ev.localPosition.dy > caja.height - 10) {
        widget.scroll.jumpTo((pos.pixels + widget.alto / 2).clamp(0, pos.maxScrollExtent).toDouble());
      } else if (ev.localPosition.dy < 10) {
        widget.scroll.jumpTo((pos.pixels - widget.alto / 2).clamp(0, pos.maxScrollExtent).toDouble());
      }
    }
    final n = widget.claves.length;
    if (n == 0) return;
    final y1 = ev.localPosition.dy + _desp;
    final a = ((y0 < y1 ? y0 : y1) ~/ widget.alto).clamp(0, n - 1);
    final b = ((y0 < y1 ? y1 : y0) ~/ widget.alto).clamp(0, n - 1);
    widget.estado.fijarMarcas({..._antes, ...widget.claves.sublist(a, b + 1)});
    setState(() {});
  }

  void _arriba(PointerEvent _) {
    _inicioY = null;
    if (_activo) setState(() => _activo = false);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Rect? r;
    if (_activo && _inicioY != null && _inicio != null && _actual != null) {
      r = Rect.fromPoints(Offset(_inicio!.dx, _inicioY! - _desp), _actual!);
    }
    return Focus(
      focusNode: _foco,
      // Esc quita todas las marcas de la lista (como el hueco vacío o «Desmarcar todo»).
      onKeyEvent: (_, ev) {
        if (ev is KeyDownEvent && ev.logicalKey == LogicalKeyboardKey.escape && widget.estado.marcados.isNotEmpty) {
          widget.estado.quitarMarcas();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Listener(
        onPointerDown: _abajo,
        onPointerMove: _mueve,
        onPointerUp: _arriba,
        onPointerCancel: _arriba,
        // Botón derecho en el hueco bajo las filas (las filas tienen su propio menú): pegar aquí.
        child: GestureDetector(
          onSecondaryTapUp: (d) {
            if (d.localPosition.dy + _desp < widget.claves.length * widget.alto) return;
            menuHuecoLista(context, widget.estado, d.globalPosition);
          },
          child: Stack(
            children: [
              widget.child,
              if (r != null)
                Positioned.fromRect(
                  rect: r,
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        color: cs.primary.withValues(alpha: 0.12),
                        border: Border.all(color: cs.primary),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Casilla pequeña para marcar filas del árbol y de la lista.
class _Casilla extends StatelessWidget {
  const _Casilla({required this.marcada, required this.alCambiar});
  final bool marcada;
  final VoidCallback? alCambiar;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 26,
    height: 26,
    child: Transform.scale(
      scale: 0.85,
      child: Checkbox(
        value: marcada,
        visualDensity: VisualDensity.compact,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        onChanged: alCambiar == null ? null : (_) => alCambiar!(),
      ),
    ),
  );
}

// --- ficha rápida -------------------------------------------------------------

class FichaRapida extends StatelessWidget {
  const FichaRapida({super.key, required this.estado});
  final EstadoApp estado;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final apartados = _apartados(context);
    final etiqueta = TextStyle(fontSize: 12, color: cs.onSurfaceVariant);
    Widget dato(_Dato d) => AyudaRaton(
      mensaje: d.ayuda,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 120, maxWidth: 560),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(d.nombre, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
            SelectableText(d.valor),
          ],
        ),
      ),
    );
    // Un apartado: título y una línea por dato («Dato   valor»), en una columna estrecha; los apartados van
    // uno al lado de otro y, si no caben, debajo.
    Widget apartado(_Apartado a, double ancho) => SizedBox(
      width: ancho,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            a.titulo,
            style: TextStyle(fontWeight: FontWeight.bold, color: cs.primary, fontSize: 12.5),
          ),
          const SizedBox(height: 3),
          Table(
            columnWidths: const {0: IntrinsicColumnWidth(), 1: FlexColumnWidth()},
            defaultVerticalAlignment: TableCellVerticalAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              for (final d in a.datos)
                if (d.valor.isNotEmpty)
                  TableRow(
                    children: [
                      AyudaRaton(
                        mensaje: d.ayuda,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 12, bottom: 2),
                          child: Text(d.nombre, style: etiqueta),
                        ),
                      ),
                      AyudaRaton(
                        mensaje: d.ayuda,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: SelectableText(d.valor, style: const TextStyle(fontSize: 13)),
                        ),
                      ),
                    ],
                  ),
            ],
          ),
          if (a.extra != null) ...[const SizedBox(height: 4), a.extra!],
        ],
      ),
    );
    return Container(
      width: double.infinity,
      alignment: Alignment.topLeft,
      color: cs.surfaceContainerLowest,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: LayoutBuilder(
        builder: (context, caja) {
          // Los apartados con título se reparten el ancho (hasta 3 por línea; nunca más estrechos de 250).
          final conTitulo = apartados.where((a) => a.titulo.isNotEmpty).length;
          const hueco = 28.0;
          final porLinea = conTitulo == 0
              ? 1
              : math.max(1, math.min(conTitulo, ((caja.maxWidth + hueco) / (250 + hueco)).floor()));
          final ancho = ((caja.maxWidth - hueco * (porLinea - 1)) / porLinea).clamp(200.0, 460.0);
          return SingleChildScrollView(
            child: Wrap(
              spacing: hueco,
              runSpacing: 10,
              children: [
                for (final a in apartados)
                  if (a.datos.any((d) => d.valor.isNotEmpty) || a.extra != null)
                    a.titulo.isEmpty
                        ? Wrap(
                            spacing: 32,
                            runSpacing: 6,
                            children: [
                              for (final d in a.datos)
                                if (d.valor.isNotEmpty) dato(d),
                            ],
                          )
                        : apartado(a, ancho),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Datos de la ficha, por apartados. Una unidad lleva tres: «Disco», «Lo catalogado» y «Espacio del
  /// disco» (con barra ocupado/libre); lo demás, uno solo sin título.
  List<_Apartado> _apartados(BuildContext context) {
    final c = estado.catalogo;
    if (c == null || estado.sinSeleccion) return const [];
    final m = estado.entradaMarcada;
    final sel = estado.seleccion;
    if ((m == null || estado.ubicacion == null) && (sel is NodoUnidad || sel is NodoCarpeta)) {
      final id = switch (sel) {
        NodoUnidad(:final id) => id,
        NodoCarpeta(:final carpeta) => carpeta.unidad,
        _ => -1,
      };
      final u = estado.unidad(id);
      if (u == null) return const [];
      final soloAlgo = u.soloCarpetas.isNotEmpty;
      return [
        _Apartado(tr('Disco'), [
          _Dato(
            tr('Unidad'),
            u.nombre,
            esTactil(context)
                ? tr('Nombre con el que ves la unidad en el catálogo (mantener pulsado → Cambiar nombre…).')
                : tr('Nombre con el que ves la unidad en el catálogo (lo puedes cambiar con F2).'),
          ),
          _Dato(tr('Soporte'), u.clase, tr('Tipo de disco: disco duro, pendrive, CD, DVD, Blu-ray…')),
          _Dato(tr('Etiqueta'), u.etiqueta, tr('Nombre que tiene el disco en Windows (la etiqueta del volumen).')),
          _Dato(
            tr('Número de serie'),
            u.serie,
            tr('Número de serie del volumen: así se reconoce el disco al conectarlo, aunque cambie de letra.'),
          ),
          _Dato(tr('Sistema de archivos'), u.sistemaArchivos, tr('Formato del disco: NTFS, FAT32, exFAT, CDFS, UDF…')),
          _Dato(tr('Ubicación'), u.ubicacion, tr('Dónde guardas el disco (se elige en Préstamos y ubicaciones).')),
          _Dato(tr('Código'), u.codigo, tr('Código que le has puesto al disco.')),
          _Dato(tr('Nombre alternativo'), u.alias, tr('Otro nombre con el que también se encuentra al buscar.')),
          _Dato(
            tr('Valoración'),
            estrellasTexto(u.valoracion),
            esTactil(context)
                ? tr('Estrellas que le has dado (mantener pulsado → Valoración).')
                : tr('Estrellas que le has dado (botón derecho → Valoración).'),
          ),
          _Dato(
            tr('Etiquetas'),
            nombresEtiquetas(estado.sesion, u.etiquetas),
            esTactil(context)
                ? tr('Etiquetas que le has puesto (mantener pulsado → Etiquetas).')
                : tr('Etiquetas que le has puesto (botón derecho → Etiquetas).'),
          ),
          _Dato(tr('Notas'), u.notas, tr('Tus notas sobre esta unidad (en Propiedades).')),
        ]),
        _Apartado(tr('Lo catalogado'), [
          // Con solo algunas carpetas no se pone «Unidad completa» (se contradecía con la línea siguiente).
          if (!soloAlgo || u.rutaOrigen.isNotEmpty)
            _Dato(
              tr('Qué se leyó'),
              u.rutaOrigen.isEmpty ? tr('Toda la unidad') : u.rutaOrigen,
              tr('Parte del disco que está en el catálogo: toda la unidad o solo una carpeta suya.'),
            ),
          if (soloAlgo)
            _Dato(
              tr('Solo las carpetas'),
              u.soloCarpetas.join(', '),
              tr(
                'Al añadirla elegiste solo estas carpetas (cada una con todo su contenido). «Actualizar» relee solo ellas.',
              ),
            ),
          _Dato(
            tr('Contenido'),
            tr('{x} en {x2}', {
              'x': cuenta(u.archivos, 'archivo', 'archivos'),
              'x2': cuenta(u.carpetas, 'carpeta', 'carpetas'),
            }),
            tr('Archivos y carpetas que hay en el catálogo de esta unidad.'),
          ),
          _Dato(
            tr('Tamaño de lo leído'),
            u.usado > 0 ? tamanoLegible(u.usado) : '',
            tr('Lo que ocupan todos los archivos catalogados de esta unidad.'),
          ),
          _Dato(tr('Añadida el'), fechaIsoLegible(u.catalogada), tr('Cuándo se añadió esta unidad al catálogo.')),
          _Dato(
            tr('Actualizada el'),
            u.modificada.isNotEmpty && u.modificada != u.catalogada ? fechaIsoLegible(u.modificada) : '',
            tr('La última vez que se actualizó (se volvió a leer el disco).'),
          ),
        ]),
        if (u.capacidad > 0 || u.libre > 0)
          _Apartado(tr('Espacio del disco'), [
            _Dato(tr('Capacidad'), u.capacidad > 0 ? tamanoLegible(u.capacidad) : '', tr('Tamaño total del disco.')),
            _Dato(
              tr('Ocupado'),
              u.capacidad > 0 ? tamanoLegible((u.capacidad - u.libre).clamp(0, u.capacidad)) : '',
              tr('Lo que estaba ocupado en el disco la última vez que se leyó (todo el disco, no solo lo catalogado).'),
            ),
            _Dato(
              tr('Libre'),
              u.libre > 0 ? tamanoLegible(u.libre) : '',
              tr('Espacio libre del disco la última vez que se leyó.'),
            ),
          ], extra: u.capacidad > 0 ? _BarraEspacio(capacidad: u.capacidad, libre: u.libre) : null),
      ];
    }
    return [
      _Apartado('', [for (final (k, v) in _datos()) _Dato(k, v, '')]),
    ];
  }

  List<(String, String)> _datos() {
    final c = estado.catalogo;
    if (c == null) return const [];
    final m = estado.entradaMarcada;
    final ubic = estado.ubicacion;
    if (m != null && ubic != null) {
      return [
        (tr('Nombre'), m.nombre),
        (tr('Ruta'), c.rutaDe(m.id)),
        (tr('Tipo'), m.tipo),
        if (!(m.esCarpeta && m.tamano == 0))
          (
            tr('Tamaño'),
            tr('{tamano} ({tamano2} bytes)', {'tamano': tamanoLegible(m.tamano), 'tamano2': miles(m.tamano)}),
          ),
        (tr('Fecha'), fechaLegible(m.fecha)),
      ];
    }
    switch (estado.seleccion) {
      case NodoGrupo(:final id):
        final g = estado.grupo(id);
        if (g == null) return const [];
        final us = estado.unidadesDeGrupo(id, conSubgrupos: true);
        return [
          (tr('Grupo'), g.nombre),
          (tr('Unidades'), miles(us.length)),
          (tr('Archivos'), miles(us.fold(0, (s, u) => s + u.archivos))),
          (tr('Tamaño'), tamanoLegible(us.fold(0, (s, u) => s + u.usado))),
          (tr('Descripción'), g.descripcion),
        ];
      default:
        final s = estado.estadisticas;
        return [
          (tr('Catálogo'), rutaVisible(c.ruta)),
          (tr('Grupos'), miles(s.grupos)),
          (tr('Unidades'), miles(s.unidades)),
          (tr('Carpetas'), miles(s.carpetas)),
          (tr('Archivos'), miles(s.archivos)),
          (tr('Tamaño total'), tamanoLegible(s.bytes)),
        ];
    }
  }
}

class _Dato {
  const _Dato(this.nombre, this.valor, this.ayuda);
  final String nombre, valor, ayuda;
}

class _Apartado {
  const _Apartado(this.titulo, this.datos, {this.extra});
  final String titulo;
  final List<_Dato> datos;
  final Widget? extra;
}

/// Barra del espacio del disco: ocupado (en color) y libre, con el porcentaje.
class _BarraEspacio extends StatelessWidget {
  const _BarraEspacio({required this.capacidad, required this.libre});
  final int capacidad, libre;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ocupado = (capacidad - libre).clamp(0, capacidad);
    final f = capacidad == 0 ? 0.0 : ocupado / capacidad;
    final casiLleno = f >= 0.9;
    return AyudaRaton(
      mensaje: tr('Ocupado: {ocupado} ({x} %). Libre: {libre}.', {
        'ocupado': tamanoLegible(ocupado),
        'x': (f * 100).round(),
        'libre': tamanoLegible(libre),
      }),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Se encoge si no cabe (lista muy estrecha) en vez de salirse por el borde.
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 160),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: f,
                  minHeight: 10,
                  color: casiLleno ? cs.error : cs.primary,
                  backgroundColor: cs.surfaceContainerHighest,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              tr('{x} % ocupado', {'x': (f * 100).round()}),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}
