// TotalTeca 2026 – ventana principal, al estilo de Easy CD-DA: barra de módulos
// arriba, barra de herramientas, módulo en el centro y barra de estado abajo.
import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../estado.dart';
import '../nucleo/catalogo.dart';
import '../nucleo/modelos.dart';
import '../util/formato.dart';
import '../util/vigilante_unidades.dart';
import 'acciones.dart';
import 'buscar.dart';
import 'catalogo_vista.dart';
import 'iconos.dart';
import 'informes.dart';
import 'inicio.dart';

class VentanaPrincipal extends StatefulWidget {
  const VentanaPrincipal({super.key, required this.estado, this.abrirAlEmpezar});
  final EstadoApp estado;
  final String? abrirAlEmpezar;

  @override
  State<VentanaPrincipal> createState() => _VentanaPrincipalState();
}

class _VentanaPrincipalState extends State<VentanaPrincipal> {
  EstadoApp get estado => widget.estado;
  late final AppLifecycleListener _ciclo;
  late final VigilanteUnidades _vigilante = VigilanteUnidades(_alConectar);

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
      throw MissingPluginException();
    });
    // Atajos globales: funcionan aunque el foco se haya perdido (p. ej. tras cambiar de módulo).
    HardwareKeyboard.instance.addHandler(_teclaGlobal);
    _vigilante.empezar();
    final r = widget.abrirAlEmpezar;
    if (r != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => abrirCatalogo(context, estado, r));
    }
  }

  static const _canalVentana = MethodChannel('totalteca/ventana');

  Future<bool> _puedeSalir() async {
    if (!mounted) return true;
    // Si hay un cuadro abierto (p. ej. otra pregunta), se cierra primero para poder preguntar.
    Navigator.of(context).popUntil((r) => r.isFirst);
    return puedeCerrarCatalogo(context, estado);
  }

  bool _teclaGlobal(KeyEvent ev) {
    if (ev is! KeyDownEvent || !mounted) return false;
    // Con un cuadro de diálogo abierto, los atajos de la ventana no actúan.
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return false;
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
    _vigilante.parar();
    estado.cerrar(avisar: false);
    super.dispose();
  }

  /// Aviso al conectar una unidad o meter un disco: si ya está en el catálogo,
  /// ofrece verla o actualizarla; si no, añadirla.
  void _alConectar(String raiz) {
    if (!mounted || !estado.ajustes.avisarUnidades) return;
    final c = estado.catalogo;
    if (c == null) return; // sin catálogo abierto no hay dónde añadirla
    final v = Catalogo.volumen(raiz);
    if (v == null) return;
    final nombre = v.etiqueta.isEmpty || v.etiqueta == '/' ? raiz : '«${v.etiqueta}» ($raiz)';
    final datos = [
      if (v.tipoSoporte != 0) nombreSoporte(v.tipoSoporte),
      if (v.capacidad > 0) tamanoLegible(v.capacidad),
      if (v.sistemaArchivos.isNotEmpty) v.sistemaArchivos,
    ].join(' · ');
    final ya = v.serie.isEmpty
        ? <Unidad>[]
        : [
            for (final u in estado.unidades)
              if (u.serie == v.serie) u,
          ];
    final m = ScaffoldMessenger.of(context);
    void cerrar() => m.hideCurrentMaterialBanner();
    final cs = Theme.of(context).colorScheme;
    m
      ..hideCurrentMaterialBanner()
      ..showMaterialBanner(
        MaterialBanner(
          backgroundColor: cs.secondaryContainer,
          leading: Icon(iconoSoporte(v.tipoSoporte), color: cs.onSecondaryContainer),
          content: Text(
            ya.isEmpty
                ? 'Se ha conectado $nombre${datos.isEmpty ? '' : ' · $datos'}. No está en el catálogo.'
                : 'Se ha conectado $nombre. Ya está en el catálogo como «${ya.first.nombre}»'
                      '${ya.length > 1 ? ' y ${cuenta(ya.length - 1, 'unidad más', 'unidades más')}' : ''}'
                      '${ya.first.modificada.isNotEmpty ? ', leída el ${fechaIsoLegible(ya.first.modificada)}' : ''}.',
            style: TextStyle(color: cs.onSecondaryContainer),
          ),
          actions: [
            if (ya.isEmpty)
              FilledButton.icon(
                icon: const Icon(Icons.add_to_drive_outlined),
                onPressed: () {
                  cerrar();
                  if (_libre) anadirUnidad(context, estado, raiz);
                },
                label: const Text('Añadir al catálogo…'),
              )
            else ...[
              TextButton(
                onPressed: () {
                  cerrar();
                  estado.cambiarModulo(Modulo.catalogo);
                  estado.desplegarHasta(estado.rutaUnidad(ya.first.id));
                  estado.irA(ya.first.id, null);
                },
                child: const Text('Ver en el catálogo'),
              ),
              TextButton(
                onPressed: () {
                  cerrar();
                  if (_libre) anadirUnidad(context, estado, raiz);
                },
                child: const Text('Añadir otras carpetas…'),
              ),
              FilledButton.icon(
                icon: const Icon(Icons.sync),
                onPressed: () {
                  cerrar();
                  if (!_libre) return;
                  estado.cambiarModulo(Modulo.catalogo);
                  estado.irA(ya.first.id, null);
                  actualizarUnidad(context, estado);
                },
                label: const Text('Actualizar…'),
              ),
            ],
            TextButton(onPressed: cerrar, child: const Text('Cerrar')),
          ],
        ),
      );
  }

  bool get _hayCatalogo => estado.catalogo != null;
  bool get _libre => estado.tarea == null;

  /// Solo si hay catálogo y no hay otra tarea en marcha.
  VoidCallback? _con(Future<void> Function(BuildContext, EstadoApp) f, {bool necesitaCatalogo = true}) =>
      (!_libre || (necesitaCatalogo && !_hayCatalogo)) ? null : () => f(context, estado);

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
      const SingleActivator(LogicalKeyboardKey.digit1, control: true): () => estado.cambiarModulo(Modulo.catalogo),
      const SingleActivator(LogicalKeyboardKey.keyF, control: true): () => estado.cambiarModulo(Modulo.buscar),
      const SingleActivator(LogicalKeyboardKey.keyR, control: true): () => estado.cambiarModulo(Modulo.informes),
      const SingleActivator(LogicalKeyboardKey.f1): () => mostrarAyuda(context),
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
      listenable: estado,
      builder: (context, _) => Focus(
        autofocus: true,
        child: Scaffold(
          body: Column(
            children: [
              _BarraModulos(estado: estado),
              if (_hayCatalogo) _barraHerramientas(context),
              const Divider(),
              Expanded(child: _cuerpo()),
              _BarraEstado(estado: estado),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cuerpo() {
    if (!_hayCatalogo) {
      return Inicio(
        estado: estado,
        nuevo: _con(nuevoCatalogo, necesitaCatalogo: false),
        abrir: _con(abrirCatalogo, necesitaCatalogo: false),
        importar: _con(importarCdBank, necesitaCatalogo: false),
        abrirReciente: _libre ? (r) => abrirCatalogo(context, estado, r) : null,
      );
    }
    return switch (estado.modulo) {
      Modulo.catalogo => VistaCatalogo(estado: estado),
      Modulo.buscar => VistaBuscar(estado: estado),
      Modulo.informes => VistaInformes(estado: estado),
    };
  }

  Widget _barraHerramientas(BuildContext context) {
    final recientes = estado.ajustes.recientes;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _Boton(
            Icons.note_add_outlined,
            'Nuevo',
            'Nuevo catálogo (Ctrl+N)',
            _con(nuevoCatalogo, necesitaCatalogo: false),
          ),
          _Boton(
            Icons.folder_open_outlined,
            'Abrir',
            'Abrir catálogo (Ctrl+O)',
            _con(abrirCatalogo, necesitaCatalogo: false),
          ),
          if (recientes.isNotEmpty)
            MenuAnchor(
              menuChildren: [
                for (final r in recientes)
                  MenuItemButton(onPressed: _libre ? () => abrirCatalogo(context, estado, r) : null, child: Text(r)),
                const Divider(),
                MenuItemButton(
                  leadingIcon: const Icon(Icons.cleaning_services_outlined),
                  onPressed: () => quitarRecientesQueFaltan(context, estado),
                  child: const Text('Quitar los que ya no se encuentran'),
                ),
                MenuItemButton(
                  leadingIcon: const Icon(Icons.delete_sweep_outlined),
                  onPressed: () => vaciarRecientes(context, estado),
                  child: const Text('Vaciar la lista…'),
                ),
              ],
              builder: (context, ctl, _) => IconButton(
                tooltip: 'Catálogos recientes',
                icon: const Icon(Icons.history),
                onPressed: () => ctl.isOpen ? ctl.close() : ctl.open(),
              ),
            ),
          _Boton(Icons.save_outlined, 'Guardar', 'Guardar (Ctrl+S)', _con(guardarCatalogo)),
          _Boton(
            Icons.save_as_outlined,
            'Guardar como',
            'Guardar con otro nombre, normal (.tteca) o comprimido (.ttecaz) (Ctrl+Mayús+S)',
            _con(guardarCatalogoComo),
          ),
          const _Separador(),
          _Boton(
            Icons.download_outlined,
            'Importar CD Bank',
            'Importar un catálogo de CD Bank (.cba) (Ctrl+I)',
            _con(importarCdBank, necesitaCatalogo: false),
          ),
          const _Separador(),
          _Boton(
            Icons.add_to_drive_outlined,
            'Añadir unidad',
            'Leer una unidad o carpeta y añadirla (Ctrl+D)',
            _con(anadirUnidad),
          ),
          _Boton(Icons.sync, 'Actualizar unidad', 'Volver a leer la unidad seleccionada (F5)', _con(actualizarUnidad)),
          _Boton(Icons.create_new_folder_outlined, 'Nuevo grupo', 'Crear un grupo (Ctrl+G)', _con(nuevoGrupo)),
        ],
      ),
    );
  }
}

