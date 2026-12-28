// TotalTeca 2026 – ventana principal, al estilo de Easy CD-DA: barra de módulos
// arriba, barra de herramientas, módulo en el centro y barra de estado abajo.
import '../util/tactil.dart';
import 'dart:async';
import 'dart:io';
import 'dart:ui' show AppExitResponse;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/rendering.dart' show RendererBinding;
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../estado.dart';
import '../nucleo/catalogo.dart';
import '../nucleo/modelos.dart';
import '../util/musicbrainz.dart' show esperaMB;
import '../util/antiguedad.dart';
import '../util/unidades_android.dart' show hayBarraNavegacion, puedeVolverAlConectar, volverAlConectarAndroid;
import 'casilla_menu.dart' show OpcionMenu;
import '../util/ayuda_raton.dart';
import '../util/elegir_archivo.dart' show copiaEnCurso, CopiaEnCurso;
import '../util/formato.dart';
import '../util/conectadas.dart';
import 'acciones.dart';
import 'rapida.dart';
import 'panel_unidades.dart' show mostrarMenuUnidadConectada, esDiscoVideoConectado, juegoDelDiscoConectado;
import 'pelicula_tmdb.dart' show buscarPeliculaTmdb, pedirClaveTmdb;
import 'clave_discogs.dart';
import '../util/codigo_producto.dart' show discogsTokenCompilado;
import 'juego.dart' show buscarJuego, pedirClavesJuegos;
import 'libro.dart' show pedirClaveGoogleBooks;
import '../util/tmdb.dart' show tmdbTokenCompilado;
import 'portapapeles.dart';
import 'ayuda.dart';
import 'buscar.dart';
import 'duplicados.dart';
import 'estadisticas.dart';
import 'prestamos.dart';
import 'catalogo_vista.dart';
import 'iconos.dart';
import 'informes.dart';
import 'inicio.dart';
import 'emoji.dart';
import 'colecciones.dart';
import 'tutorial.dart';
import 'elegir_idioma.dart';
import '../idioma/idioma.dart';

/// Lo que debe cerrarse con Esc antes de volver al catálogo (lo pone la pantalla que tenga algo
/// abierto encima, como el historial de Buscar). Devuelve true si ha cerrado algo.
bool Function()? antesDeEsc;

class VentanaPrincipal extends StatefulWidget {
  const VentanaPrincipal({super.key, required this.estado, this.abrirAlEmpezar});
  final EstadoApp estado;
  final String? abrirAlEmpezar;

  @override
  State<VentanaPrincipal> createState() => _VentanaPrincipalState();
}

class _VentanaPrincipalState extends State<VentanaPrincipal> {
  /// Todo lo que va bajo la barra de módulos: con la misma clave, girar el aparato (barra abajo ↔ a la izquierda)
  /// no rehace las pantallas y se conserva lo elegido (tipo de informe, resultados de Buscar…).
  final _claveResto = GlobalKey();
  EstadoApp get estado => widget.estado;
  late final AppLifecycleListener _ciclo;

