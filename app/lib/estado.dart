// TotalTeca 2026 – estado de la ventana principal.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'idioma/idioma.dart';
import 'nucleo/catalogo.dart';
import 'nucleo/estadisticas.dart';
import 'util/codigo_producto.dart' show claveDiscogsActual, discogsTokenCompilado;
import 'util/cache_juegos.dart' show carpetaCacheJuegos;
import 'util/juegos.dart' show ClavesJuegos, clavesJuegosActuales;
import 'util/antiguedad.dart';
import 'util/busquedas_guardadas.dart';
import 'util/columnas.dart';
import 'util/conectadas.dart';
import 'util/dats.dart' show nombreLeemeDats, textoLeemeDats;
import 'util/documentos.dart';
import 'util/elegir_archivo.dart' show origenDe;
import 'util/lectores_usb.dart';
import 'util/orden_arbol.dart';
import 'util/unidades_android.dart' show volumenesAndroid;
import 'nucleo/modelos.dart';

enum Modulo { catalogo, buscar, duplicados, estadisticas, prestamos, informes }

/// Un elemento del árbol de la izquierda.
sealed class Nodo {
  const Nodo();
  String get clave;
}

/// Compilación completa «TotalTeca 2026 Multimedia Suite» (con --dart-define=SUITE_MULTIMEDIA=true);
/// sin ella, «TotalTeca 2026», solo de catalogación.
const suiteMultimedia = bool.fromEnvironment('SUITE_MULTIMEDIA');
const nombrePrograma = suiteMultimedia ? 'TotalTeca 2026 Multimedia Suite' : 'TotalTeca 2026';

class NodoRaiz extends Nodo {
  const NodoRaiz();
  @override
  String get clave => 'r';
}

class NodoGrupo extends Nodo {
  const NodoGrupo(this.id);
  final int id;
  @override
  String get clave => 'g$id';
}

/// Unidades que no están en ningún grupo.
class NodoSinGrupo extends Nodo {
  const NodoSinGrupo();
  @override
  String get clave => 's';
}

class NodoUnidad extends Nodo {
  const NodoUnidad(this.id);
  final int id;
  @override
  String get clave => 'u$id';
}

class NodoCarpeta extends Nodo {
  const NodoCarpeta(this.carpeta);
  final Entrada carpeta;
  @override
  String get clave => 'c${carpeta.id}';
}

/// Ajustes que se recuerdan entre sesiones (tema y últimos catálogos).
///
/// Modo portable: si junto al programa hay un archivo «portable.txt», los
/// ajustes se guardan en la carpeta «ajustes» del propio programa (no en
/// %APPDATA%) y los catálogos recientes que están en la misma unidad se guardan
/// con ruta relativa, para que sigan valiendo aunque el pendrive cambie de letra.
class Ajustes {
  Ajustes._(this._archivo, {this.carpetaPortable});
  final File? _archivo;

  /// Carpeta de la caché de las bases de juegos (junto a los ajustes). null si los ajustes no se guardan.
  String? get carpetaCache => _archivo == null ? null : p.join(_archivo.parent.path, 'cache juegos');

  /// Carpeta del programa en modo portable (null = instalado).
  final String? carpetaPortable;
  bool get portable => carpetaPortable != null;

  /// Copias de seguridad de los catálogos: en la carpeta del programa (portable) o en
  /// Documentos\TotalTeca (instalada). Null sin ajustes guardados (pruebas): junto al catálogo.
  String? get carpetaCopias {
    if (_archivo == null) return null;
    if (Platform.isAndroid) return carpetaCopiasAndroid();
    if (carpetaPortable != null) return p.join(carpetaPortable!, 'Copias de seguridad');
    // Documentos de verdad (en Windows se pregunta al sistema: puede estar en otra unidad).
    final docs = carpetaDocumentosUsuario();
    if (docs == null) return null;
    return p.join(docs, 'TotalTeca', 'Copias de seguridad');
  }

  /// Carpeta de los DAT de juegos si no se ha elegido otra: «DAT» junto al programa (portable), Documentos\TotalTeca\DAT
  /// (instalada) o Documentos/TotalTeca/DAT de la memoria (Android). Null sin ajustes guardados (pruebas).
  String? get carpetaDatsPorDefecto {
    if (_archivo == null) return null;
    if (Platform.isAndroid) return carpetaDatsAndroid();
    if (carpetaPortable != null) return p.join(carpetaPortable!, 'DAT');
    final docs = carpetaDocumentosUsuario();
    if (docs == null) return null;
    return p.join(docs, 'TotalTeca', 'DAT');
  }

  /// La carpeta de los DAT que se usa: la elegida o, si no, la de siempre.
  String? get carpetaDatsUsada => carpetaDats ?? carpetaDatsPorDefecto;

