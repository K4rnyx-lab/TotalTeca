// TotalTeca 2026 – visita guiada (tutorial inicial): sobre la ventana real, oscurece todo menos la zona
// que se explica y un globo dice qué es y qué hacer. Sale sola en el primer arranque y se vuelve a ver
// desde Inicio y desde la Ayuda («Ver el tutorial»). Sin catálogo abierto, la segunda parte se enseña
// sobre un «Catálogo de ejemplo» con datos inventados, que se cierra solo al terminar, sin guardar.
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../estado.dart';
import 'emoji.dart';
import '../idioma/idioma.dart';

/// Zonas de la ventana que señala la visita (una clave por zona).
final _claves = <String, GlobalKey>{};

GlobalKey claveVisita(String zona) => _claves.putIfAbsent(zona, () => GlobalKey(debugLabel: 'visita:$zona'));

/// Marca [child] como la zona [zona] de la visita guiada.
/// Lo que señala la visita, en coordenadas de la pantalla (para las pruebas).
@visibleForTesting
Rect? zonaSenaladaVisita;

Widget zonaVisita(String zona, Widget child) => KeyedSubtree(key: claveVisita(zona), child: child);

/// Nombre del catálogo de ejemplo (también el del archivo, en la carpeta temporal).
/// Nombre (y archivo, en assets/tutorial) del catálogo de ejemplo, en el idioma del programa.
String get nombreEjemplo => enIngles ? 'Sample catalog' : 'Catálogo de ejemplo';

class _Paso {
  const _Paso(this.zona, this.titulo, this.texto, {this.conCatalogo = false, this.mensaje});

  /// Paso en dos tiempos (elegido por el usuario para las zonas que el recuadro del centro taparía): primero
  /// el recuadro, sin resaltar nada; con «Siguiente», la zona resaltada sin el recuadro y este mensaje corto.
  final String? mensaje;

  /// Zona señalada (null = globo en el centro, sin señalar nada).
  final String? zona;
  final String titulo;
  final String Function(_VisitaState v) texto;

  /// Se enseña con un catálogo abierto (el del usuario o el de ejemplo); si no, en Inicio.
  final bool conCatalogo;
}

/// Con el dedo (Android): textos para tocar en vez de clics y teclas.
bool get _tactil => defaultTargetPlatform == TargetPlatform.android;

/// Los pasos de la visita. En Android no van los de leer unidades (aún no se puede: paso del almacenamiento).
List<_Paso> get _pasos => _tactil
    ? (_pasosTactil ??= [
        for (final x in _todos)
          if (x.zona != 'inicio_unidades' && x.zona != 'anadir') x,
      ])
    : _todos;
List<_Paso>? _pasosTactil;