  @override
  void initState() {
    super.initState();
    // Al cerrar la ventana: si hay cambios sin guardar, se pregunta. En Windows lo avisa
    // la propia ventana (windows/runner/flutter_window.cpp) por el canal «totalteca/ventana».
    _ciclo = AppLifecycleListener(
      onExitRequested: () async => await _puedeSalir() ? AppExitResponse.exit : AppExitResponse.cancel,
    );
    _canalVentana.setMethodCallHandler((llamada) async {
      if (llamada.method == 'cerrar') return _puedeSalir();
      // Doble clic en un catálogo o una colección con TotalTeca ya abierto (windows/runner/una_copia.cpp).
      if (llamada.method == 'abrir' && llamada.arguments is String) {
        _abrirRecibido(llamada.arguments as String);
        return null;
      }
      throw MissingPluginException();
    });
    // Atajos globales: funcionan aunque el foco se haya perdido (p. ej. tras cambiar de módulo).
    HardwareKeyboard.instance.addHandler(_teclaGlobal);
    estado.alTerminarSeguido = _alTerminarSeguido;
    estado.conectadas
      ..alCambiar = _alCambiarUnidades
      ..alDiscoEnBlanco = _alDiscoEnBlanco
      ..empezar();
    // Primer arranque: la visita guiada (salvo si se abre el programa con un archivo: entonces sale la
    // próxima vez). Después, hasta marcar «No volver a mostrar»: cómo conservar los catálogos originales.
    // Antes que nada, en el primer arranque, el idioma (sale marcado el de Windows).
    final visita = !estado.ajustes.tutorialVisto && widget.abrirAlEmpezar == null;
    if (visita || estado.ajustes.avisoOriginales || estado.ajustes.idiomaPorElegir) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (estado.ajustes.idiomaPorElegir && mounted) await elegirIdioma(context, estado, primeraVez: true);
        if (visita && mounted) await verVisitaGuiada(context, estado);
        if (estado.ajustes.avisoOriginales && mounted) await avisoConservarOriginales(context, estado);
      });
    }
    // Al arrancar con una colección (doble clic en un .ttcol): se abre esa colección.
    final arg = widget.abrirAlEmpezar;
    if (arg != null && p.extension(arg).toLowerCase() == extColeccion) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) abrirColeccion(context, estado, arg);
      });
      return;
    }
    // Al arrancar: el catálogo que se pasa al programa o, si no, todos los que estaban abiertos.
    final rutas = widget.abrirAlEmpezar != null
        ? [widget.abrirAlEmpezar!]
        : estado.ajustes.abrirUltimos
        ? estado.ajustes.abiertos.where((x) => File(x).existsSync()).toList()
        : <String>[];
    if (rutas.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        // Se queda activo el primero, como estaba.
        for (final r in rutas) {
          if (!mounted) return;
          // Solo los de la última vez se abren sin preguntar; un catálogo pasado al programa sí pregunta.
          await abrirCatalogo(context, estado, r, widget.abrirAlEmpezar == null);
        }
        final primero = estado.sesionDe(rutas.first);
        if (primero != null) estado.activar(primero);
      });
    }
  }

  static const _canalVentana = MethodChannel('totalteca/ventana');

  /// Abre el archivo que pasa otra copia del programa, como si se hubiera elegido con «Abrir».
  Future<void> _abrirRecibido(String ruta) async {
    // Si hay una tarea en marcha (guardar, leer una unidad…), se espera a que termine.
    while (mounted && !_libre) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    if (!mounted) return;
    if (p.extension(ruta).toLowerCase() == extColeccion) {
      await abrirColeccion(context, estado, ruta);
    } else {
      await abrirCatalogo(context, estado, ruta);
    }
  }

  Future<bool> _puedeSalir() async {
    if (!mounted) return true;
    // Si hay un cuadro abierto (p. ej. otra pregunta), se cierra primero para poder preguntar.
    Navigator.of(context).popUntil((r) => r.isFirst);
    // Se pregunta por cada catálogo abierto con cambios sin guardar.
    for (final s in estado.conCambios.toList()) {
      if (!mounted) return true;
      estado.activar(s);
      if (!await puedeCerrarCatalogo(context, estado, s)) return false;
    }
    // La sesión rápida: si tiene algo, se pregunta (no se guarda nada).
    final rapida = estado.sesionRapida;
    if (rapida != null && mounted) {
      estado.activar(rapida);
      if (!await puedeCerrarRapida(context, estado, rapida)) return false;
    }
    // Ya se sale: se cierran aquí los catálogos y se borran sus copias de trabajo de %TEMP%\TotalTeca
    // (al cerrar con la X, Windows quita la ventana sin pasar por dispose y se quedaban allí).
    estado.cerrarTodos();
    return true;
  }

  /// Lo que hace Esc (y en Android, el botón Atrás antes de salir). Devuelve si ha hecho algo.
  bool _hacerEsc() {
    // El mensaje de abajo (si lo hay) también se quita con Esc.
    ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
    if (antesDeEsc?.call() ?? false) return true;
    // Con «Seleccionar» pulsado, Esc lo apaga antes que nada, en cualquier momento (pedido por el usuario),
    // salvo cambiando un nombre en el catálogo, donde Esc cancela el cambio.
    if (estado.modoSeleccion &&
        (estado.modulo != Modulo.catalogo ||
            FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<EditableText>() == null)) {
      estado.alternarModoSeleccion();
      return true;
    }
    if (!estado.enInicio && estado.modulo != Modulo.catalogo && estado.catalogo != null) {
      // Como en el catálogo (pedido por el usuario): si hay algo marcado (p. ej. en «Lo que elijas»
      // de Informes), el primer Esc lo desmarca ahí mismo; el siguiente vuelve al catálogo.
      if (estado.hayMarcas) {
        estado.quitarMarcas();
        return true;
      }
      estado.verCatalogo();
      return true;
    }
    // En el catálogo (pedido por el usuario): Esc quita las marcas de todos los niveles y catálogos; después,
    // cada Esc sube un nivel plegando el árbol hasta dejar solo los catálogos plegados; y otra vez, nada
    // elegido (la lista y la ficha en blanco). La flecha «Subir un nivel» no pliega nada. Cambiando un
    // nombre, Esc es de él.
    if (!estado.enInicio && estado.modulo == Modulo.catalogo && estado.catalogo != null) {
      if (FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<EditableText>() != null) {
        return false;
      }
      if (estado.hayMarcas) {
        estado.quitarMarcas();
        return true;
      }
      // Sin marcas: sube un nivel y pliega el árbol; en el catálogo, lo pliega todo; luego, nada elegido.
      if (estado.recogerUnNivel()) return true;
    }
    return false;
  }

  /// Móvil, en el catálogo (un panel cada vez): Atrás sube de carpeta en el contenido y, arriba del todo, vuelve
  /// al árbol; desde «Unidades», también al árbol. Las marcas y «Seleccionar» van antes (como Esc).
  bool _atrasMovil() {
    if (formaPantalla(context) != Forma.movil) return false;
    if (estado.enInicio || estado.modulo != Modulo.catalogo || estado.catalogo == null) return false;
    if (estado.hayMarcas || estado.modoSeleccion) return false;
    final panel = estado.panelMovil;
    switch (panel.value) {
      case PanelMovil.arbol:
        return false;
      case PanelMovil.unidades:
        panel.value = PanelMovil.arbol;
        return true;
      case PanelMovil.contenido:
        final s = estado.seleccion;
        if (s is NodoCarpeta || (s is NodoUnidad && estado.ubicacion?.carpeta != null)) {
          subirNivel(estado);
        } else {
          panel.value = PanelMovil.arbol;
        }
        return true;
    }
  }

  /// Botón Atrás de Android (pedido por el usuario el 20/12/2026): lo mismo que Esc; cuando Esc ya no hace nada,
  /// vuelve a Inicio y, en Inicio, con dos pulsaciones seguidas sale del programa preguntando por los catálogos con cambios sin guardar.
  Future<void> _atras() async {
    if (_atrasMovil()) return;
    if (_hacerEsc()) return;
    if (!estado.enInicio && estado.catalogo != null) {
      estado.verInicio();
      return;
    }
    // Como en muchas apps de Android (pedido por el usuario el 20/12/2026): el primer Atrás en Inicio solo avisa;
    // el segundo, antes de 2 s, sale (preguntando antes por los cambios sin guardar).
    final ahora = DateTime.now();
    final antes = _ultimoAtras;
    if (antes == null || ahora.difference(antes) > const Duration(seconds: 2)) {
      _ultimoAtras = ahora;
      final avisos = ScaffoldMessenger.maybeOf(context);
      avisos?.hideCurrentSnackBar();
      avisos?.showSnackBar(
        SnackBar(content: Text(tr('Pulsa Atrás otra vez para salir')), duration: const Duration(seconds: 2)),
      );
      return;
    }
    _ultimoAtras = null;
    ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
    if (await _puedeSalir()) await SystemNavigator.pop();
  }

  DateTime? _ultimoAtras;

  bool _teclaGlobal(KeyEvent ev) {
    if (ev is! KeyDownEvent || !mounted) return false;
    // Con un cuadro de diálogo abierto, los atajos de la ventana no actúan.
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return false;
    // Esc: primero cierra lo que haya encima (p. ej. el historial de Buscar); si no, desde Buscar,
    // Duplicados, Estadísticas, Préstamos o Informes quita las marcas y, otra vez, vuelve al catálogo; en el catálogo quita las marcas y
    // después la selección del árbol (salvo cambiando un nombre en la fila: ahí lo cancela).
    if (ev.logicalKey == LogicalKeyboardKey.escape) return _hacerEsc();
    // Escribiendo en una casilla de texto, Ctrl+Z/Y/C/X/V son de ese texto, no del catálogo.
    final deTexto = {
      LogicalKeyboardKey.keyZ,
      LogicalKeyboardKey.keyY,
      LogicalKeyboardKey.keyC,
      LogicalKeyboardKey.keyX,
      LogicalKeyboardKey.keyV,
    };
    if (deTexto.contains(ev.logicalKey) &&
        FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<EditableText>() != null) {
      return false;
    }
    for (final a in _atajos().entries) {
      if (a.key.accepts(ev, HardwareKeyboard.instance)) {
        a.value();
        return true;
      }
    }
    return false;
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_teclaGlobal);
    _canalVentana.setMethodCallHandler(null);
    _ciclo.dispose();
    _desplAvisos.dispose();
    estado.alTerminarSeguido = null;
    estado.conectadas
      ..alCambiar = null
      ..alDiscoEnBlanco = null
      ..parar();
    estado.cerrarTodos();
    super.dispose();
  }

  /// Avisos de unidades conectadas: se quedan hasta que los cierras o quitas la unidad.
  final List<({String raiz, Volumen v})> _avisos = [];

  /// Unidades conectadas con «¿Añadir otra?» abierta: su aviso sale al cerrarla ([_alTerminarSeguido]).
  final Set<String> _avisosAplazados = {};

  void _alTerminarSeguido(String? excepto) {
    if (!mounted) return;
    final raices = {..._avisosAplazados}..remove(excepto);
    _avisosAplazados.clear();
    final nuevas = [
      for (final u in estado.conectadas.lista)
        if (raices.contains(u.raiz)) u,
    ];
    if (nuevas.isNotEmpty) _alCambiarUnidades(nuevas, const {});
  }

  void _alCambiarUnidades(List<UnidadConectada> nuevas, Set<String> quitadas) {
    if (!mounted) return;
    setState(() {
      _avisos.removeWhere((a) => quitadas.contains(a.raiz));
      _avisosAplazados.removeAll(quitadas);
      if (!estado.ajustes.avisarUnidades) return;
      if (estado.anadiendoSeguido) {
        _avisosAplazados.addAll([
          for (final u in nuevas)
            if (u.volumen != null && !u.enLaNube) u.raiz,
        ]);
        return;
      }
      for (final u in nuevas) {
        final v = u.volumen;
        if (v == null || u.enLaNube) continue;
        _avisos
          ..removeWhere((a) => a.raiz == u.raiz)
          ..add((raiz: u.raiz, v: v));
      }
    });
  }

  /// Avisos de discos en blanco metidos en un lector.
  final List<UnidadConectada> _avisosBlanco = [];

  void _alDiscoEnBlanco(UnidadConectada u) {
    if (!mounted || !estado.ajustes.avisarUnidades) return;
    setState(
      () => _avisosBlanco
        ..removeWhere((x) => x.raiz == u.raiz)
        ..add(u),
    );
  }

  Widget _avisoBlanco(BuildContext context, UnidadConectada u) {
    final cs = Theme.of(context).colorScheme;
    final l = u.lector!;
    final datos = [
      if (l.tipoDisco.isNotEmpty) l.tipoDisco,
      if (l.capacidadEnBlanco > 0) tr('unos {x}', {'x': tamanoLegible(l.capacidadEnBlanco)}),
    ].join(', ');
    return Material(
      color: cs.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
        child: Row(
          children: [
            Icono(Icons.album_outlined, color: cs.onTertiaryContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                tr(
                  'Hay un disco en blanco en {letra}{x}. '
                  'No tiene nada que catalogar; cuando esté el módulo «Grabar» podrás grabarlo desde aquí.',
                  {'letra': u.letra, 'x': datos.isEmpty ? '' : ' ($datos)'},
                ),
                style: TextStyle(color: cs.onTertiaryContainer),
              ),
            ),
            TextButton.icon(
              icon: const Icono(Icons.eject_outlined),
              onPressed: () => expulsarUnidad(context, estado, u.raiz),
              label: Text(tr('Expulsar')),
            ),
            IconButton(
              tooltip: tr('Cerrar este aviso'),
              icon: Icono(Icons.close, color: cs.onTertiaryContainer),
              onPressed: () => setState(() => _avisosBlanco.removeWhere((x) => x.raiz == u.raiz)),
            ),
          ],
        ),
      ),
    );
  }

  final _desplAvisos = ScrollController();

  /// Avisos de unidades y discos en blanco. Si son muchos, ocupan como mucho un tercio de la
  /// ventana y se desplazan (así no empujan el resto fuera de la pantalla).
  Widget _zonaAvisos(BuildContext context) {
    final blancos = [
      for (final u in _avisosBlanco)
        if (estado.conectadas.lista.any((x) => x.raiz == u.raiz && x.enBlanco)) u,
    ];
    final total = _avisos.length + blancos.length;
    if (total == 0) return const SizedBox.shrink();
    final lista = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final a in _avisos) ...[_aviso(context, a), const Divider()],
        for (final u in blancos) ...[_avisoBlanco(context, u), const Divider()],
      ],
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (total > 1)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 8, 2),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    tr('{total} avisos de unidades conectadas', {'total': total}),
                    style: Theme.of(context).textTheme.labelLarge,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton.icon(
                  icon: const Icono(Icons.clear_all, size: 18),
                  onPressed: () => setState(() {
                    _avisos.clear();
                    _avisosBlanco.clear();
                  }),
                  label: Text(tr('Cerrar todos')),
                ),
              ],
            ),
          ),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height / 3),
          child: Scrollbar(
            controller: _desplAvisos,
            thumbVisibility: true,
            child: SingleChildScrollView(controller: _desplAvisos, child: lista),
          ),
        ),
      ],
    );
  }

  void _quitarAviso(String raiz) => setState(() => _avisos.removeWhere((a) => a.raiz == raiz));

  /// Aviso de una unidad conectada: si ya está en el catálogo, ofrece verla o actualizarla;
  /// si no, añadirla (y si no hay catálogo abierto, abrir o crear uno para añadirla).
  Widget _aviso(BuildContext context, ({String raiz, Volumen v}) a) {
    final v = a.v, raiz = a.raiz;
    final cs = Theme.of(context).colorScheme;
    // En Android, solo el nombre: la ruta (/storage/1234-ABCD) no le dice nada a nadie.
    final nombre = v.etiqueta.isEmpty || v.etiqueta == '/'
        ? raiz
        : Platform.isAndroid
        ? comillas(v.etiqueta)
        : '${comillas(v.etiqueta)} ($raiz)';
    final datos = [
      if (v.soporteMostrado != 0) nombreSoporte(v.soporteMostrado),
      if (v.capacidad > 0) tamanoLegible(v.capacidad),
      if (v.sistemaArchivos.isNotEmpty) v.sistemaArchivos,
    ].join(' · ');
    final ya = _hayCatalogo ? estado.unidadesConSerie(v.serie) : const <({SesionCatalogo s, Unidad u})>[];
    void cerrar() => _quitarAviso(raiz);
    // El aviso solo se quita si de verdad se lee la unidad (cancelar lo deja).
    Future<void> anadir() async {
      if (!_libre) return;
      if (!_hayCatalogo) return;
      if (await anadirUnidad(context, estado, raiz)) cerrar();
    }

    // Leerla en la sesión rápida, sin añadirla a ningún catálogo (pedido por el usuario).
    final rapido = AyudaRaton(
      mensaje: tr('Leerla en la sesión rápida para consultarla o sacar informes, sin añadirla a ningún catálogo'),
      child: TextButton.icon(
        icon: Icono(iconoRapida, size: 18, color: colorRapida),
        onPressed: !_libre
            ? null
            : () async {
                int cuantas() => estado.sesionRapida?.catalogo?.unidades().length ?? 0;
                final antes = cuantas();
                await leerVariasRapido(
                  context,
                  estado,
                  discos: estado.conectadas.lista.any((x) => x.raiz == raiz && x.esLector),
                  marcar: raiz,
                );
                // El aviso se quita solo si de verdad se leyó algo.
                if (mounted && cuantas() > antes) cerrar();
              },
        label: Text(tr('Consulta rápida…')),
      ),
    );
    final String texto;
    final List<Widget> botones;
    String? antigua; // «Sin actualizar desde hace 7 meses»
    if (!_hayCatalogo) {
      texto = tr('Se ha conectado {nombre}{x}. Abre o crea un catálogo para añadirla.', {
        'nombre': nombre,
        'x': datos.isEmpty ? '' : ' · $datos',
      });
      botones = [
        TextButton(
          onPressed: !_libre
              ? null
              : () async {
                  await abrirCatalogo(context, estado);
                  if (mounted && _hayCatalogo) await anadir();
                },
          child: Text(tr('Abrir catálogo y añadir…')),
        ),
        TextButton(
          onPressed: !_libre
              ? null
              : () async {
                  await nuevoCatalogo(context, estado);
                  if (mounted && _hayCatalogo) await anadir();
                },
          child: Text(tr('Catálogo nuevo y añadir…')),
        ),
        rapido,
      ];
    } else if (ya.isEmpty) {
      texto = tr('Se ha conectado {nombre}{x}. No está en el catálogo.', {
        'nombre': nombre,
        'x': datos.isEmpty ? '' : ' · $datos',
      });
      botones = [
        FilledButton.icon(
          icon: const Icono(Icons.add_to_drive_outlined),
          onPressed: _libre ? anadir : null,
          label: Text(tr('Añadir al catálogo…')),
        ),
        rapido,
      ];
    } else {
      antigua = estado.avisoSinActualizar(ya.first.u);
      texto = tr(
        'Se ha conectado {nombre}. Ya está en el catálogo como {first}'
        '{x}'
        '{x2}.',
        {
          'nombre': nombre,
          'first': estado.nombreConCatalogo(ya.first),
          'x': ya.length > 1 ? tr(' y {x}', {'x': cuenta(ya.length - 1, 'unidad más', 'unidades más')}) : '',
          'x2': ya.first.u.modificada.isNotEmpty
              ? tr(', leída el {modificada}', {'modificada': fechaIsoLegible(ya.first.u.modificada)})
              : '',
        },
      );
      botones = [
        TextButton(
          onPressed: () {
            estado.activar(ya.first.s);
            estado.verCatalogo();
            estado.desplegarHasta(estado.rutaUnidad(ya.first.u.id));
            estado.irA(ya.first.u.id, null);
          },
          child: Text(tr('Ver en el catálogo')),
        ),
        TextButton(onPressed: _libre ? anadir : null, child: Text(tr('Añadir otras carpetas…'))),
        FilledButton.icon(
          icon: const Icono(Icons.sync),
          onPressed: !_libre
              ? null
              : () async {
                  estado.activar(ya.first.s);
                  estado.verCatalogo();
                  estado.irA(ya.first.u.id, null);
                  if (await actualizarUnidad(context, estado, unidad: ya.first.u)) cerrar();
                },
          label: Text(tr('Actualizar…')),
        ),
      ];
    }
    // CD de audio: sus datos en MusicBrainz, sin añadir nada (pedido por el usuario).
    final conectada = estado.conectadas.lista.where((x) => x.raiz == raiz).firstOrNull;
    if ((conectada?.lector?.pistasAudio ?? 0) > 0) {
      botones.insert(
        0,
        TextButton.icon(
          icon: const Icono(Icons.album_outlined, size: 18),
          onPressed: _libre ? () => datosDiscoDelLector(context, estado, raiz) : null,
          label: Text(tr('Datos en MusicBrainz…')),
        ),
      );
    } else if (conectada != null && esDiscoVideoConectado(conectada)) {
      botones.insert(
        0,
        TextButton.icon(
          icon: const Icono(Icons.local_movies_outlined, size: 18),
          onPressed: _libre
              ? () => buscarPeliculaTmdb(context, estado, raiz: raiz, etiqueta: conectada.volumen?.etiqueta ?? '')
              : null,
          label: Text(tr('Datos en TMDb…')),
        ),
      );
    } else if (conectada != null && juegoDelDiscoConectado(conectada) != null) {
      botones.insert(
        0,
        TextButton.icon(
          icon: const Icono(Icons.sports_esports_outlined, size: 18),
          onPressed: _libre
              ? () => buscarJuego(context, estado, raiz: raiz, etiqueta: conectada.volumen?.etiqueta ?? '')
              : null,
          label: Text(tr('Datos del juego…')),
        ),
      );
    }
    // Botón derecho: el mismo menú que en «Unidades conectadas».
    void menu(Offset pos) {
      if (conectada != null) mostrarMenuUnidadConectada(context, estado, conectada, pos);
    }

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onSecondaryTapDown: (d) => menu(d.globalPosition),
      onLongPressStart: (d) => menu(d.globalPosition),
      child: Material(
        color: cs.secondaryContainer,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
          // Estrecho (móvil en vertical): los botones van debajo del texto; al lado no le dejaban sitio y el
          // texto salía letra a letra en columna (A55, APK 10).
          child: LayoutBuilder(
            builder: (context, c) {
              final estrecho = c.maxWidth < 640;
              final icono = Icono(iconoSoporte(v.soporteMostrado), color: cs.onSecondaryContainer);
              final textos = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(texto, style: TextStyle(color: cs.onSecondaryContainer)),
                  if (antigua != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Row(
                        children: [
                          Icono(Icons.update, size: 18, color: cs.error),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              tr('{antigua}: conviene actualizarla.', {'antigua': antigua}),
                              style: TextStyle(color: cs.error, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
              final acciones = Wrap(
                spacing: 4,
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ...botones,
                  IconButton(
                    tooltip: v.tipoSoporte == 3 || v.tipoSoporte == 4 ? tr('Quitar con seguridad') : tr('Expulsar'),
                    icon: Icono(Icons.eject_outlined, color: cs.onSecondaryContainer),
                    onPressed: () => expulsarUnidad(context, estado, raiz),
                  ),
                ],
              );
              final cerrarAviso = IconButton(
                tooltip: tr('Cerrar este aviso'),
                icon: Icono(Icons.close, color: cs.onSecondaryContainer),
                onPressed: cerrar,
              );
              if (estrecho) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        icono,
                        const SizedBox(width: 12),
                        Expanded(child: textos),
                        cerrarAviso,
                      ],
                    ),
                    acciones,
                  ],
                );
              }
              return Row(
                children: [
                  icono,
                  const SizedBox(width: 12),
                  // El texto se queda al menos con la mitad: los botones, sin límite, iban en una sola tira y en el
                  // móvil en horizontal dejaban el texto letra a letra (APK 36 en el A55); ahora pasan a otra fila.
                  Expanded(child: textos),
                  const SizedBox(width: 8),
                  Flexible(child: acciones),
                  cerrarAviso,
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  bool get _hayCatalogo => estado.catalogo != null;
  bool get _libre => estado.tarea == null;

  /// Solo si hay catálogo y no hay otra tarea en marcha.
  VoidCallback? _con(Future<void> Function(BuildContext, EstadoApp) f, {bool necesitaCatalogo = true}) =>
      (!_libre || (necesitaCatalogo && !_hayCatalogo)) ? null : () => f(context, estado);

  /// Guardar no se puede usar en la sesión rápida (no tiene archivo y no deja rastro).
  VoidCallback? _conGuardar(Future<void> Function(BuildContext, EstadoApp) f) => estado.sesion.rapida ? null : _con(f);

  VoidCallback? _enArbol(Future<void> Function(BuildContext, EstadoApp) f) =>
      estado.enInicio || estado.modulo != Modulo.catalogo ? null : _con(f);

  Map<ShortcutActivator, VoidCallback> _atajos() {
    void ejecutar(VoidCallback? f) => f?.call();
    return {
      const SingleActivator(LogicalKeyboardKey.keyN, control: true): () =>
          ejecutar(_con(nuevoCatalogo, necesitaCatalogo: false)),
      const SingleActivator(LogicalKeyboardKey.keyO, control: true): () =>
          ejecutar(_con(abrirCatalogo, necesitaCatalogo: false)),
      const SingleActivator(LogicalKeyboardKey.keyS, control: true): () => ejecutar(_con(guardarCatalogo)),
      const SingleActivator(LogicalKeyboardKey.keyS, control: true, shift: true): () =>
          ejecutar(_con(guardarCatalogoComo)),
      const SingleActivator(LogicalKeyboardKey.keyI, control: true): () =>
          ejecutar(_con(importarCdBank, necesitaCatalogo: false)),
      const SingleActivator(LogicalKeyboardKey.keyD, control: true): () => ejecutar(_con(anadirUnidad)),
      const SingleActivator(LogicalKeyboardKey.f5): () => ejecutar(_con(actualizarUnidad)),
      const SingleActivator(LogicalKeyboardKey.keyG, control: true): () => ejecutar(_con(nuevoGrupo)),
      const SingleActivator(LogicalKeyboardKey.keyZ, control: true): () => ejecutar(_con(deshacerCambio)),
      // Copiar, cortar y pegar grupos, unidades y carpetas: solo en la vista del catálogo.
      const SingleActivator(LogicalKeyboardKey.keyC, control: true): () => ejecutar(_enArbol(copiarElegido)),
      const SingleActivator(LogicalKeyboardKey.keyX, control: true): () =>
          ejecutar(_enArbol((c, e) => copiarElegido(c, e, cortar: true))),
      const SingleActivator(LogicalKeyboardKey.keyV, control: true): () => ejecutar(_enArbol(pegar)),
      const SingleActivator(LogicalKeyboardKey.keyY, control: true): () =>
          ejecutar(_con((c, e) => deshacerCambio(c, e, rehacer: true))),
      const SingleActivator(LogicalKeyboardKey.keyZ, control: true, shift: true): () =>
          ejecutar(_con((c, e) => deshacerCambio(c, e, rehacer: true))),
      const SingleActivator(LogicalKeyboardKey.digit1, control: true): () => estado.cambiarModulo(Modulo.catalogo),
      const SingleActivator(LogicalKeyboardKey.keyF, control: true): () => estado.cambiarModulo(Modulo.buscar),
      const SingleActivator(LogicalKeyboardKey.keyR, control: true): () => estado.cambiarModulo(Modulo.informes),
      const SingleActivator(LogicalKeyboardKey.f1): () => mostrarAyudaCompleta(
        context,
        tema: temaDePantalla(estado),
        ajustes: estado.ajustes,
        verTutorial: () => verVisitaGuiada(context, estado),
      ),
      const SingleActivator(LogicalKeyboardKey.equal, control: true): () =>
          estado.cambiarEscalaTexto(estado.ajustes.escalaTexto + 0.1),
      const SingleActivator(LogicalKeyboardKey.numpadAdd, control: true): () =>
          estado.cambiarEscalaTexto(estado.ajustes.escalaTexto + 0.1),
      const SingleActivator(LogicalKeyboardKey.minus, control: true): () =>
          estado.cambiarEscalaTexto(estado.ajustes.escalaTexto - 0.1),
      const SingleActivator(LogicalKeyboardKey.numpadSubtract, control: true): () =>
          estado.cambiarEscalaTexto(estado.ajustes.escalaTexto - 0.1),
    };
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([estado, estado.conectadas]),
      builder: (context, _) => PopScope(
        // En Android, Atrás no cierra el programa de golpe: ver [_atras].
        canPop: Theme.of(context).platform != TargetPlatform.android,
        onPopInvokedWithResult: (hecho, _) {
          if (!hecho) _atras();
        },
        child: Focus(
          autofocus: true,
          child: Builder(
            builder: (context) {
              // Pantallas táctiles (Android, diseño aprobado el 20/12/2026): en el móvil en vertical, los módulos
              // abajo; en horizontal y en la tableta, en una columna a la izquierda. En Windows, la barra de arriba.
              final forma = formaPantalla(context);
              final resto = <Widget>[
                if (_hayCatalogo && !estado.enInicio) _barraHerramientas(context),
                const Divider(),
                _zonaAvisos(context),
                Expanded(
                  child: Stack(
                    children: [
                      Positioned.fill(child: _cuerpo()),
                      if (estado.progreso case final v?) Positioned.fill(child: _progresoGrande(context, v)),
                      // Android: bajando de Google Drive u otra nube lo elegido en el selector del sistema.
                      Positioned.fill(
                        child: ValueListenableBuilder<CopiaEnCurso?>(
                          valueListenable: copiaEnCurso,
                          builder: (context, c, _) => c == null || estado.progreso != null
                              ? const SizedBox.shrink()
                              : _progresoCopia(context, c),
                        ),
                      ),
                      // Leyendo o examinando una unidad: cuántos elementos van y un botón para cancelar, bien a la vista.
                      if (estado.tareaDeLectura && estado.progreso == null)
                        Positioned.fill(child: _LecturaGrande(estado: estado)),
                    ],
                  ),
                ),
                _BarraEstado(estado: estado),
              ];
              if (forma == Forma.escritorio) {
                return Scaffold(
                  body: Column(
                    children: [
                      _BarraModulos(estado: estado),
                      ...resto,
                    ],
                  ),
                );
              }
              final t = MediaQuery.sizeOf(context);
              if (forma == Forma.movil && t.height >= t.width) {
                return Scaffold(
                  body: Column(key: _claveResto, children: resto),
                  bottomNavigationBar: zonaVisita('modulos', BarraModulosTactil(estado: estado, abajo: true)),
                );
              }
              return Scaffold(
                body: Row(
                  children: [
                    zonaVisita('modulos', BarraModulosTactil(estado: estado, completa: forma == Forma.tableta)),
                    const VerticalDivider(width: 1),
                    Expanded(
                      child: Column(key: _claveResto, children: resto),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// Copia del archivo elegido (en Android, bajándolo de su nube), como [_progresoGrande].
  Widget _progresoCopia(BuildContext context, CopiaEnCurso c) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final v = c.fraccion;
    final titulo = c.nube == null
        ? tr('Copiando «{nombre}»…', {'nombre': c.nombre})
        : tr('Bajando «{nombre}» de {nube}…', {'nombre': c.nombre, 'nube': c.nube});
    final cuanto = c.total > 0
        ? tr('{hecho} de {total}', {'hecho': tamanoLegible(c.hecho), 'total': tamanoLegible(c.total)})
        : tamanoLegible(c.hecho);
    return ColoredBox(
      key: const ValueKey('progreso-copia'),
      color: cs.surface.withValues(alpha: 0.75),
      child: Center(
        child: Card(
          elevation: 6,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(titulo, style: t.titleMedium, textAlign: TextAlign.center),
                  if (c.cuantos > 1) ...[
                    const SizedBox(height: 4),
                    Text(tr('Archivo {n} de {total}', {'n': c.indice + 1, 'total': c.cuantos}), style: t.bodySmall),
                  ],
                  const SizedBox(height: 18),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(value: v, minHeight: 16),
                  ),
                  const SizedBox(height: 12),
                  if (v != null)
                    Text(conPorcentaje('${(v * 100).floor()}'), style: t.headlineMedium?.copyWith(color: cs.primary)),
                  Text(cuanto, style: t.bodyMedium),
                  if (c.nube != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      tr('Con poca conexión puede tardar un poco.'),
                      style: t.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Progreso bien visible en el centro (p. ej. al abrir un catálogo).
  Widget _progresoGrande(BuildContext context, double v) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return ColoredBox(
      color: cs.surface.withValues(alpha: 0.75),
      child: Center(
        child: Card(
          elevation: 6,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(32, 24, 32, 28),
            child: SizedBox(
              width: 440,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(estado.tarea ?? tr('Un momento…'), style: t.titleMedium, textAlign: TextAlign.center),
                  const SizedBox(height: 18),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(value: v, minHeight: 16),
                  ),
                  const SizedBox(height: 12),
                  Text(conPorcentaje('${(v * 100).floor()}'), style: t.headlineMedium?.copyWith(color: cs.primary)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _cuerpo() {
    if (!_hayCatalogo || estado.enInicio) {
      return Inicio(
        estado: estado,
        nuevo: _con(nuevoCatalogo, necesitaCatalogo: false),
        abrir: _con(abrirCatalogo, necesitaCatalogo: false),
        importar: _con(importarCdBank, necesitaCatalogo: false),
        rapida: _con(consultaRapida, necesitaCatalogo: false),
        abrirReciente: _libre ? (r) => abrirCatalogo(context, estado, r) : null,
        abrirColeccion: _libre ? () => abrirColeccion(context, estado) : null,
        abrirColeccionReciente: _libre ? (r) => abrirColeccion(context, estado, r) : null,
        verTutorial: _libre ? () => verVisitaGuiada(context, estado) : null,
      );
    }
    final pantalla = _pantallaModulo();
    // En la sesión rápida, una franja ámbar encima recuerda que no se guarda nada.
    if (!estado.sesion.rapida) return pantalla;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FranjaRapida(estado: estado),
        Expanded(child: pantalla),
      ],
    );
  }

  Widget _pantallaModulo() {
    return switch (estado.modulo) {
      Modulo.catalogo => VistaCatalogo(estado: estado),
      Modulo.buscar => VistaBuscar(estado: estado),
      // Con otro catálogo activo, la pantalla empieza con las opciones de ese catálogo.
      Modulo.duplicados => VistaDuplicados(key: ObjectKey(estado.sesion), estado: estado),
      Modulo.estadisticas => VistaEstadisticas(key: ObjectKey(estado.sesion), estado: estado),
      Modulo.prestamos => VistaPrestamos(key: ObjectKey(estado.sesion), estado: estado),
      Modulo.informes => VistaInformes(estado: estado),
    };
  }

  /// Deshacer y Rehacer, con el nombre de la acción al pasar el ratón.
  List<Widget> _botonesDeshacer() {
    final h = estado.catalogo?.historial;
    final deshacer = enIdiomaActual(h?.deshacer ?? ''), rehacer = enIdiomaActual(h?.rehacer ?? '');
    return [
      _Boton(
        Icons.undo,
        tr('Deshacer'),
        deshacer.isEmpty
            ? tr('Deshacer (Ctrl+Z): no hay nada que deshacer')
            : tr('Deshacer «{deshacer}» (Ctrl+Z)', {'deshacer': deshacer}),
        deshacer.isEmpty ? null : _con(deshacerCambio),
        soloIcono: true,
      ),
      _Boton(
        Icons.redo,
        tr('Rehacer'),
        rehacer.isEmpty
            ? tr('Rehacer (Ctrl+Y): no hay nada que rehacer')
            : tr('Rehacer «{rehacer}» (Ctrl+Y)', {'rehacer': rehacer}),
        rehacer.isEmpty ? null : _con((c, e) => deshacerCambio(c, e, rehacer: true)),
        soloIcono: true,
      ),
    ];
  }

  /// Barra de herramientas siempre en una línea (decisión del usuario): si no cabe, primero los botones
  /// menos usados se quedan solo con el icono (el nombre sale al pasar el ratón), luego todos; y si ni
  /// así cabe, se desplaza a los lados con su barra.
  Widget _barraHerramientas(BuildContext context) => LayoutBuilder(
    builder: (context, caja) {
      final botones = _botonesHerramientas(context);
      final estilo = Theme.of(context).textTheme.labelLarge;
      final escala = MediaQuery.textScalerOf(context);
      // Botón de solo icono: 40 en escritorio; 48 donde se agranda la zona táctil (móvil y pruebas sin Windows).
      final icono = Theme.of(context).materialTapTargetSize == MaterialTapTargetSize.padded ? 48.0 : 40.0;
      double ancho(int nivel) => anchoBarra(botones, nivel, estilo, escala, icono: icono);
      var nivel = 0;
      // Margen de sobra: el cálculo es aproximado (con letra grande se quedaba corto). Comprobado con
      // test/barra_una_linea_test.dart y test/pantallas_pequenas_test.dart (texto 1,0 y 1,3).
      final util = caja.maxWidth - 24;
      while (nivel < 2 && ancho(nivel) > util) {
        nivel++;
      }
      final cabe = ancho(nivel) <= util;
      final fila = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(mainAxisSize: MainAxisSize.min, children: botones),
      );
      return _BotonesCompactos(
        nivel: nivel,
        child: cabe ? Align(alignment: Alignment.centerLeft, child: fila) : DesplazableHorizontal(child: fila),
      );
    },
  );

  List<Widget> _botonesHerramientas(BuildContext context) {
    final recientes = estado.ajustes.recientes;
    return [
      // Fuera del catálogo (Buscar, Duplicados, Estadísticas, Préstamos, Informes): volver a él.
      if (!estado.enInicio && estado.modulo != Modulo.catalogo && estado.catalogo != null) ...[
        _Boton(Icons.arrow_back, tr('Volver al catálogo'), tr('Volver al catálogo (Esc)'), estado.verCatalogo),
        const _Separador(),
      ],
      _Boton(
        Icons.note_add_outlined,
        tr('Nuevo'),
        tr('Nuevo catálogo (Ctrl+N)'),
        _con(nuevoCatalogo, necesitaCatalogo: false),
      ),
      _Boton(
        Icons.folder_open_outlined,
        tr('Abrir'),
        tr('Abrir catálogo (Ctrl+O)'),
        _con(abrirCatalogo, necesitaCatalogo: false),
      ),
      if (recientes.isNotEmpty)
        MenuAnchor(
          menuChildren: [
            for (final r in recientes)
              MenuItemButton(
                onPressed: _libre ? () => abrirCatalogo(context, estado, r) : null,
                child: Text(rutaVisible(r)),
              ),
            const Divider(),
            MenuItemButton(
              leadingIcon: const Icono(Icons.cleaning_services_outlined),
              onPressed: () => quitarRecientesQueFaltan(context, estado),
              child: Text(tr('Quitar los que ya no se encuentran')),
            ),
            MenuItemButton(
              leadingIcon: const Icono(Icons.delete_sweep_outlined),
              onPressed: () => vaciarRecientes(context, estado),
              child: Text(tr('Vaciar la lista…')),
            ),
          ],
          builder: (context, ctl, _) => IconButton(
            tooltip: tr('Catálogos recientes'),
            icon: const Icono(Icons.history),
            onPressed: () => ctl.isOpen ? ctl.close() : ctl.open(),
          ),
        ),
      zonaVisita(
        'guardar',
        _Boton(Icons.save_outlined, tr('Guardar'), tr('Guardar (Ctrl+S)'), _conGuardar(guardarCatalogo)),
      ),
      _Boton(
        Icons.save_as_outlined,
        tr('Guardar como'),
        tr('Guardar con otro nombre o en otra carpeta (Ctrl+Mayús+S)'),
        _conGuardar(guardarCatalogoComo),
        secundario: true,
      ),
      _Boton(
        Icons.event_available_outlined,
        tr('Copia con fecha'),
        tr('Guardar como copia con fecha: «Nombre (día-mes-año).tteca»; el catálogo original queda como estaba'),
        _conGuardar(guardarCopiaConFecha),
        secundario: true,
      ),
      const _Separador(),
      ..._botonesDeshacer(),
      const _Separador(),
      _Boton(
        Icons.download_outlined,
        tr('Importar CD Bank'),
        tr('Importar un catálogo de CD Bank (.cba) (Ctrl+I)'),
        _con(importarCdBank, necesitaCatalogo: false),
        secundario: true,
      ),
      _Boton(
        iconoRapida,
        tr('Rápido'),
        tr('Consulta rápida sin guardar nada: catálogos, unidades, carpetas o discos'),
        _con(consultaRapida, necesitaCatalogo: false),
        soloIcono: true,
      ),
      const _Separador(),
      zonaVisita(
        'anadir',
        _Boton(
          Icons.add_to_drive_outlined,
          tr('Añadir unidad'),
          tr('Leer una unidad o carpeta y añadirla (Ctrl+D)'),
          _con(anadirUnidad),
        ),
      ),
      _Boton(
        Icons.sync,
        tr('Actualizar unidad'),
        tr('Volver a leer la unidad seleccionada (F5)'),
        _con(actualizarUnidad),
        secundario: true,
      ),
      _Boton(
        Icons.create_new_folder_outlined,
        tr('Nuevo grupo'),
        tr('Crear un grupo (Ctrl+G)'),
        _con(nuevoGrupo),
        secundario: true,
      ),
    ];
  }
}

class _Boton extends StatelessWidget {
  const _Boton(this.icono, this.texto, this.ayuda, this.accion, {this.soloIcono = false, this.secundario = false});
  final IconData icono;
  final String texto, ayuda;
  final VoidCallback? accion;

  /// Siempre solo con el icono (el nombre sale al pasar el ratón), para que la barra quepa.
  final bool soloIcono;

  /// De los menos usados: es de los primeros en quedarse solo con el icono si no cabe la barra.
  final bool secundario;

  /// Con [nivel] de compactación (0 = todos con nombre, 1 = los secundarios sin él, 2 = ninguno).
  bool soloIconoEn(int nivel) => soloIcono || nivel >= 2 || (nivel >= 1 && secundario);

  @override
  Widget build(BuildContext context) {
    final icono = soloIconoEn(_BotonesCompactos.de(context));
    return Tooltip(
      message: sinAtajos(context, icono && !soloIcono ? '$texto: $ayuda' : ayuda),
      child: icono
          ? IconButton(onPressed: accion, icon: Icono(this.icono, size: 20))
          : TextButton.icon(
              style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
              onPressed: accion,
              icon: Icono(this.icono, size: 20),
              label: Text(texto),
            ),
    );
  }
}

/// Ancho que ocupa la barra de herramientas con [nivel] de compactación.
/// [icono] es el ancho de un botón de solo icono (40 en Windows; 48 con zona táctil agrandada).
double anchoBarra(List<Widget> botones, int nivel, TextStyle? estilo, TextScaler escala, {double icono = 40}) {
  var total = 0.0;
  for (var b in botones) {
    // Los botones que señala la visita guiada van envueltos en su zona.
    if (b is KeyedSubtree) b = b.child;
    if (b is _Boton) {
      if (b.soloIconoEn(nivel)) {
        total += icono;
      } else {
        final t = TextPainter(
          text: TextSpan(text: b.texto, style: estilo),
          textDirection: TextDirection.ltr,
          textScaler: escala,
        )..layout();
        total += 8 + 20 + 8 + t.width + 8 + 4; // relleno, icono, hueco, texto, relleno y margen
        t.dispose();
      }
    } else if (b is _Separador) {
      total += 12;
    } else {
      total += icono;
    }
  }
  return total;
}

class _BotonesCompactos extends InheritedWidget {
  const _BotonesCompactos({required this.nivel, required super.child});
  final int nivel;
  static int de(BuildContext c) => c.dependOnInheritedWidgetOfExactType<_BotonesCompactos>()?.nivel ?? 0;
  @override
  bool updateShouldNotify(_BotonesCompactos old) => old.nivel != nivel;
}

class _Separador extends StatelessWidget {
  const _Separador();
  @override
  Widget build(BuildContext context) =>
      const SizedBox(height: 24, child: VerticalDivider(width: 12, indent: 2, endIndent: 2));
}

/// Barra de módulos con botones grandes de icono y texto.
/// Contenido que se desplaza a lo ancho con una barra visible; la rueda del ratón también
/// lo mueve (en Windows la rueda solo desplaza en vertical).
class DesplazableHorizontal extends StatefulWidget {
  const DesplazableHorizontal({super.key, required this.child});
  final Widget child;
  @override
  State<DesplazableHorizontal> createState() => _DesplazableHorizontalState();
}

class _DesplazableHorizontalState extends State<DesplazableHorizontal> {
  final _ctl = ScrollController();

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerSignal: (ev) {
      if (ev is PointerScrollEvent && _ctl.hasClients) {
        final p = _ctl.position;
        _ctl.jumpTo((p.pixels + ev.scrollDelta.dy + ev.scrollDelta.dx).clamp(0.0, p.maxScrollExtent));
      }
    },
    child: Scrollbar(
      controller: _ctl,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: _ctl,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(bottom: 8),
        child: widget.child,
      ),
    ),
  );
}

/// Aspecto de los grupos de la barra de módulos (ver [_BarraModulos.estilo]).
int estiloBarraModulos = 1;

/// [hijo] con la rayita ámbar abajo, centrada (el color de la «T» del icono), si [si].
Widget _conRaya(bool si, Widget hijo) => !si
    ? hijo
    : Stack(
        children: [
          hijo,
          Positioned(
            left: 0,
            right: 0,
            bottom: 2,
            child: Center(
              child: Container(
                width: 32,
                height: 3,
                decoration: BoxDecoration(color: const Color(0xFFF59E0B), borderRadius: BorderRadius.circular(2)),
              ),
            ),
          ),
        ],
      );

/// Rayita ámbar bajo el módulo activo (elegida por el usuario el 18/12/2026).
bool rayaAmbarModulos = true;

/// Lo elegido en el menú del tema y avisos (la paleta): en la barra de módulos, en la columna de la tableta y en
/// «Más» del móvil.
void alElegirOpcion(BuildContext context, EstadoApp estado, Object v) {
  if (v is ThemeMode) estado.cambiarTema(v);
  if (v == 'idioma') elegirIdioma(context, estado);
  if (v == 'avisar') estado.cambiarAvisarUnidades(!estado.ajustes.avisarUnidades);
  if (v is int) {
    estado.ajustes.copiasSeguridad = v;
    Catalogo.copiasDeSeguridad = v;
    estado.ajustes.guardar();
    estado.avisar();
  }
  if (v is (int,)) estado.cambiarMesesSinActualizar(v.$1);
  if (v == 'sinfecha') estado.cambiarAvisarSinFecha(!estado.ajustes.avisarSinFecha);
  if (v == 'googlebooks') {
    pedirClaveGoogleBooks(
      context,
      estado,
      motivo: estado.ajustes.googleBooksClave.isNotEmpty
          ? tr('Ahora se usa la clave que pusiste. Para volver a la que lleva el programa, déjala vacía.')
          : '',
    );
  }
  if (v == 'juegos') pedirClavesJuegos(context, estado);
  if (v == 'discogs') {
    pedirClaveDiscogs(
      context,
      estado,
      motivo: estado.ajustes.discogsToken.isNotEmpty
          ? tr('Ahora se usa la clave que pusiste. Para volver a la que lleva el programa, déjala vacía.')
          : discogsTokenCompilado.isNotEmpty
          ? tr('Ahora se usa la clave que lleva el programa: no hace falta poner ninguna.')
          : '',
    );
  }
  if (v == 'tmdb') {
    pedirClaveTmdb(
      context,
      estado,
      motivo: estado.ajustes.tmdbToken.isNotEmpty
          ? tr('Ahora se usa la clave que pusiste. Para volver a la que lleva el programa, déjala vacía.')
          : tmdbTokenCompilado.isNotEmpty
          ? tr('Ahora se usa la clave que lleva el programa: no hace falta poner ninguna.')
          : tr('Este TotalTeca no lleva clave de TMDb: pon la tuya para buscar películas.'),
    );
  }
  if (v is String && v.startsWith('otro:')) {
    estado.ajustes.alAbrirOtro = v.substring(5);
    estado.ajustes.guardar();
    estado.avisar();
  }
  if (v == 'iconos:color' || v == 'iconos:clasicos') {
    estado.ajustes.iconosColores = v == 'iconos:color';
    estado.ajustes.guardar();
    estado.avisar();
  }
  if (v == 'ultimo') {
    estado.ajustes.abrirUltimos = !estado.ajustes.abrirUltimos;
    estado.ajustes.guardar();
    estado.avisar();
  }
  if (v == 'casillas') {
    estado.ajustes.casillasRaton = !estado.ajustes.casillasRaton;
    estado.ajustes.guardar();
    estado.avisar();
  }
  if (v is String && v.startsWith('barras:')) {
    estado.ajustes.barrasSistema = int.parse(v.substring(7));
    estado.ajustes.guardar();
    estado.avisar();
  }
  if (v == 'volver') {
    estado.ajustes.volverAlConectar = !estado.ajustes.volverAlConectar;
    estado.ajustes.guardar();
    unawaited(volverAlConectarAndroid(estado.ajustes.volverAlConectar));
    estado.avisar();
  }
  if (v == 'originales') {
    estado.ajustes.avisoOriginales = !estado.ajustes.avisoOriginales;
    estado.ajustes.guardar();
    estado.avisar();
  }
}

/// Las opciones del menú del tema y avisos.
List<PopupMenuEntry<Object>> opcionesDelTema(BuildContext context, EstadoApp estado) {
  // Las opciones marcables no cierran el menú: se cambian varias de una vez (pedido por el usuario el 23/12/2026).
  OpcionMenu<Object> opcion(Object v, bool Function() marcada, Widget child, {bool Function()? activa}) => OpcionMenu(
    escuchar: estado,
    marcada: marcada,
    activa: activa,
    alTocar: () => alElegirOpcion(context, estado, v),
    child: child,
  );
  return [
    PopupMenuItem(
      value: 'idioma',
      height: 32,
      child: Row(
        children: [
          const Icono(Icons.language, size: 18),
          const SizedBox(width: 10),
          Text('${tr('Idioma')}: ${idiomaActual.nombre}…'),
        ],
      ),
    ),
    const PopupMenuDivider(height: 7),
    opcion(ThemeMode.system, () => estado.ajustes.tema == ThemeMode.system, Text(tr('Tema del sistema'))),
    opcion(ThemeMode.light, () => estado.ajustes.tema == ThemeMode.light, Text(tr('Tema claro'))),
    opcion(ThemeMode.dark, () => estado.ajustes.tema == ThemeMode.dark, Text(tr('Tema oscuro'))),
    const PopupMenuDivider(height: 7),
    opcion('iconos:color', () => estado.ajustes.iconosColores, Text(tr('Iconos de colores'))),
    opcion('iconos:clasicos', () => !estado.ajustes.iconosColores, Text(tr('Iconos clásicos (de un solo color)'))),
    // En Android solo sirve con un ratón conectado (Bluetooth u OTG): sin él, en gris (decidido por el usuario el
    // 23/12/2026).
    if (Platform.isAndroid)
      opcion(
        'casillas',
        () => estado.ajustes.casillasRaton,
        Text(tr('Casillas al pasar el ratón por la lista (con un ratón conectado)')),
        activa: () => RendererBinding.instance.mouseTracker.mouseIsConnected,
      )
    else
      opcion('casillas', () => estado.ajustes.casillasRaton, Text(tr('Casillas al pasar el ratón por la lista'))),
    if (Platform.isAndroid) ...[
      PopupMenuItem(enabled: false, height: 28, child: Text(tr('Barras del sistema:'))),
      // Con botones físicos (P605) no hay barra de navegación en la pantalla: solo dos opciones (pedido por el usuario).
      for (final (n, t) in [
        (0, tr('Pantalla completa (desliza desde el borde para ver las barras)')),
        if (hayBarraNavegacion) ...[
          (1, tr('Solo la barra de navegación a la vista')),
          (2, tr('Barra de estado y de navegación a la vista')),
        ] else
          (2, tr('Barra de estado a la vista')),
      ])
        opcion(
          'barras:$n',
          () => hayBarraNavegacion || n == 2 ? estado.ajustes.barrasSistema == n : estado.ajustes.barrasSistema != 2,
          Text(t),
        ),
    ],
    const PopupMenuDivider(height: 7),
    opcion('avisar', () => estado.ajustes.avisarUnidades, Text(tr('Avisar al conectar una unidad'))),
    if (Platform.isAndroid && puedeVolverAlConectar)
      opcion('volver', () => estado.ajustes.volverAlConectar, Text(tr('Volver a TotalTeca al conectar una unidad'))),
    PopupMenuItem(enabled: false, height: 28, child: Text(tr('Al abrir otro catálogo:'))),
    for (final (v, t) in [
      ('preguntar', tr('Preguntar')),
      ('anadir', tr('Abrirlo junto a los abiertos')),
      ('solo', tr('Cerrar los abiertos y abrir solo ese')),
    ])
      opcion('otro:$v', () => estado.ajustes.alAbrirOtro == v, Text(t)),
    const PopupMenuDivider(height: 7),
    opcion('ultimo', () => estado.ajustes.abrirUltimos, Text(tr('Abrir el último catálogo al arrancar'))),
    opcion(
      'originales',
      () => estado.ajustes.avisoOriginales,
      Text(tr('Recordar al arrancar cómo conservar los originales')),
    ),
    const PopupMenuDivider(height: 7),
    PopupMenuItem(enabled: false, height: 32, child: Text(tr('Copias de seguridad al guardar'))),
    for (final (n, t) in [(0, tr('Ninguna')), (1, tr('La última')), (2, tr('Las 2 últimas')), (3, tr('Las 3 últimas'))])
      opcion(n, () => estado.ajustes.copiasSeguridad == n, Text(t)),
    const PopupMenuDivider(height: 7),
    PopupMenuItem(enabled: false, height: 32, child: Text(tr('Avisar de unidades sin actualizar desde hace'))),
    for (final (n, t) in opcionesSinActualizar) opcion((n,), () => estado.ajustes.mesesSinActualizar == n, Text(t)),
    opcion(
      'sinfecha',
      () => estado.ajustes.avisarSinFecha,
      Text(tr('Avisar también si no consta cuándo se leyó')),
      activa: () => estado.ajustes.mesesSinActualizar > 0,
    ),
    const PopupMenuDivider(height: 7),
    PopupMenuItem(value: 'tmdb', child: Text(tr('Clave de TMDb (películas)…'))),
    PopupMenuItem(value: 'googlebooks', child: Text(tr('Clave de Google Books (libros)…'))),
    PopupMenuItem(value: 'discogs', child: Text(tr('Clave de Discogs (códigos de barras)…'))),
    PopupMenuItem(value: 'juegos', child: Text(tr('Claves de las bases de juegos y DAT…'))),
  ];
}

class _BarraModulos extends StatelessWidget {
  const _BarraModulos({required this.estado});
  final EstadoApp estado;

  /// Aspecto de los grupos: 0 rayas, 1 fondo por grupo (elegido por el usuario el 18/12/2026, «B mejorada»),
  /// 2 fondo por grupo y raya suave dentro.
  static int get estilo => estiloBarraModulos;
  static const double hueco = 10;

  static Widget separador(Color frente) => SizedBox(
    width: hueco,
    child: estilo == 0 ? Center(child: Container(width: 1, height: 44, color: frente.withValues(alpha: 0.28))) : null,
  );

  static Widget grupo(Color frente, List<Widget> botones) {
    final hijos = <Widget>[];
    for (final (i, b) in botones.indexed) {
      if (i > 0 && estilo == 2) {
        hijos.add(Container(width: 1, height: 36, color: frente.withValues(alpha: 0.14)));
      }
      hijos.add(b);
    }
    final fila = Row(mainAxisSize: MainAxisSize.min, children: hijos);
    if (estilo == 0) return fila;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: frente.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: frente.withValues(alpha: 0.10)),
      ),
      child: fila,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    final fondo = oscuro ? cs.primaryContainer : cs.primary;
    final frente = oscuro ? cs.onPrimaryContainer : cs.onPrimary;
    final hay = estado.catalogo != null;
    var ancho = 106.0;
    var soloIconos = false;
    Widget modulo(IconData i, String t, {Modulo? m, String? fase, VoidCallback? accion, bool? activoSiempre}) {
      final activo = activoSiempre ?? (m != null && estado.modulo == m && hay && !estado.enInicio);
      final habilitado = accion != null || (m != null && hay);
      return Tooltip(
        message: fase != null ? tr('{t}: llegará en la {fase}', {'t': t, 'fase': fase}) : t,
        child: Semantics(
          button: true,
          selected: activo,
          label: t,
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            // Al pasar el ratón, un fondo algo más claro, como en Windows 11.
            hoverColor: frente.withValues(alpha: 0.10),
            onTap: !habilitado ? null : accion ?? () => estado.cambiarModulo(m!),
            child: _conRaya(
              activo && rayaAmbarModulos,
              Container(
                width: ancho,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: activo ? frente.withValues(alpha: 0.18) : null,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Opacity(
                  opacity: habilitado ? 1 : 0.45,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icono(i, size: soloIconos ? 26 : 30, color: frente),
                      // Con la ventana estrecha, solo el icono (el nombre sale al pasar el ratón).
                      if (!soloIconos) ...[
                        const SizedBox(height: 4),
                        Text(
                          t,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: frente, fontSize: 12),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Material(
      color: fondo,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          children: [
            Expanded(
              // Los módulos se estrechan para caber; si aun así no caben (ventana muy estrecha),
              // se desplazan con una barra visible (y con la rueda del ratón).
              child: LayoutBuilder(
                builder: (context, caja) {
                  // Por grupos (pedido por el usuario en la n265): Inicio y Catálogo · Buscar y Duplicados ·
                  // Informes y, a la derecha, junto a las opciones, Estadísticas y Préstamos (se usan menos).
                  List<List<Widget>> grupos() => [
                    [
                      modulo(
                        Icons.home_outlined,
                        tr('Inicio'),
                        accion: estado.verInicio,
                        activoSiempre: !hay || estado.enInicio,
                      ),
                      modulo(Icons.library_books_outlined, tr('Catálogo'), m: Modulo.catalogo),
                    ],
                    [
                      zonaVisita('buscar', modulo(Icons.search, tr('Buscar'), m: Modulo.buscar)),
                      modulo(Icons.file_copy_outlined, tr('Duplicados'), m: Modulo.duplicados),
                    ],
                    // Solo en «TotalTeca 2026 Multimedia Suite» (--dart-define=SUITE_MULTIMEDIA=true).
                    if (suiteMultimedia)
                      [
                        modulo(Icons.album_outlined, tr('Ripear CD'), fase: tr('fase 3')),
                        modulo(Icons.movie_outlined, tr('Ripear DVD'), fase: tr('fase 5')),
                        modulo(Icons.graphic_eq, tr('Convertir audio'), fase: tr('fase 3')),
                        modulo(Icons.video_settings_outlined, tr('Convertir vídeo'), fase: tr('fase 5')),
                        modulo(Icons.sell_outlined, tr('Etiquetar'), fase: tr('fase 2')),
                        modulo(Icons.sports_esports_outlined, tr('Juegos'), fase: tr('fase 4')),
                        modulo(Icons.local_fire_department_outlined, tr('Grabar'), fase: tr('fase 6')),
                      ],
                    [modulo(Icons.summarize_outlined, tr('Informes'), m: Modulo.informes)],
                  ];
                  List<Widget> derecha() => [
                    modulo(Icons.bar_chart, tr('Estadísticas'), m: Modulo.estadisticas),
                    modulo(Icons.handshake_outlined, tr('Préstamos'), m: Modulo.prestamos),
                  ];
                  final n = grupos().fold<int>(0, (s, g) => s + g.length) + derecha().length;
                  const huecos = 5 * _BarraModulos.hueco; // entre grupos y antes de los de la derecha
                  soloIconos = (caja.maxWidth - huecos) / n < 80;
                  ancho = soloIconos
                      ? ((caja.maxWidth - huecos) / n).clamp(44.0, 64.0)
                      : ((caja.maxWidth - huecos) / n).clamp(80.0, 106.0);
                  final cabe = n * ancho + huecos <= caja.maxWidth;
                  final izquierda = <Widget>[];
                  for (final (i, g) in grupos().indexed) {
                    if (i > 0) izquierda.add(_BarraModulos.separador(frente));
                    izquierda.add(_BarraModulos.grupo(frente, g));
                  }
                  final fila = Row(
                    children: [
                      ...izquierda,
                      // Con sitio, Estadísticas y Préstamos van a la derecha, junto a las opciones.
                      if (cabe) const Spacer() else _BarraModulos.separador(frente),
                      _BarraModulos.grupo(frente, derecha()),
                    ],
                  );
                  return zonaVisita('modulos', cabe ? fila : DesplazableHorizontal(child: fila));
                },
              ),
            ),
            PopupMenuButton<Object>(
              tooltip: tr('Tema y avisos'),
              icon: Icono(Icons.brightness_6_outlined, color: frente),
              onSelected: (v) => alElegirOpcion(context, estado, v),
              itemBuilder: (_) => opcionesDelTema(context, estado),
            ),
            zonaVisita(
              'ayuda',
              IconButton(
                tooltip: tr('Ayuda (F1)'),
                icon: Icono(Icons.help_outline, color: frente),
                onPressed: () => mostrarAyudaCompleta(
                  context,
                  tema: temaDePantalla(estado),
                  ajustes: estado.ajustes,
                  verTutorial: () => verVisitaGuiada(context, estado),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BarraEstado extends StatefulWidget {
  const _BarraEstado({required this.estado});
  final EstadoApp estado;
  @override
  State<_BarraEstado> createState() => _BarraEstadoState();
}

class _BarraEstadoState extends State<_BarraEstado> {
  Timer? _reloj;

  @override
  void dispose() {
    _reloj?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.estado;
    final cs = Theme.of(context).colorScheme;
    final c = e.catalogo;
    final s = e.estadisticas;
    if (e.tarea != null) {
      _reloj ??= Timer.periodic(const Duration(milliseconds: 500), (_) => setState(() {}));
    } else {
      _reloj?.cancel();
      _reloj = null;
    }
    final transcurrido = e.inicioTarea == null ? Duration.zero : DateTime.now().difference(e.inicioTarea!);
    String dosCifras(int n) => n.toString().padLeft(2, '0');
    return Material(
      color: cs.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        child: Row(
          children: [
            if (e.tarea != null) ...[
              SizedBox(width: 140, child: LinearProgressIndicator(value: e.progreso)),
              const SizedBox(width: 10),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    '${e.tarea}  ${dosCifras(transcurrido.inMinutes)}:${dosCifras(transcurrido.inSeconds % 60)}'
                    '${esperaMB.value.isEmpty ? '' : ' · ${esperaMB.value}'}'
                    '${e.tareaDeLectura && Catalogo.leidos() > 0 ? ' · ${cuenta(Catalogo.leidos(), e.unidadesDeLectura.$1, e.unidadesDeLectura.$2)}' : ''}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              if (e.tareaDeLectura)
                TextButton.icon(
                  icon: const Icono(Icons.stop_circle_outlined, size: 18),
                  label: Text(tr('Cancelar')),
                  onPressed: Catalogo.cancelarLectura,
                ),
            ] else
              Expanded(
                child: Text(
                  c == null
                      ? tr('Sin catálogo abierto')
                      : '${c.consultaDe != null
                                ? tr('{x} (consulta, no se guarda)', {'x': p.basename(c.consultaDe!)})
                                : c.esTemporal
                                ? tr('{nombreRapida} (no se guarda)', {'nombreRapida': EstadoApp.nombreRapida})
                                : p.basename(c.ruta)}${c.cambiosSinGuardar ? tr(' (cambios sin guardar)') : ''} · '
                            '${cuenta(s.unidades, 'unidad', 'unidades')} · '
                            '${cuenta(s.carpetas, 'carpeta', 'carpetas')} · ${cuenta(s.archivos, 'archivo', 'archivos')} · '
                            '${tamanoLegible(s.bytes)}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            const SizedBox(width: 12),
            Text(
              e.ajustes.portable ? tr('TotalTeca 2026 · portable') : tr('TotalTeca 2026'),
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// Cuadro en el centro mientras se lee o examina una unidad: el texto de la tarea, cuántos
/// elementos se llevan leídos, el tiempo y «Cancelar».
class _LecturaGrande extends StatefulWidget {
  const _LecturaGrande({required this.estado});
  final EstadoApp estado;
  @override
  State<_LecturaGrande> createState() => _LecturaGrandeState();
}

class _LecturaGrandeState extends State<_LecturaGrande> {
  late final Timer _reloj;
  bool _cancelando = false;

  @override
  void initState() {
    super.initState();
    _reloj = Timer.periodic(const Duration(milliseconds: 250), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _reloj.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.estado;
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final n = Catalogo.leidos();
    final pasado = e.inicioTarea == null ? Duration.zero : DateTime.now().difference(e.inicioTarea!);
    String dos(int x) => x.toString().padLeft(2, '0');
    return ColoredBox(
      color: cs.surface.withValues(alpha: 0.75),
      child: Center(
        child: SingleChildScrollView(
          child: Card(
            elevation: 6,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(32, 24, 32, 20),
              child: SizedBox(
                width: 440,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(e.tarea ?? tr('Leyendo…'), style: t.titleMedium, textAlign: TextAlign.center),
                    const SizedBox(height: 18),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: const LinearProgressIndicator(minHeight: 12),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      n > 0 ? cuenta(n, e.unidadesDeLectura.$1, e.unidadesDeLectura.$2) : tr('Empezando…'),
                      style: t.headlineSmall?.copyWith(color: cs.primary),
                    ),
                    Text('${dos(pasado.inMinutes)}:${dos(pasado.inSeconds % 60)}', style: t.bodyMedium),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      icon: const Icono(Icons.stop_circle_outlined),
                      label: Text(_cancelando ? tr('Cancelando…') : tr('Cancelar')),
                      onPressed: _cancelando
                          ? null
                          : () {
                              setState(() => _cancelando = true);
                              Catalogo.cancelarLectura();
                            },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Módulos en pantallas táctiles: abajo (móvil en vertical) o en una columna a la izquierda. La tableta
/// ([completa]) los lleva todos, con las opciones y la ayuda al pie; el móvil, Inicio, Catálogo, Buscar,
/// Informes y «Más» (Duplicados, Estadísticas, Préstamos, opciones y ayuda).
class BarraModulosTactil extends StatelessWidget {
  const BarraModulosTactil({super.key, required this.estado, this.abajo = false, this.completa = false});
  final EstadoApp estado;
  final bool abajo, completa;

  @override
  Widget build(BuildContext context) {
    final hay = estado.catalogo != null;
    // (icono, nombre, módulo; null = Inicio; «mas» = el menú Más)
    final destinos = <(IconData, String, Object?)>[
      (Icons.home_outlined, tr('Inicio'), null),
      (Icons.library_books_outlined, tr('Catálogo'), Modulo.catalogo),
      (Icons.search, tr('Buscar'), Modulo.buscar),
      if (completa) (Icons.file_copy_outlined, tr('Duplicados'), Modulo.duplicados),
      (Icons.summarize_outlined, tr('Informes'), Modulo.informes),
      if (completa) ...[
        (Icons.bar_chart, tr('Estadísticas'), Modulo.estadisticas),
        (Icons.handshake_outlined, tr('Préstamos'), Modulo.prestamos),
      ] else
        (Icons.more_horiz, tr('Más'), 'mas'),
    ];
    var elegido = 0;
    if (hay && !estado.enInicio) {
      final i = destinos.indexWhere((d) => d.$3 == estado.modulo);
      elegido = i >= 0 ? i : destinos.length - 1;
    }
    bool activo(Object? m) => m == null || m == 'mas' || hay;
    void ir(int i) {
      final m = destinos[i].$3;
      if (m == null) {
        estado.verInicio();
      } else if (m == 'mas') {
        _menuMas(context);
      } else if (hay) {
        estado.cambiarModulo(m as Modulo);
      }
    }

    if (abajo) {
      return NavigationBar(
        height: 68,
        selectedIndex: elegido,
        onDestinationSelected: ir,
        destinations: [
          for (final d in destinos)
            _zonaDestino(d.$3, NavigationDestination(icon: Icono(d.$1), label: d.$2, enabled: activo(d.$3))),
        ],
      );
    }
    final pie = completa
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PopupMenuButton<Object>(
                tooltip: tr('Tema y avisos'),
                icon: const Icono(Icons.brightness_6_outlined),
                onSelected: (v) => alElegirOpcion(context, estado, v),
                itemBuilder: (_) => opcionesDelTema(context, estado),
              ),
              zonaVisita(
                'ayuda',
                IconButton(
                  tooltip: tr('Ayuda'),
                  icon: const Icono(Icons.help_outline),
                  onPressed: () => _ayuda(context),
                ),
              ),
            ],
          )
        : null;
    // Si no cabe a lo alto (móvil en horizontal), la columna se desplaza.
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: c.maxHeight),
          child: IntrinsicHeight(
            child: ColumnaModulos(
              elegido: elegido,
              alElegir: ir,
              pie: pie,
              modulos: [
                for (final d in destinos)
                  (icono: d.$1, nombre: d.$2, activo: activo(d.$3), envolver: (Widget w) => _zonaDestino(d.$3, w)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Zonas de la visita guiada: «Buscar» y, en el móvil, «Más» (donde está la ayuda; la tableta la tiene al pie).
  Widget _zonaDestino(Object? m, Widget w) => m == Modulo.buscar
      ? zonaVisita('buscar', w)
      : m == 'mas'
      ? zonaVisita('ayuda', w)
      : w;

  void _ayuda(BuildContext context) => mostrarAyudaCompleta(
    context,
    tema: temaDePantalla(estado),
    ajustes: estado.ajustes,
    verTutorial: () => verVisitaGuiada(context, estado),
  );

  /// «Más» del móvil: los módulos que no caben abajo, las opciones y la ayuda.
  Future<void> _menuMas(BuildContext context) async {
    final hay = estado.catalogo != null;
    final v = await showModalBottomSheet<Object>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (h) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (i, t, m) in [
                (Icons.file_copy_outlined, tr('Duplicados'), Modulo.duplicados),
                (Icons.bar_chart, tr('Estadísticas'), Modulo.estadisticas),
                (Icons.handshake_outlined, tr('Préstamos'), Modulo.prestamos),
              ])
                ListTile(
                  leading: Icono(i),
                  title: Text(t),
                  enabled: hay,
                  selected: hay && !estado.enInicio && estado.modulo == m,
                  onTap: () => Navigator.pop(h, m),
                ),
              const Divider(),
              ListTile(
                leading: const Icono(Icons.brightness_6_outlined),
                title: Text(tr('Tema y avisos')),
                onTap: () => Navigator.pop(h, 'opciones'),
              ),
              ListTile(
                leading: const Icono(Icons.help_outline),
                title: Text(tr('Ayuda')),
                onTap: () => Navigator.pop(h, 'ayuda'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!context.mounted || v == null) return;
    if (v is Modulo) estado.cambiarModulo(v);
    if (v == 'ayuda') _ayuda(context);
    if (v == 'opciones') {
      final t = MediaQuery.sizeOf(context);
      final o = await showMenu<Object>(
        context: context,
        position: RelativeRect.fromLTRB(t.width, t.height, 0, 0),
        items: opcionesDelTema(context, estado),
      );
      if (o != null && context.mounted) alElegirOpcion(context, estado, o);
    }
  }
}

/// Columna de módulos de la tableta y del móvil en horizontal. Propia y no la NavigationRail de Flutter: en la
/// Flutter 3.32 de la APK solo respondía el dibujo y no el nombre (P600 y P605). Cada módulo es un rectángulo
/// entero que responde y se ilumina al tocarlo, como los botones de la barra de Windows (pedido por el usuario).
class ColumnaModulos extends StatelessWidget {
  const ColumnaModulos({super.key, required this.modulos, required this.elegido, required this.alElegir, this.pie});

  final List<({IconData icono, String nombre, bool activo, Widget Function(Widget) envolver})> modulos;
  final int? elegido;
  final ValueChanged<int> alElegir;
  final Widget? pie;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surface,
      child: SizedBox(
        width: 80,
        child: Column(
          children: [
            const SizedBox(height: 4),
            for (final (i, m) in modulos.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Material(
                  color: i == elegido ? cs.secondaryContainer : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: ValueKey('modulo-$i'),
                    onTap: m.activo ? () => alElegir(i) : null,
                    child: SizedBox(
                      height: 64,
                      width: double.infinity,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          m.envolver(
                            Icono(
                              m.icono,
                              color: !m.activo
                                  ? cs.onSurface.withValues(alpha: 0.38)
                                  : i == elegido
                                  ? cs.onSecondaryContainer
                                  : cs.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            m.nombre,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: i == elegido ? FontWeight.w600 : FontWeight.w500,
                              color: m.activo ? cs.onSurface : cs.onSurface.withValues(alpha: 0.38),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            const Spacer(),
            ?pie,
          ],
        ),
      ),
    );
  }
}
