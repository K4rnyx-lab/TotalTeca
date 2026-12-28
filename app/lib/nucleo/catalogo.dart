// TotalTeca 2026 – un catálogo abierto (.tteca, comprimido).
//
// Las consultas rápidas se hacen directamente; las tareas largas (importar,
// leer unidades, informes, búsquedas) van en otro isolate para que la ventana
// no se congele. capi.h pide no usar un catálogo desde dos hilos a la vez:
// [_ocupado] lo garantiza (una tarea cada vez).
import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:ffi/ffi.dart';
import 'package:path/path.dart' as p;

import 'estadisticas.dart';
import 'ffi.dart';
import 'modelos.dart';
import '../idioma/idioma.dart';

/// Un solo formato de catálogo (decisión del 09/12/2026): .tteca, comprimido. Al abrir se
/// mira el contenido, así que un archivo antiguo sin comprimir también se abre y, al
/// guardarlo, pasa a comprimido.
const extCatalogo = '.tteca';
const extensionesCatalogo = ['tteca'];

/// Extensión de la copia de trabajo descomprimida (solo en la carpeta temporal).
const extTrabajo = '.db';

int _copiasCreadas = 0;

/// Ruta libre para una copia de trabajo en [dir]: «base-proceso-microsegundos-n.db». Con solo los
/// milisegundos, dos procesos que abrían a la vez un catálogo del mismo nombre compartían la copia y el núcleo
/// daba «database is locked» (pruebas en paralelo en Windows, compilación n288).
String rutaTrabajoLibre(String dir, String base) {
  while (true) {
    final r = p.join(dir, '$base-$pid-${DateTime.now().microsecondsSinceEpoch}-${_copiasCreadas++}$extTrabajo');
    if (!File(r).existsSync()) return r;
  }
}

/// Formato real del archivo, mirando su contenido (no la extensión). Si no existe o está
/// vacío, se considera comprimido (así se crean y se guardan todos).
bool esCatalogoComprimido(String ruta) {
  final f = File(ruta);
  if (!f.existsSync() || f.lengthSync() == 0) return true;
  RandomAccessFile? r;
  try {
    r = f.openSync();
    final cabecera = r.readSync(16);
    return String.fromCharCodes(cabecera) != 'SQLite format 3\x00';
  } catch (_) {
    return true;
  } finally {
    r?.closeSync();
  }
}

bool tieneExtensionCatalogo(String ruta) => p.extension(ruta).toLowerCase() == extCatalogo;

/// [ruta] con la extensión .tteca (si no la tiene, se le añade).
String conExtensionCatalogo(String ruta) => tieneExtensionCatalogo(ruta) ? ruta : '$ruta$extCatalogo';

class Catalogo {
  Catalogo._(this._ptr, {required this.ruta, required this.rutaTrabajo}) {
    // Deshacer: las anotaciones van junto a la copia de trabajo y se borran al cerrar.
    conCadenas(['$rutaTrabajo$extDeshacer'], (s) => _n.undoEnable(_ptr, s[0], pasosDeshacer));
  }

  /// Cuántas acciones se pueden deshacer (Ctrl+Z) como mucho.
  static const pasosDeshacer = 20;
  static const extDeshacer = '.deshacer';

  Pointer<TTCatalog> _ptr;
  bool _ocupado = false;

  /// Archivo que eligió el usuario (.tteca).
  String ruta;

  /// Base de datos en uso: la copia de trabajo descomprimida en la carpeta temporal.
  final String rutaTrabajo;
  String get nombre => p.basenameWithoutExtension(ruta);
  bool get ocupado => _ocupado;

  /// Catálogo de la sesión rápida ([Catalogo.temporal]): no tiene archivo y no se guarda.
  bool esTemporal = false;

  /// Catálogo consultado (.tteca o .cba) en una consulta rápida: el archivo de origen, que no cambia.
  /// Es temporal ([esTemporal]) y sale en el árbol como un catálogo más.
  String? consultaDe;

  String get _noSeGuarda => consultaDe != null
      ? tr('Una consulta no se guarda: usa «Pasar a un catálogo…» (el archivo original no cambia).')
      : tr('La sesión rápida no se guarda: usa «Pasar a un catálogo…».');

  /// El historial de deshacer empieza de cero (p. ej. tras cargar una consulta: no se «deshace» el catálogo).
  void olvidarDeshacer() => conCadenas(['$rutaTrabajo$extDeshacer'], (s) => _n.undoEnable(_ptr, s[0], pasosDeshacer));

  /// Se trabaja en una copia: hay cambios que aún no se han escrito en [ruta].
  /// (En la sesión rápida, nunca: no hay nada que guardar.)
  bool _cambiosSinGuardar = false;
  bool get cambiosSinGuardar => _cambiosSinGuardar && !esTemporal;
  set cambiosSinGuardar(bool v) => _cambiosSinGuardar = v;

  void _cambio() => cambiosSinGuardar = true;

  // --- deshacer y rehacer ----------------------------------------------------

  String? _agrupando;

  /// Empieza una acción que se deshará de una vez (Ctrl+Z), con este nombre.
  void _paso(String etiqueta) {
    if (_agrupando != null || _ptr == nullptr) return;
    conCadenas([etiqueta], (s) => _n.undoBegin(_ptr, s[0]));
  }

  /// Hace [f] como una sola acción para deshacer, llamada [etiqueta] («Mover «Fotos» a «Copias»»…).
  Future<T> agrupar<T>(String etiqueta, FutureOr<T> Function() f) async {
    if (_agrupando != null) return f();
    _paso(etiqueta);
    _agrupando = etiqueta;
    try {
      return await f();
    } finally {
      _agrupando = null;
    }
  }

  /// Lo que se desharía y rehará, con su nombre ('' = nada).
  ({String deshacer, String rehacer, int nDeshacer, int nRehacer}) get historial {
    // Mientras otra tarea usa el catálogo (en otro hilo) no se le pregunta nada.
    if (_ptr == nullptr || _ocupado) return (deshacer: '', rehacer: '', nDeshacer: 0, nRehacer: 0);
    final j = jsonDecode(_n.tomar(_n.undoState(_ptr))) as Map<String, dynamic>;
    return (
      deshacer: j['undo'] as String? ?? '',
      rehacer: j['redo'] as String? ?? '',
      nDeshacer: (j['undo_count'] as num? ?? 0).toInt(),
      nRehacer: (j['redo_count'] as num? ?? 0).toInt(),
    );
  }

  /// Deshace la última acción; devuelve su nombre (null si no había ninguna).
  Future<String?> deshacer() => _volver(true);

  /// Rehace lo último deshecho; devuelve su nombre (null si no había nada).
  Future<String?> rehacer() => _volver(false);

  Future<String?> _volver(bool atras) async {
    final r = await _tarea((n, c) {
      final p = atras ? n.undo(c) : n.redo(c);
      if (p == nullptr) return (null, n.ultimoError());
      return (n.tomar(p), null);
    });
    if (r.$2 != null) throw ErrorNucleo(r.$2!);
    if (r.$1 == null || r.$1!.isEmpty) return null;
    _cambio();
    return r.$1;
  }

  static Nucleo get _n => Nucleo.cargar();

  static String version() => _n.version().toDartString();

  /// Android: lo que sabe el sistema de cada unidad (nombre, número de serie, si es extraíble), que el núcleo no
  /// puede leer por sí mismo. Vale para todos los hilos: la biblioteca es la misma.
  static void ponerPistasVolumenes(List<(String raiz, String nombre, String serie, int soporte, bool externa)> v) {
    final lineas = [
      for (final x in v) [x.$1, x.$2.replaceAll(RegExp(r'[\t\n]'), ' '), x.$3, '${x.$4}', x.$5 ? '1' : '0'].join('\t'),
    ].join('\n');
    conCadenas([lineas], (s) => _n.setVolumeHints(s[0]));
  }

  /// [volumen] en segundo plano. Va en su propia función para que la tarea no arrastre
  /// nada de quien la llama (lo que no se puede enviar a otro hilo da error).
  static Future<Volumen?> volumenAsync(String ruta) => Isolate.run(() => volumen(ruta));

  /// Datos del volumen que contiene [ruta], sin leer su contenido (null si no se puede).
  static Volumen? volumen(String ruta) {
    try {
      final j = jsonDecode(conCadenas([ruta], (s) => _n.tomar(_n.volumeOf(s[0])))) as Map<String, dynamic>;
      return Volumen.desdeJson(j);
    } catch (_) {
      return null;
    }
  }

  /// Número de serie del volumen que contiene [ruta] (vacío si no se sabe).
  static String serieDe(String ruta) {
    try {
      final j = jsonDecode(conCadenas([ruta], (s) => _n.tomar(_n.volumeOf(s[0])))) as Map<String, dynamic>;
      return j['serial'] as String? ?? '';
    } catch (_) {
      return '';
    }
  }