  /// Crea la carpeta de los DAT de siempre (con un Léeme que dice para qué es) si aún no existe. Devuelve la usada.
  String? prepararCarpetaDats() {
    final c = carpetaDatsUsada;
    if (c == null) return null;
    try {
      final dir = Directory(c);
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
        if (carpetaDats == null) File(p.join(c, nombreLeemeDats)).writeAsStringSync(textoLeemeDats);
      }
    } catch (_) {}
    return c;
  }

  ThemeMode tema = ThemeMode.system;

  /// Idioma del programa. Los ajustes de antes de la 1.1 (sin «idioma») siguen en castellano.
  Idioma idioma = Idioma.es;

  /// Primer arranque: aún no se ha elegido el idioma (sale la ventana para elegirlo, con el de Windows marcado).
  bool idiomaPorElegir = false;
  double escalaTexto = 1.0;
  List<String> recientes = [];

  /// Colecciones (.ttcol) abiertas o guardadas hace poco, la última primero.
  List<String> coleccionesRecientes = [];

  /// Avisar al conectar una unidad o meter un disco.
  bool avisarUnidades = true;

  /// Al añadir o actualizar unidades, qué se lee de los archivos de audio y vídeo: 0 = nada,
  /// 1 = solo duración y calidad, 2 = duración, calidad y etiquetas (título, artista…).
  int nivelMultimedia = 2;

  /// Al leer unidades, incluir System Volume Information, papeleras y demás carpetas del sistema.
  bool incluirSistema = false;

  /// Casilla «Abrir el informe al terminar» (la misma en Informes, Estadísticas y Duplicados).
  /// Abrir el informe al terminar (en Android no de entrada: el sistema pregunta con qué app cada vez).
  bool abrirInforme = !Platform.isAndroid;
  static final _claveAbrirInforme = Platform.isAndroid ? 'abrir_informe_android' : 'abrir_informe';

  /// Al arrancar, recordar cómo conservar los catálogos originales (hasta marcar «No volver a mostrar»).
  bool avisoOriginales = true;

  /// Ya se ha visto (o saltado) la visita guiada. Solo es false la primera vez que se abre el programa
  /// (sin ajustes guardados); una portable que hereda los ajustes de otra no la vuelve a enseñar.
  bool tutorialVisto = true;

  /// Casillas al pasar el ratón por la lista, como «Casillas de elementos» del Explorador de Windows:
  /// la casilla sale en la fila bajo el ratón y en las marcadas (sin pulsar «Seleccionar»).
  bool casillasRaton = false;

  /// Buscar en todos los catálogos abiertos (true) o solo en el elegido en el árbol (pedido por el usuario el 28/12/2026).
  bool buscarEnTodos = false;

  /// Android: barras del sistema. 0 = pantalla completa (escondidas; salen deslizando desde el borde),
  /// 1 = solo la barra de navegación a la vista (▢ ○ ‹; el programa sube para dejarle sitio), 2 = las dos.
  /// Decidido por el usuario: pantalla completa por defecto (20/12/2026) y las tres opciones (21/12/2026).
  int barrasSistema = 0;

  /// Android 9 o anterior: al conectar una unidad, TotalTeca vuelve al frente (las tabletas Samsung abren su
  /// explorador de archivos encima). Pedido por el usuario el 23/12/2026; activado por defecto.
  bool volverAlConectar = true;

  /// «Guardar carátula…»: tamaño ('500', '1200' o '' = original) y formato ('jpg' o 'png') de la última vez.
  String caratulaTamano = '1200', caratulaFormato = 'jpg';

  /// Apartados que se ven en Estadísticas y salen en su informe (bits, ver [apartadosEstadisticas]).
  int apartadosEstadisticas = 0x7f;

  /// Al añadir o actualizar un CD de audio, buscar sus datos en MusicBrainz (Internet).
  bool musicBrainz = true;

  /// Panel «Unidades conectadas» desplegado.
  bool panelUnidades = true;

  /// Panel «Unidades conectadas» ordenado por espacio libre (de más a menos) en vez de por
  /// letra o ruta.
  bool unidadesPorEspacioLibre = false;

  /// Candado: solo con él abierto se puede arrastrar en el árbol y en «Unidades conectadas».
  bool arrastrar = false;

  /// «Unidades conectadas» en el orden puesto arrastrando ([ordenConectadas]).
  bool conectadasManual = false;
  List<String> ordenConectadas = [];

  /// Orden de grupos y unidades en el árbol.
  OrdenArbol ordenArbol = OrdenArbol.nombre;

  /// El orden del árbol al revés (segundo clic en el título de la columna, como en el Explorador).
  bool ordenArbolInverso = false;

  /// Clave de TMDb puesta por el usuario ('' = la que lleva el programa).
  String tmdbToken = '';

  /// Clave personal de Discogs (buscar DVD y discos por código de barras); vacía = la del programa, si lleva.
  String discogsToken = '';

  /// Claves de las bases de juegos puestas por el usuario ('' = las que lleva el programa, si lleva):
  /// ScreenScraper (desarrollador y cuenta), IGDB (Twitch), TheGamesDB y RAWG.
  String ssDevId = '', ssDevClave = '', ssUsuario = '', ssClave = '';
  String igdbId = '', igdbSecreto = '', tgdbClave = '', rawgClave = '';

  /// Carpeta con los DAT de No-Intro y Redump (para reconocer las ROM por sus huellas sin Internet).
  String? carpetaDats;

  /// Clave de Google Books puesta por el usuario ('' = la que lleva el programa o, sin ella, sin clave).
  String googleBooksClave = '';

  /// Al arrancar, abrir los catálogos que estaban abiertos al cerrar (como CD Bank).
  bool abrirUltimos = true;

  /// Al abrir, crear o importar otro catálogo con alguno ya abierto: 'preguntar', 'anadir' o 'solo'
  /// (cerrar los abiertos y quedarse solo con el nuevo).
  String alAbrirOtro = 'preguntar';

  /// Iconos de colores (true) o los clásicos de una sola tinta.
  bool iconosColores = true;
  List<String> abiertos = [];

  /// Copias de la versión anterior que se guardan al guardar (0 a 3).
  int copiasSeguridad = 2;

  /// Cuántos resultados enseña Buscar como mucho (se recuerda; n265: «Todos», como CD Bank).
  int limiteBuscar = 1000;

  /// Últimas búsquedas (la más reciente primero), como mucho [maxBusquedas].
  List<String> busquedas = [];
  static const maxBusquedas = 50;

  void anotarBusqueda(String t) {
    t = t.trim();
    if (t.isEmpty) return;
    busquedas
      ..removeWhere((b) => b.toLowerCase() == t.toLowerCase())
      ..insert(0, t);
    if (busquedas.length > maxBusquedas) busquedas = busquedas.sublist(0, maxBusquedas);
    guardar();
  }

  /// Búsquedas guardadas con nombre y todos sus filtros (pantalla Buscar), para todos los catálogos.
  List<BusquedaGuardada> busquedasGuardadas = [];

  /// La última búsqueda hecha, con sus filtros: se repite al volver a Buscar tras reabrir TotalTeca (pedido por el
  /// usuario en la portable n283). «Limpiar» la quita.
  BusquedaGuardada? ultimaBusqueda;

  /// Avisar al conectar una unidad que lleva estos meses o más sin actualizar (0 = nunca).
  int mesesSinActualizar = 6;

  /// Avisar también de las unidades de las que no consta cuándo se leyeron (importadas de CD Bank).
  bool avisarSinFecha = false;

  /// Última carpeta donde se guardó un informe.
  String? carpetaInformes;

  /// Columnas de la lista de archivos (en su orden), su ancho y por cuál se ordena.
  List<String> columnasArchivos = [...columnasPorDefecto];

  /// Columnas de la lista dentro de un CD de audio o mixto (aparte de las demás).
  List<String> columnasCd = [...columnasPorDefectoCd];

  /// Columnas de la lista de un grupo (subgrupos y unidades), en su orden.
  List<String> columnasUnidades = [...columnasUnidadesPorDefecto];

  /// Columnas del árbol del catálogo, aparte de «Nombre» (que siempre está).
  List<String> columnasArbol = [...columnasArbolPorDefecto];

  /// Columnas de la lista para marcar qué entra en un informe (aparte de «Nombre», que siempre está).
  List<String> columnasMarcas = [...columnasMarcasPorDefecto];
  Map<String, double> anchosColumnas = {};

  /// Columnas quitadas con el botón derecho en los títulos de cada lista (Buscar, Duplicados, Préstamos…),
  /// por el prefijo de la lista.
  Map<String, List<String>> columnasOcultas = {};

  /// Orden de las columnas de cada lista cambiado arrastrando sus títulos (por el prefijo de la lista).
  Map<String, List<String>> ordenColumnas = {};

  /// Tamaño de los apartados que se ajustan arrastrando su separador (en píxeles lógicos).
  Map<String, double> paneles = {};
  String ordenArchivos = 'nombre';
  bool ordenAscendente = true;

  /// [carpetaPrograma] solo se indica en las pruebas; por defecto, la del .exe.
  static Ajustes cargar({String? carpetaPrograma}) {
    final prog = carpetaPrograma ?? File(Platform.resolvedExecutable).parent.path;
    final portable = File(p.join(prog, 'portable.txt')).existsSync();
    final dir = portable ? p.join(prog, 'ajustes') : _carpetaAjustes();
    if (portable) _traerAjustesDeOtraVersion(prog);
    final a = Ajustes._(
      dir == null ? null : File(p.join(dir, 'ajustes.json')),
      carpetaPortable: portable ? prog : null,
    );
    // Primer arranque (aún no hay ajustes): se enseña la visita guiada.
    if (a._archivo != null && !a._archivo.existsSync()) {
      a.tutorialVisto = false;
      a.idiomaPorElegir = true;
      a.idioma = idiomaDelInstalador(prog) ?? idiomaDelSistema();
    }
    try {
      final j = jsonDecode(a._archivo!.readAsStringSync()) as Map<String, dynamic>;
      a.tema = ThemeMode.values.byName(j['tema'] as String? ?? 'system');
      a.idioma = Idioma.values.asNameMap()[j['idioma']] ?? Idioma.es;
      a.escalaTexto = (j['escala_texto'] as num?)?.toDouble() ?? 1.0;
      a.avisarUnidades = j['avisar_unidades'] as bool? ?? true;
      a.nivelMultimedia =
          ((j['nivel_multimedia'] as num?)?.toInt() ?? ((j['leer_multimedia'] as bool? ?? true) ? 2 : 0)).clamp(0, 2);
      a.musicBrainz = j['musicbrainz'] as bool? ?? true;
      a.incluirSistema = j['incluir_sistema'] as bool? ?? false;
      // En Android se guarda con otro nombre: las APK de antes de la 26 guardaban «true» sin que nadie lo eligiera
      // (A55 con la APK 26: salía marcada al exportar un juego).
      a.abrirInforme = j[_claveAbrirInforme] as bool? ?? !Platform.isAndroid;
      a.avisoOriginales = j['aviso_originales'] as bool? ?? true;
      a.tutorialVisto = j['tutorial_visto'] as bool? ?? true;
      a.casillasRaton = j['casillas_raton'] as bool? ?? false;
      a.buscarEnTodos = j['buscar_en_todos'] as bool? ?? false;
      a.barrasSistema =
          (j['barras_sistema'] as num?)?.toInt().clamp(0, 2) ??
          ((j['pantalla_completa'] as bool? ?? true) ? 0 : 2); // ajuste de antes de las tres opciones
      a.volverAlConectar = j['volver_al_conectar'] as bool? ?? true;
      a.caratulaTamano = j['caratula_tamano'] as String? ?? '1200';
      a.caratulaFormato = j['caratula_formato'] as String? ?? 'jpg';
      final ap = (j['apartados_estadisticas'] as num?)?.toInt() ?? 0x7f;
      a.apartadosEstadisticas = ap & 0x7f == 0 ? 0x7f : ap & 0x7f;
      a.panelUnidades = j['panel_unidades'] as bool? ?? true;
      a.unidadesPorEspacioLibre = j['unidades_por_espacio_libre'] as bool? ?? false;
      a.conectadasManual = j['conectadas_manual'] as bool? ?? false;
      a.arrastrar = j['arrastrar'] as bool? ?? false;
      a.ordenConectadas = [
        for (final x in j['orden_conectadas'] as List? ?? [])
          if (x is String) x,
      ];
      a.ordenArbol = OrdenArbol.values.asNameMap()[j['orden_arbol']] ?? OrdenArbol.nombre;
      a.ordenArbolInverso = j['orden_arbol_inverso'] == true;
      a.tmdbToken = j['tmdb_token'] is String ? j['tmdb_token'] as String : '';
      a.discogsToken = j['discogs_token'] is String ? j['discogs_token'] as String : '';
      final cj = j['claves_juegos'] is Map ? j['claves_juegos'] as Map : const {};
      String cv(String k) => cj[k] is String ? cj[k] as String : '';
      a.ssDevId = cv('ss_devid');
      a.ssDevClave = cv('ss_devpassword');
      a.ssUsuario = cv('ss_usuario');
      a.ssClave = cv('ss_clave');
      a.igdbId = cv('igdb_id');
      a.igdbSecreto = cv('igdb_secreto');
      a.tgdbClave = cv('thegamesdb');
      a.rawgClave = cv('rawg');
      a.carpetaDats = j['carpeta_dats'] is String ? a._desdeGuardada(j['carpeta_dats'] as String) : null;
      a.googleBooksClave = j['google_books_clave'] is String ? j['google_books_clave'] as String : '';
      a.abrirUltimos = j['abrir_ultimos'] as bool? ?? true;
      a.alAbrirOtro = j['al_abrir_otro'] as String? ?? 'preguntar';
      a.iconosColores = j['iconos_colores'] as bool? ?? true;
      a.copiasSeguridad = ((j['copias_seguridad'] as num?)?.toInt() ?? 2).clamp(0, 3);
      a.limiteBuscar = (j['limite_buscar'] as num?)?.toInt() ?? 1000;
      a.busquedas = [for (final b in j['busquedas'] as List? ?? []) b as String];
      a.busquedasGuardadas = [for (final b in j['busquedas_guardadas'] as List? ?? []) ?BusquedaGuardada.fromJson(b)];
      a.ultimaBusqueda = BusquedaGuardada.fromJson(j['ultima_busqueda']);
      final meses = (j['meses_sin_actualizar'] as num?)?.toInt() ?? 6;
      a.mesesSinActualizar = meses < 0 ? 0 : meses;
      a.avisarSinFecha = j['avisar_sin_fecha'] as bool? ?? false;
      final cols = [
        for (final c in j['columnas_archivos'] as List? ?? [])
          if (columnaArchivos(c as String) != null) c,
      ];
      if (cols.contains('nombre')) a.columnasArchivos = cols;
      final colsMarcas = j['columnas_marcas'] as List?;
      if (colsMarcas != null) {
        a.columnasMarcas = [
          for (final c in colsMarcas)
            if (columnasMarcasDisponibles.contains(c)) c as String,
        ];
      }
      final colsCd = [
        for (final c in j['columnas_cd'] as List? ?? [])
          if (columnaArchivos(c as String) != null) c,
      ];
      if (colsCd.contains('nombre')) a.columnasCd = colsCd;
      final colsU = [
        for (final c in j['columnas_unidades'] as List? ?? [])
          if (columnaUnidades(c as String) != null) c,
      ];
      if (colsU.contains('nombre')) a.columnasUnidades = colsU;
      if (j['columnas_arbol'] is List) {
        a.columnasArbol = [
          for (final c in j['columnas_arbol'] as List)
            if (c is String && columnaArbol(c) != null) c,
        ];
      }
      a.anchosColumnas = {
        for (final MapEntry(:key, :value) in (j['anchos_columnas'] as Map? ?? {}).entries)
          key as String: (value as num).toDouble(),
      };
      a.columnasOcultas = {
        for (final MapEntry(:key, :value) in (j['columnas_ocultas'] as Map? ?? {}).entries)
          if (value is List) key as String: [for (final x in value) '$x'],
      };
      a.ordenColumnas = {
        for (final MapEntry(:key, :value) in (j['orden_columnas'] as Map? ?? {}).entries)
          if (value is List) key as String: [for (final x in value) '$x'],
      };
      a.paneles = {
        for (final MapEntry(:key, :value) in (j['paneles'] as Map? ?? {}).entries)
          if (value is num && value.isFinite) key as String: value.toDouble(),
      };
      final orden = j['orden_archivos'] as String?;
      if (orden != null && columnaArchivos(orden) != null) a.ordenArchivos = orden;
      a.ordenAscendente = j['orden_ascendente'] as bool? ?? true;
      final ci = j['carpeta_informes'] as String?;
      a.carpetaInformes = ci == null ? null : a._desdeGuardada(ci);
      a.abiertos = [for (final r in j['abiertos'] as List? ?? []) a._desdeGuardada(r as String)];
      a.recientes = [for (final r in j['recientes'] as List? ?? []) a._desdeGuardada(r as String)];
      a.coleccionesRecientes = [
        for (final r in j['colecciones_recientes'] as List? ?? []) a._desdeGuardada(r as String),
      ];
    } catch (_) {}
    return a;
  }

  /// Versión portable nueva (cada una en su carpeta «TotalTeca-versión-fecha…»): si aún no tiene
  /// ajustes, copia los de la versión portable más reciente que esté en la misma carpeta, para
  /// conservar los recientes y el último catálogo abierto.
  static void _traerAjustesDeOtraVersion(String prog) {
    final propio = File(p.join(prog, 'ajustes', 'ajustes.json'));
    if (propio.existsSync()) return;
    try {
      File? mejor;
      for (final d in Directory(p.dirname(prog)).listSync(followLinks: false)) {
        if (d is! Directory || p.equals(d.path, prog)) continue;
        if (!p.basename(d.path).toLowerCase().startsWith('totalteca')) continue;
        final f = File(p.join(d.path, 'ajustes', 'ajustes.json'));
        if (f.existsSync() && (mejor == null || f.lastModifiedSync().isAfter(mejor.lastModifiedSync()))) mejor = f;
      }
      if (mejor == null) return;
      final antes = mejor.parent.parent.path;
      final j = jsonDecode(mejor.readAsStringSync()) as Map<String, dynamic>;
      // Las rutas guardadas son relativas a la carpeta del programa: se pasan a la nueva.
      String mover(String r) {
        final abs = p.isAbsolute(r) ? r : p.normalize(p.join(antes, r));
        final misma = p.rootPrefix(abs).toLowerCase() == p.rootPrefix(prog).toLowerCase();
        return misma ? p.relative(abs, from: prog) : abs;
      }

      for (final k in ['recientes', 'abiertos', 'colecciones_recientes']) {
        if (j[k] is List) j[k] = [for (final r in j[k] as List) mover(r as String)];
      }
      if (j['carpeta_informes'] is String) j['carpeta_informes'] = mover(j['carpeta_informes'] as String);
      // Los DAT: los de la carpeta «DAT» de la otra versión se copian a la nueva (si se borra la vieja, siguen);
      // una carpeta elegida en otro sitio se sigue usando.
      final datsAntes = p.join(antes, 'DAT');
      if (j['carpeta_dats'] is String) {
        final c = p.normalize(
          p.isAbsolute(j['carpeta_dats'] as String)
              ? j['carpeta_dats'] as String
              : p.join(antes, j['carpeta_dats'] as String),
        );
        if (p.equals(c, datsAntes)) {
          j.remove('carpeta_dats');
        } else {
          j['carpeta_dats'] = mover(c);
        }
      }
      _copiarCarpeta(Directory(datsAntes), Directory(p.join(prog, 'DAT')));
      propio.parent.createSync(recursive: true);
      propio.writeAsStringSync(JsonEncoder.withIndent('  ').convert(j));
    } catch (_) {}
  }

  /// Copia lo que falte de [de] en [a] (subcarpetas incluidas), sin cambiar lo que ya haya.
  static void _copiarCarpeta(Directory de, Directory a) {
    if (!de.existsSync()) return;
    for (final e in de.listSync(recursive: true, followLinks: false)) {
      final destino = p.join(a.path, p.relative(e.path, from: de.path));
      try {
        if (e is Directory) {
          Directory(destino).createSync(recursive: true);
        } else if (e is File && !File(destino).existsSync()) {
          Directory(p.dirname(destino)).createSync(recursive: true);
          e.copySync(destino);
        }
      } catch (_) {}
    }
  }

  /// Sin ajustes guardados (pruebas).
  static Ajustes enMemoria() => Ajustes._(null)..avisoOriginales = false;

  String _aGuardar(String ruta) {
    final base = carpetaPortable;
    if (base == null) return ruta;
    final mismaUnidad = p.rootPrefix(p.absolute(ruta)).toLowerCase() == p.rootPrefix(p.absolute(base)).toLowerCase();
    return mismaUnidad ? p.relative(ruta, from: base) : ruta;
  }

  String _desdeGuardada(String ruta) {
    final base = carpetaPortable;
    if (base == null || p.isAbsolute(ruta)) return ruta;
    return p.normalize(p.join(base, ruta));
  }

  void guardar() {
    final f = _archivo;
    if (f == null) return;
    try {
      f.parent.createSync(recursive: true);
      f.writeAsStringSync(
        JsonEncoder.withIndent('  ').convert({
          'tema': tema.name,
          'idioma': idioma.name,
          'escala_texto': escalaTexto,
          'avisar_unidades': avisarUnidades,
          'nivel_multimedia': nivelMultimedia,
          'musicbrainz': musicBrainz,
          'incluir_sistema': incluirSistema,
          _claveAbrirInforme: abrirInforme,
          'aviso_originales': avisoOriginales,
          'tutorial_visto': tutorialVisto,
          'casillas_raton': casillasRaton,
          'buscar_en_todos': buscarEnTodos,
          'barras_sistema': barrasSistema,
          'volver_al_conectar': volverAlConectar,
          'caratula_tamano': caratulaTamano,
          'caratula_formato': caratulaFormato,
          'apartados_estadisticas': apartadosEstadisticas,
          'panel_unidades': panelUnidades,
          'unidades_por_espacio_libre': unidadesPorEspacioLibre,
          'conectadas_manual': conectadasManual,
          'arrastrar': arrastrar,
          'orden_conectadas': ordenConectadas,
          'orden_arbol': ordenArbol.name,
          'orden_arbol_inverso': ordenArbolInverso,
          'tmdb_token': tmdbToken,
          'discogs_token': discogsToken,
          'claves_juegos': {
            'ss_devid': ssDevId,
            'ss_devpassword': ssDevClave,
            'ss_usuario': ssUsuario,
            'ss_clave': ssClave,
            'igdb_id': igdbId,
            'igdb_secreto': igdbSecreto,
            'thegamesdb': tgdbClave,
            'rawg': rawgClave,
          },
          if (carpetaDats != null) 'carpeta_dats': _aGuardar(carpetaDats!),
          'google_books_clave': googleBooksClave,
          'abrir_ultimos': abrirUltimos,
          'al_abrir_otro': alAbrirOtro,
          'iconos_colores': iconosColores,
          'copias_seguridad': copiasSeguridad,
          'limite_buscar': limiteBuscar,
          'busquedas': busquedas,
          'busquedas_guardadas': [for (final b in busquedasGuardadas) b.toJson()],
          if (ultimaBusqueda case final b?) 'ultima_busqueda': b.toJson(),
          'meses_sin_actualizar': mesesSinActualizar,
          'avisar_sin_fecha': avisarSinFecha,
          'columnas_archivos': columnasArchivos,
          'columnas_cd': columnasCd,
          'columnas_unidades': columnasUnidades,
          'columnas_arbol': columnasArbol,
          'columnas_marcas': columnasMarcas,
          'anchos_columnas': anchosColumnas,
          'columnas_ocultas': columnasOcultas,
          'orden_columnas': ordenColumnas,
          'paneles': paneles,
          'orden_archivos': ordenArchivos,
          'orden_ascendente': ordenAscendente,
          if (carpetaInformes != null) 'carpeta_informes': _aGuardar(carpetaInformes!),
          'abiertos': [for (final r in abiertos) _aGuardar(r)],
          'recientes': [for (final r in recientes) _aGuardar(r)],
          'colecciones_recientes': [for (final r in coleccionesRecientes) _aGuardar(r)],
        }),
      );
    } catch (_) {}
  }

  void quitarReciente(String ruta) {
    recientes.remove(ruta);
    guardar();
  }

  void vaciarRecientes() {
    recientes = [];
    guardar();
  }

  /// Quita los catálogos que ya no están (borrados, movidos o en un disco desconectado).
  int quitarRecientesQueFaltan() {
    final antes = recientes.length;
    recientes = [
      for (final r in recientes)
        if (File(r).existsSync()) r,
    ];
    if (recientes.length != antes) guardar();
    return antes - recientes.length;
  }

  void anotarColeccion(String ruta) {
    coleccionesRecientes.remove(ruta);
    coleccionesRecientes.insert(0, ruta);
    if (coleccionesRecientes.length > 8) coleccionesRecientes = coleccionesRecientes.sublist(0, 8);
    guardar();
  }

  void quitarColeccionReciente(String ruta) {
    coleccionesRecientes.remove(ruta);
    guardar();
  }

  void anotarReciente(String ruta) {
    recientes.remove(ruta);
    recientes.insert(0, ruta);
    if (recientes.length > 8) recientes = recientes.sublist(0, 8);
    guardar();
  }

  static String? _carpetaAjustes() {
    final env = Platform.environment;
    if (Platform.isWindows) {
      final appData = env['APPDATA'];
      return appData == null ? null : p.join(appData, 'TotalTeca');
    }
    // Android: la carpeta privada de la app (systemTemp es su «cache»; los ajustes van a su lado).
    if (Platform.isAndroid) return p.join(Directory.systemTemp.parent.path, 'ajustes');
    final xdg = env['XDG_CONFIG_HOME'];
    final home = env['HOME'];
    if (xdg != null && xdg.isNotEmpty) return p.join(xdg, 'totalteca');
    return home == null ? null : p.join(home, '.config', 'totalteca');
  }
}

