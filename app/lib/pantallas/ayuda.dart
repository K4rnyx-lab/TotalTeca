// TotalTeca 2026 – ventana de ayuda: índice, buscador y el tema elegido (F1 abre el de la
// pantalla en la que estás). El texto está en assets/ayuda/*.md, el mismo del manual en PDF.
import 'package:flutter/gestures.dart' show TapGestureRecognizer;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'dart:io';

import 'package:file_selector/file_selector.dart' show XTypeGroup;
import 'package:flutter/services.dart';
import 'package:totalteca/pantallas/dialogo_movible.dart';
import 'package:material_ui/material_ui.dart';
import '../util/tactil.dart';
import '../util/elegir_archivo.dart';
import '../util/formato.dart' show lugarVisible;

import '../ayuda/texto_ayuda.dart';
import '../estado.dart';
import '../nucleo/catalogo.dart';
import '../util/tmdb.dart' show avisoTmdb;
import 'divisor.dart';
import 'pelicula_tmdb.dart' show LogoTmdb;
import 'emoji.dart';
import 'texto_separado.dart';
import '../idioma/idioma.dart';

final _temas = <(Idioma, bool), List<TemaAyuda>>{};

/// La ayuda va con los textos del dedo («toca», «mantén pulsado») en Android y con los del ratón en Windows.
bool get ayudaTactil => defaultTargetPlatform == TargetPlatform.android;

/// Carpeta de la ayuda en el idioma del programa (en inglés, assets/ayuda/en).
String get carpetaAyuda => enIngles ? 'assets/ayuda/en/' : 'assets/ayuda/';

/// Carga los temas de la ayuda en el idioma del programa (una vez por idioma).
Future<List<TemaAyuda>> cargarTemasAyuda([AssetBundle? bundle]) async {
  final clave = (idiomaActual, ayudaTactil);
  if (_temas[clave] case final t?) return t;
  final b = bundle ?? rootBundle;
  final manifiesto = await AssetManifest.loadFromAssetBundle(b);
  final carpeta = carpetaAyuda;
  final rutas = manifiesto
      .listAssets()
      .where((r) => r.startsWith(carpeta) && r.endsWith('.md') && !r.substring(carpeta.length).contains('/'))
      .toList();
  final temas = <TemaAyuda>[];
  for (final r in rutas) {
    final texto = await b.loadString(r);
    if (TemaAyuda.esDelSistema(texto, tactil: clave.$2)) {
      temas.add(TemaAyuda.desdeArchivo(r, texto, tactil: clave.$2));
    }
  }
  temas.sort((a, z) => a.orden.compareTo(z.orden));
  return _temas[clave] = temas;
}

/// Tema de la ayuda de cada pantalla (F1).
String temaDePantalla(EstadoApp e) {
  if (e.catalogo == null || e.enInicio) return 'inicio';
  return switch (e.modulo) {
    Modulo.catalogo => e.sesion.rapida ? 'rapida' : 'ventana',
    Modulo.buscar => 'buscar',
    Modulo.duplicados => 'duplicados',
    Modulo.estadisticas => 'estadisticas',
    Modulo.prestamos => 'prestamos',
    Modulo.informes => 'informes',
  };
}

Future<void> mostrarAyudaCompleta(
  BuildContext context, {
  String? tema,
  Ajustes? ajustes,
  VoidCallback? verTutorial,
}) async {
  final temas = await cargarTemasAyuda();
  if (!context.mounted) return;
  await mostrarDialogo<void>(
    context: context,
    builder: (_) => VentanaAyuda(temas: temas, inicial: tema, ajustes: ajustes, verTutorial: verTutorial),
  );
}

class VentanaAyuda extends StatefulWidget {
  const VentanaAyuda({super.key, required this.temas, this.inicial, this.ajustes, this.verTutorial});
  final List<TemaAyuda> temas;

  /// «Ver el tutorial»: cierra la ayuda y abre la visita guiada.
  final VoidCallback? verTutorial;

  /// Para recordar el ancho del índice.
  final Ajustes? ajustes;
  final String? inicial;
  @override
  State<VentanaAyuda> createState() => _VentanaAyudaState();
}

class _VentanaAyudaState extends State<VentanaAyuda> {
  late TemaAyuda _tema = _porId(widget.inicial) ?? widget.temas.first;
  final _historial = <TemaAyuda>[];
  final _busqueda = TextEditingController();
  final _scroll = ScrollController();
  List<ResultadoAyuda>? _resultados;

  /// Móvil en vertical: un panel cada vez, el índice o el tema (a pantalla completa).
  late bool _verIndice = widget.inicial == null;