  /// Lectores de CD/DVD/Blu-ray y su disco (vacío fuera de Windows).
  static List<Lector> lectores() {
    try {
      return [
        for (final j in jsonDecode(_n.tomar(_n.opticalDrives())) as List) Lector.desdeJson(j as Map<String, dynamic>),
      ];
    } catch (_) {
      return const [];
    }
  }

  /// ¿Disco o carpeta de vídeo? «dvd», «bluray», «hddvd», «vcd», «files» (archivos de vídeo sueltos) o vacío.
  static String tipoDiscoVideo(String ruta) {
    try {
      return conCadenas([ruta], (s) => _n.tomar(_n.videoDiscKind(s[0])));
    } catch (_) {
      return '';
    }
  }

  /// ¿Disco (o carpeta) de juego de consola? Plataforma con el nombre de util/juegos.dart («PlayStation 2»,
  /// «Saturn»…) y su número de serie si lo lleva («SLES-01234»); null si no lo parece.
  static ({String plataforma, String serie})? tipoDiscoJuego(String ruta) {
    try {
      final r = conCadenas([ruta], (s) => _n.tomar(_n.gameDiscKind(s[0])));
      if (r.isEmpty) return null;
      final i = r.indexOf('|');
      return i < 0 ? (plataforma: r, serie: '') : (plataforma: r.substring(0, i), serie: r.substring(i + 1));
    } catch (_) {
      return null;
    }
  }

  /// Android: lector de CD/DVD/Blu-ray por USB ya abierto (descriptor, extremos e interfaz). Devuelve si es un lector
  /// (si no lo es, el núcleo no lo apunta) y su nombre.
  static ({bool lector, List<String> volumenes, String nombre}) conectarLectorUsb(
    String raiz,
    int fd,
    int entrada,
    int salida,
    int interfaz,
  ) {
    try {
      return _infoUsb(conCadenas([raiz], (s) => _n.tomar(_n.usbDriveAttach(s[0], fd, entrada, salida, interfaz))));
    } catch (_) {
      return (lector: false, volumenes: const <String>[], nombre: '');
    }
  }

  static ({bool lector, List<String> volumenes, String nombre}) _infoUsb(String json) {
    final j = jsonDecode(json) as Map<String, dynamic>;
    return (
      lector: j['optical'] == true,
      volumenes: [for (final v in (j['volumes'] as List? ?? const [])) v as String],
      nombre: '${j['vendor'] ?? ''} ${j['product'] ?? ''}'.trim(),
    );
  }

  /// Pendrive de mentira con una imagen de disco dentro (pruebas): raíces de sus volúmenes NTFS o exFAT.
  static List<String> conectarDiscoPrueba(String raiz, String imagen) {
    try {
      return _infoUsb(conCadenas([raiz, imagen], (s) => _n.tomar(_n.usbTestAttachDisk(s[0], s[1])))).volumenes;
    } catch (_) {
      return const [];
    }
  }

  /// Raíces de los volúmenes NTFS o exFAT de los discos y pendrives USB que lee TotalTeca (Android sin NTFS…).
  static List<String> discosUsb() {
    try {
      return [for (final v in jsonDecode(_n.tomar(_n.usbDiskVolumes())) as List) v as String];
    } catch (_) {
      return const [];
    }
  }

  /// Lo que hay directamente dentro de [ruta] en un lector o disco USB que lee TotalTeca; null si no es de uno.
  static List<({String nombre, bool carpeta, int tamano})>? listarVirtual(String ruta) {
    try {
      final j = jsonDecode(conCadenas([ruta], (s) => _n.tomar(_n.listVirtualDir(s[0]))));
      if (j is! List) return null;
      return [
        for (final e in j.cast<Map<String, dynamic>>())
          (nombre: e['name'] as String, carpeta: e['dir'] == true, tamano: (e['size'] as num).toInt()),
      ];
    } catch (_) {
      return null;
    }
  }

  /// Lector de mentira con una imagen de disco dentro (pruebas).
  static bool conectarLectorPrueba(String raiz, String imagen) {
    try {
      final j = jsonDecode(conCadenas([raiz, imagen], (s) => _n.tomar(_n.usbTestAttach(s[0], s[1]))));
      return (j as Map<String, dynamic>)['optical'] == true;
    } catch (_) {
      return false;
    }
  }

  /// El lector USB se ha desconectado.
  static void desconectarLectorUsb(String raiz) {
    try {
      conCadenas([raiz], (s) => _n.usbDriveDetach(s[0]));
    } catch (_) {}
  }

  /// Expulsa un CD/DVD o quita con seguridad un pendrive o disco USB, en segundo plano.
  /// Devuelve null si se pudo, o el motivo.
  static Future<String?> expulsar(String raiz) => Isolate.run(() {
    final n = Nucleo.cargar();
    return conCadenas([raiz], (s) => n.eject(s[0]) == 0 ? null : n.ultimoError());
  });

  /// Dónde está conectada ahora una unidad catalogada: busca entre las unidades
  /// montadas la que tiene su número de serie y su ruta de origen.
  /// En Android, las raíces de las unidades montadas con su número de serie (como en Windows), que da el sistema.
  static Future<List<(String, String)>> Function()? raicesConSerie;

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

  /// Elementos leídos en la lectura de unidad en curso (-1 si no se está leyendo).
  static int leidos() => _n.scanProgress();

  /// Al leer unidades, qué se lee de los archivos de audio y vídeo: 0 = nada, 1 = duración y
  /// calidad, 2 = también las etiquetas. Las carátulas nunca se leen.
  static set nivelMultimedia(int v) => _n.setReadMedia(v);

  /// Leer también las carpetas internas del sistema del primer nivel (System Volume Information,
  /// papeleras de Windows, carpetas ocultas de macOS en pendrives). Por defecto, no.
  static set incluirSistema(bool v) => _n.setIncludeSystem(v ? 1 : 0);

  /// Idioma de los informes, avisos y errores que escribe el núcleo (0 = castellano, 1 = inglés).
  static set idioma(Idioma i) => _n.setLanguage(i == Idioma.en ? 1 : 0);

  /// Cancela la lectura en curso: termina con «Lectura cancelada.» y el catálogo no cambia.
  static void cancelarLectura() => _n.cancelScan();

  /// Como [rutaConectada], pero en segundo plano (un lector vacío o una unidad de red
  /// lenta no bloquean la ventana) y con un límite de tiempo.
  static Future<String?> rutaConectadaAsync(Unidad u, {Duration limite = const Duration(seconds: 15)}) async {
    if (u.serie.isEmpty) return null;
    // En Android las unidades no están en /media ni /mnt: las raíces las da el sistema (canal «totalteca/unidades»).
    // Sin esto, Propiedades decía «No (no se encuentra su número de serie)» con la tarjeta puesta (A55, APK 14).
    if (raicesConSerie case final raices?) {
      try {
        for (final (raiz, serie) in await raices().timeout(limite)) {
          if (serie != u.serie) continue;
          final partes = u.rutaOrigen.split(RegExp(r'[\\/]')).where((x) => x.isNotEmpty);
          final ruta = partes.isEmpty ? raiz : p.joinAll([raiz, ...partes]);
          // Las unidades que lee TotalTeca por USB (NTFS/exFAT sin montar, discos) no están en el sistema de
          // archivos: se miran en el núcleo (P605 con la APK 29: decía «No» con el NTFS1 puesto).
          final existe = raiz.startsWith('/lector-usb/')
              ? (ruta == raiz || listarVirtual(ruta) != null)
              : Directory(ruta).existsSync();
          if (existe) return ruta;
        }
      } catch (_) {}
      return null;
    }
    try {
      return await Isolate.run(() => rutaConectada(u)).timeout(limite);
    } catch (_) {
      return null;
    }
  }

  /// Abre (o crea, si no existe) un catálogo.
  /// Abre un catálogo para trabajar en una copia (como un documento de Word):
  /// el archivo elegido no cambia hasta [guardar]. Si [ruta] no existe, se crea vacío.
  /// [progreso] recibe de 0 a 1 mientras se prepara la copia de trabajo.
  static Future<Catalogo> abrir(String ruta, {void Function(double)? progreso}) async {
    final dir = Directory(p.join(Directory.systemTemp.path, 'TotalTeca'))..createSync(recursive: true);
    final trabajo = rutaTrabajoLibre(dir.path, p.basenameWithoutExtension(ruta));
    final comprimido = esCatalogoComprimido(ruta);
    final nuevo = _vacio(ruta);
    final addr = await _prepararConProgreso(ruta, trabajo, progreso);
    final c = Catalogo._(Pointer.fromAddress(addr), ruta: ruta, rutaTrabajo: trabajo);
    if (comprimido) c._rehacerIndice();
    // Android: el catálogo nuevo se lleva ya a su sitio (Drive, microSD…). Antes solo quedaba en la copia del aparato
    // hasta «Guardar» y en Drive se veía un archivo de 0 kB que luego no se podía abrir (A55 con la APK 30). Si
    // falla, no pasa nada: se vuelve a intentar al guardar.
    if (nuevo) {
      try {
        await despuesDeEscribir?.call(ruta);
      } catch (_) {}
    }
    return c;
  }