final _todos = <_Paso>[
  _Paso(
    null,
    tr('Bienvenido a {nombrePrograma}', {'nombrePrograma': nombrePrograma}),
    (_) => _tactil
        ? tr(
            'Esta visita te enseña en {n} pasos lo básico para empezar.\n\n'
            '• «Siguiente» avanza y «Anterior» vuelve.\n'
            '• «Saltar» la cierra en cualquier momento.\n\n'
            'Puedes volver a verla cuando quieras con «Ver el tutorial», en Inicio o en la Ayuda.',
            {'n': _pasos.length},
          )
        : tr(
            'Esta visita te enseña en 10 pasos lo básico para empezar.\n\n'
            '• «Siguiente» (o la flecha →) avanza y «Anterior» (←) vuelve.\n'
            '• «Saltar» o Esc la cierra en cualquier momento.\n\n'
            'Puedes volver a verla cuando quieras con «Ver el tutorial», en Inicio o en la Ayuda.',
          ),
  ),
  _Paso(
    'inicio_tarjetas',
    tr('Empieza aquí'),
    (_) => tr(
      'Para empezar, elige una de estas opciones:\n\n'
      '• Nuevo catálogo: uno vacío, al que luego añades tus discos.\n'
      '• Abrir catálogo: uno de TotalTeca ya guardado (.tteca).\n'
      '• Importar de CD Bank: trae tu catálogo .cba con sus grupos, unidades y archivos.\n'
      '• Abrir colección: varios catálogos guardados juntos, de una vez.',
    ),
    mensaje: tr('Aquí empiezas: elige una de estas cuatro opciones.'),
  ),
  _Paso(
    'inicio_unidades',
    tr('Unidades conectadas'),
    (_) => tr(
      'Aquí salen los discos duros, pendrives y lectores de CD/DVD conectados al PC.\n\n'
      'Con un catálogo abierto, desde aquí mismo puedes añadir una unidad, actualizarla, verla en el '
      'catálogo o expulsarla con seguridad.',
    ),
    mensaje: tr('Aquí verás los discos, pendrives y lectores conectados al PC.'),
  ),
  _Paso('modulos', tr('La barra de módulos'), (v) {
    final x = v.conEjemplo
        ? tr(
            'Para enseñarte el resto se ha abierto un «{nombreEjemplo}» con datos inventados. '
            'Se cerrará solo al terminar la visita, sin guardar nada.',
            {'nombreEjemplo': nombreEjemplo},
          )
        : tr('Seguimos sobre tu catálogo «{nombreCatalogo}»: la visita solo lo enseña, no cambia nada.', {
            'nombreCatalogo': v.nombreCatalogo,
          });
    return _tactil
        ? tr(
            '{x}\n\n'
            'En la barra de módulos (abajo, o a la izquierda en horizontal y en la tableta) cambias de pantalla: '
            'Inicio, Catálogo, Buscar, Informes y los demás (en el móvil, dentro de «Más»). '
            'El botón Atrás del aparato te devuelve al catálogo.',
            {'x': x},
          )
        : tr(
            '{x}\n\n'
            'Arriba cambias de pantalla: Inicio, Catálogo, Buscar, Duplicados e Informes; a la derecha, Estadísticas y Préstamos. '
            'Desde cualquiera de ellas, Esc te devuelve al catálogo.',
            {'x': x},
          );
  }, conCatalogo: true),
  _Paso(
    'arbol',
    tr('El árbol'),
    (_) => _tactil
        ? tr(
            'En el árbol está todo lo catalogado: el catálogo, sus grupos (por ejemplo «Discos duros»), las '
            'unidades de cada grupo y sus carpetas.\n\n'
            '• Toca una fila para ver su contenido; la flecha ▸ la despliega.\n'
            '• Mantén pulsada una fila para ver todo lo que se puede hacer con ella: cambiar el nombre, mover, '
            'eliminar del catálogo, Propiedades…\n'
            '• En el móvil, las pestañas de arriba cambian entre Árbol, Contenido y Unidades.',
          )
        : tr(
            'A la izquierda está todo lo catalogado: el catálogo, sus grupos (por ejemplo «Discos duros»), las '
            'unidades de cada grupo y sus carpetas.\n\n'
            '• Un clic en una fila la abre; la flecha ▸ la despliega.\n'
            '• Con el botón derecho tienes todo lo que se puede hacer con ella: cambiar el nombre, mover, '
            'eliminar del catálogo, Propiedades…',
          ),
    conCatalogo: true,
  ),
  _Paso(
    'lista',
    tr('La lista y la ficha'),
    (_) => _tactil
        ? tr(
            'Aquí está el contenido de lo elegido en el árbol.\n\n'
            '• Toca una carpeta para entrar en ella; Atrás sube un nivel.\n'
            '• Toca el título de una columna para ordenar por ella; manteniéndolo pulsado eliges qué columnas ver.\n\n'
            'La ficha rápida resume lo elegido: datos del disco, lo catalogado y el espacio libre (en el móvil, con '
            'el botón «Ficha»).',
          )
        : tr(
            'A la derecha, el contenido de lo elegido en el árbol.\n\n'
            '• Doble clic en una carpeta entra en ella.\n'
            '• Un clic en el título de una columna ordena por ella; con el botón derecho eliges qué columnas ver.\n\n'
            'Debajo, la ficha rápida resume lo elegido: datos del disco, lo catalogado y el espacio libre.',
          ),
    conCatalogo: true,
  ),
  _Paso(
    'anadir',
    tr('Añadir una unidad'),
    (_) => tr(
      'Para catalogar un disco:\n\n'
      '1. Conéctalo al PC (o mete el CD/DVD).\n'
      '2. Pulsa «Añadir unidad» (Ctrl+D).\n'
      '3. Elige la unidad (o solo algunas carpetas) y el grupo.\n'
      '4. Pulsa «Añadir».\n\n'
      'Si el disco cambia, «Actualizar unidad» (F5) lo vuelve a leer.',
    ),
    conCatalogo: true,
  ),
  _Paso(
    'buscar',
    tr('Buscar'),
    (_) => _tactil
        ? tr(
            'Toca «Buscar», escribe parte de un nombre y pulsa la lupa del teclado: salen todos los archivos y '
            'carpetas que coinciden y en qué unidad están, aunque ese disco no esté conectado.\n\n'
            'En «Opciones de búsqueda» puedes filtrar por tipo, tamaño, fecha, etiquetas o valoración.',
          )
        : tr(
            'Pulsa «Buscar», escribe parte de un nombre y pulsa Intro: salen todos los archivos y carpetas que '
            'coinciden y en qué unidad están, aunque ese disco no esté conectado.\n\n'
            'También puedes filtrar por tipo, tamaño, fecha, etiquetas o valoración.',
          ),
    conCatalogo: true,
  ),
  _Paso(
    'guardar',
    tr('Guardar'),
    (_) => _tactil
        ? tr(
            'Importante: los cambios no se guardan solos. Trabajas sobre una copia y el catálogo solo cambia al '
            'tocar «Guardar».\n\n'
            'Se guarda en el mismo sitio de donde lo abriste: la memoria del aparato, la tarjeta o tu nube (Google '
            'Drive, OneDrive, Dropbox…). Si sales con cambios sin guardar, TotalTeca te lo pregunta antes.',
          )
        : tr(
            'Importante: los cambios no se guardan solos. Trabajas sobre una copia y el catálogo solo cambia al '
            'pulsar «Guardar» (Ctrl+S).\n\n'
            'Si cierras el programa con cambios sin guardar, TotalTeca te lo pregunta antes.',
          ),
    conCatalogo: true,
  ),
  _Paso(
    'ayuda',
    tr('La ayuda'),
    (v) => _tactil
        ? tr(
            'La ayuda está en «Más» › «Ayuda» (en la tableta, el botón ? de la columna de la izquierda): se abre la '
            'del tema donde estás, con índice y buscador, explicada paso a paso.\n\n'
            '¡Ya está! Toca «Terminar» para empezar{x}.',
            {'x': v.conEjemplo ? tr(' (el catálogo de ejemplo se cerrará)') : ''},
          )
        : tr(
            'Pulsa este botón (o F1) en cualquier pantalla: se abre la ayuda del tema donde estás, con índice y '
            'buscador, explicada paso a paso. Junto al programa tienes también el manual en PDF.\n\n'
            '¡Ya está! Pulsa «Terminar» para empezar{x}.',
            {'x': v.conEjemplo ? tr(' (el catálogo de ejemplo se cerrará)') : ''},
          ),
    conCatalogo: true,
  ),
];