  TemaAyuda? _porId(String? id) => widget.temas.where((t) => t.id == id).firstOrNull;

  @override
  void dispose() {
    _busqueda.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _ir(TemaAyuda t, {bool guardar = true}) {
    if (identical(t, _tema)) {
      if (_verIndice) setState(() => _verIndice = false);
      return;
    }
    setState(() {
      _verIndice = false;
      if (guardar) _historial.add(_tema);
      _tema = t;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _irA(String id) {
    final t = _porId(id);
    if (t != null) _ir(t);
  }

  @override
  Widget build(BuildContext context) {
    final tam = MediaQuery.sizeOf(context);
    final cs = Theme.of(context).colorScheme;
    // Móvil: a pantalla completa; en vertical, el índice y el tema por separado.
    final movil = formaPantalla(context) == Forma.movil;
    final unPanel = movil && tam.width < 600;
    final ancho = movil ? tam.width : (tam.width - 48).clamp(320.0, 1100.0);
    final alto = movil ? tam.height : (tam.height - 48).clamp(300.0, 900.0);
    final estrecha = ancho < 700;
    final indice = SizedBox(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: TextField(
              key: const Key('buscar-ayuda'),
              controller: _busqueda,
              decoration: InputDecoration(
                isDense: true,
                prefixIcon: const Icono(Icons.search),
                hintText: tr('Buscar en la ayuda'),
                border: const OutlineInputBorder(),
                suffixIcon: _busqueda.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: tr('Limpiar'),
                        icon: const Icono(Icons.close),
                        onPressed: () => setState(() {
                          _busqueda.clear();
                          _resultados = null;
                        }),
                      ),
              ),
              onChanged: (v) => setState(() => _resultados = v.trim().isEmpty ? null : buscarEnAyuda(widget.temas, v)),
            ),
          ),
          Expanded(
            child: _resultados == null
                ? ListView(
                    children: [
                      for (final t in widget.temas)
                        ListTile(
                          dense: true,
                          selected: identical(t, _tema),
                          selectedTileColor: cs.secondaryContainer,
                          title: Text(t.titulo),
                          onTap: () => _ir(t),
                        ),
                    ],
                  )
                : _resultados!.isEmpty
                ? Padding(padding: EdgeInsets.all(16), child: Text(tr('No se ha encontrado nada.')))
                : ListView(
                    children: [
                      for (final r in _resultados!)
                        ListTile(
                          dense: true,
                          selected: identical(r.tema, _tema),
                          selectedTileColor: cs.secondaryContainer,
                          title: Text(r.tema.titulo),
                          subtitle: Text(r.fragmento, maxLines: 2, overflow: TextOverflow.ellipsis),
                          onTap: () => _ir(r.tema),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
    final tema = Scrollbar(
      controller: _scroll,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: _scroll,
        padding: EdgeInsets.fromLTRB(unPanel ? 16 : 24, 16, unPanel ? 16 : 24, 32),
        // Todo el texto del tema se puede seleccionar arrastrando y copiar (Ctrl+C);
        // Ctrl+A selecciona el tema entero. Los enlaces siguen funcionando con un clic.
        child: SelectionArea(
          // Otro tema empieza sin nada seleccionado (antes se quedaba la selección del anterior).
          key: ValueKey(_tema.id),
          // Al copiar, cada párrafo en su línea (y las celdas de una tabla, con tabuladores).
          child: TextoSeparado(
            child: ContenidoAyuda(tema: _tema, irA: _irA),
          ),
        ),
      ),
    );
    // En el móvil, Atrás desde un tema vuelve al tema anterior y luego al índice.
    final atrasDentro = unPanel && !_verIndice;
    void atras() =>
        _historial.isNotEmpty ? _ir(_historial.removeLast(), guardar: false) : setState(() => _verIndice = true);
    return PopScope(
      canPop: !atrasDentro,
      onPopInvokedWithResult: (hecho, _) {
        if (!hecho && atrasDentro) atras();
      },
      child: Dialog(
        insetPadding: movil ? EdgeInsets.zero : const EdgeInsets.all(24),
        shape: movil ? const RoundedRectangleBorder() : null,
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: ancho,
          height: alto,
          // A pantalla completa en el móvil: que el pie no quede bajo la barra de navegación de Android.
          child: SafeArea(
            top: movil,
            bottom: movil,
            left: movil,
            right: movil,
            child: Column(
              children: [
                Material(
                  color: cs.primary,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 4, 4),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: tr('Atrás'),
                          color: cs.onPrimary,
                          disabledColor: cs.onPrimary.withValues(alpha: 0.35),
                          icon: const Icono(Icons.arrow_back),
                          // En el móvil, si ya no hay adónde volver, cierra la ayuda (como el Atrás del aparato);
                          // antes se quedaba apagada y parecía no hacer nada.
                          onPressed: atrasDentro
                              ? atras
                              : _historial.isNotEmpty
                              ? () => _ir(_historial.removeLast(), guardar: false)
                              : movil
                              ? () => Navigator.of(context).pop()
                              : null,
                        ),
                        const SizedBox(width: 4),
                        Icono(Icons.help_outline, color: cs.onPrimary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            tr('Ayuda de {nombrePrograma}', {'nombrePrograma': nombrePrograma}),
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: cs.onPrimary, fontSize: 16, fontWeight: FontWeight.w500),
                          ),
                        ),
                        if (widget.verTutorial case final ver?)
                          if (unPanel)
                            IconButton(
                              tooltip: tr('Ver el tutorial'),
                              color: cs.onPrimary,
                              icon: const Icono(Icons.tour_outlined),
                              onPressed: () {
                                Navigator.pop(context);
                                ver();
                              },
                            )
                          else
                            TextButton.icon(
                              style: TextButton.styleFrom(foregroundColor: cs.onPrimary),
                              onPressed: () {
                                Navigator.pop(context);
                                ver();
                              },
                              icon: const Icono(Icons.tour_outlined, size: 18),
                              label: Text(tr('Ver el tutorial')),
                            ),
                        if (ayudaTactil)
                          IconButton(
                            tooltip: tr('Guardar el manual en PDF…'),
                            color: cs.onPrimary,
                            icon: const Icono(Icons.picture_as_pdf_outlined),
                            onPressed: () => guardarManualAndroid(context),
                          ),
                        IconButton(
                          tooltip: sinAtajos(context, tr('Cerrar (Esc)')),
                          color: cs.onPrimary,
                          icon: const Icono(Icons.close),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: unPanel
                      ? (_verIndice ? indice : tema)
                      : DosPaneles(
                          ajustes: widget.ajustes,
                          clave: 'ayuda_indice',
                          tamano: estrecha ? 190 : 250,
                          minimo: 150,
                          minimoResto: 200,
                          primero: indice,
                          segundo: tema,
                        ),
                ),
                const Divider(),
                // Estrecha: la versión y el crédito uno debajo del otro, enteros.
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: Flex(
                    direction: unPanel ? Axis.vertical : Axis.horizontal,
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Flexible(
                        fit: unPanel ? FlexFit.loose : FlexFit.tight,
                        child: Text(
                          _versionSegura(),
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                        ),
                      ),
                      Text(
                        tr('Creado por KnX & Claude (Anthropic)'),
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                // Mención de las fuentes de datos (TMDb la pide en sus condiciones, con su logotipo).
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                  child: Row(
                    children: [
                      const LogoTmdb(alto: 12),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          tr('Datos de discos: MusicBrainz. Datos de películas: TMDb. {avisoTmdb}', {
                            'avisoTmdb': avisoTmdb,
                          }),
                          maxLines: unPanel ? 4 : 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _versionSegura() {
    try {
      return Catalogo.version();
    } catch (_) {
      return nombrePrograma;
    }
  }
}

/// Los bloques de un tema, con su formato.
class ContenidoAyuda extends StatefulWidget {
  const ContenidoAyuda({super.key, required this.tema, required this.irA});
  final TemaAyuda tema;
  final void Function(String id) irA;
  @override
  State<ContenidoAyuda> createState() => _ContenidoAyudaState();
}

class _ContenidoAyudaState extends State<ContenidoAyuda> {
  /// Los enlaces del texto: se crean en cada dibujo y se sueltan en el siguiente.
  final _enlaces = <TapGestureRecognizer>[];

  void _soltarEnlaces() {
    for (final r in _enlaces) {
      r.dispose();
    }
    _enlaces.clear();
  }

  TapGestureRecognizer _enlace(VoidCallback alPulsar) {
    final r = TapGestureRecognizer()..onTap = alPulsar;
    _enlaces.add(r);
    return r;
  }

  @override
  void dispose() {
    _soltarEnlaces();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _soltarEnlaces();
    final tema = widget.tema;
    final irA = widget.irA;
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    TextSpan spans(List<Trozo> trozos, TextStyle? base) => TextSpan(
      style: base,
      children: [
        for (final x in trozos)
          if (x.enlace != null)
            // Parte del mismo texto (se selecciona y se copia con él), con la mano al pasar el ratón.
            TextSpan(
              text: x.texto,
              style: TextStyle(color: cs.primary, decoration: TextDecoration.underline),
              mouseCursor: SystemMouseCursors.click,
              recognizer: _enlace(() => irA(x.enlace!)),
            )
          else
            TextSpan(
              text: x.texto,
              style: x.negrita ? const TextStyle(fontWeight: FontWeight.bold) : null,
            ),
      ],
    );
    final hijos = <Widget>[];
    for (final b in tema.bloques) {
      switch (b) {
        case Titulo(:final nivel, :final trozos):
          final estilo = switch (nivel) {
            1 => t.headlineSmall?.copyWith(color: cs.primary),
            2 => t.titleLarge,
            _ => t.titleMedium,
          };
          hijos.add(
            Padding(
              padding: EdgeInsets.only(top: nivel == 1 ? 0 : 18, bottom: 8),
              child: Text.rich(spans(trozos, estilo)),
            ),
          );
        case Parrafo(:final trozos):
          hijos.add(Padding(padding: const EdgeInsets.only(bottom: 10), child: Text.rich(spans(trozos, t.bodyLarge))));
        case Lista(:final elementos):
          hijos.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final e in elementos)
                    Padding(
                      padding: EdgeInsets.only(left: 8.0 + e.nivel * 24, bottom: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 24,
                            child: Text(
                              e.numero != null ? '${e.numero}.' : (e.nivel == 0 ? '•' : '◦'),
                              style: t.bodyLarge,
                            ),
                          ),
                          Expanded(child: Text.rich(spans(e.trozos, t.bodyLarge))),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          );
        case Tabla(:final filas):
          hijos.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Table(
                border: TableBorder.all(color: cs.outlineVariant),
                columnWidths: const {0: IntrinsicColumnWidth(flex: 1), 1: FlexColumnWidth(2)},
                children: [
                  for (var i = 0; i < filas.length; i++)
                    TableRow(
                      decoration: i == 0 ? BoxDecoration(color: cs.secondaryContainer) : null,
                      children: [
                        for (final c in filas[i])
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            child: Text.rich(
                              spans(c, i == 0 ? t.bodyLarge?.copyWith(fontWeight: FontWeight.bold) : t.bodyLarge),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          );
        case Imagen(:final ruta, :final pie):
          hijos.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: DecoratedBox(
                      decoration: BoxDecoration(border: Border.all(color: cs.outlineVariant)),
                      child: Image.asset(
                        '$carpetaAyuda$ruta',
                        // Si falta la captura en inglés, la de castellano.
                        errorBuilder: (_, _, _) =>
                            Image.asset('assets/ayuda/$ruta', errorBuilder: (_, _, _) => const SizedBox.shrink()),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(pie, style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                ],
              ),
            ),
          );
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: hijos);
  }
}

/// Nombre del manual para Android en el idioma de ahora. La compilación de la APK lo crea con
/// `dart run tool/manual_pdf.dart --android` y lo mete en assets/manual (no está en el repositorio).
String get nombreManualAndroid =>
    idiomaActual == Idioma.en ? 'TotalTeca 2026 Manual for Android.pdf' : 'Manual de TotalTeca 2026 para Android.pdf';

/// «Guardar el manual en PDF…» de la ayuda de Android: copia el manual que va dentro de la APK donde se elija
/// (Descargas, Google Drive…), para leerlo o imprimirlo con cualquier lector de PDF.
Future<void> guardarManualAndroid(BuildContext context) async {
  final avisos = ScaffoldMessenger.maybeOf(context);
  ByteData? datos;
  try {
    datos = await rootBundle.load('assets/manual/$nombreManualAndroid');
  } catch (_) {
    datos = null;
  }
  if (datos == null) {
    avisos?.showSnackBar(
      SnackBar(
        content: Text(
          tr(
            'Esta versión no lleva el manual en PDF. Puedes descargarlo de la página de TotalTeca en GitHub (Releases).',
          ),
        ),
      ),
    );
    return;
  }
  final r = await dondeGuardar(
    acceptedTypeGroups: [
      XTypeGroup(label: 'PDF', extensions: ['pdf']),
    ],
    suggestedName: nombreManualAndroid,
    confirmButtonText: tr('Guardar'),
  );
  if (r == null) return;
  try {
    await File(r.path).writeAsBytes(datos.buffer.asUint8List(datos.offsetInBytes, datos.lengthInBytes), flush: true);
    await devolverAlOriginal(r.path);
    avisos?.showSnackBar(SnackBar(content: Text(tr('Manual guardado en {lugar}.', {'lugar': lugarVisible(r.path)}))));
  } catch (e) {
    avisos?.showSnackBar(SnackBar(content: Text(tr('No se ha podido guardar el manual: {e}', {'e': e}))));
  }
}