/// Un catálogo abierto, con su árbol, su selección, sus marcas y su búsqueda.
/// Puede haber varios abiertos a la vez; uno de ellos es el activo (el de la lista).
/// Opciones y resultado de la pantalla Duplicados de un catálogo.
class BusquedaDuplicados {
  bool nombreYTamano = true, soloTamano = false, carpetas = false;

  /// Tamaños mínimos tal como se escriben (en [unidadTamano]); el de «solo mismo tamaño», en MB.
  String minimo = '', minimoSoloTamano = '100';
  String unidadTamano = 'MB';

  /// Solo estos archivos / excepto, como en Windows (*.jpg *.png, -*.tmp), tal como se escribe.
  String archivos = '';

  /// Buscar solo en las unidades de [unidades] (si no, en todas).
  bool soloAlgunasUnidades = false;
  final Set<int> unidades = {};
  int limite = 5000;
  String orden = 'ahorro';

  /// Segundo clic en el título por el que ya está ordenado: al revés.
  bool ordenInverso = false;
  ResultadoDuplicados? resultado;

  /// Opciones con las que se buscó [resultado] (para el informe): que, mínimos y unidades.
  ({int que, int? minimo, int? minimoSoloTamano, List<int> unidades, String archivos})? buscado;

  /// Grupos plegados (por defecto se ven todos desplegados).
  final Set<GrupoDuplicados> plegados = Set.identity();

