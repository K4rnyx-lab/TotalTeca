// TotalTeca 2026 – visita guiada (tutorial inicial): sobre la ventana real, oscurece todo menos la zona
// que se explica y un globo dice qué es y qué hacer. Sale sola en el primer arranque y se vuelve a ver
// desde Inicio y desde la Ayuda («Ver el tutorial»). Sin catálogo abierto, la segunda parte se enseña
// sobre un «Catálogo de ejemplo» con datos inventados, que se cierra solo al terminar, sin guardar.
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../estado.dart';
import 'emoji.dart';

/// Zonas de la ventana que señala la visita (una clave por zona).
final _claves = <String, GlobalKey>{};

GlobalKey claveVisita(String zona) => _claves.putIfAbsent(zona, () => GlobalKey(debugLabel: 'visita:$zona'));

/// Marca [child] como la zona [zona] de la visita guiada.
Widget zonaVisita(String zona, Widget child) => KeyedSubtree(key: claveVisita(zona), child: child);

/// Nombre del catálogo de ejemplo (también el del archivo, en la carpeta temporal).
const nombreEjemplo = 'Catálogo de ejemplo';

class _Paso {
  const _Paso(this.zona, this.titulo, this.texto, {this.conCatalogo = false});

  /// Zona señalada (null = globo en el centro, sin señalar nada).
  final String? zona;
  final String titulo;
  final String Function(_VisitaState v) texto;

  /// Se enseña con un catálogo abierto (el del usuario o el de ejemplo); si no, en Inicio.
  final bool conCatalogo;
}

