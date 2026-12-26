// TotalTeca 2026 – «Añadir al catálogo…» desde la ficha de un juego, de un libro o revista EN PAPEL o de una
// película (DVD, Blu-ray, VHS… sin leerla en el lector; formato a elegir, grupo «Películas › Formato») (pedido por
// el usuario el 26/12/2026): lo que está en la estantería no se lee en ninguna unidad, así que se crea una unidad
// sin archivos con el soporte «Juego» (8) o «Libro o revista» (9), los datos de la ficha en sus notas y el código de
// barras en su campo. Las ROM, ISO y libros electrónicos ya están en el catálogo como archivos: desde ellos no se
// ofrece. Se elige el catálogo (cualquiera de los abiertos, también la sesión rápida) y el grupo: se propone
// «Juegos › Consola», «Libros» o «Revistas», que se crean si no existen. Todo se deshace de una vez.
// Al terminar se pregunta «¿Añadir otro?», como CD Bank al añadir discos.
import 'package:material_ui/material_ui.dart';
import 'package:totalteca/pantallas/dialogo_movible.dart';

import '../estado.dart';
import '../idioma/idioma.dart';
import '../nucleo/catalogo.dart';
import '../nucleo/modelos.dart';
import '../util/formato.dart';
import '../util/tactil.dart';
import 'acciones.dart' show abrirCatalogo, mostrarError, nuevoCatalogo;
import 'destino.dart' show grupoConNombre;
import 'emoji.dart';
import 'iconos.dart';

/// Lo que se añade: nombre de la unidad, soporte ([soporteJuego] o [soporteLibro]), notas (los datos de la ficha),
/// código de barras y grupo propuesto (de arriba abajo: «Juegos», «Super Nintendo»).
class ObjetoFisico {
  const ObjetoFisico({
    required this.nombre,
    required this.soporte,
    this.notas = '',
    this.codigoBarras = '',
    this.grupo = const [],
    this.formatos = const [],
  });
  final String nombre;
  final int soporte;
  final String notas, codigoBarras;
  final List<String> grupo;

  /// Formatos entre los que se elige (películas: DVD, Blu-ray…). El elegido se añade al grupo propuesto
  /// («Películas › DVD») y a las notas («Formato: DVD»), salvo [formatoOtro].
  final List<String> formatos;

  /// El objeto con el formato [f] elegido: en el grupo propuesto y en la primera línea de las notas.
  ObjetoFisico conFormato(String f) => f.isEmpty || f == formatoOtro
      ? this
      : ObjetoFisico(
          nombre: nombre,
          soporte: soporte,
          notas: '${tr('Formato')}: $f${notas.isEmpty ? '' : '\n$notas'}',
          codigoBarras: codigoBarras,
          grupo: [...grupo, f],
        );
}

/// Formatos de las películas (el último, «Otro», no añade nada al grupo ni a las notas).
String get formatoOtro => tr('Otro');
List<String> get formatosPelicula => ['DVD', 'Blu-ray', '4K Ultra HD', 'VHS', formatoOtro];

/// Formato elegido la última vez para cada soporte (para el siguiente).
final _ultimoFormato = <int, String>{};

/// Notas de la unidad con los datos de la ficha: «Dato: valor» por línea; la carátula o portada en su línea (de
/// ahí la saca Propiedades si hay conexión), los enlaces y, al final, la descripción.
String notasDeFicha(
  Iterable<(String, String)> datos, {
  Map<String, String> enlaces = const {},
  String imagen = '',
  String etiquetaImagen = '',
  String descripcion = '',
  String etiquetaDescripcion = '',
}) {
  final b = StringBuffer();
  for (final (k, v) in datos) {
    if (v.trim().isEmpty) continue;
    b.writeln('$k: ${v.replaceAll(RegExp(r'\s*\n\s*'), ' · ')}');
  }
  for (final MapEntry(:key, :value) in enlaces.entries) {
    if (value.isNotEmpty) b.writeln('${tr('Página en {base}', {'base': key})}: $value');
  }
  if (imagen.isNotEmpty) b.writeln('$etiquetaImagen: $imagen');
  if (descripcion.trim().isNotEmpty) {
    b
      ..writeln()
      ..writeln('$etiquetaDescripcion:')
      ..writeln(descripcion.trim());
  }
  return b.toString().trimRight();
}

