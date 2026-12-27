// TotalTeca 2026 – unidades conectadas ahora mismo (para el panel «Unidades conectadas»
// y los avisos): pendrives, discos, tarjetas, discos metidos en el lector y lectores vacíos.
//
// Se mira cada pocos segundos en segundo plano. Las que ya estaban al empezar no avisan.
import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:material_ui/material_ui.dart';

import '../nucleo/catalogo.dart';
import '../nucleo/modelos.dart';
import 'formato.dart';
import 'lectores_usb.dart';
import 'vigilante_unidades.dart';

/// Una unidad conectada: con su volumen (si tiene sistema de archivos) y, si es un lector
/// de CD/DVD, lo que hay dentro.
class UnidadConectada {
  const UnidadConectada(this.raiz, this.volumen, this.lector);
  final String raiz;
  final Volumen? volumen;
  final Lector? lector;

  /// «E:» (o la carpeta de montaje en Linux). En Android, nada: las unidades no tienen letra y su ruta
  /// (/storage/1234-ABCD) no le dice nada a nadie; se ven por su nombre.
  String get letra => Platform.isAndroid || raiz.startsWith('/storage/') || LectoresUsb.esRaizLector(raiz)
      ? ''
      : raiz.length == 3 && raiz[1] == ':'
      ? raiz.substring(0, 2)
      : raiz;

  bool get enLaNube => volumen != null && esUnidadEnLaNube(volumen!);
  bool get esLector => lector != null;
  bool get sinDisco => lector != null && !lector!.conDisco;
  bool get enBlanco => lector?.enBlanco ?? false;

  /// El disco está arrancando: «Leyendo el disco…» (lectores USB de Android).
  bool get preparando => lector?.preparando ?? false;

  /// Tiene botón de expulsar: los lectores de CD/DVD y lo conectado por USB o similar
  /// (no los discos internos, sus particiones ni las unidades en la nube).
  bool get expulsable => !enLaNube && (esLector || (volumen?.externa ?? false));

  /// Se puede leer y añadir al catálogo.
  bool get legible => volumen != null && !sinDisco && !enBlanco && !preparando;
}

class Conectadas extends ChangeNotifier {
  Conectadas({this.cada = const Duration(seconds: 3)});

  final Duration cada;

  /// Ordenadas por letra.
  List<UnidadConectada> lista = const [];

  /// Unidades que aparecen (no al empezar) y desaparecen.
  void Function(List<UnidadConectada> nuevas, Set<String> quitadas)? alCambiar;

  /// Se ha metido un disco en blanco en un lector.
  void Function(UnidadConectada u)? alDiscoEnBlanco;

  Timer? _reloj;
  bool _mirando = false, _primera = true;
  int _pausas = 0;

  /// Hace [f] sin empezar a mirar las unidades mientras tanto, pero sin esperar a la vuelta que ya esté en marcha
  /// (al leer una unidad: basta con no mandar más órdenes al lector durante la lectura).
  Future<T> sinMirar<T>(Future<T> Function() f) async {
    _pausas++;
    try {
      return await f();
    } finally {
      _pausas--;
    }
  }

  /// Hace [f] sin que se mire ninguna unidad mientras tanto (al expulsar, mirar la unidad
  /// la tendría ocupada y Windows no dejaría quitarla).
  Future<T> enPausa<T>(Future<T> Function() f) async {
    _pausas++;
    try {
      while (_mirando) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      return await f();
    } finally {
      _pausas--;
    }
  }

  void empezar() {
    _reloj ??= Timer.periodic(cada, (_) => refrescar());
    refrescar();
  }

  void parar() {
    _reloj?.cancel();
    _reloj = null;
  }

  @override
  void dispose() {
    parar();
    super.dispose();
  }

  Future<void> refrescar() async {
    if (_mirando || _pausas > 0) return;
    _mirando = true;
    try {
      await LectoresUsb.revisar();
      final raices = await VigilanteUnidades.raicesConectadas();
      // El núcleo se consulta en segundo plano: un lector que tarda no bloquea la ventana.
      final nueva = await Isolate.run(() {
        final lectores = {for (final l in Catalogo.lectores()) l.raiz.toUpperCase(): l};
        // Discos y pendrives USB que Android no monta (NTFS en Android 5…) y que lee TotalTeca.
        raices.addAll(Catalogo.discosUsb());
        // Los lectores USB de Android no están montados: su disco, si se puede leer, cuenta como unidad.
        for (final l in lectores.values) {
          if (LectoresUsb.esRaizLector(l.raiz) && l.legible) raices.add(l.raiz);
        }
        // Con la raíz tal cual (los lectores USB de Android no son letras: no se pasan a mayúsculas).
        final todas = {...raices};
        for (final l in lectores.values) {
          if (!todas.any((r) => r.toUpperCase() == l.raiz.toUpperCase())) todas.add(l.raiz);
        }
        return [
          for (final r in todas)
            UnidadConectada(r, raices.contains(r) ? Catalogo.volumen(r) : null, lectores[r.toUpperCase()]),
        ]..sort((a, b) => compararNombres(a.raiz, b.raiz));
      });
      final antes = {for (final u in lista) u.raiz: u};
      final ahora = {for (final u in nueva) u.raiz: u};
      bool cambia(UnidadConectada? a, UnidadConectada b) =>
          a == null ||
          a.volumen?.serie != b.volumen?.serie ||
          a.volumen?.etiqueta != b.volumen?.etiqueta ||
          a.lector?.conDisco != b.lector?.conDisco ||
          a.lector?.enBlanco != b.lector?.enBlanco ||
          a.lector?.preparando != b.lector?.preparando ||
          a.lector?.pistasAudio != b.lector?.pistasAudio;
      // Un disco que empieza a girar en un lector USB: si el lector se va enseguida, le falta corriente.
      for (final u in nueva) {
        final a = antes[u.raiz]?.lector, l = u.lector;
        if (l != null && ((l.preparando && !(a?.preparando ?? false)) || (l.conDisco && !(a?.conDisco ?? false)))) {
          LectoresUsb.anotarArranque(u.raiz, DateTime.now());
        }
      }
      final hayCambios = antes.length != ahora.length || nueva.any((u) => cambia(antes[u.raiz], u));
      lista = nueva;
      if (!_primera) {
        // «Nueva»: aparece la unidad o se mete un disco legible en un lector.
        final nuevas = [
          for (final u in nueva)
            if (u.legible && !(antes[u.raiz]?.legible ?? false)) u,
        ];
        final quitadas = {
          for (final r in antes.keys)
            if (!(ahora[r]?.legible ?? false) && (antes[r]?.legible ?? false)) r,
        };
        if (nuevas.isNotEmpty || quitadas.isNotEmpty) alCambiar?.call(nuevas, quitadas);
        for (final u in nueva) {
          if (u.enBlanco && !(antes[u.raiz]?.enBlanco ?? false)) alDiscoEnBlanco?.call(u);
        }
      }
      _primera = false;
      if (hayCambios) notifyListeners();
    } catch (_) {
      // Si algo falla al mirar, se vuelve a intentar en la próxima vuelta.
    } finally {
      _mirando = false;
    }
  }
}