  /// Últimas opciones del informe.
  String formatoInforme = 'xlsx';
  bool arbolInforme = true;

  /// Vuelve a las opciones de siempre y quita el resultado (las del informe se mantienen).
  void limpiar() {
    nombreYTamano = true;
    soloTamano = false;
    carpetas = false;
    minimo = '';
    minimoSoloTamano = '100';
    unidadTamano = 'MB';
    archivos = '';
    soloAlgunasUnidades = false;
    unidades.clear();
    limite = 5000;
    orden = 'ahorro';
    ordenInverso = false;
    resultado = null;
    buscado = null;
    plegados.clear();
  }
}

class SesionCatalogo {
  SesionCatalogo(this.catalogo);

  final Catalogo? catalogo;

  /// Catálogo de ejemplo de la visita guiada: no se anota en recientes ni en abiertos y se cierra
  /// sin guardar ni preguntar.
  bool ejemplo = false;

  /// La sesión rápida (acciones rápidas): catálogo temporal que reúne lo consultado y se borra al
  /// cerrarla, sin dejar rastro (ni recientes, ni abiertos, ni historial de Buscar).
  /// También los catálogos consultados ([esConsulta]): todo lo temporal sale con el rayo y no se guarda.
  bool get rapida => catalogo?.esTemporal ?? false;

  /// Catálogo consultado en una consulta rápida (.tteca o .cba): sale como un catálogo más, con el rayo.
  bool get esConsulta => catalogo?.consultaDe != null;

  /// Tiene algo dentro (para preguntar antes de cerrar la sesión rápida).
  bool get tieneAlgo => unidades.isNotEmpty || grupos.isNotEmpty;

  List<Grupo> grupos = [];
  List<Unidad> unidades = [];

  /// Etiquetas propias del catálogo («Favoritos», «Revisar»…), por nombre.
  List<Etiqueta> etiquetas = [];
  Estadisticas estadisticas = Estadisticas.vacias();
  Nodo seleccion = NodoRaiz();

  /// Claves de ruta del árbol desplegadas ("r/g3/u7/c120").
  final Set<String> desplegados = {'r'};
  final Map<int, List<Entrada>> _subcarpetas = {};
  final Map<String, List<Entrada>> _contenido = {};

  /// Fila marcada en la lista de contenido (archivo o carpeta).
  Entrada? entradaMarcada;

  /// Lo marcado para crear informes: 'r' (catálogo), 's' (sin grupo), 'g12' (grupo),
  /// 'u5' (unidad), 'c123' (carpeta) y 'f456' (archivo).
  final Set<String> marcados = {};

  /// Búsqueda (se conserva al cambiar de módulo).
  String consulta = '';
  List<Entrada>? resultados;

  /// Pantalla Duplicados: opciones y resultado (se conservan al cambiar de módulo).
  final duplicados = BusquedaDuplicados();

  /// Pantalla Estadísticas: lo calculado la última vez (se vuelve a calcular si el catálogo cambia)
  /// y qué se mide en los gráficos.
  EstadisticasDetalle? estadisticasDetalle;
  Medida medidaEstadisticas = Medida.tamano;

  /// Filtro «Qué archivos» de Estadísticas (*.mp3…): lo escrito y con el que se calculó lo que se ve.
  String archivosEstadisticas = '', archivosCalculados = '';

  /// Totales del catálogo cuando se calcularon (para saber si ha cambiado desde entonces).
  Estadisticas? baseEstadisticas;
  String formatoInformeEstadisticas = 'xlsx';

  /// ¿Es el catálogo de [ruta]?
  bool esDe(String ruta) {
    final c = catalogo;
    if (c == null) return false;
    try {
      return p.equals(p.canonicalize(c.ruta), p.canonicalize(ruta));
    } catch (_) {
      return p.equals(c.ruta, ruta);
    }
  }

  /// Vuelve a leer grupos, unidades y totales del núcleo.
  void leer() {
    final c = catalogo;
    if (c == null) return;
    grupos = c.grupos();
    unidades = c.unidades();
    etiquetas = c.etiquetas();
    estadisticas = c.estadisticas();
    _subcarpetas.clear();
    _contenido.clear();
  }

  /// Las unidades por su id. Se rehace solo cuando cambia la lista (antes, cada [unidad] recorría todas, y
  /// el árbol la pide muchas veces en cada redibujo).
  Map<int, Unidad> get _unidadesPorId {
    final ya = _porId;
    if (ya != null && identical(_porIdDe, unidades) && ya.length == unidades.length) return ya;
    _porIdDe = unidades;
    return _porId = {for (final u in unidades) u.id: u};
  }

  Map<int, Unidad>? _porId;
  List<Unidad>? _porIdDe;
  Unidad? unidad(int id) => _unidadesPorId[id];
  Etiqueta? etiqueta(int id) {
    for (final t in etiquetas) {
      if (t.id == id) return t;
    }
    return null;
  }

  Grupo? grupo(int id) {
    for (final g in grupos) {
      if (g.id == id) return g;
    }
    return null;
  }

  /// Orden del árbol (lo pone EstadoApp desde los ajustes; igual para todos los catálogos).
  static OrdenArbol orden = OrdenArbol.nombre;
  static bool inverso = false;

  List<Grupo> gruposHijos(int? padre) {
    final l = [
      for (final g in grupos)
        if (g.padre == padre) g,
    ];
    ordenarGrupos(
      l,
      orden,
      inverso: inverso,
      (g) => unidadesDeGrupo(g.id, conSubgrupos: true).fold(0, (s, u) => s + u.usado),
    );
    return l;
  }

  /// Unidades de un grupo: solo las directas (árbol) o también las de subgrupos.
  List<Unidad> unidadesDeGrupo(int grupo, {bool conSubgrupos = false}) {
    final g = this.grupo(grupo);
    if (g == null) return [];
    final porId = _unidadesPorId;
    final ids = conSubgrupos ? g.unidades : g.unidadesDirectas;
    final l = [
      for (final id in ids)
        if (porId[id] != null) porId[id]!,
    ];
    ordenarUnidades(l, orden, inverso: inverso);
    return l;
  }

  List<Unidad> unidadesSinGrupo() {
    final con = {for (final g in grupos) ...g.unidades};
    return _ordenadas([
      for (final u in unidades)
        if (!con.contains(u.id)) u,
    ]);
  }