  /// Consulta rápida de un catálogo de TotalTeca: se abre en una copia de trabajo temporal (como la sesión
  /// rápida, «rapida-…», que se borra al cerrar) y no se puede guardar: el archivo [ruta] no cambia.
  /// [nombre] es el que se ve en el árbol (por defecto, el del archivo).
  static Future<Catalogo> consulta(String ruta, {String? nombre, void Function(double)? progreso}) async {
    if (!File(ruta).existsSync()) throw ErrorNucleo(tr('No se encuentra «{ruta}».', {'ruta': ruta}));
    final dir = Directory(p.join(Directory.systemTemp.path, 'TotalTeca'))..createSync(recursive: true);
    final trabajo = rutaTrabajoLibre(dir.path, 'rapida');
    final comprimido = esCatalogoComprimido(ruta);
    final addr = await _prepararConProgreso(ruta, trabajo, progreso, crear: false);
    final c =
        Catalogo._(
            Pointer.fromAddress(addr),
            ruta: p.join(dir.path, '${nombre ?? p.basenameWithoutExtension(ruta)}$extCatalogo'),
            rutaTrabajo: trabajo,
          )
          ..esTemporal = true
          ..consultaDe = ruta;
    if (comprimido) c._rehacerIndice();
    return c;
  }

  /// Índice de búsqueda que se está rehaciendo en otro hilo tras abrir un .tteca (se guarda sin él).
  /// Así el catálogo se ve enseguida; solo Buscar espera, si se usa antes de que termine. Con 2,6 M de
  /// archivos, en una tableta de 2013, eran unos 45 s de los 60 que tardaba en abrir (APK 4, 21/12/2026).
  Future<void>? _indice;
  bool _indiceListo = true;

  /// Si el índice de búsqueda aún se está preparando (Buscar tendrá que esperar).
  bool get preparandoBusqueda => !_indiceListo;

  void _rehacerIndice() {
    _indiceListo = false;
    final trabajo = rutaTrabajo;
    _indice =
        Isolate.run(
              () => conCadenas([trabajo], (s) {
                final n = Nucleo.cargar();
                return n.rebuildIndexAt(s[0]) == 0 ? null : n.ultimoError();
              }),
            )
            .then((error) {
              if (error != null) throw ErrorNucleo(error);
            })
            .whenComplete(() => _indiceListo = true);
    // Un error se ve al buscar ([esperarIndice]); aquí no se pierde sin más.
    _indice!.catchError((_) {});
  }

  /// Espera a que el índice de búsqueda esté listo (al instante si ya lo está).
  Future<void> esperarIndice() async {
    if (_indice != null) await _indice;
  }

  /// Prepara la copia de trabajo [trabajo] de [ruta], avisando del avance con [progreso].
  static Future<int> _prepararConProgreso(
    String ruta,
    String trabajo,
    void Function(double)? progreso, {
    bool crear = true,
  }) async {
    final comprimido = esCatalogoComprimido(ruta);
    // Progreso: en los comprimidos lo dice el núcleo; en los normales, lo que ya ocupa la copia.
    final total = File(ruta).existsSync() ? File(ruta).lengthSync() : 0;
    Timer? reloj;
    if (progreso != null) {
      reloj = Timer.periodic(const Duration(milliseconds: 120), (_) {
        double v;
        if (comprimido) {
          final n = _n.openProgress();
          if (n < 0) return;
          v = n / 1000;
        } else {
          final f = File(trabajo);
          if (total <= 0 || !f.existsSync()) return;
          v = f.lengthSync() / total;
        }
        progreso(v.clamp(0, 0.99).toDouble());
      });
    }
    final addr = await _prepararTrabajo(ruta, trabajo, comprimido, crear).whenComplete(() => reloj?.cancel());
    progreso?.call(1);
    return addr;
  }

  static bool _vacio(String ruta) {
    final f = File(ruta);
    return !f.existsSync() || f.lengthSync() == 0;
  }

  /// Copia de trabajo en segundo plano. Va aparte de [abrir] para que la tarea no arrastre
  /// nada que no se pueda enviar a otro hilo (como el reloj del progreso).
  static Future<int> _prepararTrabajo(String ruta, String trabajo, bool comprimido, bool crear) {
    // Un archivo de 0 bytes no tiene ningún catálogo dentro: es uno nuevo que no se llegó a escribir (en Android,
    // el que crea «Catálogo nuevo…» en Drive antes de escribirlo). Se abre vacío, como uno nuevo.
    final vacio = _vacio(ruta);
    if (vacio && !crear) {
      return Future.error(ErrorNucleo(tr('El archivo está vacío (0 bytes): no tiene ningún catálogo dentro.')));
    }
    final nuevo = vacio;
    return Isolate.run(
      () => conCadenas([ruta, trabajo], (s) {
        final n = Nucleo.cargar();
        if (nuevo) {
          // Catálogo nuevo: se crea vacío en la copia de trabajo y se guarda ya en su formato.
          final c = n.open(s[1]);
          if (c == nullptr) throw ErrorNucleo(n.ultimoError());
          if (n.saveAs(c, s[0], 1) != 0) {
            final error = n.ultimoError();
            n.close(c);
            throw ErrorNucleo(error);
          }
          return c.address;
        }
        if (comprimido) {
          // Sin el índice de búsqueda: se rehace después, en otro hilo ([_rehacerIndice]).
          final c = n.openCompressedEx(s[0], s[1], 1);
          if (c == nullptr) throw ErrorNucleo(n.ultimoError());
          // Los recuentos por unidad (para el árbol) se hacen aquí, en este hilo: el núcleo los guarda y la
          // pantalla los reutiliza. Hechos en el hilo de la pantalla, la congelaban en el 98 % (unos 15 s con
          // 2,6 M de archivos en una tableta de 2013).
          final u = n.units(c);
          if (u != nullptr) n.free(u);
          return c.address;
        }
        // Copia coherente del catálogo (incluye lo que hubiera pendiente en su diario).
        final original = n.open(s[0]);
        if (original == nullptr) throw ErrorNucleo(n.ultimoError());
        final r = n.saveAs(original, s[1], 0);
        final error = r == 0 ? null : n.ultimoError();
        n.close(original);
        if (error != null) throw ErrorNucleo(error);
        final c = n.open(s[1]);
        if (c == nullptr) throw ErrorNucleo(n.ultimoError());
        return c.address;
      }),
    );
  }

  /// Prefijo de la copia de trabajo de la sesión rápida (se borra siempre al cerrarla y, si quedó
  /// alguna atrás, al arrancar: la sesión rápida no deja rastro).
  static const prefijoRapida = 'rapida-';

  /// La sesión rápida: un catálogo temporal sin archivo propio (solo la copia de trabajo, en la
  /// carpeta temporal). No se puede [guardar]; al [cerrar] se borra.
  static Future<Catalogo> temporal(String nombre) async {
    // Las que quedaron atrás se borran al arrancar (main.dart): aquí podría haber otras abiertas.
    final dir = Directory(p.join(Directory.systemTemp.path, 'TotalTeca'))..createSync(recursive: true);
    final trabajo = rutaTrabajoLibre(dir.path, 'rapida');
    final addr = await Isolate.run(
      () => conCadenas([trabajo], (s) {
        final n = Nucleo.cargar();
        final c = n.open(s[0]);
        if (c == nullptr) throw ErrorNucleo(n.ultimoError());
        return c.address;
      }),
    );
    return Catalogo._(Pointer.fromAddress(addr), ruta: p.join(dir.path, '$nombre$extCatalogo'), rutaTrabajo: trabajo)
      ..esTemporal = true;
  }

  /// Al arrancar: borra de la carpeta temporal lo que quedó atrás de otras veces (copias de trabajo de
  /// catálogos y de sesiones rápidas, sus diarios y su deshacer; en Windows, al salir del programa no da
  /// tiempo a borrarlas). Lo que esté en uso (otra copia del programa abierta) Windows no deja borrarlo y
  /// se deja; se mira cada copia junto con sus archivos (-wal, -shm, .deshacer): si la principal no se puede
  /// borrar, no se toca ninguno. Las copias de trabajo normales de menos de dos minutos también se dejan
  /// (otra copia del programa podría estar preparándolas). Antes era una hora, y al cerrar y abrir el
  /// programa varias veces seguidas se iban juntando copias del mismo catálogo (n257, punto 4).
  static void borrarRapidasViejas() => limpiarTemporales();