/// Dirección de la carátula o portada guardada en las notas por [notasDeFicha] (o '' si no hay).
String imagenDeNotas(String notas) {
  for (final l in notas.split('\n')) {
    final m = RegExp(
      r'^(?:Carátula|Portada|Póster|Cover|Front cover|Poster)\s*:\s*(https?://\S+)\s*$',
      caseSensitive: false,
    ).firstMatch(l);
    if (m != null) return m.group(1)!;
  }
  return '';
}

/// Catálogo y grupo elegidos la última vez para cada soporte (para el siguiente, con «Añadir otro»). El grupo solo
/// se recuerda si no era el propuesto (el propuesto cambia con la consola).
final _ultimo = <int, ({Catalogo c, int? grupo, bool manual})>{};

/// Catálogo y grupo desde cuyo menú se pidió añadir («Añadir disco, película, libro o juego…»): la ventana de añadir
/// los trae elegidos (el grupo, en vez del propuesto). null = sin preferencia.
({Catalogo c, int? grupo})? destinoPedido;

/// Los catálogos donde se puede añadir: los abiertos (también la sesión rápida), sin las consultas ni el ejemplo
/// de la visita guiada. El activo primero.
List<SesionCatalogo> destinosObjeto(EstadoApp e) => [
  for (final s in [e.sesion, ...e.sesiones.where((x) => !identical(x, e.sesion))])
    if (s.catalogo != null && e.sesiones.contains(s) && !s.esConsulta && !s.ejemplo) s,
];

String nombreDestino(SesionCatalogo s) => s.rapida ? EstadoApp.nombreRapida : s.catalogo!.nombre;

/// Pregunta dónde se añade [o], lo añade y pregunta «¿Añadir otro?». Devuelve null si se canceló o falló, true si
/// se quiere añadir otro y false si se terminó.
Future<bool?> anadirObjetoAlCatalogo(BuildContext context, EstadoApp e, ObjetoFisico objeto) async {
  var o = objeto;
  final destinos = destinosObjeto(e);
  final eleccion = await mostrarDialogo<_Eleccion>(
    context: context,
    builder: (_) => _DialogoAnadirObjeto(estado: e, objeto: o, destinos: destinos),
  );
  if (eleccion == null || !context.mounted) return null;
  if (eleccion.formato.isNotEmpty) {
    _ultimoFormato[o.soporte] = eleccion.formato;
    o = o.conFormato(eleccion.formato);
  }
  final ses = eleccion.sesion;
  final c = ses.catalogo!;
  int id;
  String donde;
  try {
    final r = await crearObjeto(c, o, nombre: eleccion.nombre, grupo: eleccion.grupo, rutaGrupo: eleccion.rutaGrupo);
    id = r.id;
    donde = r.donde;
  } catch (err) {
    e.recargarSesion(ses);
    if (context.mounted) await mostrarError(context, err);
    return null;
  }
  _ultimo[o.soporte] = (c: c, grupo: eleccion.manual ? eleccion.grupo : null, manual: eleccion.manual);
  e.recargarSesion(ses);
  e.activar(ses);
  e.desplegarHasta(e.rutaUnidad(id));
  e.irA(id, null);
  if (!context.mounted) return false;
  final lugar = [nombreDestino(ses), if (donde.isNotEmpty) donde].join(' › ');
  return preguntarAnadirOtro(
    context,
    titulo: tr('Añadido al catálogo'),
    texto: o.soporte == soportePelicula
        ? tr('Se ha añadido «{nombre}» a «{lugar}». ¿Quieres añadir otra?', {'nombre': eleccion.nombre, 'lugar': lugar})
        : tr('Se ha añadido «{nombre}» a «{lugar}». ¿Quieres añadir otro?', {
            'nombre': eleccion.nombre,
            'lugar': lugar,
          }),
    otro: switch (o.soporte) {
      soporteJuego => tr('Añadir otro juego'),
      soportePelicula => tr('Añadir otra película'),
      _ => tr('Añadir otro libro o revista'),
    },
  );
}

