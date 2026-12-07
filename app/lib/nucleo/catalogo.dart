// TotalTeca 2026 – un catálogo abierto (.ttc o .ttcz).
//
// Las consultas rápidas se hacen directamente; las tareas largas (importar,
// leer unidades, informes, búsquedas) van en otro isolate para que la ventana
// no se congele. capi.h pide no usar un catálogo desde dos hilos a la vez:
// [_ocupado] lo garantiza (una tarea cada vez).
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:ffi/ffi.dart';
import 'package:path/path.dart' as p;

import 'ffi.dart';
import 'modelos.dart';

class Catalogo {
  Catalogo._(this._ptr, {required this.ruta, required this.rutaTrabajo});

  Pointer<TTCatalog> _ptr;
  bool _ocupado = false;

  /// Archivo que eligió el usuario (.ttc o .ttcz).
  String ruta;

  /// Base de datos en uso (igual a [ruta] salvo en .ttcz, que se descomprime aparte).
  final String rutaTrabajo;

  bool get comprimido => p.extension(ruta).toLowerCase() == '.ttcz';
  String get nombre => p.basenameWithoutExtension(ruta);
  bool get ocupado => _ocupado;

  static Nucleo get _n => Nucleo.cargar();

  static String version() => _n.version().toDartString();

  /// Número de serie del volumen que contiene [ruta] (vacío si no se sabe).
  static String serieDe(String ruta) {
    try {
      final j = jsonDecode(conCadenas([ruta], (s) => _n.tomar(_n.volumeOf(s[0])))) as Map<String, dynamic>;
      return j['serial'] as String? ?? '';
    } catch (_) {
      return '';
    }
  }

  /// Dónde está conectada ahora una unidad catalogada: busca entre las unidades
  /// montadas la que tiene su número de serie y su ruta de origen.
  static String? rutaConectada(Unidad u) {
    if (u.serie.isEmpty) return null;
    final raices = <String>[];
    if (Platform.isWindows) {
      for (var l = 'A'.codeUnitAt(0); l <= 'Z'.codeUnitAt(0); l++) {
        final r = '${String.fromCharCode(l)}:\\';
        if (Directory(r).existsSync()) raices.add(r);
      }
    } else {
      raices.add('/');
      final usuario = Platform.environment['USER'] ?? '';
      for (final base in ['/media', '/mnt', '/media/$usuario', '/run/media/$usuario']) {
        try {
          for (final d in Directory(base).listSync()) {
            if (d is Directory) raices.add(d.path);
          }
        } catch (_) {}
      }
    }
    for (final r in raices) {
      if (serieDe(r) != u.serie) continue;
      final partes = u.rutaOrigen.split(RegExp(r'[\\/]')).where((x) => x.isNotEmpty);
      final ruta = partes.isEmpty ? r : p.joinAll([r, ...partes]);
      if (Directory(ruta).existsSync()) return ruta;
    }
    return null;
  }

  /// Abre (o crea, si no existe) un catálogo.
  static Future<Catalogo> abrir(String ruta) async {
    if (p.extension(ruta).toLowerCase() == '.ttcz') {
      final dir = Directory(p.join(Directory.systemTemp.path, 'TotalTeca'))..createSync(recursive: true);
      final trabajo = p.join(
        dir.path,
        '${p.basenameWithoutExtension(ruta)}-${DateTime.now().millisecondsSinceEpoch}.ttc',
      );
      final addr = await Isolate.run(
        () => conCadenas([ruta, trabajo], (s) {
          final c = Nucleo.cargar().openCompressed(s[0], s[1]);
          if (c == nullptr) throw ErrorNucleo(Nucleo.cargar().ultimoError());
          return c.address;
        }),
      );
      return Catalogo._(Pointer.fromAddress(addr), ruta: ruta, rutaTrabajo: trabajo);
    }
    final c = conCadenas([ruta], (s) => _n.open(s[0]));
    if (c == nullptr) throw ErrorNucleo(_n.ultimoError());
    return Catalogo._(c, ruta: ruta, rutaTrabajo: ruta);
  }

  void cerrar() {
    if (_ptr == nullptr) return;
    _n.close(_ptr);
    _ptr = nullptr;
    if (rutaTrabajo != ruta) {
      for (final f in [rutaTrabajo, '$rutaTrabajo-wal', '$rutaTrabajo-shm']) {
        try {
          File(f).deleteSync();
        } catch (_) {}
      }
    }
  }

  // --- consultas rápidas ---------------------------------------------------

  dynamic _json(Pointer<Utf8> Function() f) {
    _comprobarLibre();
    return jsonDecode(_n.tomar(f()));
  }

  void _comprobarLibre() {
    if (_ptr == nullptr) throw ErrorNucleo('Catálogo cerrado.');
    if (_ocupado) throw ErrorNucleo('El catálogo está ocupado con otra tarea; espera a que termine.');
  }

  Estadisticas estadisticas() => Estadisticas.desdeJson(_json(() => _n.stats(_ptr)) as Map<String, dynamic>);

  List<Grupo> grupos() => [
    for (final g in _json(() => _n.groups(_ptr)) as List) Grupo.desdeJson(g as Map<String, dynamic>),
  ];

  List<Unidad> unidades() => [
    for (final u in _json(() => _n.units(_ptr)) as List) Unidad.desdeJson(u as Map<String, dynamic>),
  ];