  List<Unidad> _ordenadas(List<Unidad> l) {
    ordenarUnidades(l, orden, inverso: inverso);
    return l;
  }

  /// Subcarpetas de una unidad (carpeta null) o de una carpeta.
  List<Entrada> subcarpetas(int unidad, int? carpeta) {
    final clave = carpeta ?? -unidad;
    return _subcarpetas[clave] ??= [
      for (final e in contenido(unidad, carpeta))
        if (e.esCarpeta) e,
    ];
  }

  List<Entrada> contenido(int unidad, int? carpeta) {
    final c = catalogo;
    if (c == null) return [];
    return _contenido['$unidad/${carpeta ?? ''}'] ??= c.contenido(unidad, carpeta);
  }

  /// Ruta del árbol en la que se ve un grupo.
  String rutaGrupo(int id) {
    final g = grupo(id);
    if (g == null) return 'r';
    return '${g.padre == null ? 'r' : rutaGrupo(g.padre!)}/g$id';
  }

  /// Ruta del árbol en la que se ve una unidad (primer grupo que la contiene).
  String rutaUnidad(int unidad) {
    for (final g in grupos) {
      if (g.unidadesDirectas.contains(unidad)) return '${rutaGrupo(g.id)}/u$unidad';
    }
    return 'r/s/u$unidad';
  }
}

enum PanelMovil { arbol, contenido, unidades }

class EstadoApp extends ChangeNotifier {
  EstadoApp(this.ajustes) {
    claveDiscogsActual = () =>
        ajustes.discogsToken.trim().isNotEmpty ? ajustes.discogsToken.trim() : discogsTokenCompilado;
    clavesJuegosActuales = () => clavesJuegosDe(ajustes);
    carpetaCacheJuegos = ajustes.carpetaCache;
    Catalogo.copiasDeSeguridad = ajustes.copiasSeguridad;
    Catalogo.carpetaCopiasFija = ajustes.carpetaCopias;
    if (Platform.isAndroid && ajustes.carpetaCopias != null) Catalogo.carpetaCopiasDe = carpetaCopiasAndroid;
    if (Platform.isAndroid) {
      Catalogo.raicesConSerie = () async => [
        for (final v in await volumenesAndroid()) (v.ruta, v.serie),
        // Discos y pendrives en NTFS o exFAT que lee TotalTeca por USB (Android no los monta).
        for (final r in Catalogo.discosUsb()) (r, Catalogo.volumen(r)?.serie ?? ""),
        // Discos de los lectores de CD/DVD por USB (P605 con la APK 31: decía «No» con el DVD puesto). El núcleo habla
        // con el lector: en segundo plano.
        ...await Isolate.run(
          () => [
            for (final l in Catalogo.lectores())
              if (LectoresUsb.esRaizLector(l.raiz) && l.legible) (l.raiz, Catalogo.volumen(l.raiz)?.serie ?? ''),
          ],
        ),
      ];
    }
    SesionCatalogo.orden = ajustes.ordenArbol;
    SesionCatalogo.inverso = ajustes.ordenArbolInverso;
  }

  final Ajustes ajustes;

  /// En el móvil, el catálogo enseña un panel cada vez (diseño aprobado el 20/12/2026): árbol, contenido o
  /// unidades conectadas. Tocar una fila del árbol pasa al contenido; Atrás vuelve al árbol.
  final panelMovil = ValueNotifier<PanelMovil>(PanelMovil.arbol);

  /// Catálogos abiertos, en el orden en que salen en el árbol.
  final List<SesionCatalogo> sesiones = [];
  SesionCatalogo? _activa;
  static final _vacia = SesionCatalogo(null);

  /// El catálogo activo: el de la lista de la derecha, Buscar, Informes y la barra de herramientas.
  SesionCatalogo get sesion => _activa ?? _vacia;
  Catalogo? get catalogo => sesion.catalogo;

  /// La sesión del catálogo de [ruta], si está abierto.
  SesionCatalogo? sesionDe(String ruta) => sesiones.where((s) => s.esDe(ruta)).firstOrNull;

  /// Android: el catálogo elegido con el selector ya está abierto desde el mismo original (otra copia local del mismo
  /// archivo de Drive, la microSD…). Así no se abre dos veces.
  Future<SesionCatalogo?> _sesionDelMismoOrigen(String ruta) async {
    if (!Platform.isAndroid) return null;
    try {
      final o = await origenDe(ruta);
      if (o == null || o.isEmpty) return null;
      for (final s in sesiones) {
        final c = s.catalogo;
        if (c == null || c.esTemporal) continue;
        if (await origenDe(c.ruta) == o) return s;
      }
    } catch (_) {}
    return null;
  }

  /// Pasa a trabajar con otro de los catálogos abiertos.
  void activar(SesionCatalogo s) {
    if (identical(s, _activa) || !sesiones.contains(s)) return;
    _activa = s;
    sinSeleccion = false;
    notifyListeners();
  }

  /// Unidades con ese número de serie en todos los catálogos abiertos (el activo primero).
  List<({SesionCatalogo s, Unidad u})> unidadesConSerie(String serie) {
    if (serie.isEmpty) return [];
    return [
      for (final s in [?_activa, ...sesiones.where((x) => !identical(x, _activa))])
        for (final u in s.unidades)
          if (u.serie == serie) (s: s, u: u),
    ];
  }

  /// «Sin actualizar desde hace 7 meses» si la unidad lleva más tiempo del elegido en los
  /// ajustes sin actualizar; null si no toca avisar.
  String? avisoSinActualizar(Unidad u) =>
      avisoSinActualizarUnidad(u, meses: ajustes.mesesSinActualizar, avisarSinFecha: ajustes.avisarSinFecha);

  void cambiarMesesSinActualizar(int meses) {
    ajustes.mesesSinActualizar = meses;
    ajustes.guardar();
    notifyListeners();
  }

  void cambiarAvisarSinFecha(bool v) {
    ajustes.avisarSinFecha = v;
    ajustes.guardar();
    notifyListeners();
  }

  /// Nombre de la unidad para los avisos; con varios catálogos abiertos, también el del catálogo.
  String nombreConCatalogo(({SesionCatalogo s, Unidad u}) x) => sesiones.length > 1
      ? tr('«{nombre}» (en {nombre2})', {'nombre': x.u.nombre, 'nombre2': x.s.catalogo!.nombre})
      : comillas(x.u.nombre);

  /// Algún catálogo abierto tiene cambios sin guardar.
  Iterable<SesionCatalogo> get conCambios =>
      sesiones.where((s) => !s.ejemplo && (s.catalogo?.cambiosSinGuardar ?? false));

  /// La sesión rápida, si está abierta.
  SesionCatalogo? get sesionRapida => sesiones.where((s) => s.rapida && !s.esConsulta).firstOrNull;

  /// Aviso de la sesión rápida o de una consulta, en la franja ámbar (no tapa nada); se va solo.
  String? avisoRapida;
  Timer? _relojAviso;

  void avisarRapida(String texto) {
    avisoRapida = texto;
    _relojAviso?.cancel();
    _relojAviso = Timer(Duration(seconds: 8), () {
      avisoRapida = null;
      notifyListeners();
    });
    notifyListeners();
  }

  void quitarAvisoRapida() {
    _relojAviso?.cancel();
    _relojAviso = null;
    avisoRapida = null;
  }

  /// Nombre libre para una consulta nueva: «Discos», o «Discos (2)» si ya hay otro abierto con ese nombre.
  String nombreLibreConsulta(String nombre) {
    final usados = {for (final s in sesiones) s.catalogo?.nombre.toLowerCase()};
    if (!usados.contains(nombre.toLowerCase())) return nombre;
    for (var n = 2; ; n++) {
      if (!usados.contains('$nombre ($n)'.toLowerCase())) return '$nombre ($n)';
    }
  }

  /// Pone en el árbol un catálogo consultado (detrás de la sesión rápida y las otras consultas) y lo deja activo.
  SesionCatalogo anadirConsulta(Catalogo c) {
    final s = SesionCatalogo(c);
    sesiones.insert(sesiones.takeWhile((x) => x.rapida).length, s);
    _activa = s;
    s.leer();
    sinSeleccion = false;
    enInicio = false;
    if (modulo != Modulo.catalogo) modulo = Modulo.catalogo;
    notifyListeners();
    return s;
  }

  /// Nombre de la sesión rápida en el árbol, los informes y los avisos.
  static String get nombreRapida => tr('Sesión rápida');

  /// Abre la sesión rápida (si no lo está), la deja como activa y la devuelve. Va la primera del árbol.
  Future<SesionCatalogo> abrirRapida() async {
    final ya = sesionRapida;
    if (ya != null) {
      _activa = ya;
    } else {
      final s = SesionCatalogo(await Catalogo.temporal(nombreRapida));
      sesiones.insert(0, s);
      _activa = s;
      s.leer();
    }
    sinSeleccion = false;
    enInicio = false;
    if (modulo != Modulo.catalogo) modulo = Modulo.catalogo;
    notifyListeners();
    return _activa!;
  }

  /// Si [s] es la sesión rápida recién abierta para una búsqueda o lectura que se ha cancelado y sigue vacía,
  /// se cierra y se vuelve al catálogo y la pantalla de antes: cancelar no deja una «Sesión rápida» vacía en el
  /// árbol (pedido por el usuario, A55 con la APK 17).
  void quitarRapidaVacia(SesionCatalogo s, {SesionCatalogo? antes, bool enInicioAntes = false}) {
    if (!sesiones.contains(s) || !s.rapida || s.esConsulta) return;
    recargarSesion(s);
    if (s.unidades.isNotEmpty || s.grupos.isNotEmpty) return;
    cerrar(cual: s, avisar: false);
    if (antes != null && sesiones.contains(antes)) _activa = antes;
    enInicio = enInicioAntes || sesiones.isEmpty;
    notifyListeners();
  }