/// Abre la visita guiada. [alSalir] se llama al terminarla (o saltarla).
Future<void> verVisitaGuiada(BuildContext context, EstadoApp estado) async {
  if (estado.tarea != null) return;
  if (!estado.ajustes.tutorialVisto) {
    estado.ajustes
      ..tutorialVisto = true
      ..guardar();
  }
  if (estado.modoSeleccion) estado.alternarModoSeleccion();
  final hayCatalogo = estado.catalogo != null;
  final volverACatalogo = hayCatalogo && !estado.enInicio;
  final moduloAntes = estado.modulo;
  final ayudante = _Ejemplo(estado);
  estado.verInicio();
  await Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierDismissible: false,
      transitionDuration: const Duration(milliseconds: 150),
      reverseTransitionDuration: const Duration(milliseconds: 100),
      pageBuilder: (_, _, _) => _Visita(estado: estado, ejemplo: ayudante),
      transitionsBuilder: (_, anim, _, child) => FadeTransition(opacity: anim, child: child),
    ),
  );
  ayudante.cerrar();
  // Se deja la ventana como estaba antes de la visita.
  if (volverACatalogo && estado.catalogo != null) {
    estado
      ..enInicio = false
      ..modulo = moduloAntes
      ..avisar();
  } else if (!volverACatalogo) {
    estado.verInicio();
  }
}