  /// Contenido de una carpeta; [carpeta] null = raíz de la unidad. Carpetas primero.
  List<Entrada> contenido(int unidad, int? carpeta) => [
    for (final e in _json(() => _n.children(_ptr, unidad, carpeta ?? -1)) as List)
      Entrada.desdeJson(e as Map<String, dynamic>),
  ];

  Entrada entrada(int id) => Entrada.desdeJson(_json(() => _n.entry(_ptr, id)) as Map<String, dynamic>);

  /// Carpetas desde la raíz de la unidad hasta [id] (incluida si es carpeta).
  List<Entrada> antepasados(int id) {
    final cadena = <Entrada>[];
    int? actual = id;
    while (actual != null) {
      final e = entrada(actual);
      if (e.esCarpeta) cadena.insert(0, e);
      actual = e.padre;
    }
    return cadena;
  }

  String rutaDe(int entrada) => _json(() => _n.pathOf(_ptr, entrada)) as String;

  int crearGrupo(String nombre, {int? padre}) {
    _comprobarLibre();
    final id = conCadenas([nombre], (s) => _n.groupAdd(_ptr, s[0], padre ?? -1));
    if (id < 0) throw ErrorNucleo(_n.ultimoError());
    return id;
  }

  void ponerEnGrupo(int unidad, int grupo) {
    _comprobarLibre();
    if (_n.groupAddUnit(_ptr, unidad, grupo) != 0) throw ErrorNucleo(_n.ultimoError());
  }

  // --- tareas largas (en segundo plano) -------------------------------------

  Future<T> _tarea<T>(T Function(Nucleo n, Pointer<TTCatalog> c) f) async {
    _comprobarLibre();
    _ocupado = true;
    final addr = _ptr.address;
    try {
      return await Isolate.run(() => f(Nucleo.cargar(), Pointer<TTCatalog>.fromAddress(addr)));
    } finally {
      _ocupado = false;
    }
  }

  /// Búsqueda avanzada. [que]: 0 todo, 1 solo archivos, 2 solo carpetas.
  Future<List<Entrada>> buscar(
    String consulta, {
    int? unidad,
    int? dentroDe,
    String? extensiones,
    int que = 0,
    int limite = 1000,
    int? tamanoMin,
    int? tamanoMax,
  }) async {
    final texto = await _tarea(
      (n, c) => conCadenas(
        [consulta, extensiones],
        (s) => n.tomar(
          n.search(c, s[0], unidad ?? -1, dentroDe ?? -1, s[1], que, limite, tamanoMin ?? -1, tamanoMax ?? -1),
        ),
      ),
    );
    return [for (final e in jsonDecode(texto) as List) Entrada.desdeJson(e as Map<String, dynamic>)];
  }

  Future<ResultadoImportacion> importarCdBank(String cba) async {
    final texto = await _tarea((n, c) => conCadenas([cba], (s) => n.tomar(n.importCdbank(c, s[0]))));
    return ResultadoImportacion.desdeJson(jsonDecode(texto) as Map<String, dynamic>);
  }

  Future<PlanLectura> planLectura(String ruta) async {
    final texto = await _tarea((n, c) => conCadenas([ruta], (s) => n.tomar(n.scanPlan(c, s[0]))));
    return PlanLectura.desdeJson(jsonDecode(texto) as Map<String, dynamic>);
  }

  /// Añade la ruta como unidad nueva y devuelve su id.
  Future<int> anadirUnidad(String ruta, {String? nombre, int? grupo}) => _tarea((n, c) {
    final id = conCadenas([ruta, nombre], (s) => n.scanAdd(c, s[0], s[1], grupo ?? -1));
    if (id < 0) throw ErrorNucleo(n.ultimoError());
    return id;
  });

  /// Vuelve a leer la ruta y sustituye el contenido de la unidad.
  Future<void> actualizarUnidad(String ruta, int unidad) => _tarea((n, c) {
    if (conCadenas([ruta], (s) => n.scanUpdate(c, s[0], unidad)) != 0) throw ErrorNucleo(n.ultimoError());
  });

  /// Informe. [tipo]: unidades, lista, espacio. [formato]: html, csv, txt, rtf, xlsx, docx, ods, odt.
  Future<void> informe(
    String tipo,
    String formato,
    String destino, {
    int? unidad,
    int? carpeta,
    bool recursivo = true,
    bool arbol = true,
  }) => _tarea((n, c) {
    final r = conCadenas([
      tipo,
      formato,
      destino,
    ], (s) => n.report(c, s[0], s[1], s[2], unidad ?? -1, carpeta ?? -1, recursivo ? 1 : 0, arbol ? 1 : 0));
    if (r != 0) throw ErrorNucleo(n.ultimoError());
  });

  /// Guarda una copia (.ttc o .ttcz según la extensión de [destino]).
  Future<void> guardarComo(String destino) {
    final comp = p.extension(destino).toLowerCase() == '.ttcz';
    return _tarea((n, c) {
      if (conCadenas([destino], (s) => n.saveAs(c, s[0], comp ? 1 : 0)) != 0) throw ErrorNucleo(n.ultimoError());
    });
  }

  /// En un .ttcz, vuelve a escribir el archivo comprimido con los cambios.
  /// Un .ttc se guarda solo según se trabaja.
  Future<void> guardar() async {
    if (comprimido) await guardarComo(ruta);
  }
}