  /// Ver [borrarRapidasViejas]. [carpeta] solo para las pruebas. Devuelve cuántos archivos borró.
  static int limpiarTemporales({String? carpeta, Duration margen = const Duration(minutes: 2)}) {
    var borrados = 0;
    try {
      final dir = Directory(carpeta ?? p.join(Directory.systemTemp.path, 'TotalTeca'));
      if (!dir.existsSync()) return 0;
      final limite = DateTime.now().subtract(margen);
      final archivos = dir.listSync().whereType<File>().toList();
      final sufijos = ['-wal', '-shm', extDeshacer, '$extDeshacer-journal', '-journal'];
      String principal(String ruta) {
        for (final s in sufijos) {
          if (ruta.endsWith(s)) return ruta.substring(0, ruta.length - s.length);
        }
        return ruta;
      }

      final grupos = <String, List<File>>{};
      for (final f in archivos) {
        grupos.putIfAbsent(principal(f.path), () => []).add(f);
      }
      for (final MapEntry(key: base, value: fs) in grupos.entries) {
        final rapida = p.basename(base).startsWith(prefijoRapida);
        try {
          final reciente = fs.any((f) => f.statSync().modified.isAfter(limite));
          if (!rapida && reciente) continue;
        } catch (_) {
          continue;
        }
        // Primero la principal: si está en uso, no se puede borrar y el resto se deja.
        final principalF = fs.where((f) => f.path == base).firstOrNull;
        if (principalF != null) {
          try {
            principalF.deleteSync();
            borrados++;
          } catch (_) {
            continue;
          }
        }
        for (final f in fs.where((f) => f.path != base)) {
          try {
            f.deleteSync();
            borrados++;
          } catch (_) {}
        }
      }
      // La copia del catálogo de ejemplo de la visita guiada se vuelve a poner cada vez que se abre.
      final visita = Directory(p.join(dir.path, 'Visita guiada'));
      if (visita.existsSync()) {
        for (final f in visita.listSync().whereType<File>()) {
          try {
            f.deleteSync();
            borrados++;
          } catch (_) {}
        }
        try {
          visita.deleteSync();
        } catch (_) {}
      }
    } catch (_) {}
    return borrados;
  }

  /// Cierra sin guardar: la copia de trabajo se borra.
  void cerrar() {
    if (_ptr == nullptr) return;
    _n.close(_ptr);
    _ptr = nullptr;
    void borrar() {
      for (final f in [rutaTrabajo, '$rutaTrabajo-wal', '$rutaTrabajo-shm', '$rutaTrabajo$extDeshacer']) {
        try {
          File(f).deleteSync();
        } catch (_) {}
      }
    }

    borrar();
    // Si el índice aún se está rehaciendo, la copia sigue abierta allí (Windows no deja borrarla): otra vez al terminar.
    if (!_indiceListo) _indice?.whenComplete(borrar).catchError((_) {});
  }

  // --- consultas rápidas ---------------------------------------------------

  dynamic _json(Pointer<Utf8> Function() f) {
    _comprobarLibre();
    return jsonDecode(_n.tomar(f()));
  }

  void _comprobarLibre() {
    if (_ptr == nullptr) throw ErrorNucleo(tr('Catálogo cerrado.'));
    if (_ocupado) throw ErrorNucleo(tr('El catálogo está ocupado con otra tarea; espera a que termine.'));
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
    _paso(tr('Crear el grupo «{nombre}»', {'nombre': nombre}));
    final id = conCadenas([nombre], (s) => _n.groupAdd(_ptr, s[0], padre ?? -1));
    if (id < 0) throw ErrorNucleo(_n.ultimoError());
    _cambio();
    return id;
  }

  void ponerEnGrupo(int unidad, int grupo) {
    _comprobarLibre();
    _paso(tr('Poner en un grupo'));
    if (_n.groupAddUnit(_ptr, unidad, grupo) != 0) throw ErrorNucleo(_n.ultimoError());
    _cambio();
  }

  void _comprobar(int r) {
    if (r != 0) throw ErrorNucleo(_n.ultimoError());
    _cambio();
  }

  /// Cambia el nombre en el catálogo (nunca en el disco). [tipo]: grupo, unidad o entrada.
  void renombrar(String tipo, int id, String nombre) {
    _comprobarLibre();
    _paso(tr('Cambiar el nombre a «{nombre}»', {'nombre': nombre}));
    _comprobar(conCadenas([tipo, nombre], (s) => _n.rename(_ptr, s[0], id, s[1])));
  }

  /// Comentario de un archivo o carpeta (vacío = sin comentario).
  void comentar(int entrada, String comentario) {
    _comprobarLibre();
    _paso(tr('Comentario'));
    _comprobar(conCadenas([comentario], (s) => _n.setComment(_ptr, entrada, s[0])));
  }

  /// Propiedades de audio/vídeo de un archivo (ver [Multimedia.aTexto]).
  void ponerMultimedia(int entrada, String media) {
    _comprobarLibre();
    _paso(tr('Datos de audio y vídeo'));
    _comprobar(conCadenas([media], (s) => _n.setMedia(_ptr, entrada, s[0])));
  }

  /// Código de barras de una unidad.
  void ponerCodigoBarras(int unidad, String codigo) {
    _comprobarLibre();
    _paso(tr('Código de barras'));
    _comprobar(conCadenas([codigo], (s) => _n.unitSetBarcode(_ptr, unidad, s[0])));
  }

  /// Informe de una tabla hecha por la ventana (sin catálogo), en [formato] ('xlsx', 'docx'…). [spec]: una línea
  /// por elemento (ver tt_report_table en capi.h y [TablaInforme], que la prepara).
  static Future<void> informeTabla(String spec, String formato, String destino) => Isolate.run(() {
    final n = Nucleo.cargar();
    final r = conCadenas([spec, formato, destino], (s) => n.reportTable(s[0], s[1], s[2]));
    if (r != 0) throw ErrorNucleo(n.ultimoError());
  });

  /// Identificador de MusicBrainz del CD de audio de [raiz] ("E:\"), o "" si no hay.
  static String idDisco(String raiz) {
    try {
      return conCadenas([raiz], (s) => _n.tomar(_n.discId(s[0])));
    } catch (_) {
      return '';
    }
  }

  /// Huellas de un archivo de ROM (en otro hilo): {size, crc32, md5, sha1, inner, zip, partial}. Los archivos de más
  /// de [maxBytes] (> 0) no se leen: solo su tamaño. Lanza [ErrorNucleo] si no se puede leer.
  static Future<Map<String, dynamic>> huellasRom(String ruta, {int maxBytes = 0}) => Isolate.run(() {
    final n = Nucleo.cargar();
    final r = conCadenas([ruta], (s) => n.romHashes(s[0], maxBytes));
    if (r == nullptr) throw ErrorNucleo(n.ultimoError());
    return jsonDecode(n.tomar(r)) as Map<String, dynamic>;
  });

  /// Busca una ROM por sus huellas en los DAT (No-Intro, Redump) de [carpeta], en otro hilo: [{dat, game,
  /// description, rom, status, by}].
  static Future<List<Map<String, dynamic>>> buscarEnDats(
    String carpeta, {
    String crc32 = '',
    String md5 = '',
    String sha1 = '',
    int tamano = -1,
  }) => Isolate.run(() {
    final n = Nucleo.cargar();
    final r = conCadenas([carpeta, crc32, md5, sha1], (s) => n.datFind(s[0], s[1], s[2], s[3], tamano));
    if (r == nullptr) throw ErrorNucleo(n.ultimoError());
    return [for (final x in jsonDecode(n.tomar(r)) as List) (x as Map).cast<String, dynamic>()];
  });

  /// Nombres alternativos de un archivo o carpeta (sustituyen a los que tuviera).
  void ponerNombresAlternativos(int entrada, List<String> nombres) {
    _comprobarLibre();
    _paso(tr('Nombres alternativos'));
    _comprobar(conCadenas([nombres.join('\n')], (s) => _n.setAliases(_ptr, entrada, s[0])));
  }

  // --- etiquetas propias, valoración y notas -------------------------------

  /// Etiquetas propias del catálogo, por nombre.
  List<Etiqueta> etiquetas() => [
    for (final t in _json(() => _n.tags(_ptr)) as List) Etiqueta.desdeJson(t as Map<String, dynamic>),
  ];

  /// Crea una etiqueta y devuelve su id (falla si ya hay una con ese nombre).
  int crearEtiqueta(String nombre, {int color = 0}) {
    _comprobarLibre();
    _paso(tr('Crear la etiqueta «{nombre}»', {'nombre': nombre}));
    final id = conCadenas([nombre], (s) => _n.tagAdd(_ptr, s[0], color));
    if (id < 0) throw ErrorNucleo(_n.ultimoError());
    _cambio();
    return id;
  }

  void cambiarEtiqueta(int id, String nombre, int color) {
    _comprobarLibre();
    _paso(tr('Cambiar la etiqueta «{nombre}»', {'nombre': nombre}));
    _comprobar(conCadenas([nombre], (s) => _n.tagUpdate(_ptr, id, s[0], color)));
  }