class _Boton extends StatelessWidget {
  const _Boton(this.icono, this.texto, this.ayuda, this.accion);
  final IconData icono;
  final String texto, ayuda;
  final VoidCallback? accion;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: ayuda,
    child: TextButton.icon(onPressed: accion, icon: Icon(icono, size: 20), label: Text(texto)),
  );
}

class _Separador extends StatelessWidget {
  const _Separador();
  @override
  Widget build(BuildContext context) =>
      const SizedBox(height: 24, child: VerticalDivider(width: 12, indent: 2, endIndent: 2));
}

/// Barra de módulos con botones grandes de icono y texto.
class _BarraModulos extends StatelessWidget {
  const _BarraModulos({required this.estado});
  final EstadoApp estado;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    final fondo = oscuro ? cs.primaryContainer : cs.primary;
    final frente = oscuro ? cs.onPrimaryContainer : cs.onPrimary;
    final hay = estado.catalogo != null;
    Widget modulo(IconData i, String t, {Modulo? m, String? fase}) {
      final activo = m != null && estado.modulo == m && hay;
      final habilitado = m != null && hay;
      return Tooltip(
        message: fase != null ? '$t: llegará en la $fase' : t,
        child: Semantics(
          button: true,
          selected: activo,
          label: t,
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: habilitado ? () => estado.cambiarModulo(m) : null,
            child: Container(
              width: 106,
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
                    Icon(i, size: 30, color: frente),
                    const SizedBox(height: 4),
                    Text(
                      t,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: frente, fontSize: 12),
                    ),
                  ],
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
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    modulo(Icons.library_books_outlined, 'Catálogo', m: Modulo.catalogo),
                    modulo(Icons.search, 'Buscar', m: Modulo.buscar),
                    modulo(Icons.album_outlined, 'Ripear CD', fase: 'fase 3'),
                    modulo(Icons.movie_outlined, 'Ripear DVD', fase: 'fase 5'),
                    modulo(Icons.graphic_eq, 'Convertir audio', fase: 'fase 3'),
                    modulo(Icons.video_settings_outlined, 'Convertir vídeo', fase: 'fase 5'),
                    modulo(Icons.sell_outlined, 'Etiquetar', fase: 'fase 2'),
                    modulo(Icons.sports_esports_outlined, 'Juegos', fase: 'fase 4'),
                    modulo(Icons.local_fire_department_outlined, 'Grabar', fase: 'fase 6'),
                    modulo(Icons.summarize_outlined, 'Informes', m: Modulo.informes),
                  ],
                ),
              ),
            ),
            PopupMenuButton<Object>(
              tooltip: 'Tema y avisos',
              icon: Icon(Icons.brightness_6_outlined, color: frente),
              onSelected: (v) {
                if (v is ThemeMode) estado.cambiarTema(v);
                if (v == 'avisar') estado.cambiarAvisarUnidades(!estado.ajustes.avisarUnidades);
              },
              itemBuilder: (_) => [
                CheckedPopupMenuItem(
                  value: ThemeMode.system,
                  checked: estado.ajustes.tema == ThemeMode.system,
                  child: const Text('Tema del sistema'),
                ),
                CheckedPopupMenuItem(
                  value: ThemeMode.light,
                  checked: estado.ajustes.tema == ThemeMode.light,
                  child: const Text('Tema claro'),
                ),
                CheckedPopupMenuItem(
                  value: ThemeMode.dark,
                  checked: estado.ajustes.tema == ThemeMode.dark,
                  child: const Text('Tema oscuro'),
                ),
                const PopupMenuDivider(),
                CheckedPopupMenuItem(
                  value: 'avisar',
                  checked: estado.ajustes.avisarUnidades,
                  child: const Text('Avisar al conectar una unidad'),
                ),
              ],
            ),
            IconButton(
              tooltip: 'Ayuda (F1)',
              icon: Icon(Icons.help_outline, color: frente),
              onPressed: () => mostrarAyuda(context),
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
      _reloj ??= Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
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
              const SizedBox(width: 140, child: LinearProgressIndicator()),
              const SizedBox(width: 10),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    '${e.tarea}  ${dosCifras(transcurrido.inMinutes)}:${dosCifras(transcurrido.inSeconds % 60)}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ] else
              Expanded(
                child: Text(
                  c == null
                      ? 'Sin catálogo abierto'
                      : '${p.basename(c.ruta)}${c.cambiosSinGuardar ? ' (cambios sin guardar)' : ''} · '
                            '${cuenta(s.unidades, 'unidad', 'unidades')} · '
                            '${cuenta(s.carpetas, 'carpeta', 'carpetas')} · ${cuenta(s.archivos, 'archivo', 'archivos')} · '
                            '${tamanoLegible(s.bytes)}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            const SizedBox(width: 12),
            Text(
              e.ajustes.portable ? 'TotalTeca 2026 · portable' : 'TotalTeca 2026',
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