  Modulo modulo = Modulo.catalogo;

  /// Mostrando la pantalla de inicio aunque haya un catálogo abierto.
  bool enInicio = false;

  void verInicio() {
    enInicio = true;
    notifyListeners();
  }

  void verCatalogo() {
    enInicio = false;
    modulo = Modulo.catalogo;
    notifyListeners();
  }

  List<Grupo> get grupos => sesion.grupos;
  List<Unidad> get unidades => sesion.unidades;
  Estadisticas get estadisticas => sesion.estadisticas;

  Nodo get seleccion => sesion.seleccion;
  set seleccion(Nodo n) => sesion.seleccion = n;

  /// Claves de ruta del árbol desplegadas ("r/g3/u7/c120") del catálogo activo.
  Set<String> get desplegados => sesion.desplegados;

  /// Fila marcada en la lista de contenido (archivo o carpeta).
  Entrada? get entradaMarcada => sesion.entradaMarcada;
  set entradaMarcada(Entrada? x) => sesion.entradaMarcada = x;

  /// Texto de la tarea larga en curso (null = ninguna).
  String? tarea;

  /// Unidades y lectores conectados ahora (panel «Unidades conectadas» y avisos).
  final conectadas = Conectadas();

  /// Está abierta la ventana «¿Añadir otra?»: se están conectando unidades o metiendo discos a propósito, así que no
  /// salen los avisos de unidad conectada.
  bool anadiendoSeguido = false;

  /// Al cerrar «¿Añadir otra?»: la ventana enseña los avisos de lo conectado mientras estaba abierta, salvo [excepto]
  /// (la unidad elegida para añadir a continuación).
  void Function(String? excepto)? alTerminarSeguido;

  /// Lo marcado para crear informes: 'r' (catálogo), 's' (sin grupo), 'g12' (grupo),
  /// 'u5' (unidad), 'c123' (carpeta) y 'f456' (archivo).
  Set<String> get marcados => sesion.marcados;

  /// Hay algo marcado en alguno de los catálogos abiertos.
  bool get hayMarcas => sesiones.any((s) => s.marcados.isNotEmpty);

  /// Casillas a la vista en el árbol y en la lista (botón «Seleccionar»).
  bool modoSeleccion = false;

  void alternarModoSeleccion() {
    modoSeleccion = !modoSeleccion;
    notifyListeners();
  }

  void alternarMarca(String clave) {
    if (!marcados.remove(clave)) marcados.add(clave);
    notifyListeners();
  }

  void ponerMarcas(Iterable<String> claves, bool marcar) {
    if (marcar) {
      marcados.addAll(claves);
    } else {
      marcados.removeAll(claves);
    }
    notifyListeners();
  }

  /// Deja marcado exactamente [claves] (lo usa el recuadro de selección al arrastrar).
  void fijarMarcas(Set<String> claves) {
    marcados
      ..clear()
      ..addAll(claves);
    notifyListeners();
  }

  void quitarMarcas() {
    for (final s in sesiones) {
      s.marcados.clear();
    }
    notifyListeners();
  }

  /// Las líneas que necesita el informe de lo seleccionado, de todos los catálogos abiertos
  /// (el número de delante es el de [sesiones]).
  List<String> elementosMarcados() => [
    for (var i = 0; i < sesiones.length; i++)
      for (final k in sesiones[i].marcados)
        switch (k[0]) {
          'r' => '$i catalog 0',
          's' => '$i ungrouped 0',
          'g' => '$i group ${k.substring(1)}',
          'u' => '$i unit ${k.substring(1)}',
          'c' => '$i folder ${k.substring(1)}',
          _ => '$i file ${k.substring(1)}',
        },
  ];

  /// Clave de marca de una carpeta o archivo de la lista.
  static String claveEntrada(Entrada x) => x.esCarpeta ? 'c${x.id}' : 'f${x.id}';

  /// Abre el módulo Informes con «Lo seleccionado» ya elegido.
  bool informeSeleccionPedido = false;

  void pedirInformeSeleccion([Iterable<String> claves = const []]) {
    marcados.addAll(claves);
    informeSeleccionPedido = true;
    cambiarModulo(Modulo.informes);
  }

  /// Avance de la tarea (0 a 1) cuando se sabe; null si no.
  double? progreso;
  DateTime? inicioTarea;

  /// Búsqueda del catálogo activo (se conserva al cambiar de módulo). Con [buscarEnTodosAhora], la de todos los
  /// catálogos abiertos, que es una sola y no cambia al pasar de un catálogo a otro.
  String get consulta => buscarEnTodosAhora ? _consultaTodos : sesion.consulta;
  set consulta(String t) => buscarEnTodosAhora ? _consultaTodos = t : sesion.consulta = t;
  List<Entrada>? get resultados => buscarEnTodosAhora ? _resultadosTodos : sesion.resultados;
  set resultados(List<Entrada>? r) => buscarEnTodosAhora ? _resultadosTodos = r : sesion.resultados = r;
  String _consultaTodos = '';
  List<Entrada>? _resultadosTodos;

  /// Buscar mira todos los catálogos abiertos (hay más de uno y está elegido así).
  /// La última búsqueda de la vez anterior ya se ha repetido (una sola vez por arranque).
  bool ultimaBusquedaRepetida = false;

  bool get buscarEnTodosAhora => ajustes.buscarEnTodos && sesiones.length > 1;

  /// Elige en Buscar «Todos los catálogos abiertos» ([s] null) o un catálogo, que pasa a ser el activo.
  void buscarEn(SesionCatalogo? s) {
    ajustes.buscarEnTodos = s == null;
    ajustes.guardar();
    if (s != null) {
      activar(s);
    }
    notifyListeners();
  }

  /// Nombre de un catálogo abierto tal como sale en el árbol.
  String nombreSesion(SesionCatalogo s) {
    final c = s.catalogo;
    if (c == null) return '';
    if (c.consultaDe != null) return p.basenameWithoutExtension(c.consultaDe!);
    return s.rapida ? nombreRapida : c.nombre;
  }

  /// Quita de los resultados de todos los catálogos los de [s] (se ha cerrado o vuelto a leer).
  void _olvidarResultadosDe(SesionCatalogo s) => _resultadosTodos?.removeWhere((r) => identical(r.sesion, s));

  /// Abre en el árbol un grupo (con sus padres desplegados) y lo elige.
  void irAGrupo(int id) {
    if (catalogo == null) return;
    modulo = Modulo.catalogo;
    panelMovil.value = PanelMovil.arbol;
    desplegarHasta(rutaGrupo(id));
    seleccionar(NodoGrupo(id));
  }

  Unidad? unidad(int id) => sesion.unidad(id);
  Grupo? grupo(int id) => sesion.grupo(id);

  // --- catálogo -------------------------------------------------------------

  /// Abre un catálogo sin cerrar los que ya están abiertos (si ya lo está, pasa a él). Con [ejemplo]
  /// (visita guiada) no se anota en recientes ni en abiertos.
  Future<void> abrir(String ruta, {bool ejemplo = false}) async {
    final ya = sesionDe(ruta) ?? await _sesionDelMismoOrigen(ruta);
    if (ya != null) {
      _activa = ya;
      sinSeleccion = false;
      enInicio = false;
      notifyListeners();
      return;
    }
    final propia = tarea == null;
    if (propia) {
      tarea = tr('Abriendo {ruta}…', {'ruta': p.basename(ruta)});
      inicioTarea = DateTime.now();
    }
    progreso = 0;
    notifyListeners();
    final Catalogo nuevo;
    try {
      nuevo = await Catalogo.abrir(
        ruta,
        progreso: (v) {
          progreso = v;
          notifyListeners();
        },
      );
    } finally {
      progreso = null;
      if (propia) {
        tarea = null;
        inicioTarea = null;
      }
    }
    final s = SesionCatalogo(nuevo)..ejemplo = ejemplo;
    sesiones.add(s);
    _activa = s;
    sinSeleccion = false;
    enInicio = false;
    if (!ejemplo) {
      ajustes.anotarReciente(ruta);
      _anotarAbiertos();
    }
    recargar();
  }

  /// Los catálogos abiertos se recuerdan para abrirlos al arrancar.
  /// Cambia de sitio un catálogo abierto en el árbol: lo pone antes o después de [junto].
  void moverSesion(SesionCatalogo cual, SesionCatalogo junto, {required bool antes}) {
    if (identical(cual, junto) || !sesiones.contains(cual) || !sesiones.contains(junto)) return;
    sesiones.remove(cual);
    final i = sesiones.indexOf(junto);
    sesiones.insert(antes ? i : i + 1, cual);
    _anotarAbiertos();
    notifyListeners();
  }

  void cambiarArrastrar(bool v) {
    ajustes.arrastrar = v;
    ajustes.guardar();
    notifyListeners();
  }

  /// Orden manual de «Unidades conectadas» (claves de [claveConectada], de arriba abajo).
  void ordenarConectadas(List<String> claves) {
    ajustes
      ..conectadasManual = true
      ..ordenConectadas = claves
      ..guardar();
    notifyListeners();
  }

  void _anotarAbiertos() {
    ajustes.abiertos = [
      for (final s in sesiones)
        if (!s.ejemplo && !s.rapida) s.catalogo!.ruta,
    ];
    ajustes.guardar();
  }