  /// Elimina la etiqueta y la quita de todo lo que la llevaba.
  void eliminarEtiqueta(int id) {
    _comprobarLibre();
    _paso(tr('Eliminar una etiqueta'));
    _comprobar(_n.tagDelete(_ptr, id));
  }

  static String _elementos(List<int> unidades, List<int> entradas) =>
      [for (final u in unidades) 'unit $u', for (final e in entradas) 'entry $e'].join('\n');

  /// Pone ([poner] = true) o quita una etiqueta a varias unidades y carpetas o archivos a la vez.
  void marcarEtiqueta(int etiqueta, {List<int> unidades = const [], List<int> entradas = const [], bool poner = true}) {
    _comprobarLibre();
    _paso(poner ? tr('Poner una etiqueta') : tr('Quitar una etiqueta'));
    _comprobar(conCadenas([_elementos(unidades, entradas)], (s) => _n.setTag(_ptr, s[0], etiqueta, poner ? 1 : 0)));
  }

  /// Valoración (0 = sin valorar, 1–5 estrellas) de varias unidades y carpetas o archivos a la vez.
  void valorar(int estrellas, {List<int> unidades = const [], List<int> entradas = const []}) {
    _comprobarLibre();
    _paso(tr('Valoración'));
    _comprobar(conCadenas([_elementos(unidades, entradas)], (s) => _n.setRating(_ptr, s[0], estrellas)));
  }

  /// Notas de una unidad (texto libre; vacío = sin notas).
  void ponerNotas(int unidad, String notas) {
    _comprobarLibre();
    _paso(tr('Notas'));
    _comprobar(conCadenas([notas], (s) => _n.unitSetNotes(_ptr, unidad, s[0])));
  }

  /// Deja la unidad solo en [grupo] (null = «Sin grupo»).
  void moverUnidad(int unidad, int? grupo) {
    _comprobarLibre();
    _paso(tr('Mover una unidad'));
    _comprobar(_n.unitSetGroup(_ptr, unidad, grupo ?? -1));
  }

  /// Orden manual del árbol: los grupos o unidades [ids] en este orden.
  void ordenar({required bool grupos, required List<int> ids}) {
    _comprobarLibre();
    _paso(tr('Cambiar el orden'));
    _comprobar(conCadenas([grupos ? 'group' : 'unit', ids.join('\n')], (s) => _n.setOrder(_ptr, s[0], s[1])));
  }

  /// Mete el grupo dentro de [padre] (null = primer nivel).
  void moverGrupo(int grupo, int? padre) {
    _comprobarLibre();
    _paso(tr('Mover un grupo'));
    _comprobar(_n.groupSetParent(_ptr, grupo, padre ?? -1));
  }

  /// Copia una unidad, o solo una [carpeta] suya, a [destino] (puede ser este mismo
  /// catálogo) dentro de [grupo]. Devuelve el id de la unidad nueva en [destino].
  Future<int> copiarA(Catalogo destino, int unidad, {int? carpeta, int? grupo, String? nombre}) async {
    final otro = !identical(destino, this);
    if (otro) destino._comprobarLibre();
    _comprobarLibre();
    destino._paso(carpeta == null ? tr('Copiar una unidad') : tr('Copiar una carpeta'));
    final dst = destino._ptr.address;
    if (otro) destino._ocupado = true;
    try {
      final id = await _tarea(
        (n, c) => conCadenas([nombre], (s) {
          final r = n.copyUnit(c, Pointer<TTCatalog>.fromAddress(dst), unidad, carpeta ?? -1, grupo ?? -1, s[0]);
          if (r < 0) throw ErrorNucleo(n.ultimoError());
          return r;
        }),
      );
      destino._cambio();
      return id;
    } finally {
      if (otro) destino._ocupado = false;
    }
  }

  /// Junta el contenido de [unidad] (o solo de su [carpeta]) en la unidad [en] de [destino] (puede ser
  /// este mismo catálogo): las carpetas con el mismo nombre se juntan, de un archivo repetido se queda
  /// el más reciente y lo demás se añade. Esta unidad no cambia. Devuelve cuántos archivos se añadieron,
  /// se sustituyeron por uno más reciente y se quedaron como estaban. Con [enCarpeta], dentro de esa
  /// carpeta de la unidad [en] en vez de en su raíz.
  Future<({int anadidos, int sustituidos, int iguales})> juntarEn(
    Catalogo destino,
    int unidad, {
    int? carpeta,
    required int en,
    int? enCarpeta,
  }) async {
    final otro = !identical(destino, this);
    if (otro) destino._comprobarLibre();
    _comprobarLibre();
    destino._paso(tr('Juntar en una unidad'));
    final dst = destino._ptr.address;
    if (otro) destino._ocupado = true;
    try {
      final texto = await _tarea((n, c) {
        final r = n.mergeInto(c, Pointer<TTCatalog>.fromAddress(dst), unidad, carpeta ?? -1, en, enCarpeta ?? -1);
        if (r == nullptr) throw ErrorNucleo(n.ultimoError());
        return n.tomar(r);
      });
      destino._cambio();
      final j = jsonDecode(texto) as Map<String, dynamic>;
      return (
        anadidos: (j['added'] as num).toInt(),
        sustituidos: (j['replaced'] as num).toInt(),
        iguales: (j['kept'] as num).toInt(),
      );
    } finally {
      if (otro) destino._ocupado = false;
    }
  }

  /// Carpetas, archivos y bytes de una carpeta con todas sus subcarpetas
  /// (en segundo plano: en carpetas enormes tarda algo).
  /// [reciente]: fecha (Unix) del archivo más nuevo que contiene (0 si no hay).
  Future<({int carpetas, int archivos, int bytes, int reciente})> totalesCarpeta(int carpeta) async {
    final texto = await _tarea((n, c) => n.tomar(n.folderTotals(c, carpeta)));
    final j = jsonDecode(texto) as Map<String, dynamic>;
    return (
      carpetas: (j['folders'] as num).toInt(),
      archivos: (j['files'] as num).toInt(),
      bytes: (j['bytes'] as num).toInt(),
      reciente: (j['newest'] as num? ?? 0).toInt(),
    );
  }

  /// Fecha (Unix) del archivo más nuevo de una unidad (0 si no tiene archivos).
  Future<int> archivoMasReciente(int unidad) async {
    final texto = await _tarea((n, c) => n.tomar(n.unitNewest(c, unidad)));
    return ((jsonDecode(texto) as Map<String, dynamic>)['newest'] as num? ?? 0).toInt();
  }

  // Borrar puede tardar con millones de archivos (también se quitan de la búsqueda).

  /// Quita la unidad del catálogo (no toca el disco).
  Future<void> eliminarUnidad(int unidad) => _borrar(tr('Eliminar una unidad'), (n, c) => n.deleteUnit(c, unidad));

  /// Quita el grupo; sus unidades pasan a «Sin grupo», o se quitan también si [conUnidades].
  Future<void> eliminarGrupo(int grupo, {required bool conUnidades}) =>
      _borrar(tr('Eliminar un grupo'), (n, c) => n.deleteGroup(c, grupo, conUnidades ? 1 : 0));

  /// Quita del catálogo un archivo, o una carpeta con todo su contenido.
  Future<void> eliminarEntrada(int entrada) =>
      _borrar(tr('Eliminar un archivo o carpeta'), (n, c) => n.deleteEntry(c, entrada));

  Future<void> _borrar(String etiqueta, int Function(Nucleo n, Pointer<TTCatalog> c) f) async {
    _comprobarLibre();
    _paso(etiqueta);
    // El error se lee en el mismo hilo que lo produjo (tt_last_error es por hilo).
    final error = await _tarea((n, c) => f(n, c) == 0 ? null : n.ultimoError());
    if (error != null) throw ErrorNucleo(error);
    _cambio();
  }

  // --- tareas largas (en segundo plano) -------------------------------------

  Future<T> _tarea<T>(T Function(Nucleo n, Pointer<TTCatalog> c) f) async {
    _comprobarLibre();
    _ocupado = true;
    final addr = _ptr.address;
    final idioma = idiomaActual;
    try {
      return await Isolate.run(() {
        idiomaActual = idioma; // los textos de la tarea, en el idioma del programa
        return f(Nucleo.cargar(), Pointer<TTCatalog>.fromAddress(addr));
      });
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
    String archivos = '',
    int que = 0,
    int limite = 1000,
    int? tamanoMin,
    int? tamanoMax,
    List<int> etiquetas = const [],
    int valoracionMin = 0,
  }) async {
    await esperarIndice();
    // El texto se lee en el mismo proceso aparte que busca: con cientos de miles de resultados («Todos»), la
    // ventana no se queda parada mientras tanto (la lista ya hecha pasa sin copiarse).
    return _tarea((n, c) {
      final texto = conFiltroArchivos(
        n,
        c,
        archivos,
        () => conCadenas(
          [consulta, extensiones, etiquetas.join(',')],
          (s) => n.tomar(
            n.searchMarks(
              c,
              s[0],
              unidad ?? -1,
              dentroDe ?? -1,
              s[1],
              que,
              limite,
              tamanoMin ?? -1,
              tamanoMax ?? -1,
              s[2],
              valoracionMin,
            ),
          ),
        ),
      );
      // Cada resultado se convierte al leerlo (no se guardan todos como diccionarios a la vez) y los textos que
      // se repiten se comparten: con 500.000 resultados, mucha menos memoria (n265).
      final copias = <String, String>{};
      String compartir(String t) => t.isEmpty ? '' : copias.putIfAbsent(t, () => t);
      final lista = jsonDecode(
        texto,
        reviver: (k, v) => k is int && v is Map<String, dynamic> ? Entrada.desdeJson(v, compartir) : v,
      );
      return [for (final e in lista as List) e as Entrada];
    });
  }

