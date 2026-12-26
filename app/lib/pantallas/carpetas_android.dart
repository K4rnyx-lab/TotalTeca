// TotalTeca 2026 – elegir carpetas de las unidades y el permiso para leerlas. En Windows, el diálogo de
// file_selector; en Android, un explorador propio (las rutas de /storage se leen directamente con el permiso de
// leer el almacenamiento, y así el núcleo las cataloga igual que en Windows).
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../idioma/idioma.dart';
import '../nucleo/catalogo.dart';
import '../util/formato.dart';
import '../util/lectores_usb.dart';
import '../util/unidades_android.dart';
import 'acciones.dart';
import 'dialogo_movible.dart';
import 'emoji.dart';

/// Android: se asegura de poder leer las unidades; si falta el permiso, explica para qué es y lo pide.
/// true = se puede leer. En los demás sistemas, siempre true.
Future<bool> asegurarPermisoUnidades(BuildContext context) async {
  if (!Platform.isAndroid) return true;
  if (await hayPermisoUnidades()) return true;
  if (!context.mounted) return false;
  final ok = await mostrarDialogo<bool>(
    context: context,
    encajar: true,
    builder: (d) => AlertDialog(
      scrollable: true,
      icon: const Icono(Icons.usb_outlined),
      title: Text(tr('Permiso para leer las unidades')),
      content: SizedBox(
        width: anchoAviso(d, 440),
        child: Text(
          tr(
            'Para catalogar pendrives, tarjetas microSD y discos USB, TotalTeca necesita permiso para leer el '
            'almacenamiento. Solo lee: no cambia nada en tus unidades.\n\n'
            'En Android 11 o posterior se abre la pantalla «Acceso a todos los archivos»: activa TotalTeca y vuelve '
            'con Atrás.',
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr('Cancelar'))),
        FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(tr('Dar permiso'))),
      ],
    ),
  );
  if (ok != true) return false;
  final concedido = await pedirPermisoUnidades();
  if (!concedido && context.mounted) {
    await mostrarError(
      context,
      tr('Sin el permiso no se pueden leer las unidades. Puedes darlo cuando quieras volviendo a intentarlo.'),
    );
  }
  return concedido;
}

/// Una carpeta (o una unidad entera) para leer. null = cancelado.
Future<String?> elegirCarpeta(BuildContext context, {required String boton}) async {
  if (!Platform.isAndroid) return getDirectoryPath(confirmButtonText: boton);
  if (!await asegurarPermisoUnidades(context) || !context.mounted) return null;
  return mostrarDialogo<String>(
    context: context,
    builder: (d) => _ExploradorCarpetas(boton: boton),
  );
}

/// Varias carpetas. En Android se elige una cada vez (se puede volver a pulsar para añadir otra).
Future<List<String>> elegirVariasCarpetas(BuildContext context, {required String boton}) async {
  if (!Platform.isAndroid) {
    return [for (final r in await getDirectoryPaths(confirmButtonText: boton)) ?r];
  }
  final r = await elegirCarpeta(context, boton: boton);
  return r == null ? const [] : [r];
}

/// Android no deja que una app expulse una unidad: se explica y se abren los ajustes de almacenamiento.
Future<void> expulsarEnAndroid(BuildContext context) async {
  // Android no deja expulsar a las apps: se abre directamente donde se puede (pedido por el usuario tras la APK 9:
  // sin ventana de aviso). En las tabletas (Android 5) son los ajustes de Almacenamiento; en los móviles recientes
  // (A55) la unidad no sale ahí, pero su notificación lleva «Expulsar» (APK 10).
  final mensajero = ScaffoldMessenger.maybeOf(context);
  final donde = await abrirDondeExpulsar();
  final texto = switch (donde) {
    'ajustes' => tr('En Almacenamiento, toca la unidad y elige «Expulsar» (o «Desmontar»). Luego ya puedes quitarla.'),
    'notificaciones' => tr(
      'Toca la flecha ˅ de la notificación «Almacenamiento USB añadido» y luego «Expulsar». Luego ya puedes '
      'quitarla. Si no la ves, hazlo desde Mis archivos o desde Ajustes › Almacenamiento.',
    ),
    _ => tr(
      'Para quitarla con seguridad, desliza desde arriba y toca «Expulsar» en la notificación de la unidad, o hazlo '
      'desde Mis archivos o desde Ajustes › Almacenamiento.',
    ),
  };
  mensajero?.showSnackBar(
    SnackBar(behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 8), content: Text(texto)),
  );
}

/// El explorador de carpetas de Android, para las pruebas (fuera de Android se usa el del sistema).
@visibleForTesting
Widget exploradorCarpetasPrueba({required String boton}) => _ExploradorCarpetas(boton: boton);

class _ExploradorCarpetas extends StatefulWidget {
  const _ExploradorCarpetas({required this.boton});
  final String boton;

  @override
  State<_ExploradorCarpetas> createState() => _ExploradorCarpetasState();
}

class _ExploradorCarpetasState extends State<_ExploradorCarpetas> {
  List<VolumenAndroid> _unidades = const [];

  /// La unidad y la carpeta en la que se está (null = la lista de unidades).
  VolumenAndroid? _unidad;
  String? _carpeta;
  List<String> _hijas = const [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargarUnidades();
  }