/// El catálogo de ejemplo: se copia de los recursos del programa a la carpeta temporal y se abre sin
/// anotarlo en recientes ni en abiertos.
class _Ejemplo {
  _Ejemplo(this.estado);
  final EstadoApp estado;
  SesionCatalogo? _sesion;
  File? _archivo;

  bool get abierto => _sesion != null && estado.sesiones.contains(_sesion);

  Future<void> abrir() async {
    if (abierto) {
      estado.activar(_sesion!);
      return;
    }
    final datos = await rootBundle.load('assets/tutorial/$nombreEjemplo.tteca');
    final dir = Directory(p.join(Directory.systemTemp.path, 'TotalTeca', 'Visita guiada'))..createSync(recursive: true);
    final f = File(p.join(dir.path, '$nombreEjemplo.tteca'))
      ..writeAsBytesSync(datos.buffer.asUint8List(datos.offsetInBytes, datos.lengthInBytes), flush: true);
    _archivo = f;
    await estado.abrir(f.path, ejemplo: true);
    _sesion = estado.sesionDe(f.path);
    // Una unidad elegida y su grupo desplegado, para que la lista y la ficha no salgan vacías.
    final u =
        estado.unidades
            .where((u) => u.nombre == 'Fotos y vídeos 2024' || u.nombre == 'Photos and videos 2024')
            .firstOrNull ??
        estado.unidades.firstOrNull;
    if (u != null) {
      final ruta = estado.rutaUnidad(u.id).split('/');
      for (var i = 1; i <= ruta.length; i++) {
        estado.sesion.desplegados.add(ruta.take(i).join('/'));
      }
      estado.seleccionar(NodoUnidad(u.id));
    }
  }

  void cerrar() {
    final s = _sesion;
    _sesion = null;
    if (s != null && estado.sesiones.contains(s)) estado.cerrar(cual: s);
    try {
      _archivo?.deleteSync();
    } catch (_) {}
    _archivo = null;
  }
}

class _Visita extends StatefulWidget {
  const _Visita({required this.estado, required this.ejemplo});
  final EstadoApp estado;
  final _Ejemplo ejemplo;

  @override
  State<_Visita> createState() => _VisitaState();
}

class _VisitaState extends State<_Visita> {
  EstadoApp get estado => widget.estado;
  int _paso = 0;
  bool _preparando = false;
  Rect? _zona;
  Rect? _rectGlobo;

  /// Paso en dos tiempos, segundo tiempo: sin recuadro, la zona resaltada con su mensaje.
  bool _verPantalla = false;
  bool get _dosTiempos => _pasos[_paso].mensaje != null;
  final _claveGlobo = GlobalKey();
  final _medidas = [for (final _ in _pasos) GlobalKey()];

  /// Reducción común de todos los recuadros (1 = sin reducir): la justa para que quepa el más alto.
  double _escala = 1;
  Timer? _vigilar;
  final _foco = FocusNode();

  bool get conEjemplo => widget.ejemplo.abierto;
  String get nombreCatalogo => estado.catalogo?.nombre ?? '';

  @override
  void initState() {
    super.initState();
    // La zona señalada se sigue aunque cambie la ventana (tamaño, paneles, un catálogo que acaba de abrirse).
    _vigilar = Timer.periodic(const Duration(milliseconds: 150), (_) => _medir());
    WidgetsBinding.instance.addPostFrameCallback((_) => _alCambiarPaso());
  }

  @override
  void dispose() {
    _vigilar?.cancel();
    _foco.dispose();
    super.dispose();
  }