/// Crea la unidad de [o] en [c]: en el grupo [grupo] o, si se da [rutaGrupo], en el grupo de esa ruta (creando lo
/// que falte). Con el código de barras. Todo en un solo paso de deshacer; si algo falla, no queda nada a medias.
/// Devuelve el id de la unidad y la ruta del grupo («Juegos › Super Nintendo»; '' = sin grupo).
Future<({int id, String donde})> crearObjeto(
  Catalogo c,
  ObjetoFisico o, {
  String? nombre,
  int? grupo,
  List<String> rutaGrupo = const [],
}) async {
  final n = (nombre ?? o.nombre).trim().isEmpty ? o.nombre : (nombre ?? o.nombre).trim();
  var hecho = false;
  var id = -1;
  var g = grupo;
  try {
    await c.agrupar(tr('Añadir «{nombre}»', {'nombre': n}), () {
      if (rutaGrupo.isNotEmpty) {
        int? padre;
        for (final parte in rutaGrupo.map((x) => x.trim()).where((x) => x.isNotEmpty)) {
          var sig = grupoConNombre(c, padre, parte);
          if (sig == null) {
            sig = c.crearGrupo(parte, padre: padre);
            hecho = true;
          }
          padre = sig;
        }
        g = padre;
      }
      id = c.anadirObjeto(n, o.soporte, grupo: g, notas: o.notas);
      hecho = true;
      if (o.codigoBarras.isNotEmpty) c.ponerCodigoBarras(id, o.codigoBarras);
    });
  } catch (_) {
    if (hecho) await c.deshacer();
    rethrow;
  }
  final gf = g;
  return (id: id, donde: gf == null ? '' : rutaDeGrupo(c.grupos(), gf));
}

/// «Juegos › Super Nintendo»: la ruta del grupo [id] desde arriba.
String rutaDeGrupo(List<Grupo> grupos, int id) {
  final porId = {for (final g in grupos) g.id: g};
  final partes = <String>[];
  int? x = id;
  var vueltas = 0;
  while (x != null && vueltas++ < 64) {
    final g = porId[x];
    if (g == null) break;
    partes.insert(0, g.nombre);
    x = g.padre;
  }
  return partes.join(' › ');
}

/// «¿Añadir otro?» al terminar de añadir algo (como CD Bank). true = añadir otro.
Future<bool> preguntarAnadirOtro(
  BuildContext context, {
  required String titulo,
  required String texto,
  required String otro,
  String terminar = '',
}) async =>
    await mostrarDialogo<bool>(
      context: context,
      encajar: true,
      builder: (d) => AlertDialog(
        scrollable: true,
        icon: const Icono(Icons.check_circle_outline),
        title: Text(titulo),
        content: Text(texto),
        actions: [
          TextButton(
            key: const ValueKey('terminar-anadir'),
            onPressed: () => Navigator.pop(d, false),
            child: Text(terminar.isEmpty ? tr('Terminar') : terminar),
          ),
          FilledButton.icon(
            key: const ValueKey('anadir-otro'),
            autofocus: true,
            onPressed: () => Navigator.pop(d, true),
            icon: const Icono(Icons.add),
            label: Text(otro),
          ),
        ],
      ),
    ) ??
    false;

class _Eleccion {
  const _Eleccion({
    required this.sesion,
    required this.nombre,
    this.grupo,
    this.rutaGrupo = const [],
    this.manual = false,
    this.formato = '',
  });
  final SesionCatalogo sesion;
  final String nombre, formato;