  /// Cierra el catálogo activo (o [cual]) y pasa a otro de los abiertos. Con [olvidar], ya no
  /// se abrirá solo al arrancar (al salir del programa no se olvida: así se abre la próxima vez).
  void cerrar({bool avisar = true, bool olvidar = false, SesionCatalogo? cual}) {
    final s = cual ?? _activa;
    if (s == null || !sesiones.contains(s)) return;
    final i = sesiones.indexOf(s);
    sesiones.removeAt(i);
    s.catalogo?.cerrar();
    _olvidarResultadosDe(s);
    if (identical(s, _activa)) {
      _activa = sesiones.isEmpty ? null : sesiones[i.clamp(0, sesiones.length - 1)];
      sinSeleccion = false;
    }
    if (olvidar) _anotarAbiertos();
    if (avisar) notifyListeners();
  }

  /// Cierra todos (al salir del programa; se recuerdan para la próxima vez).
  void cerrarTodos() {
    quitarAvisoRapida();
    for (final s in sesiones) {
      s.catalogo?.cerrar();
    }
    sesiones.clear();
    _activa = null;
    sinSeleccion = false;
  }

  /// Vuelve a leer grupos, unidades y totales (tras importar o leer unidades).
  /// Con [conservarCarpeta] (tras borrar o cambiar un nombre, que no renumeran
  /// las entradas) se sigue en la misma carpeta si aún existe.
  void recargar({bool conservarCarpeta = false}) => recargarSesion(sesion, conservarCarpeta: conservarCarpeta);

  /// Como [recargar], para cualquiera de los catálogos abiertos.
  void recargarSesion(SesionCatalogo ses, {bool conservarCarpeta = false}) {
    final c = ses.catalogo;
    if (c == null) return;
    ses.leer();
    final unidad = ses.unidad, grupo = ses.grupo;
    final desplegados = ses.desplegados;
    // Al importar o actualizar, las entradas pueden renumerarse.
    ses.resultados = null;
    // En la búsqueda de todos los catálogos: sus unidades y grupos se ponen al día; las carpetas y archivos, solo si
    // no se han podido renumerar (cambiar un nombre, borrar); si no, se quitan.
    final todos = _resultadosTodos;
    if (todos != null) {
      _resultadosTodos = [
        for (final r in todos)
          if (!identical(r.sesion, ses)) r else if (r.esContenedor || conservarCarpeta) ?_releer(r),
      ];
    }
    ses.entradaMarcada = null;
    final s = ses.seleccion;
    if (s is NodoUnidad && unidad(s.id) == null || s is NodoGrupo && grupo(s.id) == null) {
      ses.seleccion = NodoRaiz();
    }
    if (s is NodoCarpeta) {
      Entrada? sigue;
      if (conservarCarpeta && unidad(s.carpeta.unidad) != null) {
        try {
          sigue = c.entrada(s.carpeta.id);
        } catch (_) {}
      }
      ses.seleccion = sigue != null
          ? NodoCarpeta(sigue)
          : unidad(s.carpeta.unidad) == null
          ? NodoRaiz()
          : NodoUnidad(s.carpeta.unidad);
    }
    if (!conservarCarpeta) desplegados.removeWhere((r) => r.contains('/c'));
    notifyListeners();
  }

  /// Tras borrar o cambiar un nombre, vuelve a poner los resultados de la búsqueda
  /// (sin los que ya no existen y con los nombres al día).
  void refrescarResultados(List<Entrada>? antes) {
    if (antes == null || catalogo == null) return;
    resultados = [for (final r in antes) ?_releer(r)];
    notifyListeners();
  }

  /// [r] al día en su catálogo (null si ya no está).
  Entrada? _releer(Entrada r) {
    final s = r.sesion is SesionCatalogo ? r.sesion as SesionCatalogo : sesion;
    final c = s.catalogo;
    if (c == null || !sesiones.contains(s) && sesiones.isNotEmpty) return null;
    try {
      switch (r.clase) {
        case ClaseResultado.unidad:
          final u = s.unidad(r.id);
          return u == null ? null : (contenedorDeUnidad(s, u)..sesion = r.sesion);
        case ClaseResultado.grupo:
          final g = s.grupo(r.id);
          return g == null ? null : (contenedorDeGrupo(s, g)..sesion = r.sesion);
        case ClaseResultado.entrada:
          if (s.unidad(r.unidad) == null) return null;
          return c.entrada(r.id)..sesion = r.sesion;
      }
    } catch (_) {
      return null;
    }
  }

  /// Grupos de [s] hasta [g] («Películas › DVD»), sin [g].
  static String _rutaDeGrupos(SesionCatalogo s, int? g) {
    final partes = <String>[];
    var id = g;
    final vistos = <int>{};
    while (id != null && vistos.add(id)) {
      final x = s.grupo(id);
      if (x == null) break;
      partes.insert(0, x.nombre);
      id = x.padre;
    }
    return partes.join(' › ');
  }

  /// Una unidad como resultado de Buscar.
  static Entrada contenedorDeUnidad(SesionCatalogo s, Unidad u) {
    final g = s.grupos.where((g) => g.unidadesDirectas.contains(u.id)).firstOrNull;
    return Entrada.contenedor(
      clase: ClaseResultado.unidad,
      id: u.id,
      unidad: u.id,
      nombre: u.nombre,
      dondeEsta: g == null ? '' : _rutaDeGrupos(s, g.id),
      tamano: u.usado,
      valoracion: u.valoracion,
      etiquetas: u.etiquetas,
    );
  }

  /// Un grupo como resultado de Buscar.
  static Entrada contenedorDeGrupo(SesionCatalogo s, Grupo g) =>
      Entrada.contenedor(clase: ClaseResultado.grupo, id: g.id, nombre: g.nombre, dondeEsta: _rutaDeGrupos(s, g.padre));

  /// Despliega en el árbol todos los niveles hasta [ruta] ("r/g3/g5/u7" → r, r/g3, r/g3/g5).
  void desplegarHasta(String ruta) {
    final partes = ruta.split('/');
    for (var i = 1; i < partes.length; i++) {
      desplegados.add(partes.sublist(0, i).join('/'));
    }
  }

  void cambiarAvisarUnidades(bool v) {
    ajustes.avisarUnidades = v;
    ajustes.guardar();
    notifyListeners();
  }

  // --- catálogos recientes (con aviso a la ventana) ----------------------------

  void quitarReciente(String ruta) {
    ajustes.quitarReciente(ruta);
    notifyListeners();
  }

  void vaciarRecientes() {
    ajustes.vaciarRecientes();
    notifyListeners();
  }

  int quitarRecientesQueFaltan() {
    final n = ajustes.quitarRecientesQueFaltan();
    notifyListeners();
    return n;
  }

  /// Para que la ventana se redibuje (p. ej. tras guardar).
  void avisar() => notifyListeners();

  /// Ejecuta una tarea larga mostrando la barra de progreso.
  /// La tarea en curso lee una unidad: se puede cancelar y se ve cuánto lleva.
  bool tareaDeLectura = false;

  /// Cómo se cuenta lo leído en la barra de abajo (singular, plural).
  (String, String) unidadesDeLectura = (/*tr*/ 'elemento leído', /*tr*/ 'elementos leídos');

  Future<T> enTarea<T>(
    String texto,
    Future<T> Function() f, {
    bool lectura = false,
    (String, String) cuenta = (/*tr*/ 'elemento leído', /*tr*/ 'elementos leídos'),
  }) async {
    tarea = texto;
    tareaDeLectura = lectura;
    unidadesDeLectura = cuenta;
    inicioTarea = DateTime.now();
    notifyListeners();
    try {
      // En Windows, mirar las unidades cada 3 s manda órdenes al lector mientras lee (tabla de pistas, tipo de
      // disco…); con un lector USB eso puede acabar en que Windows lo reinicie a mitad (portable n276, punto 28).
      // En Android no: el aviso de falta de corriente necesita ver que el lector se va y vuelve.
      if (lectura && Platform.isWindows) return await conectadas.sinMirar(f);
      return await f();
    } finally {
      tarea = null;
      tareaDeLectura = false;
      inicioTarea = null;
      progreso = null;
      notifyListeners();
    }
  }

  /// Para pasar a lo que sabe decir su avance (p. ej. guardar): la barra grande lo muestra.
  void avance(double v) {
    progreso = v;
    notifyListeners();
  }

  /// Opciones y resultado de la pantalla Duplicados del catálogo activo.
  BusquedaDuplicados get duplicados => sesion.duplicados;

  /// Abre la pantalla Duplicados. Con [unidades], buscando solo en esas (vacío = en todas);
  /// sin él, con las opciones de la última vez.
  void verDuplicados({Iterable<int>? unidades}) {
    if (unidades != null) {
      final d = duplicados;
      d.unidades
        ..clear()
        ..addAll(unidades);
      d.soloAlgunasUnidades = d.unidades.isNotEmpty;
    }
    cambiarModulo(Modulo.duplicados);
  }

  /// Pestaña de «Préstamos y ubicaciones»: 0 Ubicaciones, 1 Préstamos, 2 Personas.
  int pestanaPrestamos = 1;

  /// Abre «Préstamos y ubicaciones» (en [pestana], si se da).
  void verPrestamos({int? pestana}) {
    if (pestana != null) pestanaPrestamos = pestana;
    cambiarModulo(Modulo.prestamos);
  }

  void cambiarModulo(Modulo m) {
    modulo = m;
    enInicio = false;
    notifyListeners();
  }