  /// Ejecuta [f] con el filtro de archivos de Windows [archivos] (*.mp3, -*.tmp…; ver tt_set_name_filter)
  /// puesto en [c] y lo quita después.
  static T conFiltroArchivos<T>(Nucleo n, Pointer<TTCatalog> c, String archivos, T Function() f) {
    if (archivos.trim().isEmpty) return f();
    conCadenas([archivos], (s) => n.setNameFilter(c, s[0]));
    try {
      return f();
    } finally {
      conCadenas([''], (s) => n.setNameFilter(c, s[0]));
    }
  }

  /// Qué duplicados buscar (suma de bits, como tt_duplicates).
  static const dupNombreYTamano = 1, dupSoloTamano = 2, dupCarpetas = 4;

  /// Busca duplicados (no borra nada). [que]: suma de [dupNombreYTamano], [dupSoloTamano] y
  /// [dupCarpetas]. [tamanoMin]: tamaño mínimo de archivos y carpetas; [tamanoMinSoloTamano]: el de
  /// «solo mismo tamaño» (null = 100 MB). [unidades]: vacío = todas. [limite]: 0 = sin límite.
  Future<ResultadoDuplicados> duplicados({
    int que = dupNombreYTamano,
    int? tamanoMin,
    int? tamanoMinSoloTamano,
    List<int> unidades = const [],
    int limite = 0,
    String archivos = '',
  }) async {
    final texto = await _tarea(
      (n, c) => conFiltroArchivos(
        n,
        c,
        archivos,
        () => conCadenas([
          unidades.join(','),
        ], (s) => n.tomar(n.duplicates(c, que, tamanoMin ?? -1, tamanoMinSoloTamano ?? -1, s[0], limite))),
      ),
    );
    return ResultadoDuplicados.desdeJson(jsonDecode(texto) as Map<String, dynamic>);
  }

  /// Informe de duplicados con las mismas opciones que [duplicados] (sin límite de grupos).
  /// [arbol]: cada grupo con sus copias debajo; si no, una fila por copia (en CSV, siempre así).
  Future<void> informeDuplicados(
    String formato,
    String destino, {
    int que = dupNombreYTamano,
    int? tamanoMin,
    int? tamanoMinSoloTamano,
    List<int> unidades = const [],
    bool arbol = true,
    String archivos = '',
  }) => _tarea((n, c) {
    final r = conFiltroArchivos(
      n,
      c,
      archivos,
      () => conCadenas(
        [unidades.join(','), formato, destino],
        (s) => n.reportDuplicates(c, que, tamanoMin ?? -1, tamanoMinSoloTamano ?? -1, s[0], s[1], s[2], arbol ? 1 : 0),
      ),
    );
    if (r != 0) throw ErrorNucleo(n.ultimoError());
  });

  /// Estadísticas detalladas para la pantalla Estadísticas (consultas agregadas en el núcleo).
  /// [archivos]: solo los archivos que cumplen ese filtro de Windows (*.mp3, -*.tmp…).
  Future<EstadisticasDetalle> estadisticasDetalle({String archivos = ''}) async {
    final texto = await _tarea((n, c) => conFiltroArchivos(n, c, archivos, () => n.tomar(n.statsDetail(c))));
    return EstadisticasDetalle.desdeJson(jsonDecode(texto) as Map<String, dynamic>);
  }

  /// Informe de estadísticas en [formato] ('xlsx', 'html'…) con los [apartados] elegidos (bits, ver
  /// `ApartadoEstadisticas`) y las barras y el orden por número de archivos ([porArchivos]) o por tamaño.
  /// [graficos]: una línea por gráfico dibujado por la ventana, `bit<TAB>ancho<TAB>alto<TAB>ruta del PNG`
  /// (Word, Writer, RTF y HTML los llevan bajo el título de cada apartado).
  Future<void> informeEstadisticas(
    String formato,
    String destino, {
    int apartados = 0x7f,
    bool porArchivos = false,
    String graficos = '',
    String archivos = '',
  }) => _tarea((n, c) {
    final r = conFiltroArchivos(
      n,
      c,
      archivos,
      () => conCadenas([
        formato,
        destino,
        graficos,
      ], (s) => n.reportStatsImg(c, s[0], s[1], apartados, porArchivos ? 1 : 0, s[2])),
    );
    if (r != 0) throw ErrorNucleo(n.ultimoError());
  });

  Future<ResultadoImportacion> importarCdBank(String cba) async {
    _comprobarLibre();
    _paso(tr('Importar de CD Bank'));
    final texto = await _tarea((n, c) => conCadenas([cba], (s) => n.tomar(n.importCdbank(c, s[0]))));
    _cambio();
    return ResultadoImportacion.desdeJson(jsonDecode(texto) as Map<String, dynamic>);
  }

  /// Exporta el catálogo a un .cba que CD Bank abre con «Open from archive». No cambia el catálogo.
  /// Se cuenta por unidades (progreso de lectura) y se cancela con [cancelarLectura].
  Future<ResultadoExportacionCdBank> exportarCdBank(String cba) async {
    final texto = await _tarea((n, c) => conCadenas([cba], (s) => n.tomar(n.exportCdbank(c, s[0]))));
    return ResultadoExportacionCdBank.desdeJson(jsonDecode(texto) as Map<String, dynamic>);
  }

  /// Nombres mal leídos que se pueden reparar (UTF-8 leído como Windows-1252: «SÃ©nÃ©gal» → «Sénégal»).
  Future<List<ReparacionNombre>> reparacionesNombres() async {
    final texto = await _tarea((n, c) => n.tomar(n.nameRepairs(c)));
    return [for (final x in jsonDecode(texto) as List) ReparacionNombre.desdeJson(x as Map<String, dynamic>)];
  }

  /// Repara [solo] (todas si es null) como una sola acción para deshacer. Devuelve cuántos nombres cambió.
  Future<int> repararNombres([List<ReparacionNombre>? solo]) async {
    _comprobarLibre();
    if (solo != null && solo.isEmpty) return 0;
    final lista = solo == null ? '' : solo.map((r) => '${r.tipo}:${r.id}').join('\n');
    _paso(tr('Reparar nombres mal leídos'));
    final n = await _tarea((n, c) {
      final r = conCadenas([lista], (s) => n.repairNames(c, s[0]));
      if (r < 0) throw ErrorNucleo(n.ultimoError());
      return r;
    });
    if (n > 0) _cambio();
    return n;
  }

  /// Qué pasaría al leer [ruta]. Con [solo], solo esas carpetas (relativas a [ruta], con '/').
  Future<PlanLectura> planLectura(String ruta, {List<String> solo = const []}) async {
    final texto = await _tarea(
      (n, c) => conCadenas([ruta, solo.join('\n')], (s) => n.tomar(n.scanPlan(c, s[0], s[1]))),
    );
    return PlanLectura.desdeJson(jsonDecode(texto) as Map<String, dynamic>);
  }

  /// Añade la ruta como unidad nueva y devuelve su id. Con [solo], la unidad incluye solo
  /// esas carpetas (con todo su contenido) y las recuerda para «Actualizar».
  Future<int> anadirUnidad(String ruta, {String? nombre, int? grupo, List<String> solo = const []}) async {
    _comprobarLibre();
    _paso(nombre == null || nombre.isEmpty ? tr('Añadir una unidad') : tr('Añadir «{nombre}»', {'nombre': nombre}));
    final id = await _tarea((n, c) {
      final id = conCadenas([ruta, nombre, solo.join('\n')], (s) => n.scanAdd(c, s[0], s[1], grupo ?? -1, s[2]));
      if (id < 0) throw ErrorNucleo(n.ultimoError());
      return id;
    });
    _cambio();
    return id;
  }

  /// Añade un CD de audio sin leer el disco (con los datos buscados en MusicBrainz): pistas «Pista 01»…
  /// con la duración de [duracionesMs] y el tamaño de su audio (176 400 bytes por segundo), sin número de
  /// serie ni ruta de origen. Devuelve el id de la unidad nueva.
  int anadirCdAudio(String nombre, List<int> duracionesMs, {int? grupo}) {
    _comprobarLibre();
    _paso(tr('Añadir «{nombre}»', {'nombre': nombre}));
    final id = conCadenas([nombre, duracionesMs.join('\n')], (s) => _n.addAudioCd(_ptr, s[0], grupo ?? -1, s[1]));
    if (id < 0) throw ErrorNucleo(_n.ultimoError());
    _cambio();
    return id;
  }

