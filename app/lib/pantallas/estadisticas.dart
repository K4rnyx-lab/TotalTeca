// TotalTeca 2026 – pantalla Estadísticas del catálogo activo: totales arriba y gráficos por tipo
// de archivo, extensión, soporte, grupo y año, y las unidades más grandes. Todo se calcula en el
// núcleo con consultas agregadas (tt_stats_detail), así que vale para catálogos muy grandes.
//
// Gráficos dibujados con CustomPaint (sin bibliotecas). Colores de las categorías: paleta
// categórica comprobada para daltonismo, con un tono para el tema claro y otro para el oscuro.
// Al pasar el ratón por una barra sale el valor exacto.

import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:totalteca/pantallas/dialogo_movible.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../estado.dart';
import '../main.dart' show tema;
import '../nucleo/estadisticas.dart';
import '../util/ayuda_raton.dart';
import '../util/formato.dart';
import '../util/tactil.dart' show esTactil;
import 'acciones.dart';
import 'adaptable.dart';
import 'campo_archivos.dart';
import 'iconos.dart';
import 'informes.dart' show FilaFormatos, avisarInformeCreado, elegirDestinoInforme;
import 'emoji.dart';
import '../idioma/idioma.dart';

/// Colores de las 7 categorías, en el orden de [categoriasEstadisticas] (claro, oscuro).
const _coloresCategoria = <(int, int)>[
  (0xFF257DE0, 0xFF338CED), // vídeo: azul
  (0xFFF47230, 0xFFE76624), // audio: naranja
  (0xFF00B894, 0xFF00A888), // imágenes: aguamarina
  (0xFFF2A600, 0xFFD28E05), // documentos: amarillo
  (0xFFEE7FAC, 0xFFE24D8B), // comprimidos: rosa
  (0xFF008A17, 0xFF0AAC23), // programas: verde
  (0xFF6A4CE2, 0xFF9887EF), // otros: violeta
];

Color colorCategoria(BuildContext context, int i) {
  final c = _coloresCategoria[i % _coloresCategoria.length];
  return Color(Theme.of(context).brightness == Brightness.dark ? c.$2 : c.$1);
}

class VistaEstadisticas extends StatefulWidget {
  const VistaEstadisticas({super.key, required this.estado, this.datos});
  final EstadoApp estado;

  /// Datos ya calculados (pruebas); si no, se piden al núcleo al abrir la pantalla.
  final EstadisticasDetalle? datos;

  @override
  State<VistaEstadisticas> createState() => _VistaEstadisticasState();
}

class _VistaEstadisticasState extends State<VistaEstadisticas> {
  EstadoApp get e => widget.estado;
  SesionCatalogo get s => e.sesion;
  final _scroll = ScrollController();
  late final _archivos = TextEditingController(text: s.archivosEstadisticas);
  String? _error;

  @override
  void initState() {
    super.initState();
    // No se calcula nada sin pedirlo (decisión del usuario): solo con «Calcular». Lo calculado se queda
    // (aunque se cambie de módulo) hasta «Limpiar» o volver a calcular.
    if (widget.datos != null) s.estadisticasDetalle = widget.datos;
  }

  @override
  void dispose() {
    _scroll.dispose();
    _archivos.dispose();
    super.dispose();
  }

  /// Lo calculado ya no coincide con el catálogo (ha cambiado desde entonces).
  bool get _desfasadas {
    final d = s.estadisticasDetalle;
    final b = e.estadisticas;
    // Con filtro de archivos, lo calculado no da los totales del catálogo: se compara con los que tenía.
    final a = s.baseEstadisticas;
    if (d == null) return true;
    if (a != null) {
      return a.archivos != b.archivos ||
          a.bytes != b.bytes ||
          a.unidades != b.unidades ||
          a.grupos != b.grupos ||
          a.carpetas != b.carpetas;
    }
    return d.archivos != b.archivos ||
        d.bytes != b.bytes ||
        d.unidades != b.unidades ||
        d.grupos != b.grupos ||
        d.carpetas != b.carpetas;
  }

  /// Lo escrito en «Qué archivos» no es con lo que se calculó lo que se ve.
  bool get _otroFiltro => _archivos.text.trim() != s.archivosCalculados;