  Future<void> _cargarUnidades() async {
    try {
      final l = [...await volumenesAndroid(), ...await _discosUsb()];
      // Primero lo extraíble (pendrives, tarjetas), luego la memoria del aparato.
      l.sort((a, b) => a.extraible == b.extraible ? compararNombres(a.nombre, b.nombre) : (a.extraible ? -1 : 1));
      if (mounted) setState(() => _unidades = l);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  /// Pendrives y discos NTFS o exFAT que Android no monta y lee TotalTeca por USB («/lector-usb/…»; P605 con la
  /// APK 30: NTFS1 no salía en «Añadir carpetas…»).
  static Future<List<VolumenAndroid>> _discosUsb() async {
    final out = <VolumenAndroid>[];
    for (final raiz in Catalogo.discosUsb()) {
      final v = await Catalogo.volumenAsync(raiz);
      out.add(
        VolumenAndroid.desdeMapa({
          'ruta': raiz,
          'nombre': (v?.etiqueta ?? '').isNotEmpty ? v!.etiqueta : tr('Unidad USB'),
          'uuid': v?.serie ?? '',
          'extraible': true,
          'capacidad': v?.capacidad ?? 0,
          'libre': v?.libre ?? 0,
        }),
      );
    }
    return out;
  }

  // Fuera de la clase del estado: el cierre que va a otro Isolate no puede llevar la ventana consigo.
  static Future<List<({String nombre, bool carpeta, int tamano})>?> _listarVirtual(String ruta) =>
      Isolate.run(() => Catalogo.listarVirtual(ruta));

  Future<void> _entrar(VolumenAndroid u, String carpeta) async {
    final hijas = <String>[];
    String? error;
    try {
      if (LectoresUsb.esRaizLector(u.ruta)) {
        final l = await _listarVirtual(carpeta);
        if (l == null) throw const FileSystemException();
        for (final x in l) {
          if (x.carpeta && !x.nombre.startsWith('.') && !x.nombre.startsWith(r'$')) {
            hijas.add(p.posix.join(carpeta, x.nombre));
          }
        }
      } else {
        for (final x in Directory(carpeta).listSync(followLinks: false)) {
          if (x is Directory && !p.basename(x.path).startsWith('.')) hijas.add(x.path);
        }
      }
      hijas.sort((a, b) => compararNombres(p.basename(a), p.basename(b)));
    } catch (_) {
      error = tr('No se puede leer esta carpeta.');
    }
    if (!mounted) return;
    setState(() {
      _unidad = u;
      _carpeta = carpeta;
      _hijas = hijas;
      _error = error;
    });
  }

  void _subir() {
    final u = _unidad, c = _carpeta;
    if (u == null || c == null) return;
    if (p.equals(c, u.ruta)) {
      setState(() {
        _unidad = null;
        _carpeta = null;
        _error = null;
      });
    } else {
      _entrar(u, p.dirname(c));
    }
  }

  /// Dónde se está, como lo vería la persona: «Pendrive › Música › Rock».
  String get _dondeEstoy {
    final u = _unidad, c = _carpeta;
    if (u == null || c == null) return tr('Unidades');
    final rel = p.relative(c, from: u.ruta);
    return [u.nombre, if (rel != '.') ...p.split(rel)].join(' › ');
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tam = MediaQuery.sizeOf(context);
    final enUnidad = _unidad != null;
    final filas = <Widget>[
      if (!enUnidad)
        for (final u in _unidades)
          ListTile(
            leading: Icono(u.extraible ? Icons.usb_outlined : Icons.phone_android_outlined),
            title: Text(u.nombre, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: u.capacidad > 0
                ? Text(tr('{x} libres de {y}', {'x': tamanoLegible(u.libre), 'y': tamanoLegible(u.capacidad)}))
                : null,
            onTap: () => _entrar(u, u.ruta),
          )
      else
        for (final h in _hijas)
          ListTile(
            leading: const Icono(Icons.folder_outlined),
            title: Text(p.basename(h), maxLines: 2, overflow: TextOverflow.ellipsis),
            trailing: const Icono(Icons.chevron_right),
            onTap: () => _entrar(_unidad!, h),
          ),
    ];
    // El botón Atrás de Android sube una carpeta; en la lista de unidades cierra el explorador.
    return PopScope(
      canPop: !enUnidad,
      onPopInvokedWithResult: (hecho, _) {
        if (!hecho) _subir();
      },
      child: _ventana(context, cs, tam, filas, enUnidad),
    );
  }

  Widget _ventana(BuildContext context, ColorScheme cs, Size tam, List<Widget> filas, bool enUnidad) {
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      titlePadding: const EdgeInsets.fromLTRB(8, 12, 16, 0),
      title: Row(
        children: [
          // En la lista de unidades la flecha vuelve a la ventana de antes (estaba apagada: APK 14 en el A55).
          IconButton(
            tooltip: tr('Atrás'),
            icon: const Icono(Icons.arrow_back),
            onPressed: enUnidad ? _subir : () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: Text(
              _dondeEstoy,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 18),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: math.min(520, tam.width - 24),
        height: tam.height * 0.6,
        child: _error != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(_error!, textAlign: TextAlign.center),
                ),
              )
            : filas.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    enUnidad
                        ? tr('No hay carpetas dentro. Puedes elegir esta.')
                        : tr('No hay ninguna unidad conectada.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                ),
              )
            : Scrollbar(child: ListView(children: filas)),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancelar'))),
        FilledButton(
          onPressed: _carpeta == null ? null : () => Navigator.pop(context, _carpeta),
          child: Text(widget.boton),
        ),
      ],
    );
  }
}
