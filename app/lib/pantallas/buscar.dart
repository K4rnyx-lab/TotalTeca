// TotalTeca 2026 – módulo Buscar: opciones a la izquierda, resultados en el
// centro y botón de acción grande debajo.

import 'chip_marca.dart';
import 'divisor.dart';

import 'package:totalteca/pantallas/dialogo_movible.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../estado.dart';
import '../nucleo/modelos.dart';
import '../util/ayuda_raton.dart';
import '../util/busquedas_guardadas.dart';
import '../util/coincide_nombre.dart';
import '../util/formato.dart';
import '../util/tactil.dart';
import 'acciones.dart';
import 'adaptable.dart';
import 'ayuda.dart';
import 'catalogo_vista.dart' show ayudaEntrada;
import 'iconos.dart';
import 'marcas.dart';
import 'menus.dart';
import 'propiedades.dart';
import 'tabla.dart';
import 'tutorial.dart';
import 'ventana.dart' show antesDeEsc;
import 'emoji.dart';
import '../idioma/idioma.dart';

/// «Todos» en Buscar: tope de seguridad (con 2,6 millones de archivos, 500.000 resultados son unos 3 s y 1 GB
/// de memoria; un millón, el doble). CD Bank los enseña todos; aquí, todos hasta este número.
const limiteTodos = 500000;
const limitesBuscar = [200, 1000, 5000, 20000, 100000, limiteTodos];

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
  AmbitoBusqueda _ambito = AmbitoBusqueda.todo;
  int? _unidad;
  int _que = 0;
  late int _limite = limitesBuscar.contains(e.ajustes.limiteBuscar) ? e.ajustes.limiteBuscar : 1000;

  /// Máximo con el que se hizo la última búsqueda: «Ver todos» vale solo para esa (n266: luego no había forma
  /// de volver a los primeros); las siguientes usan [_limite], el de «Mostrar como máximo».
  late int _limiteUsado = _limite;

  /// En la última búsqueda algún catálogo tenía más resultados que el máximo (salen sus primeros).
  late bool _recortado = (e.resultados?.length ?? 0) >= _limiteUsado;
  String _unidadTamano = 'MB';
  final Set<String> _categorias = {};

  /// Solo lo que lleve todas estas etiquetas propias, y al menos estas estrellas (0 = da igual).
  final Set<int> _etiquetas = {};
  int _valoracionMin = 0;
  int _elegido = -1;
  final _scroll = ScrollController();
  final _menuGuardadas = MenuController();

  EstadoApp get e => widget.estado;

  @override
  void initState() {
    super.initState();
    antesDeEsc = _cerrarHistorialConEsc;
    final u = e.ubicacion;
    _unidad = u?.unidad;
    // En Android no: el teclado salía solo cada vez que se entraba en Buscar y tapaba la pantalla (P600, APK 8).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !esTactil(context)) _focoConsulta.requestFocus();
      // Tras reabrir TotalTeca, la última búsqueda vuelve con sus resultados (pedido por el usuario, portable n283).
      final ultima = e.ajustes.ultimaBusqueda;
      if (mounted &&
          !e.ultimaBusquedaRepetida &&
          ultima != null &&
          e.resultados == null &&
          e.catalogo != null &&
          !e.sesion.rapida) {
        e.ultimaBusquedaRepetida = true;
        _aplicar(ultima);
      }
    });
    // La lista de últimas búsquedas sale al entrar en la barra y se va al salir de ella.
    _focoConsulta.addListener(() {
      if (_focoConsulta.hasFocus) {
        _mostrarHistorial();
      } else {
        _historial.hide();
        _todas = false;
      }
    });
  }

  /// La lista se abrió con la flecha ▾: salen todas, aunque haya algo escrito (como en el Explorador).
  bool _todas = false;

  /// Últimas búsquedas que encajan con lo escrito (todas si no hay nada escrito o se pulsó ▾).
  List<String> get _sugeridas {
    if (_todas) return e.ajustes.busquedas;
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
          // Alto disponible bajo la barra: la lista nunca pasa del borde inferior de la ventana.
          final campoCaja = this.context.findRenderObject() as RenderBox?;
          final abajo = campoCaja == null || !campoCaja.attached
              ? 200.0
              : campoCaja.localToGlobal(Offset.zero).dy + (_enlace.leaderSize?.height ?? 56) + 12;
          final altoMax = (MediaQuery.sizeOf(context).height - abajo - 8).clamp(120.0, 420.0);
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
                    constraints: BoxConstraints(maxHeight: altoMax),
                    child: ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
                          child: Text(
                            tr('Búsquedas recientes ({length})', {'length': lista.length}),
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                        ),
                        for (final b in lista)
                          ListTile(
                            dense: true,
                            leading: const Icono(Icons.history, size: 18),
                            title: Text(b, overflow: TextOverflow.ellipsis),
                            onTap: () {
                              _historial.hide();
                              _consulta.text = b;
                              _buscar();
                            },
                            trailing: IconButton(
                              tooltip: tr('Quitar esta búsqueda de la lista'),
                              iconSize: 18,
                              visualDensity: VisualDensity.compact,
                              color: c.onSurfaceVariant,
                              icon: const Icono(Icons.close),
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
                              tr('Borrar el historial de búsquedas'),
                              tr(
                                '¿Borrar las {length} búsquedas recientes?\n\n'
                                'Solo se borra la lista; los catálogos no cambian.',
                                {'length': e.ajustes.busquedas.length},
                              ),
                              si: tr('Borrar'),
                            );
                            if (ok) setState(() => e.ajustes.busquedas = []);
                            if (ok) e.ajustes.guardar();
                          },
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                            child: Text(
                              tr('Borrar el historial de búsquedas'),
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

  /// La búsqueda tal como está ahora en pantalla, con el nombre dado.
  BusquedaGuardada _actual(String nombre) => BusquedaGuardada(
    nombre: nombre,
    texto: _consulta.text.trim(),
    ambito: _ambito,
    unidad: _ambito == AmbitoBusqueda.unidad ? e.unidad(_unidad ?? -1)?.nombre ?? '' : '',
    que: _que,
    categorias: [
      for (final c in categorias.keys)
        if (_categorias.contains(c)) c,
    ],
    extensiones: _extensiones.text.trim(),
    tamanoMin: _min.text.trim(),
    tamanoMax: _max.text.trim(),
    unidadTamano: _unidadTamano,
    limite: _limite,
    etiquetas: [
      for (final id in _etiquetas)
        if (e.sesion.etiqueta(id) case final t?) t.nombre,
    ],
    valoracionMin: _valoracionMin,
  );

  bool get _hayAlgoQueBuscar =>
      _consulta.text.trim().isNotEmpty ||
      _categorias.isNotEmpty ||
      _extensiones.text.trim().isNotEmpty ||
      _min.text.trim().isNotEmpty ||
      _max.text.trim().isNotEmpty ||
      _etiquetas.isNotEmpty ||
      _valoracionMin > 0;

  void _aviso(String t) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t)));

  /// Rellena el texto y todos los filtros con los de [b] y busca.
  void _aplicar(BusquedaGuardada b) {
    _historial.hide();
    String? nota;
    setState(() {
      _consulta.text = b.texto;
      _extensiones.text = b.extensiones;
      _min.text = b.tamanoMin;
      _max.text = b.tamanoMax;
      _unidadTamano = b.unidadTamano;
      _que = b.que;
      _limite = limitesBuscar.contains(b.limite) ? b.limite : 1000;
      _categorias
        ..clear()
        ..addAll(b.categorias.where(categorias.containsKey));
      _valoracionMin = b.valoracionMin;
      _etiquetas.clear();
      final faltan = <String>[];
      for (final n in b.etiquetas) {
        final t = e.sesion.etiquetas.where((t) => t.nombre.toLowerCase() == n.toLowerCase()).firstOrNull;
        t == null ? faltan.add(n) : _etiquetas.add(t.id);
      }
      if (faltan.isNotEmpty) {
        nota = tr('Este catálogo no tiene la etiqueta {x}: se busca sin ella.', {
          'x': faltan.map((n) => comillas(n)).join(', '),
        });
      }
      _ambito = b.ambito;
      if (b.ambito == AmbitoBusqueda.unidad) {
        final u = e.unidades.where((u) => u.nombre.toLowerCase() == b.unidad.toLowerCase()).firstOrNull;
        if (u == null) {
          _ambito = AmbitoBusqueda.todo;
          nota = tr('La unidad «{unidad}» no está en este catálogo: se busca en todo el catálogo.', {
            'unidad': b.unidad,
          });
        } else {
          _unidad = u.id;
        }
      } else if (b.ambito == AmbitoBusqueda.carpeta && e.ubicacion?.carpeta == null) {
        _ambito = AmbitoBusqueda.todo;
        nota = tr('No hay ninguna carpeta abierta: se busca en todo el catálogo.');
      }
    });
    _buscar().then((_) {
      if (nota != null && mounted) _aviso(nota!);
    });
  }

  /// Pide un nombre (con [actual] escrito) para guardar o renombrar una búsqueda.
  Future<String?> _pedirNombre(String titulo, String actual, String boton) async {
    final ctl = TextEditingController(text: actual)
      ..selection = TextSelection(baseOffset: 0, extentOffset: actual.length);
    final n = await mostrarDialogo<String>(
      context: context,
      builder: (d) => AlertDialog(
        scrollable: true,
        title: Text(titulo),
        content: SizedBox(
          width: 380,
          child: TextField(
            controller: ctl,
            autofocus: true,
            decoration: InputDecoration(labelText: tr('Nombre'), hintText: tr('Por ejemplo: Películas grandes')),
            onSubmitted: (v) => Navigator.pop(d, v),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('Cancelar'))),
          FilledButton(onPressed: () => Navigator.pop(d, ctl.text), child: Text(boton)),
        ],
      ),
    );
    final t = n?.trim() ?? '';
    return t.isEmpty ? null : t;
  }

  /// Si ya hay otra búsqueda con ese nombre, pregunta si reemplazarla.
  Future<bool> _puedeUsarNombre(String nombre, {BusquedaGuardada? salvo}) async {
    final i = indiceBusqueda(e.ajustes.busquedasGuardadas, nombre);
    if (i < 0 || identical(e.ajustes.busquedasGuardadas[i], salvo)) return true;
    return confirmar(
      context,
      tr('Reemplazar búsqueda guardada'),
      tr(
        'Ya hay una búsqueda guardada que se llama «{x}».\n\n'
        '¿Reemplazarla por esta?',
        {'x': e.ajustes.busquedasGuardadas[i].nombre},
      ),
      si: tr('Reemplazar'),
    );
  }

  Future<void> _guardarBusqueda() async {
    if (!_hayAlgoQueBuscar) {
      _aviso(tr('No hay nada que guardar: escribe qué buscar, o elige una categoría, extensiones o un tamaño.'));
      return;
    }
    final nombre = await _pedirNombre(tr('Guardar búsqueda'), _consulta.text.trim(), tr('Guardar'));
    if (nombre == null || !mounted || !await _puedeUsarNombre(nombre)) return;
    setState(() => e.ajustes.busquedasGuardadas = conBusqueda(e.ajustes.busquedasGuardadas, _actual(nombre)));
    e.ajustes.guardar();
    if (mounted) _aviso(tr('Búsqueda guardada como «{nombre}».', {'nombre': nombre}));
  }

  Future<void> _renombrarBusqueda(BusquedaGuardada b) async {
    final nombre = await _pedirNombre(tr('Cambiar nombre'), b.nombre, tr('Aceptar'));
    if (nombre == null || nombre == b.nombre || !mounted || !await _puedeUsarNombre(nombre, salvo: b)) return;
    setState(() {
      final sinOtra = [
        for (final x in e.ajustes.busquedasGuardadas)
          if (identical(x, b) || x.nombre.toLowerCase() != nombre.toLowerCase()) x,
      ];
      e.ajustes.busquedasGuardadas = [for (final x in sinOtra) identical(x, b) ? b.conNombre(nombre) : x];
    });
    e.ajustes.guardar();
  }

  Future<void> _eliminarBusqueda(BusquedaGuardada b) async {
    final ok = await confirmar(
      context,
      tr('Eliminar búsqueda guardada'),
      tr('¿Eliminar la búsqueda guardada «{nombre}»?\n\nSolo se quita de la lista; los catálogos no cambian.', {
        'nombre': b.nombre,
      }),
      si: tr('Eliminar'),
    );
    if (!ok || !mounted) return;
    setState(() => e.ajustes.busquedasGuardadas = [...e.ajustes.busquedasGuardadas]..remove(b));
    e.ajustes.guardar();
  }

  /// Botón «Búsquedas guardadas» (menú: un clic aplica; lápiz cambia el nombre; papelera
  /// elimina) y botón «Guardar búsqueda».
  Widget _guardadas(BuildContext context) {
    final lista = e.ajustes.busquedasGuardadas;
    void cerrarY(VoidCallback f) {
      _menuGuardadas.close();
      f();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MenuAnchor(
          controller: _menuGuardadas,
          menuChildren: [
            if (lista.isEmpty) MenuItemButton(child: Text(tr('Aún no hay búsquedas guardadas'))),
            for (final b in lista)
              MenuItemButton(
                leadingIcon: const Icono(Icons.bookmark_outline),
                onPressed: () => _aplicar(b),
                trailingIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: tr('Cambiar nombre'),
                      iconSize: 18,
                      visualDensity: VisualDensity.compact,
                      icon: const Icono(Icons.edit_outlined),
                      onPressed: () => cerrarY(() => _renombrarBusqueda(b)),
                    ),
                    IconButton(
                      tooltip: tr('Eliminar'),
                      iconSize: 18,
                      visualDensity: VisualDensity.compact,
                      icon: const Icono(Icons.delete_outline),
                      onPressed: () => cerrarY(() => _eliminarBusqueda(b)),
                    ),
                  ],
                ),
                child: AyudaRaton(
                  mensaje: tr('{resumen}\n\nClic: aplicar y buscar', {'resumen': b.resumen}),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 160, maxWidth: 320),
                    child: Text(b.nombre, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ),
          ],
          builder: (context, ctl, _) => OutlinedButton.icon(
            onPressed: () => ctl.isOpen ? ctl.close() : ctl.open(),
            icon: const Icono(Icons.bookmarks_outlined),
            label: Row(
              children: [
                Expanded(
                  child: Text(
                    lista.isEmpty
                        ? tr('Búsquedas guardadas')
                        : tr('Búsquedas guardadas ({length})', {'length': lista.length}),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Icono(Icons.arrow_drop_down),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: e.tarea == null ? _guardarBusqueda : null,
          icon: const Icono(Icons.bookmark_add_outlined),
          label: Text(tr('Guardar búsqueda…')),
        ),
      ],
    );
  }

  /// Esc con el historial abierto lo cierra (sin borrar lo escrito); si no, la ventana vuelve al catálogo.
  bool _cerrarHistorialConEsc() {
    if (!_historial.isShowing) return false;
    _historial.hide();
    return true;
  }

  @override
  void dispose() {
    if (antesDeEsc == _cerrarHistorialConEsc) antesDeEsc = null;
    for (final c in [_consulta, _extensiones, _min, _max]) {
      c.dispose();
    }
    _focoConsulta.dispose();
    _scroll.dispose();
    _plegarOpciones.dispose();
    super.dispose();
  }

  int? _bytes(String t) {
    final v = double.tryParse(enIngles ? t.trim().replaceAll(',', '') : t.trim().replaceAll(',', '.'));
    if (v == null || v < 0) return null;
    const f = {'KB': 1000, 'MB': 1000000, 'GB': 1000000000}; // decimales, como en pantalla e informes
    return (v * f[_unidadTamano]!).round();
  }

  void _ponerLimite(int n) {
    setState(() => _limite = n);
    e.ajustes
      ..limiteBuscar = n
      ..guardar();
  }

  /// Pliega las opciones del móvil al buscar.
  final _plegarOpciones = ValueNotifier<int>(0);

  Future<void> _buscar({int? limite}) async {
    _plegarOpciones.value++;
    final c = e.catalogo;
    final maximo = limite ?? _limite;
    final texto = _consulta.text.trim();
    if (c == null) return;
    // Categorías: sus extensiones. El campo «Extensiones o nombres» va tal cual al núcleo, que lo entiende
    // como en Windows (mp3, *.mp3, *.mp?, queen*.flac, -*.tmp); vale lo de las categorías o lo del campo.
    final exts = {for (final cat in _categorias) ...categorias[cat]!};
    final archivos = _extensiones.text.trim();
    // Etiquetas que ya no existen (eliminadas en «Gestionar etiquetas…») no cuentan.
    _etiquetas.removeWhere((id) => e.sesion.etiqueta(id) == null);
    if (texto.isEmpty &&
        exts.isEmpty &&
        archivos.isEmpty &&
        _min.text.trim().isEmpty &&
        _max.text.trim().isEmpty &&
        _etiquetas.isEmpty &&
        _valoracionMin == 0) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              tr('Escribe qué buscar, o elige una categoría, extensiones, un tamaño, etiquetas o estrellas.'),
            ),
          ),
        );
      return;
    }
    final ubic = e.ubicacion;
    final todos = e.buscarEnTodosAhora;
    // Con todos los catálogos abiertos, «Una unidad» y «Dentro de la carpeta abierta» no valen (son de uno).
    final ambito = todos ? AmbitoBusqueda.todo : _ambito;
    final sesiones = todos ? [...e.sesiones] : [e.sesion];
    try {
      final r = <Entrada>[];
      var recortado = false;
      for (final s in sesiones) {
        final cs = s.catalogo;
        if (cs == null) continue;
        // Recién abierto un catálogo, su índice de búsqueda se prepara aparte: se espera aquí, avisando.
        if (cs.preparandoBusqueda) await e.enTarea(tr('Preparando la búsqueda…'), cs.esperarIndice);
        // Unidades y grupos por su nombre (pedido por el usuario el 28/12/2026): primero, como las carpetas.
        if (ambito == AmbitoBusqueda.todo &&
            _que != 1 &&
            (texto.isNotEmpty || archivos.isNotEmpty) &&
            !tienePatronesDeArchivo(texto) &&
            exts.isEmpty &&
            _bytes(_min.text) == null &&
            _bytes(_max.text) == null) {
          // Lo de la barra y lo del campo «Extensiones o nombres», si lo hay, a la vez.
          bool cumple(String nombre) =>
              (texto.isEmpty || coincideConsulta(texto, nombre)) &&
              (archivos.isEmpty || coincideCampoNombres(archivos, nombre));
          for (final g in s.grupos) {
            if (_etiquetas.isEmpty && _valoracionMin == 0 && cumple(g.nombre)) {
              r.add(EstadoApp.contenedorDeGrupo(s, g)..sesion = s);
            }
          }
          for (final u in s.unidades) {
            if (u.valoracion >= _valoracionMin &&
                _etiquetas.every(u.etiquetas.contains) &&
                (cumple(u.nombre) || u.alias.isNotEmpty && cumple(u.alias))) {
              r.add(EstadoApp.contenedorDeUnidad(s, u)..sesion = s);
            }
          }
        }
        final hallados = await e.enTarea(
          tr('Buscando…'),
          () => cs.buscar(
            texto,
            unidad: ambito == AmbitoBusqueda.unidad ? _unidad : null,
            dentroDe: ambito == AmbitoBusqueda.carpeta ? ubic?.carpeta?.id : null,
            extensiones: exts.isEmpty ? null : exts.join(','),
            archivos: archivos,
            que: _que,
            limite: maximo,
            tamanoMin: _bytes(_min.text),
            tamanoMax: _bytes(_max.text),
            etiquetas: _etiquetas.toList(),
            valoracionMin: _valoracionMin,
          ),
        );
        for (final x in hallados) {
          x.sesion = s;
        }
        if (hallados.length >= maximo) recortado = true;
        r.addAll(hallados);
      }
      // La sesión rápida no deja rastro: sus búsquedas no van al historial.
      if (!e.sesion.rapida) {
        e
          ..ultimaBusquedaRepetida = true
          ..ajustes.ultimaBusqueda = _actual('última')
          ..ajustes.anotarBusqueda(texto)
          ..ajustes.guardar();
      }
      _historial.hide();
      setState(() {
        _limiteUsado = maximo;
        _recortado = recortado;
        e.consulta = texto;
        e.resultados = r;
        _elegido = r.isEmpty ? -1 : 0;
      });
      if (_scroll.hasClients) _scroll.jumpTo(0);
    } catch (err) {
      if (mounted) await mostrarError(context, err);
    }
  }

  SesionCatalogo _sesionDe(Entrada x) => x.sesion is SesionCatalogo ? x.sesion as SesionCatalogo : e.sesion;

  Nodo _nodo(Entrada x) => x.clase == ClaseResultado.unidad ? NodoUnidad(x.id) : NodoGrupo(x.id);

  IconData _icono(Entrada x) => switch (x.clase) {
    ClaseResultado.grupo => Icons.folder_special_outlined,
    ClaseResultado.unidad => iconoSoporte(_sesionDe(x).unidad(x.id)?.tipoSoporte ?? 0),
    ClaseResultado.entrada => iconoEntrada(x),
  };

  Color? _colorIcono(BuildContext context, Entrada x) => switch (x.clase) {
    ClaseResultado.grupo => Theme.of(context).colorScheme.primary,
    ClaseResultado.unidad => colorSoporte(context, _sesionDe(x).unidad(x.id)?.tipoSoporte ?? 0),
    ClaseResultado.entrada => colorIcono(context, x),
  };

  String _tipoUnidad(Entrada x) {
    final t = _sesionDe(x).unidad(x.id)?.tipoSoporte ?? 0;
    return t == 0 ? tr('Unidad') : tr('Unidad · {soporte}', {'soporte': nombreSoporte(t)});
  }

  String _ayudaContenedor(Entrada x) => [
    x.nombre,
    if (x.dondeEsta.isNotEmpty) tr('En: {grupo}', {'grupo': x.dondeEsta}),
    if (e.buscarEnTodosAhora) tr('Catálogo: {nombre}', {'nombre': e.nombreSesion(_sesionDe(x))}),
  ].join('\n');

  void _propiedades(Entrada x) {
    _alCatalogoDe(x);
    x.esContenedor ? mostrarPropiedadesNodo(context, e, _nodo(x)) : mostrarPropiedadesEntrada(context, e, x);
  }

  void _eliminar(Entrada x) {
    _alCatalogoDe(x);
    x.esContenedor ? eliminarNodo(context, e, _nodo(x)) : eliminarEntrada(context, e, x);
  }

  void _renombrar(Entrada x) {
    _alCatalogoDe(x);
    x.esContenedor ? renombrarNodo(context, e, _nodo(x)) : renombrarEntrada(context, e, x);
  }

  void _menu(Entrada x, Offset pos) {
    _alCatalogoDe(x);
    x.esContenedor ? menuNodo(context, e, _nodo(x), pos) : menuEntrada(context, e, x, pos, enBusqueda: true);
  }

  /// Pasa al catálogo de [x] si es otro de los abiertos (resultados de todos los catálogos).
  void _alCatalogoDe(Entrada x) {
    final s = x.sesion;
    if (s is SesionCatalogo && !identical(s, e.sesion) && e.sesiones.contains(s)) e.activar(s);
  }

  Future<void> _irA(Entrada x) async {
    _alCatalogoDe(x);
    final c = e.catalogo!;
    try {
      if (x.clase == ClaseResultado.unidad) {
        e.irA(x.id, null);
      } else if (x.clase == ClaseResultado.grupo) {
        e.irAGrupo(x.id);
      } else if (x.esCarpeta) {
        e.irA(x.unidad, x);
      } else {
        e.irA(x.unidad, x.padre == null ? null : c.entrada(x.padre!), marcar: x);
      }
    } catch (err) {
      if (mounted) await mostrarError(context, err);
    }
  }

  /// Título de un grupo de botones con «Desmarcar todas» a la derecha (pedido por el usuario el 24/12/2026: volver
  /// a elegir desde cero). [desmarcar] null = no hay nada marcado.
  Widget _tituloConDesmarcar(BuildContext context, String titulo, VoidCallback? desmarcar, Key clave) => Row(
    children: [
      Expanded(child: Text(titulo, style: Theme.of(context).textTheme.titleSmall)),
      TextButton(
        key: clave,
        onPressed: desmarcar,
        style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
        child: Text(tr('Desmarcar todas')),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ubic = e.ubicacion;
    final carpetaActual = ubic?.carpeta;
    final libre = e.tarea == null;
    final todos = e.buscarEnTodosAhora;
    return DosPaneles(
      ajustes: e.ajustes,
      clave: 'buscar_filtros',
      plegableEnMovil: tr('Opciones de búsqueda'),
      plegar: _plegarOpciones,
      tamano: 330,
      minimo: 220,
      minimoResto: 300,
      primero: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _guardadas(context),
          const SizedBox(height: 16),
          Text(tr('Dónde buscar'), style: Theme.of(context).textTheme.titleSmall),
          // Con varios catálogos abiertos: en todos o en uno (pedido por el usuario el 28/12/2026).
          if (e.sesiones.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 4),
              child: DropdownButton<SesionCatalogo?>(
                key: const ValueKey('buscar-catalogo'),
                isExpanded: true,
                value: todos ? null : e.sesion,
                items: [
                  DropdownMenuItem(
                    value: null,
                    child: Text(
                      tr('Todos los catálogos abiertos ({n})', {'n': e.sesiones.length}),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  for (final s in e.sesiones)
                    DropdownMenuItem(
                      value: s,
                      child: Text(
                        tr('Catálogo: {nombre}', {'nombre': e.nombreSesion(s)}),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: libre
                    ? (v) {
                        e.buscarEn(v);
                        setState(() {
                          _elegido = -1;
                          if (v != null && e.unidad(_unidad ?? -1) == null) _unidad = null;
                        });
                      }
                    : null,
              ),
            ),
          RadioGroup<AmbitoBusqueda>(
            groupValue: todos ? AmbitoBusqueda.todo : _ambito,
            onChanged: (v) => setState(() => _ambito = v ?? AmbitoBusqueda.todo),
            child: Column(
              children: [
                RadioListTile(
                  dense: true,
                  value: AmbitoBusqueda.todo,
                  title: Text(todos ? tr('Todo') : tr('Todo el catálogo')),
                ),
                RadioListTile(
                  dense: true,
                  value: AmbitoBusqueda.unidad,
                  enabled: !todos && e.unidades.isNotEmpty,
                  title: DropdownButton<int>(
                    isExpanded: true,
                    value: e.unidad(_unidad ?? -1) == null ? null : _unidad,
                    hint: Text(tr('Una unidad')),
                    // Una línea con «…»: un nombre largo partía en dos la fila del botón (portable n281).
                    items: [
                      for (final u in e.unidades)
                        DropdownMenuItem(
                          value: u.id,
                          child: Text(u.nombre, maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: todos
                        ? null
                        : (v) => setState(() {
                            _unidad = v;
                            _ambito = AmbitoBusqueda.unidad;
                          }),
                  ),
                ),
                RadioListTile(
                  dense: true,
                  value: AmbitoBusqueda.carpeta,
                  enabled: !todos && carpetaActual != null,
                  title: Text(tr('Dentro de la carpeta abierta')),
                  subtitle: Text(
                    carpetaActual == null
                        ? tr('Abre una carpeta en el catálogo para usar esta opción')
                        : e.catalogo!.rutaDe(carpetaActual.id),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(tr('Qué buscar'), style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 6),
          // En un panel estrecho (móvil), se desplaza de lado en lugar de salirse.
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedButton<int>(
              // Sin la ✓: así no cambia de ancho al elegir; lo elegido se ve por el color.
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: 0, label: Text(tr('Todo'))),
                ButtonSegment(value: 1, label: Text(tr('Archivos'))),
                ButtonSegment(value: 2, label: Text(tr('Carpetas'))),
              ],
              selected: {_que},
              onSelectionChanged: (s) => setState(() => _que = s.first),
            ),
          ),
          const SizedBox(height: 16),
          _tituloConDesmarcar(
            context,
            tr('Categorías'),
            _categorias.isEmpty ? null : () => setState(_categorias.clear),
            const ValueKey('desmarcar-categorias'),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final cat in categorias.keys)
                ChipMarca(
                  label: Text(tr(cat)),
                  selected: _categorias.contains(cat),
                  onSelected: (s) => setState(() => s ? _categorias.add(cat) : _categorias.remove(cat)),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('buscar-extensiones'),
            controller: _extensiones,
            decoration: InputDecoration(
              labelText: tr('Extensiones o nombres'),
              hintText: tr('*.mp3, flac, -*.tmp'),
              helperText: tr('Como en Windows: * = cualquier texto, ? = una letra, - delante = excepto'),
              helperMaxLines: 2,
            ),
            onSubmitted: (_) => _buscar(),
          ),
          const SizedBox(height: 16),
          Text(tr('Tamaño'), style: Theme.of(context).textTheme.titleSmall),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _min,
                  decoration: InputDecoration(labelText: tr('Desde')),
                  keyboardType: TextInputType.number,
                  onSubmitted: (_) => _buscar(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _max,
                  decoration: InputDecoration(labelText: tr('Hasta')),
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
          _tituloConDesmarcar(
            context,
            tr('Etiquetas'),
            _etiquetas.isEmpty ? null : () => setState(_etiquetas.clear),
            const ValueKey('desmarcar-etiquetas'),
          ),
          const SizedBox(height: 6),
          if (e.sesion.etiquetas.isEmpty)
            Text(
              esTactil(context)
                  ? tr('Aún no hay etiquetas. Ponlas manteniendo pulsadas unidades, carpetas y archivos.')
                  : tr('Aún no hay etiquetas. Ponlas con el botón derecho en unidades, carpetas y archivos.'),
              style: TextStyle(color: cs.onSurfaceVariant),
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in e.sesion.etiquetas)
                  ChipMarca(
                    avatar: CircleAvatar(backgroundColor: colorDeEtiqueta(context, t), radius: 6),
                    label: Text(t.nombre),
                    tooltip: tr('Solo lo que lleve esta etiqueta (si eliges varias, todas)'),
                    selected: _etiquetas.contains(t.id),
                    onSelected: (s) => setState(() => s ? _etiquetas.add(t.id) : _etiquetas.remove(t.id)),
                  ),
              ],
            ),
          const SizedBox(height: 16),
          Text(tr('Valoración'), style: Theme.of(context).textTheme.titleSmall),
          DropdownButton<int>(
            isExpanded: true,
            value: _valoracionMin,
            items: [
              DropdownMenuItem(value: 0, child: Text(tr('Con o sin estrellas'))),
              for (var n = 1; n <= 5; n++)
                DropdownMenuItem(
                  value: n,
                  child: Row(
                    children: [
                      Estrellas(valor: n, tamano: 16),
                      const SizedBox(width: 8),
                      Text(n == 5 ? tr('5 estrellas') : tr('o más')),
                    ],
                  ),
                ),
            ],
            onChanged: (v) => setState(() => _valoracionMin = v ?? 0),
          ),
          const SizedBox(height: 16),
          // Título encima y la lista a todo el ancho: en el panel estrecho «resultados» se quedaba solo en otra línea
          // (portable n281).
          Text(tr('Mostrar como máximo')),
          DropdownButton<int>(
            key: const ValueKey('limite-buscar'),
            isExpanded: true,
            value: _limite,
            items: [
              for (final n in limitesBuscar)
                DropdownMenuItem(
                  value: n,
                  child: Text(
                    n == limiteTodos ? tr('Todos') : cuenta(n, 'resultado', 'resultados'),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (v) => _ponerLimite(v ?? 1000),
          ),
          const SizedBox(height: 12),
          // Buscar también desde aquí, tras elegir los filtros (sin volver a la barra de arriba).
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(44)),
            icon: const Icono(Icons.search),
            label: Text(tr('Buscar')),
            onPressed: _buscar,
          ),
        ],
      ),
      segundo: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: _conHistorial(
              TextField(
                key: const ValueKey('barra-buscar'),
                controller: _consulta,
                onTap: _mostrarHistorial,
                onChanged: (_) => setState(() {
                  _todas = false;
                  _mostrarHistorial();
                }),
                focusNode: _focoConsulta,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _buscar(),
                decoration: InputDecoration(
                  prefixIcon: const Icono(Icons.search),
                  border: const OutlineInputBorder(),
                  labelText: tr('Buscar'),
                  hintText: tr('"frase exacta"  palabra -excluir  una O otra  comodín*  *.mp3'),
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Flecha ▾ para desplegar las últimas búsquedas, como en el Explorador.
                      IconButton(
                        tooltip: tr('Últimas búsquedas'),
                        icon: const Icono(Icons.arrow_drop_down),
                        onPressed: e.ajustes.busquedas.isEmpty
                            ? null
                            : () {
                                // Antes, con algo escrito (p. ej. la misma búsqueda), la lista salía vacía y
                                // la flecha parecía no hacer nada: ahora muestra siempre todas.
                                final abierta = _historial.isShowing && _todas;
                                setState(() => _todas = !abierta);
                                _focoConsulta.requestFocus();
                                abierta ? _historial.hide() : _historial.show();
                              },
                      ),
                      // X para limpiar, como en la barra de búsqueda de otros programas.
                      if (_consulta.text.isNotEmpty || e.resultados != null)
                        IconButton(
                          tooltip: tr('Limpiar la búsqueda'),
                          icon: const Icono(Icons.close),
                          onPressed: _limpiar,
                        ),
                      IconButton(
                        tooltip: tr('Ayuda de búsqueda (F1)'),
                        icon: const Icono(Icons.help_outline),
                        onPressed: () => mostrarAyudaCompleta(
                          context,
                          tema: 'buscar',
                          ajustes: e.ajustes,
                          verTutorial: () => verVisitaGuiada(context, e),
                        ),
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
            child: BarraAdaptable(
              ocultable: e.resultados == null,
              principal: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  Text(
                    e.resultados == null
                        ? tr('Sin tildes ni mayúsculas: «cancion» encuentra «Canción».')
                        : !_recortado
                        ? cuenta(e.resultados!.length, 'resultado', 'resultados')
                        : e.resultados!.length != _limiteUsado
                        ? tr('{x}; de algún catálogo solo salen los {y} primeros.', {
                            'x': cuenta(e.resultados!.length, 'resultado', 'resultados'),
                            'y': miles(_limiteUsado),
                          })
                        : _limiteUsado == limiteTodos
                        ? tr(
                            'Hay más de {limiteTodos} resultados: se muestran los {limiteTodos} '
                            'primeros. Afina la búsqueda para ver otros.',
                            {'limiteTodos': miles(limiteTodos)},
                          )
                        : tr('Se muestran los {x} primeros resultados.', {'x': miles(_limiteUsado)}),
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                  // Como CD Bank: verlos todos de una vez (n265), solo en esta búsqueda.
                  if (e.resultados != null && _recortado && _limiteUsado != limiteTodos)
                    TextButton.icon(
                      key: const ValueKey('ver-todos'),
                      onPressed: () => _buscar(limite: limiteTodos),
                      icon: const Icono(Icons.unfold_more),
                      label: Text(tr('Ver todos')),
                    ),
                  // Y volver a los primeros (los de «Mostrar como máximo»).
                  if (e.resultados != null && _limiteUsado != _limite && e.resultados!.length > _limite)
                    TextButton.icon(
                      key: const ValueKey('ver-primeros'),
                      onPressed: () => _buscar(limite: _limite),
                      icon: const Icono(Icons.unfold_less),
                      label: Text(tr('Ver solo los {x} primeros', {'x': miles(_limite)})),
                    ),
                ],
              ),
              acciones: [
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(120, 48)),
                  onPressed: _limpiar,
                  icon: const Icono(Icons.clear_all),
                  label: Text(tr('Limpiar')),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(120, 48)),
                  onPressed: e.verCatalogo,
                  icon: const Icono(Icons.close),
                  label: Text(tr('Cerrar')),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size(180, 48)),
                  onPressed: libre ? _buscar : null,
                  icon: const Icono(Icons.search),
                  label: Text(tr('Buscar')),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Resultados en el orden en que se ven (cambia al pulsar el título de una columna).
  List<Entrada> _vista = const [];

  Widget _resultados(BuildContext context) {
    final r = e.resultados;
    if (r == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            esTactil(context)
                ? tr('Los resultados aparecerán aquí. Toca uno para verlo en el catálogo.')
                : tr('Los resultados aparecerán aquí. Doble clic en uno para verlo en el catálogo.'),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    if (r.isEmpty) return Center(child: Text(tr('No se ha encontrado nada.')));
    if (!identical(_vistaDe, r)) {
      _vista = r;
      _vistaDe = r;
    }
    final cs = Theme.of(context).colorScheme;
    // Copias: el mismo archivo (nombre y tamaño) en varios sitios de los resultados.
    String claveCopia(Entrada x) => '${x.nombre.toLowerCase()}|${x.tamano}';
    final copias = <String, int>{};
    for (final x in r) {
      if (!x.esCarpeta && !x.esContenedor) copias.update(claveCopia(x), (n) => n + 1, ifAbsent: () => 1);
    }
    int nCopias(Entrada x) => x.esCarpeta || x.esContenedor ? 0 : copias[claveCopia(x)] ?? 0;
    String ubicacion(Entrada x) {
      if (x.esContenedor) return x.dondeEsta;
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
          _propiedades(v[_elegido]);
        } else if (k == LogicalKeyboardKey.enter && _elegido >= 0 && _elegido < v.length) {
          _irA(v[_elegido]);
        } else if (k == LogicalKeyboardKey.delete && _elegido >= 0 && _elegido < v.length) {
          _eliminar(v[_elegido]);
        } else if (k == LogicalKeyboardKey.f2 && _elegido >= 0 && _elegido < v.length) {
          _renombrar(v[_elegido]);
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
        alPulsar: (x) {
          setState(() => _elegido = _vista.indexOf(x));
          // En táctil, un toque lleva al catálogo (como dice el texto «Toca uno para verlo en el catálogo»).
          if (esTactil(context)) _irA(x);
        },
        alDobleClic: _irA,
        alBotonDerecho: (x, pos) {
          setState(() => _elegido = _vista.indexOf(x));
          _menu(x, pos);
        },
        colorTexto: (context, x) => x.esContenedor ? null : colorTexto(context, x),
        ayuda: (x) => [
          if (x.esContenedor) _ayudaContenedor(x) else ayudaEntrada(_sesionDe(x), x),
          if (nCopias(x) > 1) tr('Hay {x} copias de este archivo en los resultados.', {'x': nCopias(x)}),
        ].join('\n'),
        columnas: [
          ColumnaTabla(
            'nombre',
            tr('Nombre'),
            ancho: 300,
            conIcono: true,
            texto: (x) => x.nombre,
            celda: (context, x) => Row(
              children: [
                Icono(_icono(x), size: 18, color: _colorIcono(context, x)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    x.nombre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: x.esContenedor ? null : colorTexto(context, x),
                      fontWeight: x.esContenedor ? FontWeight.bold : null,
                    ),
                  ),
                ),
              ],
            ),
          ),
          ColumnaTabla(
            'copias',
            tr('Copias'),
            ancho: 80,
            texto: (x) => nCopias(x) > 1 ? tr('{n} copias', {'n': nCopias(x)}) : '',
            orden: (x) => nCopias(x),
            celda: (context, x) => nCopias(x) <= 1
                ? const SizedBox()
                : Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(color: cs.tertiaryContainer, borderRadius: BorderRadius.circular(10)),
                      child: Text(
                        tr('{n} copias', {'n': nCopias(x)}),
                        style: TextStyle(fontSize: 12, color: cs.onTertiaryContainer),
                      ),
                    ),
                  ),
          ),
          ColumnaTabla('ubicacion', tr('Ubicación'), ancho: 300, texto: ubicacion),
          ColumnaTabla('unidad', tr('Unidad'), ancho: 150, texto: (x) => x.nombreUnidad),
          if (e.buscarEnTodosAhora)
            ColumnaTabla('catalogo', tr('Catálogo'), ancho: 180, texto: (x) => e.nombreSesion(_sesionDe(x))),
          ColumnaTabla(
            'tamano',
            tr('Tamaño'),
            ancho: 100,
            derecha: true,
            texto: (x) => (x.esCarpeta || x.esContenedor) && x.tamano == 0 ? '' : tamanoLegible(x.tamano),
            orden: (x) => x.tamano,
          ),
          ColumnaTabla(
            'tipo',
            tr('Tipo'),
            ancho: 150,
            texto: (x) => switch (x.clase) {
              ClaseResultado.grupo => tr('Grupo'),
              ClaseResultado.unidad => _tipoUnidad(x),
              ClaseResultado.entrada => x.esCarpeta ? tr('Carpeta') : (x.tipo.isEmpty ? tipoDe(x).nombre : x.tipo),
            },
          ),
          ColumnaTabla('ext', tr('Extensión'), ancho: 80, texto: (x) => x.extension),
          ColumnaTabla(
            'fecha',
            tr('Fecha de modificación'),
            ancho: 150,
            texto: (x) => fechaLegible(x.fecha),
            orden: (x) => x.fecha,
          ),
          ColumnaTabla(
            'valoracion',
            tr('Valoración'),
            ancho: 100,
            texto: (x) => x.clase == ClaseResultado.grupo ? '' : '★★★★★',
            orden: (x) => x.valoracion,
            celda: (context, x) => x.clase == ClaseResultado.grupo
                ? const SizedBox()
                : Align(
                    alignment: Alignment.centerLeft,
                    child: Estrellas(valor: x.valoracion, tamano: 14),
                  ),
          ),
          ColumnaTabla(
            'etiquetas',
            tr('Etiquetas'),
            ancho: 160,
            texto: (x) => nombresEtiquetas(_sesionDe(x), x.etiquetas),
            celda: (context, x) => EtiquetasEnLinea(sesion: _sesionDe(x), ids: x.etiquetas),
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
    _etiquetas.clear();
    _valoracionMin = 0;
    _ambito = AmbitoBusqueda.todo;
    _que = 0;
    _elegido = -1;
    _vista = const [];
    e.consulta = '';
    e.resultados = null;
    e.ajustes
      ..ultimaBusqueda = null
      ..guardar();
    _focoConsulta.requestFocus();
  });
}