  /// Añade una unidad sin leer nada, para algo físico de la estantería: [soporte] 8 = juego, 9 = libro o revista
  /// en papel. Sin archivos; [notas] = los datos de su ficha. Devuelve el id de la unidad.
  int anadirObjeto(String nombre, int soporte, {int? grupo, String notas = ''}) {
    _comprobarLibre();
    _paso(tr('Añadir «{nombre}»', {'nombre': nombre}));
    final id = conCadenas([nombre, notas], (s) => _n.addItem(_ptr, s[0], grupo ?? -1, soporte, s[1]));
    if (id < 0) throw ErrorNucleo(_n.ultimoError());
    _cambio();
    return id;
  }

  /// Vuelve a leer la ruta y sustituye el contenido de la unidad. Con [solo], lee esas carpetas
  /// (vacío = toda la unidad) y la unidad las recuerda; sin él, las que ya tenía.
  Future<void> actualizarUnidad(String ruta, int unidad, {List<String>? solo}) async {
    _comprobarLibre();
    _paso(tr('Actualizar una unidad'));
    await _tarea((n, c) {
      final r = solo == null
          ? conCadenas([ruta], (s) => n.scanUpdate(c, s[0], unidad))
          : conCadenas([ruta, solo.join('\n')], (s) => n.scanUpdateEx(c, s[0], unidad, s[1]));
      if (r != 0) throw ErrorNucleo(n.ultimoError());
    });
    _cambio();
  }

  /// Informe. [tipo]: unidades, lista, espacio. [formato]: html, csv, txt, rtf, xlsx, docx, ods, odt.
  Future<void> informe(
    String tipo,
    String formato,
    String destino, {
    int? unidad,
    int? carpeta,
    bool recursivo = true,
    bool arbol = true,
    String archivos = '',
  }) => _tarea((n, c) {
    final r = conFiltroArchivos(
      n,
      c,
      archivos,
      () => conCadenas([
        tipo,
        formato,
        destino,
      ], (s) => n.report(c, s[0], s[1], s[2], unidad ?? -1, carpeta ?? -1, recursivo ? 1 : 0, arbol ? 1 : 0)),
    );
    if (r != 0) throw ErrorNucleo(n.ultimoError());
  });

  /// Informe «unidades» o «espacio» solo con las unidades [unidades] (vacío = todas).
  Future<void> informeUnidades(String tipo, String formato, String destino, Iterable<int> unidades) => _tarea((n, c) {
    final r = conCadenas([tipo, formato, destino, unidades.join(',')], (s) => n.reportUnits(c, s[0], s[1], s[2], s[3]));
    if (r != 0) throw ErrorNucleo(n.ultimoError());
  });

  /// Informe de lo seleccionado en uno o varios catálogos. [elementos]: líneas
  /// «índice_catálogo tipo id» (ver tt_report_selection). Los catálogos deben estar libres.
  static Future<void> informeSeleccion(
    List<Catalogo> catalogos,
    List<String> elementos,
    String formato,
    String destino, {
    bool arbol = true,
    String archivos = '',
  }) async {
    for (final c in catalogos) {
      c._comprobarLibre();
    }
    for (final c in catalogos) {
      c._ocupado = true;
    }
    final direcciones = [for (final c in catalogos) c._ptr.address];
    final nombres = [for (final c in catalogos) c.nombre].join('\n');
    final lineas = elementos.join('\n');
    try {
      await Isolate.run(() {
        final n = Nucleo.cargar();
        final arr = calloc<Pointer<TTCatalog>>(direcciones.length);
        try {
          for (var i = 0; i < direcciones.length; i++) {
            arr[i] = Pointer<TTCatalog>.fromAddress(direcciones[i]);
          }
          final r = conFiltroArchivos(
            n,
            arr[0],
            archivos,
            () => conCadenas([
              nombres,
              lineas,
              formato,
              destino,
            ], (s) => n.reportSelection(arr, s[0], direcciones.length, s[1], s[2], s[3], arbol ? 1 : 0)),
          );
          if (r != 0) throw ErrorNucleo(n.ultimoError());
        } finally {
          calloc.free(arr);
        }
      });
    } finally {
      for (final c in catalogos) {
        c._ocupado = false;
      }
    }
  }

  // --- ubicaciones, personas y préstamos ----------------------------------------

  /// Ubicaciones, por nombre, con cuántas unidades hay en cada una.
  List<Ubicacion> ubicaciones() => [
    for (final u in _json(() => _n.locations(_ptr)) as List) Ubicacion.desdeJson(u as Map<String, dynamic>),
  ];

  int _id(int r) {
    if (r < 0) throw ErrorNucleo(_n.ultimoError());
    _cambio();
    return r;
  }

  int crearUbicacion(String nombre, {String descripcion = ''}) {
    _comprobarLibre();
    _paso(tr('Crear la ubicación «{nombre}»', {'nombre': nombre}));
    return _id(conCadenas([nombre, descripcion], (s) => _n.locationAdd(_ptr, s[0], s[1])));
  }

  void editarUbicacion(int id, String nombre, {String descripcion = ''}) {
    _comprobarLibre();
    _paso(tr('Cambiar la ubicación «{nombre}»', {'nombre': nombre}));
    _comprobar(conCadenas([nombre, descripcion], (s) => _n.locationUpdate(_ptr, id, s[0], s[1])));
  }

  /// Borra la ubicación; sus unidades se quedan sin ubicación.
  void eliminarUbicacion(int id) {
    _comprobarLibre();
    _paso(tr('Eliminar una ubicación'));
    _comprobar(_n.locationDelete(_ptr, id));
  }

  /// Pone la unidad en esa ubicación (null = sin ubicación).
  void ponerUbicacion(int unidad, int? ubicacion) {
    _comprobarLibre();
    _paso(tr('Cambiar la ubicación de una unidad'));
    _comprobar(_n.unitSetLocation(_ptr, unidad, ubicacion ?? 0));
  }

  List<Persona> personas() => [
    for (final p in _json(() => _n.borrowers(_ptr)) as List) Persona.desdeJson(p as Map<String, dynamic>),
  ];

  int crearPersona(String nombre, {String contacto = '', String notas = ''}) {
    _comprobarLibre();
    _paso(tr('Añadir a «{nombre}»', {'nombre': nombre}));
    return _id(conCadenas([nombre, contacto, notas], (s) => _n.borrowerAdd(_ptr, s[0], s[1], s[2])));
  }

  void editarPersona(int id, String nombre, {String contacto = '', String notas = ''}) {
    _comprobarLibre();
    _paso(tr('Cambiar los datos de «{nombre}»', {'nombre': nombre}));
    _comprobar(conCadenas([nombre, contacto, notas], (s) => _n.borrowerUpdate(_ptr, id, s[0], s[1], s[2])));
  }

  /// Falla si la persona tiene préstamos (activos o en el historial).
  void eliminarPersona(int id) {
    _comprobarLibre();
    _paso(tr('Eliminar una persona'));
    _comprobar(_n.borrowerDelete(_ptr, id));
  }

  /// Presta la unidad. [prestadoEl] «aaaa-mm-dd» (null = hoy). Devuelve el id del préstamo.
  int prestar(int unidad, int persona, {String? prestadoEl, int dias = 30, String notas = ''}) {
    _comprobarLibre();
    _paso(tr('Prestar una unidad'));
    return _id(conCadenas([prestadoEl, notas], (s) => _n.lend(_ptr, unidad, persona, s[0], dias, s[1])));
  }

  /// Tipo de préstamo: [meLoPrestaron] = me lo prestó la persona; si no, lo presté yo.
  void tipoPrestamo(int prestamo, {required bool meLoPrestaron}) {
    _comprobarLibre();
    _paso(tr('Cambiar el tipo de préstamo'));
    _comprobar(_n.loanSetDirection(_ptr, prestamo, meLoPrestaron ? 1 : 0));
  }

  /// Marca el préstamo como devuelto ([el] «aaaa-mm-dd»; null = hoy).
  void devolver(int prestamo, {String? el}) {
    _comprobarLibre();
    _paso(tr('Devolver un préstamo'));
    _comprobar(conCadenas([el], (s) => _n.loanReturn(_ptr, prestamo, s[0])));
  }

  /// Cambia la fecha de devolución prevista («aaaa-mm-dd») y las notas.
  void editarPrestamo(int prestamo, String devolverEl, String notas) {
    _comprobarLibre();
    _paso(tr('Cambiar un préstamo'));
    _comprobar(conCadenas([devolverEl, notas], (s) => _n.loanUpdate(_ptr, prestamo, s[0], s[1])));
  }