  final int? grupo;
  final List<String> rutaGrupo;

  /// El grupo no es el propuesto (se recuerda para el siguiente).
  final bool manual;
}

/// Valores especiales del desplegable de grupo.
const _propuesto = -1, _sinGrupo = -2, _nuevo = -3;

/// Valores especiales del desplegable de catálogo.
const _abrirOtro = 'abrir', _catalogoNuevo = 'nuevo';

class _DialogoAnadirObjeto extends StatefulWidget {
  const _DialogoAnadirObjeto({required this.estado, required this.objeto, required this.destinos});
  final EstadoApp estado;
  final ObjetoFisico objeto;
  final List<SesionCatalogo> destinos;

  @override
  State<_DialogoAnadirObjeto> createState() => _DialogoAnadirObjetoState();
}

class _DialogoAnadirObjetoState extends State<_DialogoAnadirObjeto> {
  late final _nombre = TextEditingController(text: widget.objeto.nombre);
  final _grupoNuevo = TextEditingController();
  late List<SesionCatalogo> _destinos = widget.destinos;

  /// null = aún no hay ningún catálogo abierto donde añadirlo (se abre o se crea desde el desplegable).
  SesionCatalogo? _sesion;
  late int _grupo;
  late String _formato = o.formatos.isEmpty
      ? ''
      : (o.formatos.contains(_ultimoFormato[o.soporte]) ? _ultimoFormato[o.soporte]! : o.formatos.first);

  ObjetoFisico get o => widget.objeto;

  /// El grupo propuesto con el formato elegido («Películas › DVD»).
  List<String> get _propuesta => o.conFormato(_formato).grupo;

  @override
  void initState() {
    super.initState();
    final u = _ultimo[o.soporte];
    final pedido = destinoPedido;
    final dePedido = pedido == null ? null : _destinos.where((s) => identical(s.catalogo, pedido.c)).firstOrNull;
    _sesion = dePedido ?? _destinos.where((s) => identical(s.catalogo, u?.c)).firstOrNull ?? _destinos.firstOrNull;
    final g = pedido?.grupo;
    _grupo = dePedido != null && g != null && _grupos.any((x) => x.id == g) ? g : _grupoInicial(u);
  }

  int _grupoInicial(({Catalogo c, int? grupo, bool manual})? u) {
    if (u != null && u.manual && identical(u.c, _sesion?.catalogo)) {
      final g = u.grupo;
      if (g == null) return _sinGrupo;
      if (_grupos.any((x) => x.id == g)) return g;
    }
    return _propuesta.isEmpty ? _sinGrupo : _propuesto;
  }

  @override
  void dispose() {
    _nombre.dispose();
    _grupoNuevo.dispose();
    super.dispose();
  }

  List<Grupo> get _grupos => _sesion?.catalogo?.grupos() ?? const [];

  /// El grupo propuesto ya existe entero en el catálogo elegido.
  bool get _propuestoExiste {
    final c = _sesion?.catalogo;
    if (c == null) return false;
    int? padre;
    for (final parte in _propuesta) {
      padre = grupoConNombre(c, padre, parte);
      if (padre == null) return false;
    }
    return true;
  }

  bool get _listo =>
      _sesion != null && _nombre.text.trim().isNotEmpty && (_grupo != _nuevo || _grupoNuevo.text.trim().isNotEmpty);

  /// «Abrir otro catálogo…» o «Catálogo nuevo…»: se abre en la ventana, junto a los demás, y pasa a ser el elegido
  /// (pedido por el usuario el 26/12/2026). Si se cancela, sigue el que estaba.
  /// Sube con cada «Abrir otro catálogo…»/«Catálogo nuevo…»: si se cancela o falla, el campo vuelve a enseñar el
  /// catálogo que había (se quedaba en «Abrir otro catálogo…»; A55 con la APK 30).
  int _vueltas = 0;