  Future<void> _calcular() async {
    final c = e.catalogo;
    if (c == null || !mounted) return;
    try {
      final archivos = _archivos.text.trim();
      final base = e.estadisticas;
      final d = await e.enTarea(tr('Calculando las estadísticas…'), () => c.estadisticasDetalle(archivos: archivos));
      if (!mounted) return;
      setState(() {
        s.estadisticasDetalle = d;
        s.archivosEstadisticas = archivos;
        s.archivosCalculados = archivos;
        s.baseEstadisticas = base;
        _error = null;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() => _error = '$err');
    }
  }

  int get _apartados => e.ajustes.apartadosEstadisticas;

  String _nombresApartados() {
    final l = [
      for (final a in ApartadoEstadisticas.values)
        if (a.en(_apartados)) a.nombre.toLowerCase(),
    ];
    if (l.length == ApartadoEstadisticas.values.length) return 'todos';
    return l.length == 1 ? l.first : '${l.take(l.length - 1).join(', ')} y ${l.last}';
  }

  /// Tras «Desmarcar todos»: lo que se va marcando (aún sin guardar mientras no haya ninguno). La pantalla sigue
  /// con los apartados de antes hasta que se marca el primero (pedido por el usuario el 24/12/2026).
  int? _eligiendo;

  void _cambiarApartado(ApartadoEstadisticas a, bool si) {
    final base = _eligiendo ?? _apartados;
    final nuevo = si ? base | a.bit : base & ~a.bit;
    if (_eligiendo != null) {
      setState(() => _eligiendo = nuevo == 0 ? 0 : null);
      if (nuevo == 0) return;
    }
    if (nuevo == 0) return; // siempre queda alguno
    setState(() => e.ajustes.apartadosEstadisticas = nuevo);
    e.ajustes.guardar();
  }

  /// Casillas para elegir qué apartados se ven (y salen en el informe).
  Widget _elegirApartados(BuildContext context) {
    final marcados = _eligiendo ?? _apartados;
    final solo = _eligiendo == null && ApartadoEstadisticas.values.where((a) => a.en(marcados)).length == 1;
    final todos = ApartadoEstadisticas.values.every((a) => a.en(marcados));
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          AyudaRaton(
            mensaje: tr(
              'Marca los apartados que quieres ver. Los mismos salen en el informe. Siempre queda al menos uno.',
            ),
            child: Text(tr('Apartados:'), style: Theme.of(context).textTheme.titleSmall),
          ),
          for (final a in ApartadoEstadisticas.values)
            FilterChip(
              label: Text(a.nombre),
              selected: a.en(marcados),
              // En táctil sin la ✓: al marcar o desmarcar uno cambiaba de ancho y movía a los demás de fila.
              showCheckmark: !esTactil(context),
              // El último marcado no se puede quitar.
              onSelected: solo && a.en(marcados) ? null : (v) => _cambiarApartado(a, v),
            ),
          AyudaRaton(
            mensaje: todos
                ? tr('Quitar todas las marcas para elegir desde cero (la pantalla no cambia hasta que marques uno)')
                : tr('Marcar todos los apartados'),
            child: TextButton(
              key: const ValueKey('apartados-todos'),
              onPressed: () {
                if (todos) {
                  setState(() => _eligiendo = 0);
                } else {
                  setState(() {
                    _eligiendo = null;
                    e.ajustes.apartadosEstadisticas = ApartadoEstadisticas.values.fold(0, (m, a) => m | a.bit);
                  });
                  e.ajustes.guardar();
                }
              },
              child: Text(todos ? tr('Desmarcar todos') : tr('Marcar todos')),
            ),
          ),
          if (_eligiendo == 0)
            Text(tr('Marca los que quieras ver.'), style: TextStyle(color: Theme.of(context).colorScheme.primary)),
        ],
      ),
    );
  }

  Future<void> _crearInforme() async {
    final c = e.catalogo;
    if (c == null) return;
    var formato = s.formatoInformeEstadisticas;
    final crear = await mostrarDialogo<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, ponerEstado) => AlertDialog(
          scrollable: true,
          icon: const Icono(Icons.summarize_outlined),
          title: Text(tr('Informe de estadísticas')),
          content: SizedBox(
            width: 520,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(
                    'Salen los apartados marcados en la pantalla ({x}), con sus cifras y '
                    'porcentajes, ordenados por {x2} '
                    'como en la pantalla.',
                    {
                      'x': _nombresApartados(),
                      'x2': s.medidaEstadisticas == Medida.archivos ? tr('número de archivos') : tr('tamaño'),
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  tr(
                    'Gráficos: Word, LibreOffice Writer, RTF y Página web llevan los mismos gráficos de la pantalla '
                    '(el anillo, las barras y las columnas de los años) debajo del título de cada apartado. Texto '
                    'lleva una barra hecha con caracteres en cada fila. Excel, LibreOffice Calc y CSV llevan solo '
                    'las cifras, para poder trabajar con ellas.',
                  ),
                  style: TextStyle(color: Theme.of(d).colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 16),
                Text(tr('Formato'), style: Theme.of(d).textTheme.titleSmall),
                const SizedBox(height: 8),
                FilaFormatos(formato: formato, alCambiar: (k) => ponerEstado(() => formato = k)),
                const SizedBox(height: 8),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: e.ajustes.abrirInforme,
                  onChanged: (v) => ponerEstado(
                    () => e.ajustes
                      ..abrirInforme = v ?? true
                      ..guardar(),
                  ),
                  title: Text(tr('Abrir el informe al terminar')),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr('Cancelar'))),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(tr('Crear informe…'))),
          ],
        ),
      ),
    );
    if (crear != true || !mounted) return;
    s.formatoInformeEstadisticas = formato;
    final ruta = await elegirDestinoInforme(e, tr('{nombre} - Estadísticas', {'nombre': c.nombre}), formato);
    if (ruta == null || !mounted) return;
    final d = s.estadisticasDetalle;
    final m = s.medidaEstadisticas;
    Directory? temporal;
    try {
      // Los gráficos, dibujados igual que en pantalla, para los formatos que llevan imágenes.
      var graficos = '';
      if (d != null && formatosConGraficos.contains(formato)) {
        temporal = Directory.systemTemp.createTempSync('tt_graficos_');
        graficos = await dibujarGraficosEstadisticas(context, d, m, _apartados, temporal);
        if (!mounted) return;
      }
      await e.enTarea(
        tr('Creando el informe de estadísticas…'),
        () => c.informeEstadisticas(
          formato,
          ruta,
          apartados: _apartados,
          porArchivos: m == Medida.archivos,
          graficos: graficos,
          archivos: s.archivosCalculados,
        ),
      );
    } catch (err) {
      if (mounted) await mostrarError(context, err);
      return;
    } finally {
      try {
        temporal?.deleteSync(recursive: true);
      } catch (_) {}
    }
    if (mounted) await avisarInformeCreado(context, e, ruta, abrir: e.ajustes.abrirInforme);
  }

  @override
  Widget build(BuildContext context) {
    final d = s.estadisticasDetalle;
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final libre = e.tarea == null;
    final m = s.medidaEstadisticas;
    final nombre = e.catalogo?.nombre ?? '';
    // Móvil en horizontal: si no cabe, toda la pantalla se desplaza (la lista de gráficos guarda unos 200 px).
    return AltoMinimo(minimo: 560, child: _pantalla(context, d, cs, t, libre, m, nombre));
  }

  Widget _pantalla(
    BuildContext context,
    EstadisticasDetalle? d,
    ColorScheme cs,
    TextTheme t,
    bool libre,
    Medida m,
    String nombre,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                nombre.isEmpty ? tr('Estadísticas') : tr('Estadísticas de «{nombre}»', {'nombre': nombre}),
                style: t.titleLarge,
              ),
              if (d != null && s.archivosCalculados.isNotEmpty)
                Chip(
                  avatar: const Icono(Icons.filter_alt_outlined, size: 18),
                  label: Text(tr('Solo: {archivosCalculados}', {'archivosCalculados': s.archivosCalculados})),
                ),
              SegmentedButton<Medida>(
                segments: [
                  ButtonSegment(value: Medida.archivos, icon: Icono(Icons.numbers), label: Text(tr('Archivos'))),
                  ButtonSegment(value: Medida.tamano, icon: Icono(Icons.data_usage), label: Text(tr('Tamaño'))),
                ],
                selected: {m},
                onSelectionChanged: (v) => setState(() => s.medidaEstadisticas = v.first),
              ),
            ],
          ),
        ),
        _elegirApartados(context),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Text(tr('Qué archivos:'), style: t.titleSmall),
              ),
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: CampoArchivos(
                    compacto: true,
                    controlador: _archivos,
                    alPulsarIntro: libre && e.catalogo != null ? _calcular : null,
                    alCambiar: (v) => setState(() => s.archivosEstadisticas = v.trim()),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (d != null && _otroFiltro && libre)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              s.archivosCalculados.isEmpty
                  ? tr(
                      'Lo que se ve es de todos los archivos: pulsa «Volver a calcular» para ver solo los que has escrito.',
                    )
                  : tr(
                      'Lo que se ve es solo de «{archivosCalculados}»: pulsa «Volver a calcular» para aplicar lo escrito.',
                      {'archivosCalculados': s.archivosCalculados},
                    ),
              style: TextStyle(color: cs.tertiary),
            ),
          ),
        if (d != null && _desfasadas && libre)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              tr('El catálogo ha cambiado desde que se calcularon: pulsa «Volver a calcular» para ponerlas al día.'),
              style: TextStyle(color: cs.tertiary),
            ),
          ),
        Expanded(
          child: d == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      _error ??
                          (libre
                              ? tr(
                                  'Pulsa «Calcular» para ver las estadísticas de «{nombre}»: totales, tipos de archivo, '
                                  'extensiones, soportes, grupos, años y las unidades más grandes.',
                                  {'nombre': nombre},
                                )
                              : tr('Calculando las estadísticas…')),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: _error == null ? cs.onSurfaceVariant : cs.error),
                    ),
                  ),
                )
              : Scrollbar(
                  controller: _scroll,
                  thumbVisibility: true,
                  child: SingleChildScrollView(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    child: _contenido(context, d, m),
                  ),
                ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.all(12),
          child: BarraAdaptable(
            ocultable: true,
            principal: Text(
              tr(
                'Pasa el ratón por una barra para ver su valor exacto. Tamaños en unidades decimales '
                '(1 GB = 1000 MB).',
              ),
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
            acciones: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(120, 48)),
                onPressed: libre && e.catalogo != null ? _calcular : null,
                icon: Icono(d == null ? Icons.play_arrow : Icons.refresh),
                label: Text(d == null ? tr('Calcular') : tr('Volver a calcular')),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(120, 48)),
                onPressed: libre && d != null
                    ? () => setState(() {
                        s.estadisticasDetalle = null;
                        _error = null;
                      })
                    : null,
                icon: const Icono(Icons.cleaning_services_outlined),
                label: Text(tr('Limpiar')),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(120, 48)),
                onPressed: libre && d != null && e.catalogo != null ? _crearInforme : null,
                icon: const Icono(Icons.summarize_outlined),
                label: Text(tr('Crear informe…')),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(120, 48)),
                onPressed: e.verCatalogo,
                icon: const Icono(Icons.close),
                label: Text(tr('Cerrar')),
              ),
            ],
            anchoMinimo: 900,
          ),
        ),
      ],
    );
  }

  Widget _contenido(BuildContext context, EstadisticasDetalle d, Medida m) {
    final cs = Theme.of(context).colorScheme;
    final tarjetas = piezaEstadisticas(context, ApartadoEstadisticas.totales, d, m);
    if (d.archivos == 0 && d.unidades == 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          tarjetas,
          const SizedBox(height: 32),
          Text(
            tr('El catálogo está vacío: añade unidades para ver sus estadísticas.'),
            style: TextStyle(color: cs.onSurfaceVariant),
          ),
        ],
      );
    }
    final ap = _apartados;
    final paneles = <Widget>[
      for (final a in ApartadoEstadisticas.values)
        if (a != ApartadoEstadisticas.totales && a.en(ap)) piezaEstadisticas(context, a, d, m),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (ApartadoEstadisticas.totales.en(ap)) ...[tarjetas, const SizedBox(height: 16)],
        LayoutBuilder(
          builder: (context, c) {
            // Dos columnas en pantallas anchas; una en las estrechas.
            if (c.maxWidth < 900) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final p in paneles) ...[p, const SizedBox(height: 16)],
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < paneles.length; i += 2) ...[
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: paneles[i]),
                        const SizedBox(width: 16),
                        Expanded(child: i + 1 < paneles.length ? paneles[i + 1] : const SizedBox()),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Un apartado de Estadísticas tal como se ve en pantalla: las tarjetas de los totales o el panel con su gráfico.
/// Se usa en la pantalla y para dibujar los gráficos de los informes.
Widget piezaEstadisticas(BuildContext context, ApartadoEstadisticas a, EstadisticasDetalle d, Medida m) {
  final principal = Theme.of(context).colorScheme.primary;
  List<Barra> ordenar(List<Barra> l) => [...l]..sort((x, z) => z.valor(m).compareTo(x.valor(m)));
  return switch (a) {
    ApartadoEstadisticas.totales => Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _Tarjeta(icono: Icons.folder_special_outlined, titulo: tr('Grupos'), valor: miles(d.grupos)),
        _Tarjeta(icono: Icons.storage_outlined, titulo: tr('Unidades'), valor: miles(d.unidades)),
        _Tarjeta(icono: Icons.folder_outlined, titulo: tr('Carpetas'), valor: miles(d.carpetas)),
        _Tarjeta(icono: Icons.insert_drive_file_outlined, titulo: tr('Archivos'), valor: miles(d.archivos)),
        _Tarjeta(
          icono: Icons.data_usage,
          titulo: tr('Tamaño total'),
          valor: tamanoLegible(d.bytes),
          ayuda: '${miles(d.bytes)} bytes',
        ),
      ],
    ),
    ApartadoEstadisticas.tipos => _Panel(
      titulo: tr('Por tipo de archivo'),
      child: _Categorias(datos: d, medida: m),
    ),
    ApartadoEstadisticas.extensiones => _Panel(
      titulo: m == Medida.tamano ? tr('Extensiones con más tamaño') : tr('Extensiones con más archivos'),
      child: _Barras(
        datos: d,
        medida: m,
        color: principal,
        filas: [
          for (final b in d.extensionesPor(m))
            _DatoBarra(nombreExtension(b.clave), b, icono: Icons.insert_drive_file_outlined),
        ],
      ),
    ),
    ApartadoEstadisticas.soportes => _Panel(
      titulo: tr('Por soporte'),
      child: _Barras(
        datos: d,
        medida: m,
        color: principal,
        filas: [
          for (final b in ordenar(d.soportes))
            _DatoBarra(
              nombreSoporte(b.bluray ? soporteBluRay : b.id),
              b,
              icono: iconoSoporte(b.bluray ? soporteBluRay : b.id),
              colorIcono: colorSoporte(context, b.bluray ? soporteBluRay : b.id),
              detalle: cuenta(b.unidades, 'unidad', 'unidades'),
            ),
        ],
      ),
    ),
    ApartadoEstadisticas.grupos => _Panel(
      titulo: tr('Por grupo'),
      child: _Barras(
        datos: d,
        medida: m,
        color: principal,
        maximo: 15,
        filas: [
          for (final b in ordenar(d.porGrupo))
            _DatoBarra(
              b.clave,
              b,
              icono: b.id == 0 ? Icons.folder_off_outlined : Icons.folder_special_outlined,
              detalle: cuenta(b.unidades, 'unidad', 'unidades'),
            ),
        ],
      ),
    ),
    ApartadoEstadisticas.anios => _Panel(
      titulo: tr('Por año de modificación'),
      child: _Anios(datos: d, medida: m, color: principal),
    ),
    ApartadoEstadisticas.mayores => _Panel(
      titulo: tr('Unidades más grandes'),
      child: _Mayores(datos: d, color: principal),
    ),
  };
}