final _pasos = <_Paso>[
  _Paso(
    null,
    'Bienvenido a $nombrePrograma',
    (_) =>
        'Esta visita te enseña en 10 pasos lo básico para empezar.\n\n'
        '• «Siguiente» (o la flecha →) avanza y «Anterior» (←) vuelve.\n'
        '• «Saltar» o Esc la cierra en cualquier momento.\n\n'
        'Puedes volver a verla cuando quieras con «Ver el tutorial», en Inicio o en la Ayuda.',
  ),
  _Paso(
    'inicio_tarjetas',
    'Empieza aquí',
    (_) =>
        'Para empezar, elige una de estas opciones:\n\n'
        '• Nuevo catálogo: uno vacío, al que luego añades tus discos.\n'
        '• Abrir catálogo: uno de TotalTeca ya guardado (.tteca).\n'
        '• Importar de CD Bank: trae tu catálogo .cba con sus grupos, unidades y archivos.\n'
        '• Abrir colección: varios catálogos guardados juntos, de una vez.',
  ),
  _Paso(
    'inicio_unidades',
    'Unidades conectadas',
    (_) =>
        'Aquí salen los discos duros, pendrives y lectores de CD/DVD conectados al PC.\n\n'
        'Con un catálogo abierto, desde aquí mismo puedes añadir una unidad, actualizarla, verla en el '
        'catálogo o expulsarla con seguridad.',
  ),
  _Paso(
    'modulos',
    'La barra de módulos',
    (v) =>
        '${v.conEjemplo ? 'Para enseñarte el resto se ha abierto un «$nombreEjemplo» con datos inventados. '
                  'Se cerrará solo al terminar la visita, sin guardar nada.' : 'Seguimos sobre tu catálogo «${v.nombreCatalogo}»: la visita solo lo enseña, no cambia nada.'}\n\n'
        'Arriba cambias de pantalla: Inicio, Catálogo, Buscar, Duplicados, Estadísticas, Préstamos e Informes. '
        'Desde cualquiera de ellas, Esc te devuelve al catálogo.',
    conCatalogo: true,
  ),
  _Paso(
    'arbol',
    'El árbol',
    (_) =>
        'A la izquierda está todo lo catalogado: el catálogo, sus grupos (por ejemplo «Discos duros»), las '
        'unidades de cada grupo y sus carpetas.\n\n'
        '• Un clic en una fila la abre; la flecha ▸ la despliega.\n'
        '• Con el botón derecho tienes todo lo que se puede hacer con ella: cambiar el nombre, mover, '
        'eliminar del catálogo, Propiedades…',
    conCatalogo: true,
  ),
  _Paso(
    'lista',
    'La lista y la ficha',
    (_) =>
        'A la derecha, el contenido de lo elegido en el árbol.\n\n'
        '• Doble clic en una carpeta entra en ella.\n'
        '• Un clic en el título de una columna ordena por ella; con el botón derecho eliges qué columnas ver.\n\n'
        'Debajo, la ficha rápida resume lo elegido: datos del disco, lo catalogado y el espacio libre.',
    conCatalogo: true,
  ),
  _Paso(
    'anadir',
    'Añadir una unidad',
    (_) =>
        'Para catalogar un disco:\n\n'
        '1. Conéctalo al PC (o mete el CD/DVD).\n'
        '2. Pulsa «Añadir unidad» (Ctrl+D).\n'
        '3. Elige la unidad (o solo algunas carpetas) y el grupo.\n'
        '4. Pulsa «Añadir».\n\n'
        'Si el disco cambia, «Actualizar unidad» (F5) lo vuelve a leer.',
    conCatalogo: true,
  ),
  _Paso(
    'buscar',
    'Buscar',
    (_) =>
        'Pulsa «Buscar», escribe parte de un nombre y pulsa Intro: salen todos los archivos y carpetas que '
        'coinciden y en qué unidad están, aunque ese disco no esté conectado.\n\n'
        'También puedes filtrar por tipo, tamaño, fecha, etiquetas o valoración.',
    conCatalogo: true,
  ),
  _Paso(
    'guardar',
    'Guardar',
    (_) =>
        'Importante: los cambios no se guardan solos. Trabajas sobre una copia y el catálogo solo cambia al '
        'pulsar «Guardar» (Ctrl+S).\n\n'
        'Si cierras el programa con cambios sin guardar, TotalTeca te lo pregunta antes.',
    conCatalogo: true,
  ),
  _Paso(
    'ayuda',
    'La ayuda',
    (v) =>
        'Pulsa este botón (o F1) en cualquier pantalla: se abre la ayuda del tema donde estás, con índice y '
        'buscador, explicada paso a paso. Junto al programa tienes también el manual en PDF.\n\n'
        '¡Ya está! Pulsa «Terminar» para empezar${v.conEjemplo ? ' (el catálogo de ejemplo se cerrará)' : ''}.',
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
        estado.unidades.where((u) => u.nombre == 'Fotos y vídeos 2024').firstOrNull ?? estado.unidades.firstOrNull;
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
  final _claveGlobo = GlobalKey();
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
    Rect? r;
    final ro = zona == null ? null : claveVisita(zona).currentContext?.findRenderObject();
    if (ro is RenderBox && ro.attached && ro.hasSize) {
      r = ro.localToGlobal(Offset.zero) & ro.size;
      // Lo que queda fuera de la ventana no se señala.
      final pantalla = Offset.zero & MediaQuery.sizeOf(context);
      r = r.intersect(pantalla);
      if (r.width <= 0 || r.height <= 0) r = null;
    }
    final g = _claveGlobo.currentContext?.findRenderObject();
    final rg = g is RenderBox && g.attached && g.hasSize ? g.localToGlobal(Offset.zero) & g.size : null;
    if (r != _zona || rg != _rectGlobo) {
      setState(() {
        _zona = r;
        _rectGlobo = rg;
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
    final hueco = _zona?.inflate(6);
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
          // El recuadro, siempre fijo en el centro (decisión del usuario); una flecha señala la zona.
          Positioned.fill(
            child: CustomSingleChildLayout(
              delegate: _SitioGlobo(hueco),
              child: KeyedSubtree(key: _claveGlobo, child: _globo(context, paso)),
            ),
          ),
          if (hueco != null && _rectGlobo != null)
            Positioned.fill(
              child: IgnorePointer(child: CustomPaint(painter: _Flecha(_rectGlobo!, hueco))),
            ),
        ],
      ),
    );
  }

  Widget _globo(BuildContext context, _Paso paso) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final ultimo = _paso == _pasos.length - 1;
    return Material(
      key: const ValueKey('globo_visita'),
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
                    'Paso ${_paso + 1} de ${_pasos.length}',
                    style: t.labelLarge?.copyWith(color: cs.onPrimary),
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: cs.onPrimary),
                  onPressed: _cerrar,
                  child: Text(ultimo ? 'Cerrar (Esc)' : 'Saltar (Esc)'),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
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
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: Row(
              children: [
                OutlinedButton.icon(
                  onPressed: _paso == 0 || _preparando ? null : () => _ir(_paso - 1),
                  icon: const Icono(Icons.arrow_back, size: 18),
                  label: const Text('Anterior'),
                ),
                const Spacer(),
                FilledButton.icon(
                  onPressed: _preparando ? null : () => _ir(_paso + 1),
                  icon: Icono(ultimo ? Icons.check : Icons.arrow_forward, size: 18),
                  label: Text(ultimo ? 'Terminar' : 'Siguiente'),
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

/// Sitio del recuadro: en el centro de la ventana (decisión del usuario). Solo si ahí tapa la zona, va a un
/// segundo sitio fijo: centrado arriba o abajo, o a la izquierda o la derecha, el primero donde no la tape (o el
/// que menos la tape). Nunca sale de la ventana.
class _SitioGlobo extends SingleChildLayoutDelegate {
  _SitioGlobo(this.zona);
  final Rect? zona;
  static const _margen = 12.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints c) {
    final ancho = math.min(420.0, c.maxWidth - 2 * _margen);
    return BoxConstraints(minWidth: ancho, maxWidth: ancho, maxHeight: math.max(0, c.maxHeight - 2 * _margen));
  }

  @override
  Offset getPositionForChild(Size s, Size g) {
    final cx = (s.width - g.width) / 2, cy = (s.height - g.height) / 2;
    final centro = Offset(cx, cy);
    final z = zona?.inflate(8);
    if (z == null) return centro;
    final abajo = math.max(_margen, s.height - g.height - _margen);
    final derecha = math.max(_margen, s.width - g.width - _margen);
    final sitios = [
      centro,
      // Lo más lejos posible de la zona: si está abajo, arriba; si está arriba, abajo.
      if (z.center.dy > s.height / 2) ...[
        Offset(cx, _margen),
        Offset(cx, abajo),
      ] else ...[
        Offset(cx, abajo),
        Offset(cx, _margen),
      ],
      if (z.center.dx > s.width / 2) ...[
        Offset(_margen, cy),
        Offset(derecha, cy),
      ] else ...[
        Offset(derecha, cy),
        Offset(_margen, cy),
      ],
    ];
    double tapa(Offset o) {
      final r = (o & g).intersect(z);
      return r.width <= 0 || r.height <= 0 ? 0 : r.width * r.height;
    }

    for (final o in sitios) {
      if (tapa(o) == 0) return o;
    }
    // Ninguno libre: el que menos tape (en empate, el centro, que va primero).
    var mejor = sitios.first;
    for (final o in sitios.skip(1)) {
      if (tapa(o) < tapa(mejor) - 1) mejor = o;
    }
    return mejor;
  }

  @override
  bool shouldRelayout(_SitioGlobo old) => old.zona != zona;
}