  Future<void> _otroCatalogo(String que) async {
    final e = widget.estado;
    final antes = e.sesiones.toSet();
    if (que == _abrirOtro) {
      await abrirCatalogo(context, e, null, true);
    } else {
      await nuevoCatalogo(context, e, junto: true);
    }
    if (!mounted) return;
    final nuevos = destinosObjeto(e);
    final abierto = nuevos.where((s) => !antes.contains(s)).firstOrNull ?? (que == _abrirOtro ? null : e.sesion);
    final previa = _sesion;
    setState(() {
      _vueltas++;
      _destinos = nuevos;
      if (abierto != null && nuevos.contains(abierto)) _sesion = abierto;
      if (_sesion != null && !nuevos.contains(_sesion)) _sesion = nuevos.firstOrNull;
      // Si se canceló y sigue el mismo catálogo, se queda también el grupo que había (volvía al propuesto: A55, APK 31).
      if (!identical(previa, _sesion)) _grupo = _propuesta.isEmpty ? _sinGrupo : _propuesto;
    });
  }

  void _aceptar() {
    if (!_listo) return;
    Navigator.pop(
      context,
      _Eleccion(
        sesion: _sesion!,
        nombre: _nombre.text.trim(),
        grupo: _grupo >= 0 ? _grupo : null,
        rutaGrupo: switch (_grupo) {
          _propuesto => _propuesta,
          _nuevo => [_grupoNuevo.text.trim()],
          _ => const [],
        },
        manual: _grupo != _propuesto,
        formato: _formato,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final grupos = [..._grupos]
      ..sort((a, b) => compararNombres(rutaDeGrupo(_grupos, a.id), rutaDeGrupo(_grupos, b.id)));
    final tactil = esTactil(context);
    final ancho = MediaQuery.sizeOf(context).width;
    final estrecho = ancho < 560;
    return AlertDialog(
      scrollable: true,
      // En el móvil en vertical, la ventana casi a todo el ancho (con los márgenes de siempre cortaba los textos).
      insetPadding: estrecho ? const EdgeInsets.symmetric(horizontal: 12, vertical: 24) : null,
      contentPadding: estrecho ? const EdgeInsets.fromLTRB(16, 12, 16, 8) : null,
      icon: Icono(iconoSoporte(o.soporte), color: colorSoporte(context, o.soporte)),
      title: Text(tr('Añadir al catálogo')),
      content: SizedBox(
        width: estrecho ? ancho - 56 : 500,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(switch (o.soporte) {
              soporteJuego => tr('Se añade como una unidad de tipo «Juego», con los datos de la ficha en sus notas.'),
              soportePelicula => tr(
                'Se añade como una unidad de tipo «Película», con los datos de la ficha en sus notas.',
              ),
              _ => tr('Se añade como una unidad de tipo «Libro o revista», con los datos de la ficha en sus notas.'),
            }, style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('nombre-objeto'),
              controller: _nombre,
              autofocus: !tactil,
              // En el móvil en vertical el nombre no cabía en una línea: se ve entero, en varias.
              minLines: 1,
              maxLines: 3,
              keyboardType: TextInputType.text,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(labelText: tr('Nombre en el catálogo'), border: const OutlineInputBorder()),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _aceptar(),
            ),
            if (o.formatos.isNotEmpty) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: const ValueKey('formato-objeto'),
                initialValue: _formato,
                isExpanded: true,
                decoration: InputDecoration(labelText: tr('Formato'), border: const OutlineInputBorder()),
                items: [for (final f in o.formatos) DropdownMenuItem(value: f, child: Text(f))],
                onChanged: (f) => setState(() => _formato = f ?? _formato),
              ),
            ],
            // El catálogo siempre a la vista, también con uno solo abierto, con «Abrir otro catálogo…» y
            // «Catálogo nuevo…».
            const SizedBox(height: 12),
            DropdownButtonFormField<Object>(
              key: ValueKey('catalogo-objeto-${_destinos.length}-${identityHashCode(_sesion)}-$_vueltas'),
              initialValue: _sesion,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: tr('Catálogo'),
                hintText: tr('Elige o crea un catálogo'),
                border: const OutlineInputBorder(),
              ),
              selectedItemBuilder: (_) => [
                for (final s in _destinos) _textoCampo(nombreDestino(s)),
                _textoCampo(tr('Abrir otro catálogo…')),
                _textoCampo(tr('Catálogo nuevo…')),
              ],
              items: [
                for (final s in _destinos) DropdownMenuItem(value: s, child: _textoOpcion(nombreDestino(s))),
                DropdownMenuItem(value: _abrirOtro, child: _textoOpcion(tr('Abrir otro catálogo…'))),
                DropdownMenuItem(value: _catalogoNuevo, child: _textoOpcion(tr('Catálogo nuevo…'))),
              ],
              onChanged: (v) {
                if (v is String) {
                  _otroCatalogo(v);
                  return;
                }
                if (v is! SesionCatalogo || identical(v, _sesion)) return;
                setState(() {
                  _sesion = v;
                  _grupo = _propuesta.isEmpty ? _sinGrupo : _propuesto;
                });
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              // Con otro catálogo, las opciones cambian: el desplegable se rehace.
              key: ValueKey('grupo-objeto-${identityHashCode(_sesion)}'),
              initialValue: _grupo,
              isExpanded: true,
              decoration: InputDecoration(labelText: tr('Grupo'), border: const OutlineInputBorder()),
              selectedItemBuilder: (_) => [
                if (_propuesta.isNotEmpty)
                  _textoCampo(
                    _propuestoExiste
                        ? _propuesta.join(' › ')
                        : tr('{grupo} (nuevo)', {'grupo': _propuesta.join(' › ')}),
                  ),
                for (final g in grupos) _textoCampo(rutaDeGrupo(_grupos, g.id)),
                _textoCampo(tr('Sin grupo')),
                _textoCampo(tr('Grupo nuevo…')),
              ],
              items: [
                if (_propuesta.isNotEmpty)
                  DropdownMenuItem(
                    value: _propuesto,
                    child: _textoOpcion(
                      _propuestoExiste
                          ? _propuesta.join(' › ')
                          : tr('{grupo} (nuevo)', {'grupo': _propuesta.join(' › ')}),
                    ),
                  ),
                for (final g in grupos) DropdownMenuItem(value: g.id, child: _textoOpcion(rutaDeGrupo(_grupos, g.id))),
                DropdownMenuItem(value: _sinGrupo, child: Text(tr('Sin grupo'))),
                DropdownMenuItem(value: _nuevo, child: Text(tr('Grupo nuevo…'))),
              ],
              onChanged: (v) => setState(() => _grupo = v ?? _grupo),
            ),
            if (_grupo == _nuevo) ...[
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('grupo-nuevo-objeto'),
                controller: _grupoNuevo,
                autofocus: !tactil,
                decoration: InputDecoration(
                  labelText: tr('Nombre del grupo nuevo'),
                  border: const OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _aceptar(),
              ),
            ],
            if (o.codigoBarras.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                tr('Código de barras: {codigo}', {'codigo': o.codigoBarras}),
                style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancelar'))),
        FilledButton.icon(
          key: const ValueKey('anadir-objeto'),
          onPressed: _listo ? _aceptar : null,
          icon: const Icono(Icons.add),
          label: Text(tr('Añadir')),
        ),
      ],
    );
  }
}

/// Texto de una opción de los desplegables: entero, en dos líneas si hace falta (en el móvil en vertical se cortaba
/// «Juegos › Super Nintendo (nue…»).
Widget _textoOpcion(String texto) => Text(texto, maxLines: 2, overflow: TextOverflow.ellipsis);

/// Lo mismo dentro del campo, ya elegido.
Widget _textoCampo(String texto) => Align(
  alignment: AlignmentDirectional.centerStart,
  child: Text(texto, maxLines: 2, overflow: TextOverflow.ellipsis),
);