  /// Cambia el idioma de todo el programa al momento (sin cerrar nada).
  void cambiarIdioma(Idioma i) {
    ajustes
      ..idioma = i
      ..idiomaPorElegir = false
      ..guardar();
    idiomaActual = i;
    Catalogo.idioma = i;
    notifyListeners();
    // Todos los textos se vuelven a escribir, también los de las ventanas abiertas, sin perder nada de lo abierto.
    void marcar(Element e) {
      e.markNeedsBuild();
      e.visitChildren(marcar);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(marcar);
  }

  void cambiarTema(ThemeMode t) {
    ajustes.tema = t;
    ajustes.guardar();
    notifyListeners();
  }

  void cambiarPanelUnidades(bool v) {
    ajustes.panelUnidades = v;
    ajustes.guardar();
    notifyListeners();
  }

  /// Cambia el orden del árbol; [inverso], al revés del normal (el manual no tiene revés).
  void cambiarOrdenArbol(OrdenArbol o, {bool inverso = false}) {
    ajustes.ordenArbol = o;
    ajustes.ordenArbolInverso = inverso && o != OrdenArbol.manual;
    SesionCatalogo.orden = o;
    SesionCatalogo.inverso = ajustes.ordenArbolInverso;
    ajustes.guardar();
    notifyListeners();
  }

  void cambiarOrdenUnidades(bool porEspacioLibre) {
    ajustes.unidadesPorEspacioLibre = porEspacioLibre;
    ajustes.conectadasManual = false;
    ajustes.guardar();
    notifyListeners();
  }

  void cambiarEscalaTexto(double e) {
    ajustes.escalaTexto = e.clamp(0.8, 1.6);
    ajustes.guardar();
    notifyListeners();
  }

  // --- árbol ----------------------------------------------------------------

  List<Grupo> gruposHijos(int? padre) => sesion.gruposHijos(padre);

  /// Unidades de un grupo: solo las directas (árbol) o también las de subgrupos.
  List<Unidad> unidadesDeGrupo(int grupo, {bool conSubgrupos = false}) =>
      sesion.unidadesDeGrupo(grupo, conSubgrupos: conSubgrupos);

  List<Unidad> unidadesSinGrupo() => sesion.unidadesSinGrupo();

  /// Subcarpetas de una unidad (carpeta null) o de una carpeta.
  List<Entrada> subcarpetas(int unidad, int? carpeta) => sesion.subcarpetas(unidad, carpeta);

  List<Entrada> contenido(int unidad, int? carpeta) => sesion.contenido(unidad, carpeta);

  /// Nada elegido en el árbol (tras pulsar Esc varias veces): la lista y la ficha quedan en blanco.
  bool sinSeleccion = false;

  void quitarSeleccion() {
    sinSeleccion = true;
    entradaMarcada = null;
    notifyListeners();
  }

  void seleccionar(Nodo n, {Entrada? marcar}) {
    sinSeleccion = false;
    seleccion = n;
    entradaMarcada = marcar;
    notifyListeners();
  }

  void marcar(Entrada? e) {
    entradaMarcada = e;
    notifyListeners();
  }

  /// Despliega o pliega una fila del árbol (del catálogo activo o de [en]).
  void alternar(String ruta, [SesionCatalogo? en]) {
    final d = (en ?? sesion).desplegados;
    if (!d.remove(ruta)) d.add(ruta);
    notifyListeners();
  }

  String rutaGrupo(int id) => sesion.rutaGrupo(id);
  String rutaUnidad(int unidad) => sesion.rutaUnidad(unidad);

  /// Clave de ruta en el árbol del catálogo activo de [n] ("r/g3/u7/c120").
  String rutaDeNodo(Nodo n) => switch (n) {
    NodoRaiz() => 'r',
    NodoSinGrupo() => 'r/s',
    NodoGrupo(:final id) => rutaGrupo(id),
    NodoUnidad(:final id) => rutaUnidad(id),
    NodoCarpeta(:final carpeta) => [
      rutaUnidad(carpeta.unidad),
      for (final c in catalogo?.antepasados(carpeta.id) ?? const <Entrada>[]) 'c${c.id}',
    ].join('/'),
  };

  /// Esc en el catálogo, sin marcas (pedido por el usuario): sube un nivel y pliega aquel al que llega (con
  /// todo lo que tiene dentro). Al llegar al catálogo, pliega todos los catálogos abiertos: solo quedan sus
  /// nombres. La vez siguiente deja el árbol sin nada elegido. Devuelve false si ya no queda nada que hacer.
  bool recogerUnNivel() {
    if (sinSeleccion) return false;
    final n = seleccion;
    if (n is! NodoRaiz) {
      final padre = _nodoPadre(n);
      if (padre is NodoRaiz) {
        for (final s in sesiones) {
          s.desplegados.clear();
        }
      } else {
        final r = rutaDeNodo(padre);
        desplegados.removeWhere((d) => d == r || d.startsWith('$r/'));
      }
      seleccionar(padre, marcar: n is NodoCarpeta ? n.carpeta : null);
      return true;
    }
    if (sesiones.any((s) => s.desplegados.isNotEmpty)) {
      for (final s in sesiones) {
        s.desplegados.clear();
      }
      notifyListeners();
      return true;
    }
    quitarSeleccion();
    return true;
  }

  Nodo _nodoPadre(Nodo n) {
    switch (n) {
      case NodoCarpeta(:final carpeta):
        return carpeta.padre == null ? NodoUnidad(carpeta.unidad) : NodoCarpeta(catalogo!.entrada(carpeta.padre!));
      case NodoUnidad(:final id):
        final ruta = rutaUnidad(id).split('/');
        final g = ruta.length >= 3 ? ruta[ruta.length - 2] : 'r';
        return g.startsWith('g')
            ? NodoGrupo(int.parse(g.substring(1)))
            : g == 's'
            ? const NodoSinGrupo()
            : const NodoRaiz();
      case NodoGrupo(:final id):
        final padre = grupo(id)?.padre;
        return padre == null ? const NodoRaiz() : NodoGrupo(padre);
      case NodoSinGrupo():
      case NodoRaiz():
        return const NodoRaiz();
    }
  }

  /// Abre en el árbol la carpeta [carpeta] (con todos sus padres) y la selecciona;
  /// con [marcar], deja marcada esa fila en la lista de contenido.
  void irA(int unidad, Entrada? carpeta, {Entrada? marcar}) {
    final c = catalogo;
    if (c == null) return;
    modulo = Modulo.catalogo;
    // En el móvil (un panel cada vez): una unidad se ve en el árbol; un archivo o carpeta, en el contenido.
    panelMovil.value = carpeta == null && marcar == null ? PanelMovil.arbol : PanelMovil.contenido;
    var ruta = rutaUnidad(unidad);
    final partes = ruta.split('/');
    for (var i = 1; i <= partes.length; i++) {
      desplegados.add(partes.sublist(0, i).join('/'));
    }
    if (carpeta == null) {
      seleccionar(NodoUnidad(unidad), marcar: marcar);
      return;
    }
    final cadena = c.antepasados(carpeta.id);
    for (final e in cadena) {
      if (e.id == carpeta.id) break;
      ruta = '$ruta/c${e.id}';
      desplegados.add(ruta);
    }
    seleccionar(NodoCarpeta(cadena.isEmpty ? carpeta : cadena.last), marcar: marcar);
  }

  /// Unidad y carpeta que se ven ahora en la lista (null si es un grupo).
  ({int unidad, Entrada? carpeta})? get ubicacion => sinSeleccion
      ? null
      : switch (seleccion) {
          NodoUnidad(:final id) => (unidad: id, carpeta: null),
          NodoCarpeta(:final carpeta) => (unidad: carpeta.unidad, carpeta: carpeta),
          _ => null,
        };

  /// Unidades que se ven en la lista cuando está seleccionado un grupo o la raíz.
  List<Unidad> unidadesVisibles() => switch (seleccion) {
    NodoRaiz() => unidades,
    NodoGrupo(:final id) => unidadesDeGrupo(id, conSubgrupos: true),
    NodoSinGrupo() => unidadesSinGrupo(),
    _ => const [],
  };

  String tituloSeleccion() => switch (seleccion) {
    NodoRaiz() => catalogo?.nombre ?? 'TotalTeca',
    NodoGrupo(:final id) => grupo(id)?.nombre ?? '',
    NodoSinGrupo() => tr('Unidades sin grupo'),
    NodoUnidad(:final id) => unidad(id)?.nombre ?? '',
    NodoCarpeta(:final carpeta) => catalogo?.rutaDe(carpeta.id) ?? carpeta.nombre,
  };
}

/// Columnas que se pueden mostrar en la lista para marcar qué entra en un informe (en su orden).
const columnasMarcasDisponibles = ['tamano', 'tipo', 'unidades', 'archivos', 'creado', 'actualizado'];
const columnasMarcasPorDefecto = ['tamano', 'tipo', 'unidades', 'actualizado'];

/// Las claves de juegos con que se pregunta: cada base con las del usuario si puso las suyas; si no, las del programa.
ClavesJuegos clavesJuegosDe(Ajustes a) {
  const c = ClavesJuegos.compiladas;
  final ss = a.ssDevId.trim().isNotEmpty && a.ssDevClave.trim().isNotEmpty;
  final ig = a.igdbId.trim().isNotEmpty && a.igdbSecreto.trim().isNotEmpty;
  return ClavesJuegos(
    ssDevId: ss ? a.ssDevId : c.ssDevId,
    ssDevClave: ss ? a.ssDevClave : c.ssDevClave,
    ssUsuario: a.ssUsuario,
    ssClave: a.ssClave,
    igdbId: ig ? a.igdbId : c.igdbId,
    igdbSecreto: ig ? a.igdbSecreto : c.igdbSecreto,
    tgdbClave: a.tgdbClave.trim().isNotEmpty ? a.tgdbClave : c.tgdbClave,
    rawgClave: a.rawgClave.trim().isNotEmpty ? a.rawgClave : c.rawgClave,
  );
}