  void _medir() {
    if (!mounted) return;
    final zona = _pasos[_paso].zona;
    // Todo en las coordenadas de la visita, que puede no empezar en la esquina de la pantalla: en Android va
    // dentro del SafeArea, y con la barra de estado a la vista (tabletas) lo señalado salía más abajo.
    final mia = context.findRenderObject();
    final yo = mia is RenderBox && mia.hasSize ? mia : null;
    Rect caja(RenderBox o) => o.localToGlobal(Offset.zero, ancestor: yo) & o.size;
    Rect? r;
    final ro = zona == null ? null : claveVisita(zona).currentContext?.findRenderObject();
    if (ro is RenderBox && ro.attached && ro.hasSize) {
      r = caja(ro);
      // Dentro de algo que se desplaza (la barra de herramientas en el móvil), solo la parte que se ve.
      final RenderObject? vista = RenderAbstractViewport.maybeOf(ro);
      if (vista is RenderBox && vista.hasSize) r = r.intersect(caja(vista));
      // Lo que queda fuera de la ventana no se señala.
      final pantalla = Offset.zero & (yo?.size ?? MediaQuery.sizeOf(context));
      r = r.intersect(pantalla);
      if (r.width <= 0 || r.height <= 0) r = null;
    }
    Rect? medir(GlobalKey k) {
      final o = k.currentContext?.findRenderObject();
      return o is RenderBox && o.attached && o.hasSize ? caja(o) : null;
    }

    zonaSenaladaVisita = r == null || yo == null ? null : r.shift(yo.localToGlobal(Offset.zero));
    final rg = medir(_claveGlobo);
    final ventana = MediaQuery.sizeOf(context);
    var mayor = 0.0;
    for (final k in _medidas) {
      final o = k.currentContext?.findRenderObject();
      if (o is RenderBox && o.hasSize) mayor = math.max(mayor, o.size.height);
    }
    final escala = mayor <= 0 ? _escala : math.min(1.0, _SitioGlobo.alto(ventana.height) / mayor);
    if (r != _zona || rg != _rectGlobo || (escala - _escala).abs() > 0.001) {
      setState(() {
        _zona = r;
        _rectGlobo = rg;
        _escala = escala;
      });
    }
  }

  Future<void> _alCambiarPaso() async {
    _medir();
    final zona = _pasos[_paso].zona;
    final ctx = zona == null ? null : claveVisita(zona).currentContext;
    // Si la zona está dentro de algo que se desplaza (Inicio en una ventana pequeña), se trae a la vista.
    if (ctx != null && ctx.mounted) {
      await Scrollable.ensureVisible(ctx, alignment: 0.5, duration: const Duration(milliseconds: 200));
    }
    _medir();
  }