  /// Borra un préstamo, también del historial.
  void eliminarPrestamo(int prestamo) {
    _comprobarLibre();
    _paso(tr('Eliminar un préstamo'));
    _comprobar(_n.loanDelete(_ptr, prestamo));
  }

  /// Préstamos activos, vencidos (a [aFecha], «aaaa-mm-dd»; null = hoy), el historial de [unidad] o todos.
  List<Prestamo> prestamos(ConsultaPrestamos que, {int unidad = 0, String? aFecha}) => [
    for (final x in _json(() => conCadenas([aFecha], (s) => _n.loans(_ptr, que.index, unidad, s[0]))) as List)
      Prestamo.desdeJson(x as Map<String, dynamic>),
  ];

  /// El préstamo sin devolver de [unidad], si lo tiene.
  Prestamo? prestamoActivo(int unidad) =>
      prestamos(ConsultaPrestamos.deUnidad, unidad: unidad).where((x) => x.activo).firstOrNull;

  /// Exporta ubicaciones, personas y préstamos a Excel o CSV ([formato] «xlsx» o «csv»).
  Future<void> exportarPrestamos(String formato, String destino) => _tarea((n, c) {
    if (conCadenas([formato, destino], (s) => n.loansExport(c, s[0], s[1])) != 0) throw ErrorNucleo(n.ultimoError());
  });

  /// Importa un .xlsx o .csv de préstamos y ubicaciones. Sin [aplicar], solo dice qué haría.
  Future<ResultadoImportacionPrestamos> importarPrestamos(String archivo, {bool aplicar = false}) async {
    if (aplicar) {
      _comprobarLibre();
      _paso(tr('Importar préstamos y ubicaciones'));
    }
    final texto = await _tarea(
      (n, c) => conCadenas([archivo], (s) => n.tomar(n.loansImport(c, s[0], aplicar ? 1 : 0))),
    );
    final r = ResultadoImportacionPrestamos.desdeJson(jsonDecode(texto) as Map<String, dynamic>);
    if (aplicar && r.hayCambios) _cambio();
    return r;
  }

  /// Compara [unidad] con lo que hay ahora en [ruta] (solo sus carpetas elegidas, si las tiene),
  /// sin cambiar el catálogo. Se cancela con [cancelarLectura].
  Future<Comparacion> comparar(String ruta, int unidad) async {
    final texto = await _tarea((n, c) => conCadenas([ruta], (s) => n.tomar(n.compareUnit(c, s[0], unidad))));
    return Comparacion.desdeJson(jsonDecode(texto) as Map<String, dynamic>);
  }

  /// Escribe el catálogo en [destino] (siempre comprimido) y, como en
  /// Word, a partir de ahí el catálogo abierto es ese archivo.
  Future<void> guardarComo(String destino, {void Function(double)? progreso}) async {
    if (esTemporal) throw ErrorNucleo(_noSeGuarda);
    await _escribir(destino, progreso);
    ruta = destino;
    cambiosSinGuardar = false;
  }

  /// Escribe los cambios en el archivo del catálogo.
  /// Con [progreso], se va diciendo el avance (0 a 1).
  Future<void> guardar({void Function(double)? progreso}) async {
    if (esTemporal) throw ErrorNucleo(_noSeGuarda);
    await _escribir(ruta, progreso);
    cambiosSinGuardar = false;
  }

  Future<void> _escribir(String destino, [void Function(double)? progreso]) async {
    // Copia de seguridad: la versión anterior se aparta (mover es instantáneo) antes de escribir
    // la nueva; si la escritura falla, se devuelve a su sitio.
    final copia = _apartarVersionAnterior(destino);
    // Avance: hasta la mitad, la copia compacta (por lo que ya ocupa frente a la copia de trabajo);
    // luego, la compresión (lo dice el núcleo).
    Timer? reloj;
    if (progreso != null) {
      final total = File(rutaTrabajo).existsSync() ? File(rutaTrabajo).lengthSync() : 0;
      reloj = Timer.periodic(const Duration(milliseconds: 150), (_) {
        final n = _n.saveProgress();
        if (n < 0) return;
        var v = n / 1000;
        if (n < 500) {
          final f = File('$destino.tmp-db');
          if (total > 0 && f.existsSync()) v = 0.5 * (f.lengthSync() / total).clamp(0, 1);
        }
        progreso(v.clamp(0, 0.99).toDouble());
      });
    }
    try {
      await _tarea(_guardarEn(destino));
    } catch (_) {
      if (copia != null) {
        try {
          if (File(destino).existsSync()) File(destino).deleteSync();
          File(copia).copySync(destino);
        } catch (_) {}
      }
      rethrow;
    } finally {
      reloj?.cancel();
    }
    if (copia != null) _limpiarCopias(destino);
    // Android: la copia local se escribe en su original (memoria, microSD o una nube).
    await despuesDeEscribir?.call(destino);
  }

  /// Lo que se hace con el archivo recién guardado (en Android, llevarlo a su original: lo pone main.dart).
  /// Si falla, el guardado cuenta como no hecho (el catálogo sigue con cambios sin guardar).
  static Future<void> Function(String ruta)? despuesDeEscribir;

  /// La tarea de guardar va aparte de [_escribir] para que no arrastre nada que no se pueda
  /// enviar a otro hilo (el reloj y la función del progreso, que llevan a toda la ventana).
  static void Function(Nucleo n, Pointer<TTCatalog> c) _guardarEn(String destino) => (n, c) {
    if (conCadenas([destino], (s) => n.saveAs(c, s[0], 1)) != 0) throw ErrorNucleo(n.ultimoError());
  };

  /// Cuántas versiones anteriores se guardan de cada catálogo.
  static int copiasDeSeguridad = 2;

  /// Carpeta fija de las copias (la del programa en la portable, Documentos\TotalTeca en la instalada);
  /// sin ella, junto al catálogo.
  static String? carpetaCopiasFija;

  static String carpetaCopias(String catalogo) =>
      carpetaCopiasDe?.call() ?? carpetaCopiasFija ?? p.join(p.dirname(catalogo), 'Copias de seguridad de TotalTeca');

  /// Si está puesta, da la carpeta de las copias en cada guardado (Android: depende del permiso, que puede llegar
  /// después de arrancar).
  static String Function()? carpetaCopiasDe;

  String? _apartarVersionAnterior(String destino) {
    final f = File(destino);
    if (copiasDeSeguridad <= 0 || !f.existsSync()) return null;
    try {
      final dir = Directory(carpetaCopias(destino))..createSync(recursive: true);
      final t = DateTime.now();
      String dos(int n) => n.toString().padLeft(2, '0');
      final sello = '${t.year}-${dos(t.month)}-${dos(t.day)} ${dos(t.hour)}.${dos(t.minute)}.${dos(t.second)}';
      final copia = p.join(dir.path, '${p.basenameWithoutExtension(destino)} ($sello)${p.extension(destino)}');
      try {
        f.renameSync(copia); // instantáneo si está en el mismo disco
      } on FileSystemException {
        f.copySync(copia); // en otro disco: se copia y el original sigue en su sitio
      }
      return copia;
    } catch (_) {
      return null; // sin copia (p. ej., carpeta de solo lectura): se guarda igual
    }
  }

  /// Deja solo las [copiasDeSeguridad] más recientes de este catálogo.
  static void _limpiarCopias(String destino) {
    try {
      final base = '${p.basenameWithoutExtension(destino)} (';
      final copias =
          Directory(
              carpetaCopias(destino),
            ).listSync().whereType<File>().where((f) => p.basename(f.path).startsWith(base)).toList()
            ..sort((a, b) => p.basename(b.path).compareTo(p.basename(a.path)));
      for (final f in copias.skip(copiasDeSeguridad)) {
        f.deleteSync();
      }
    } catch (_) {}
  }
}

/// Un nombre mal leído y cómo queda al repararlo (ver [Catalogo.reparacionesNombres]).
class ReparacionNombre {
  const ReparacionNombre({
    required this.tipo,
    required this.id,
    required this.donde,
    required this.que,
    required this.antes,
    required this.despues,
    required this.supuesto,
  });

  factory ReparacionNombre.desdeJson(Map<String, dynamic> j) => ReparacionNombre(
    tipo: j['kind'] as String? ?? '',
    id: (j['id'] as num?)?.toInt() ?? 0,
    donde: j['where'] as String? ?? '',
    que: j['what'] as String? ?? '',
    antes: j['from'] as String? ?? '',
    despues: j['to'] as String? ?? '',
    supuesto: j['guessed'] as bool? ?? false,
  );

  /// "grupo", "unidad", "etiqueta", "entrada" o "alias".
  final String tipo;
  final int id;

  /// Dónde está («UNIDAD:\carpeta»; '' para grupos y unidades) y qué es («Archivo», «Grupo»…).
  final String donde, que;
  final String antes, despues;

  /// Alguna letra se perdió al importar y se ha puesto la más probable.
  final bool supuesto;
}