/// Formatos de informe que llevan los gráficos de la pantalla como imágenes.
const formatosConGraficos = {'docx', 'odt', 'rtf', 'html'};

/// Dibuja el gráfico de cada apartado de [apartados] igual que en pantalla (tema claro, 680 puntos de ancho, al
/// doble de resolución) como PNG en [carpeta]. Devuelve las líneas para `informeEstadisticas(graficos: …)`.
Future<String> dibujarGraficosEstadisticas(
  BuildContext context,
  EstadisticasDetalle d,
  Medida m,
  int apartados,
  Directory carpeta,
) async {
  final overlay = Overlay.of(context, rootOverlay: true);
  final lineas = StringBuffer();
  for (final a in ApartadoEstadisticas.values) {
    if (!a.en(apartados)) continue;
    final clave = GlobalKey();
    // Fuera de la vista (no se ve en la ventana), pero se pinta y se puede copiar como imagen.
    final entrada = OverlayEntry(
      builder: (_) => Positioned(
        left: -20000,
        top: 0,
        width: 680,
        child: Theme(
          data: tema(Brightness.light),
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
            child: RepaintBoundary(
              key: clave,
              child: Material(
                color: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Builder(builder: (c) => piezaEstadisticas(c, a, d, m)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    overlay.insert(entrada);
    try {
      await WidgetsBinding.instance.endOfFrame;
      final caja = clave.currentContext?.findRenderObject();
      if (caja is! RenderRepaintBoundary) continue;
      final imagen = await caja.toImage(pixelRatio: 2);
      final datos = await imagen.toByteData(format: ui.ImageByteFormat.png);
      if (datos == null) continue;
      final f = File(p.join(carpeta.path, 'grafico_${a.bit}.png'))..writeAsBytesSync(datos.buffer.asUint8List());
      lineas.writeln('${a.bit}\t${imagen.width}\t${imagen.height}\t${f.path}');
      imagen.dispose();
    } finally {
      entrada.remove();
    }
  }
  return lineas.toString();
}

// --- piezas -------------------------------------------------------------------

class _Tarjeta extends StatelessWidget {
  const _Tarjeta({required this.icono, required this.titulo, required this.valor, this.ayuda = ''});
  final IconData icono;
  final String titulo, valor, ayuda;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final tarjeta = Container(
      width: 180,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Row(
        children: [
          Icono(icono, color: cs.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(valor, style: t.titleLarge, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
    return ayuda.isEmpty ? tarjeta : AyudaRaton(mensaje: ayuda, child: tarjeta);
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.titulo, required this.child});
  final String titulo;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(titulo, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _DatoBarra {
  const _DatoBarra(this.nombre, this.barra, {this.icono, this.colorIcono, this.detalle = ''});
  final String nombre;
  final Barra barra;
  final IconData? icono;
  final Color? colorIcono;
  final String detalle;
}

/// Barras horizontales: nombre, barra (largo según el mayor), valor y porcentaje del total.
class _Barras extends StatelessWidget {
  const _Barras({required this.datos, required this.medida, required this.color, required this.filas, this.maximo = 0});
  final EstadisticasDetalle datos;
  final Medida medida;
  final Color color;
  final List<_DatoBarra> filas;

  /// Cuántas filas como mucho (0 = todas); las demás se resumen en una línea.
  final int maximo;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (filas.isEmpty) return Text(tr('Nada que mostrar.'), style: TextStyle(color: cs.onSurfaceVariant));
    final vistas = maximo > 0 && filas.length > maximo ? filas.take(maximo).toList() : filas;
    final mayor = vistas.map((f) => f.barra.valor(medida)).fold(0, math.max);
    final total = datos.total(medida);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final f in vistas)
          _FilaBarra(
            nombre: f.nombre,
            icono: f.icono,
            colorIcono: f.colorIcono,
            fraccion: fraccion(f.barra.valor(medida), mayor),
            color: color,
            valor: valorLegible(f.barra.valor(medida), medida),
            porcentaje: porcentaje(f.barra.valor(medida), total),
            ayuda: ayudaBarra(f.detalle.isEmpty ? f.nombre : '${f.nombre} · ${f.detalle}', f.barra, datos),
          ),
        if (vistas.length < filas.length)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              tr('Y {x} más (están todos en el informe).', {'x': miles(filas.length - vistas.length)}),
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
          ),
      ],
    );
  }
}

class _FilaBarra extends StatefulWidget {
  const _FilaBarra({
    required this.nombre,
    required this.fraccion,
    required this.color,
    required this.valor,
    required this.porcentaje,
    required this.ayuda,
    this.icono,
    this.colorIcono,
  });
  final String nombre, valor, porcentaje, ayuda;
  final double fraccion;
  final Color color;
  final IconData? icono;
  final Color? colorIcono;

  @override
  State<_FilaBarra> createState() => _FilaBarraState();
}

class _FilaBarraState extends State<_FilaBarra> {
  bool _encima = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AyudaRaton(
      mensaje: widget.ayuda,
      espera: const Duration(milliseconds: 300),
      child: MouseRegion(
        onEnter: (_) => setState(() => _encima = true),
        onExit: (_) => setState(() => _encima = false),
        child: Container(
          height: 26,
          color: _encima ? cs.onSurface.withValues(alpha: 0.06) : null,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              if (widget.icono != null) ...[
                Icono(widget.icono, size: 16, color: widget.colorIcono ?? cs.onSurfaceVariant),
                const SizedBox(width: 6),
              ],
              SizedBox(width: 130, child: Text(widget.nombre, overflow: TextOverflow.ellipsis, maxLines: 1)),
              const SizedBox(width: 8),
              Expanded(
                child: CustomPaint(
                  size: const Size.fromHeight(14),
                  painter: _PintorBarra(widget.fraccion, widget.color, cs.surfaceContainerHighest),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 110,
                child: Text(widget.valor, textAlign: TextAlign.right, overflow: TextOverflow.ellipsis),
              ),
              SizedBox(
                width: 70,
                child: Text(
                  widget.porcentaje,
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.fade,
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Barra horizontal fina con el extremo de datos redondeado, sobre una pista suave.
class _PintorBarra extends CustomPainter {
  _PintorBarra(this.fraccion, this.color, this.pista);
  final double fraccion;
  final Color color, pista;

  @override
  void paint(Canvas canvas, Size size) {
    final alto = math.min(size.height, 12.0);
    final y = (size.height - alto) / 2;
    final r = Radius.circular(alto / 3);
    canvas.drawRRect(RRect.fromLTRBR(0, y, size.width, y + alto, r), Paint()..color = pista);
    if (fraccion <= 0) return;
    // Lo que no es cero se ve siempre (al menos 2 px).
    final ancho = math.max(2.0, size.width * fraccion);
    canvas.drawRRect(
      RRect.fromLTRBAndCorners(0, y, ancho, y + alto, topRight: r, bottomRight: r),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_PintorBarra o) => o.fraccion != fraccion || o.color != color || o.pista != pista;
}

/// Anillo por categoría y, al lado, la leyenda con valores y porcentajes. Al pasar el ratón por el
/// anillo o por la leyenda, la categoría se resalta y su valor sale en el centro.
class _Categorias extends StatefulWidget {
  const _Categorias({required this.datos, required this.medida});
  final EstadisticasDetalle datos;
  final Medida medida;

  @override
  State<_Categorias> createState() => _CategoriasState();
}

class _CategoriasState extends State<_Categorias> {
  int? _resaltada;

  @override
  Widget build(BuildContext context) {
    final d = widget.datos;
    final m = widget.medida;
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final cats = [
      for (final (k, _) in categoriasEstadisticas) d.categorias.firstWhere((b) => b.clave == k, orElse: () => Barra(k)),
    ];
    final valores = [for (final c in cats) c.valor(m)];
    final colores = [for (var i = 0; i < cats.length; i++) colorCategoria(context, i)];
    final total = d.total(m);
    final r = _resaltada;
    final centroTitulo = r == null ? tr('Total') : nombreCategoria(cats[r].clave);
    final centroValor = valorLegible(r == null ? total : valores[r], m);
    final centroPct = r == null ? '' : porcentaje(valores[r], total);
    const lado = 190.0;
    final anillo = SizedBox(
      key: const ValueKey('anillo'),
      width: lado,
      height: lado,
      child: MouseRegion(
        onHover: (ev) => setState(() => _resaltada = _segmentoEn(ev.localPosition, lado, valores)),
        onExit: (_) => setState(() => _resaltada = null),
        child: Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: const Size(lado, lado),
              painter: _PintorAnillo(valores, colores, cs.surface, cs.surfaceContainerHighest, r),
            ),
            SizedBox(
              width: lado * 0.55,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(centroTitulo, style: t.bodySmall, textAlign: TextAlign.center, maxLines: 1),
                  FittedBox(child: Text(centroValor, style: t.titleMedium, maxLines: 1)),
                  if (centroPct.isNotEmpty) Text(centroPct, style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    final leyenda = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < cats.length; i++)
          AyudaRaton(
            mensaje: ayudaBarra(nombreCategoria(cats[i].clave), cats[i], d),
            espera: const Duration(milliseconds: 300),
            child: MouseRegion(
              onEnter: (_) => setState(() => _resaltada = i),
              onExit: (_) => setState(() => _resaltada = null),
              child: Container(
                height: 26,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                color: r == i ? cs.onSurface.withValues(alpha: 0.06) : null,
                child: Row(
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(color: colores[i], borderRadius: BorderRadius.circular(3)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(nombreCategoria(cats[i].clave), overflow: TextOverflow.ellipsis)),
                    Text(valorLegible(valores[i], m)),
                    SizedBox(
                      width: 70,
                      child: Text(
                        porcentaje(valores[i], total),
                        textAlign: TextAlign.right,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.fade,
                        style: TextStyle(color: cs.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
    return Wrap(
      spacing: 16,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        anillo,
        ConstrainedBox(constraints: const BoxConstraints(minWidth: 260, maxWidth: 360), child: leyenda),
      ],
    );
  }

  /// Segmento del anillo bajo el ratón (null fuera del anillo).
  static int? _segmentoEn(Offset p, double lado, List<int> valores) {
    final c = Offset(lado / 2, lado / 2);
    final v = p - c;
    final radio = v.distance;
    if (radio > lado / 2 || radio < lado / 2 * 0.62) return null;
    final total = valores.fold(0, (a, b) => a + b);
    if (total <= 0) return null;
    // Ángulo desde las 12 en punto, en el sentido de las agujas del reloj.
    var a = math.atan2(v.dy, v.dx) + math.pi / 2;
    if (a < 0) a += 2 * math.pi;
    var acumulado = 0.0;
    for (var i = 0; i < valores.length; i++) {
      acumulado += valores[i] / total * 2 * math.pi;
      if (a <= acumulado && valores[i] > 0) return i;
    }
    return null;
  }
}

class _PintorAnillo extends CustomPainter {
  _PintorAnillo(this.valores, this.colores, this.fondo, this.vacio, this.resaltada);
  final List<int> valores;
  final List<Color> colores;
  final Color fondo, vacio;
  final int? resaltada;

  @override
  void paint(Canvas canvas, Size size) {
    final centro = size.center(Offset.zero);
    final grosor = size.width / 2 * 0.34;
    final radio = size.width / 2 - grosor / 2 - 3;
    final total = valores.fold(0, (a, b) => a + b);
    final pincel = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = grosor;
    if (total <= 0) {
      canvas.drawCircle(centro, radio, pincel..color = vacio);
      return;
    }
    var inicio = -math.pi / 2;
    final rect = Rect.fromCircle(center: centro, radius: radio);
    final separacion = Paint()
      ..color = fondo
      ..strokeWidth = 2;
    final presentes = valores.where((v) => v > 0).length;
    for (var i = 0; i < valores.length; i++) {
      if (valores[i] <= 0) continue;
      final barrido = valores[i] / total * 2 * math.pi;
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = resaltada == i ? grosor + 6 : grosor
        ..color = resaltada == null || resaltada == i ? colores[i] : colores[i].withValues(alpha: 0.45);
      canvas.drawArc(rect, inicio, barrido, false, p);
      // Separación de 2 px entre segmentos, del color del fondo.
      if (presentes > 1) {
        final dentro = radio - grosor / 2 - 4, fuera = radio + grosor / 2 + 4;
        canvas.drawLine(
          centro + Offset(math.cos(inicio), math.sin(inicio)) * dentro,
          centro + Offset(math.cos(inicio), math.sin(inicio)) * fuera,
          separacion,
        );
      }
      inicio += barrido;
    }
  }

  @override
  bool shouldRepaint(_PintorAnillo o) =>
      o.resaltada != resaltada || o.fondo != fondo || o.valores.join(',') != valores.join(',') || o.colores != colores;
}

/// Columnas por año (de más antiguo a más nuevo); los archivos sin fecha se indican debajo.
class _Anios extends StatelessWidget {
  const _Anios({required this.datos, required this.medida, required this.color});
  final EstadisticasDetalle datos;
  final Medida medida;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final anios = datos.aniosConFecha;
    final sin = datos.sinFecha;
    final mayor = anios.map((a) => a.valor(medida)).fold(0, math.max);
    // Con muchos años, solo se rotulan algunos (uno de cada [paso]) para que no se pisen.
    final paso = math.max(1, (anios.length / 12).ceil());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (anios.isEmpty)
          Text(tr('Ningún archivo tiene fecha.'), style: TextStyle(color: cs.onSurfaceVariant))
        else
          SizedBox(
            height: 200,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < anios.length; i++)
                  Expanded(
                    child: AyudaRaton(
                      mensaje: ayudaBarra(tr('Año {x}', {'x': anios[i].id}), anios[i], datos),
                      espera: const Duration(milliseconds: 300),
                      child: _Columna(
                        fraccion: fraccion(anios[i].valor(medida), mayor),
                        color: color,
                        rotulo: i % paso == 0 || i == anios.length - 1 ? '${anios[i].id}' : '',
                      ),
                    ),
                  ),
              ],
            ),
          ),
        if (anios.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              tr('Máximo: {x} en un año.', {'x': valorLegible(mayor, medida)}),
              style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
          ),
        if (sin != null && sin.archivos > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              tr(
                'Sin fecha: {x} ({bytes}), '
                'por ejemplo los importados de CD Bank.',
                {'x': cuenta(sin.archivos, 'archivo', 'archivos'), 'bytes': tamanoLegible(sin.bytes)},
              ),
              style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
          ),
      ],
    );
  }
}

class _Columna extends StatefulWidget {
  const _Columna({required this.fraccion, required this.color, required this.rotulo});
  final double fraccion;
  final Color color;
  final String rotulo;

  @override
  State<_Columna> createState() => _ColumnaState();
}

class _ColumnaState extends State<_Columna> {
  bool _encima = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return MouseRegion(
      onEnter: (_) => setState(() => _encima = true),
      onExit: (_) => setState(() => _encima = false),
      child: Container(
        color: _encima ? cs.onSurface.withValues(alpha: 0.06) : Colors.transparent,
        child: Column(
          children: [
            Expanded(
              child: CustomPaint(
                size: Size.infinite,
                painter: _PintorColumna(widget.fraccion, widget.color, cs.outlineVariant),
              ),
            ),
            SizedBox(
              height: 18,
              child: OverflowBox(
                maxWidth: 60,
                child: Text(widget.rotulo, style: Theme.of(context).textTheme.labelSmall, maxLines: 1),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PintorColumna extends CustomPainter {
  _PintorColumna(this.fraccion, this.color, this.base);
  final double fraccion;
  final Color color, base;

  @override
  void paint(Canvas canvas, Size size) {
    // 2 px de separación a cada lado y como mucho 28 px de ancho.
    final ancho = math.min(28.0, math.max(1.0, size.width - 4));
    final x = (size.width - ancho) / 2;
    canvas.drawLine(Offset(0, size.height), Offset(size.width, size.height), Paint()..color = base);
    if (fraccion <= 0) return;
    final alto = math.max(2.0, size.height * fraccion);
    final r = Radius.circular(math.min(4.0, ancho / 2));
    canvas.drawRRect(
      RRect.fromLTRBAndCorners(x, size.height - alto, x + ancho, size.height, topLeft: r, topRight: r),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_PintorColumna o) => o.fraccion != fraccion || o.color != color || o.base != base;
}

/// Las unidades con más datos: soporte, nombre, tamaño, archivos y cuánto ocupan de su capacidad.
class _Mayores extends StatelessWidget {
  const _Mayores({required this.datos, required this.color});
  final EstadisticasDetalle datos;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l = datos.mayores;
    if (l.isEmpty) return Text(tr('No hay unidades.'), style: TextStyle(color: cs.onSurfaceVariant));
    final mayor = l.map((u) => u.bytes).fold(0, math.max);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final u in l)
          () {
            final sop = u.bluray ? soporteBluRay : u.soporte;
            final ocupado = u.capacidad > 0
                ? tr(' · {x} de su capacidad', {'x': porcentaje(u.bytes, u.capacidad)})
                : '';
            return _FilaBarra(
              nombre: u.clave,
              icono: iconoSoporte(sop),
              colorIcono: colorSoporte(context, sop),
              fraccion: fraccion(u.bytes, mayor),
              color: color,
              valor: tamanoLegible(u.bytes),
              porcentaje: porcentaje(u.bytes, datos.bytes),
              ayuda: [
                '${u.clave} · ${nombreSoporte(sop)}',
                tr('{bytes} · {bytes2} bytes{ocupado}', {
                  'bytes': tamanoLegible(u.bytes),
                  'bytes2': miles(u.bytes),
                  'ocupado': ocupado,
                }),
                if (u.capacidad > 0) tr('Capacidad: {capacidad}', {'capacidad': tamanoLegible(u.capacidad)}),
                cuenta(u.archivos, 'archivo', 'archivos'),
                tr('{x} del tamaño del catálogo', {'x': porcentaje(u.bytes, datos.bytes)}),
              ].join('\n'),
            );
          }(),
      ],
    );
  }
}