  Future<void> _ir(int n) async {
    if (_preparando) return;
    // Paso en dos tiempos: primero el recuadro; «Siguiente» enseña la pantalla y «Anterior» vuelve al recuadro.
    if (_dosTiempos && n == _paso + 1 && !_verPantalla) {
      setState(() => _verPantalla = true);
      return;
    }
    if (_dosTiempos && n == _paso - 1 && _verPantalla) {
      setState(() => _verPantalla = false);
      return;
    }
    if (n < 0) return;
    if (n >= _pasos.length) {
      _cerrar();
      return;
    }
    final paso = _pasos[n];
    setState(() => _preparando = true);
    try {
      if (paso.conCatalogo) {
        if (estado.sesiones.where((s) => !s.ejemplo).isEmpty) {
          try {
            await widget.ejemplo.abrir();
          } catch (_) {
            // Sin catálogo de ejemplo, los globos salen igualmente (en el centro si no hay zona).
          }
        }
        if (estado.catalogo != null) estado.verCatalogo();
        // Móvil (un panel cada vez): el árbol o el contenido, según el paso.
        estado.panelMovil.value = paso.zona == 'lista' ? PanelMovil.contenido : PanelMovil.arbol;
      } else {
        // Vuelta a la primera parte: Inicio, sin el catálogo de ejemplo.
        widget.ejemplo.cerrar();
        estado.verInicio();
      }
    } finally {
      if (mounted) {
        setState(() {
          _preparando = false;
          _paso = n;
          _zona = null;
          _verPantalla = false;
        });
      }
    }
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _alCambiarPaso());
    _foco.requestFocus();
  }

  void _cerrar() {
    if (mounted) Navigator.of(context).pop();
  }

  KeyEventResult _tecla(FocusNode _, KeyEvent ev) {
    if (ev is! KeyDownEvent && ev is! KeyRepeatEvent) return KeyEventResult.ignored;
    final k = ev.logicalKey;
    if (k == LogicalKeyboardKey.escape) {
      _cerrar();
    } else if (k == LogicalKeyboardKey.arrowRight ||
        k == LogicalKeyboardKey.enter ||
        k == LogicalKeyboardKey.numpadEnter) {
      _ir(_paso + 1);
    } else if (k == LogicalKeyboardKey.arrowLeft) {
      _ir(_paso - 1);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final paso = _pasos[_paso];
    // En dos tiempos, el primero es solo el recuadro (sin resaltar nada) y el segundo, solo la pantalla.
    final hueco = _dosTiempos && !_verPantalla ? null : _zona?.inflate(6);
    final conRecuadro = !(_dosTiempos && _verPantalla);
    return Focus(
      focusNode: _foco,
      autofocus: true,
      onKeyEvent: _tecla,
      child: Stack(
        children: [
          // El velo oscuro (con el hueco de la zona) no deja tocar la ventana mientras dura la visita.
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {},
              child: CustomPaint(painter: _Velo(hueco)),
            ),
          ),
          // Los recuadros de todos los pasos, sin verse, para medir el más alto.
          Positioned(
            left: 0,
            top: 0,
            child: Offstage(
              child: ExcludeFocus(
                child: IgnorePointer(
                  child: Stack(
                    children: [
                      for (var i = 0; i < _pasos.length; i++)
                        SizedBox(
                          width: _SitioGlobo.ancho(MediaQuery.sizeOf(context).width, MediaQuery.sizeOf(context).height),
                          child: KeyedSubtree(key: _medidas[i], child: _globo(context, i, medida: true)),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // El recuadro, siempre fijo en el centro (decisión del usuario); una flecha señala la zona.
          if (conRecuadro)
            Positioned.fill(
              child: CustomSingleChildLayout(
                delegate: _SitioGlobo(),
                // Sin desplazamiento (pedido por el usuario): si no cabe (ventana pequeña, letra grande), el
                // recuadro entero se reduce lo justo para caber.
                // Todos los pasos con la misma reducción (la que necesita el más alto), para que no se note.
                child: KeyedSubtree(
                  key: _claveGlobo,
                  child: LayoutBuilder(
                    builder: (context, caja) => SizedBox(
                      width: caja.maxWidth * _escala,
                      child: FittedBox(
                        fit: BoxFit.fitWidth,
                        child: SizedBox(width: caja.maxWidth, child: _globo(context, _paso)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (!conRecuadro && hueco != null)
            Positioned.fill(
              child: CustomSingleChildLayout(delegate: _SitioMensaje(hueco), child: _mensaje(context, paso)),
            ),
          if (conRecuadro && hueco != null && _rectGlobo != null)
            Positioned.fill(
              child: IgnorePointer(child: CustomPaint(painter: _Flecha(_rectGlobo!, hueco))),
            ),
        ],
      ),
    );
  }

  /// Segundo tiempo de un paso: un bocadillo naranja junto a la zona, con su mensaje y los botones.
  Widget _mensaje(BuildContext context, _Paso paso) {
    final t = Theme.of(context).textTheme;
    const ambar = Color(0xFFF59E0B);
    return Material(
      key: const ValueKey('mensaje_visita'),
      elevation: 8,
      color: ambar,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 8, 8),
        // Si el texto y los botones no caben en una fila (móvil en vertical), los botones van debajo.
        child: LayoutBuilder(
          builder: (context, c) {
            final texto = Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icono(Icons.touch_app_outlined, size: 22, color: Colors.black),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    paso.mensaje!,
                    style: t.titleSmall?.copyWith(color: Colors.black, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            );
            final botones = [
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: Colors.black),
                onPressed: () => _ir(_paso - 1),
                icon: const Icono(Icons.arrow_back, size: 18, color: Colors.black),
                label: Text(tr('Volver a leer')),
              ),
              const SizedBox(width: 4),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: Colors.black, foregroundColor: ambar),
                onPressed: () => _ir(_paso + 1),
                icon: const Icono(Icons.arrow_forward, size: 18, color: ambar),
                label: Text(tr('Siguiente')),
              ),
            ];
            if (c.maxWidth >= 620) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: texto),
                  const SizedBox(width: 12),
                  ...botones,
                ],
              );
            }
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Padding(padding: const EdgeInsets.fromLTRB(0, 6, 12, 4), child: texto),
                Row(mainAxisSize: MainAxisSize.min, children: botones),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _globo(BuildContext context, int n, {bool medida = false}) {
    final paso = _pasos[n];
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final ultimo = n == _pasos.length - 1;
    return Material(
      key: medida ? null : const ValueKey('globo_visita'),
      elevation: 10,
      color: cs.surface,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: cs.primary,
            padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
            child: Row(
              children: [
                Icono(Icons.tour_outlined, size: 20, color: cs.onPrimary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tr('Paso {x} de {length}', {'x': n + 1, 'length': _pasos.length}),
                    style: t.labelLarge?.copyWith(color: cs.onPrimary),
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: cs.onPrimary),
                  onPressed: _cerrar,
                  child: Text(
                    _tactil
                        ? (ultimo ? tr('Cerrar') : tr('Saltar'))
                        : (ultimo ? tr('Cerrar (Esc)') : tr('Saltar (Esc)')),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(paso.titulo, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Text(paso.texto(this), style: t.bodyMedium),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: Row(
              children: [
                OutlinedButton.icon(
                  onPressed: n == 0 || _preparando ? null : () => _ir(_paso - 1),
                  icon: const Icono(Icons.arrow_back, size: 18),
                  label: Text(tr('Anterior')),
                ),
                const Spacer(),
                FilledButton.icon(
                  onPressed: _preparando ? null : () => _ir(_paso + 1),
                  icon: Icono(ultimo ? Icons.check : Icons.arrow_forward, size: 18),
                  label: Text(ultimo ? tr('Terminar') : tr('Siguiente')),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Velo oscuro con un hueco (y un borde ámbar) alrededor de la zona señalada.
class _Velo extends CustomPainter {
  _Velo(this.hueco);
  final Rect? hueco;

  @override
  void paint(Canvas canvas, Size size) {
    final todo = Path()..addRect(Offset.zero & size);
    final h = hueco;
    if (h == null) {
      canvas.drawPath(todo, Paint()..color = const Color(0x99000000));
      return;
    }
    final rr = RRect.fromRectAndRadius(h, const Radius.circular(8));
    canvas.drawPath(
      Path.combine(PathOperation.difference, todo, Path()..addRRect(rr)),
      Paint()..color = const Color(0x99000000),
    );
    {
      // Halo luminoso alrededor de la zona.
      canvas.drawRRect(
        rr.inflate(3),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..color = const Color(0xCCF59E0B)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
    }
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xFFF59E0B),
    );
  }

  @override
  bool shouldRepaint(_Velo old) => old.hueco != hueco;
}

/// Flecha curva del recuadro a la zona señalada (elegida por el usuario, con el halo de [_Velo]). Si el
/// recuadro tapa la zona (una zona muy grande), no hay flecha: el borde y el halo la marcan.
class _Flecha extends CustomPainter {
  _Flecha(this.globo, this.zona);
  final Rect globo, zona;
  static const _ambar = Color(0xFFF59E0B);

  /// Punto del borde de [r] en la dirección de [hacia], saliendo desde su centro.
  static Offset _borde(Rect r, Offset hacia) {
    final d = hacia - r.center;
    if (d.distance == 0) return r.center;
    final tx = d.dx == 0 ? double.infinity : (r.width / 2) / d.dx.abs();
    final ty = d.dy == 0 ? double.infinity : (r.height / 2) / d.dy.abs();
    return r.center + d * math.min(tx, ty);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (globo.inflate(4).overlaps(zona)) return;
    final desde = _borde(globo.inflate(6), zona.center);
    final hasta = _borde(zona.inflate(8), globo.center);
    final largo = (hasta - desde).distance;
    // Muy cerca no hace falta (y quedaría un trazo feo): basta con el halo.
    if (largo < 60) return;
    final medio = (desde + hasta) / 2;
    final d = (hasta - desde) / largo;
    final control = medio + Offset(-d.dy, d.dx) * (largo * 0.25);
    canvas.drawPath(
      Path()
        ..moveTo(desde.dx, desde.dy)
        ..quadraticBezierTo(control.dx, control.dy, hasta.dx, hasta.dy),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..color = _ambar,
    );
    // Punta de flecha y punto de salida en el recuadro.
    final f = hasta - control;
    final u = f / f.distance;
    final n = Offset(-u.dy, u.dx);
    final a = hasta - u * 18 + n * 10, b = hasta - u * 18 - n * 10;
    canvas.drawPath(
      Path()
        ..moveTo(hasta.dx, hasta.dy)
        ..lineTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..close(),
      Paint()..color = _ambar,
    );
    canvas.drawCircle(desde, 5, Paint()..color = _ambar);
  }

  @override
  bool shouldRepaint(_Flecha old) => old.globo != globo || old.zona != zona;
}

/// El recuadro de cada paso, siempre fijo en el centro de la ventana (decisión del usuario), sin salirse.
class _SitioGlobo extends SingleChildLayoutDelegate {
  static const _margen = 12.0, _barras = 135.0;

  /// En ventanas bajas y anchas (móvil en horizontal) el recuadro se ensancha para no tener que encogerse.
  static double ancho(double ventana, [double altoVentana = double.infinity]) =>
      math.max(0, math.min(altoVentana < 520 && ventana > altoVentana ? 640.0 : 420.0, ventana - 2 * _margen));

  /// Alto máximo: centrado, no llega a las barras de arriba (módulos y herramientas, unos 130 px), así nunca
  /// tapa un botón que se esté señalando. Si un recuadro no cabe, todos se reducen igual (ver [_escala]).
  static double alto(double ventana) =>
      math.max(0, math.min(ventana - 2 * _margen, math.max(220.0, ventana - 2 * (_tactil ? _barrasTactil : _barras))));

  /// En Android arriba solo está la barra de herramientas (los módulos van abajo o a la izquierda).
  static const _barrasTactil = 64.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints c) =>
      BoxConstraints(maxWidth: ancho(c.maxWidth, c.maxHeight), maxHeight: alto(c.maxHeight));

  @override
  Offset getPositionForChild(Size s, Size g) => Offset((s.width - g.width) / 2, (s.height - g.height) / 2);

  @override
  bool shouldRelayout(_SitioGlobo old) => false;
}

/// El mensaje del segundo tiempo: centrado bajo la zona (o encima si no cabe debajo), dentro de la ventana.
class _SitioMensaje extends SingleChildLayoutDelegate {
  _SitioMensaje(this.zona);
  final Rect zona;
  static const _margen = 12.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints c) =>
      BoxConstraints(maxWidth: math.min(760.0, c.maxWidth - 2 * _margen), maxHeight: c.maxHeight - 2 * _margen);

  @override
  Offset getPositionForChild(Size s, Size g) {
    final x = (zona.center.dx - g.width / 2).clamp(_margen, math.max(_margen, s.width - g.width - _margen)).toDouble();
    final debajo = zona.bottom + 18;
    final y = debajo + g.height <= s.height - _margen ? debajo : math.max(_margen, zona.top - 18 - g.height).toDouble();
    return Offset(x, y);
  }

  @override
  bool shouldRelayout(_SitioMensaje old) => old.zona != zona;
}
