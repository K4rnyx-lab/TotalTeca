// TotalTeca 2026 – módulo Informes: las tres pestañas del cuadro «Informes» de
// CD Bank como plantillas, en 8 formatos.

import '../util/tactil.dart';
import 'divisor.dart';

import 'dart:io';

import 'package:file_selector/file_selector.dart';
import '../util/elegir_archivo.dart';
import 'package:totalteca/pantallas/dialogo_movible.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../estado.dart';
import '../nucleo/catalogo.dart';
import '../nucleo/modelos.dart';
import '../util/formato.dart';
import '../util/ayuda_raton.dart';
import 'acciones.dart';
import 'adaptable.dart';
import 'campo_archivos.dart';
import 'casilla_menu.dart';
import 'catalogo_vista.dart' show ayudaNodo, ayudaEntrada;
import 'iconos.dart';
import 'emoji.dart';
import 'menus.dart';
import 'mover_columna.dart';
import 'borde_columna.dart';
import '../idioma/idioma.dart';

class _Tipo {
  const _Tipo(this.clave, this.titulo, this.texto, this.icono, this.archivo);
  final String clave, titulo, texto, archivo;
  final IconData icono;
}

/// Explicación resumida de cada tipo, para el móvil.
String? _textoCorto(String clave) => switch (clave) {
  'unidades' => tr('Una fila por unidad, con sus datos.'),
  'lista' => tr('Lo que hay en una unidad o carpeta.'),
  'espacio' => tr('Ocupado y libre de cada unidad.'),
  'seleccion' => tr('Lo que marques con casillas.'),
  _ => null,
};

final _tiposPorIdioma = PorIdioma<List<_Tipo>>(
  () => [
    _Tipo(
      'unidades',
      tr('Informe por unidades'),
      tr('Una fila por unidad: nombre, soporte, archivos, tamaño, fechas…'),
      Icons.storage_outlined,
      tr('Unidades'),
    ),
    _Tipo(
      'lista',
      tr('Lista de archivos'),
      tr('El contenido de una unidad o carpeta, con o sin subcarpetas.'),
      Icons.list_alt_outlined,
      tr('Lista'),
    ),
    _Tipo(
      'espacio',
      tr('Espacio usado'),
      tr('Cuánto ocupa cada unidad y cuánto queda libre.'),
      Icons.pie_chart_outline,
      tr('Espacio'),
    ),
    _Tipo(
      'seleccion',
      tr('Lo que elijas'),
      tr('Uno o varios catálogos, grupos, unidades, carpetas o archivos, marcados con casillas.'),
      Icons.checklist,
      tr('Seleccion'),
    ),
  ],
);

List<_Tipo> get _tipos => _tiposPorIdioma.valor;

/// Formatos de informe (extensión y nombre), en el orden en que se ofrecen.
final _formatosInformePorIdioma = PorIdioma<List<(String, String)>>(
  () => <(String, String)>[
    ('xlsx', tr('Excel (.xlsx)')),
    ('docx', tr('Word (.docx)')),
    ('txt', tr('Texto (.txt)')),
    ('csv', 'CSV'),
    ('html', tr('Página web (HTML)')),
    ('rtf', 'RTF'),
    ('ods', tr('LibreOffice Calc (.ods)')),
    ('odt', tr('LibreOffice Writer (.odt)')),
  ],
);
List<(String, String)> get formatosInforme => _formatosInformePorIdioma.valor;

/// Nombre corto de un formato, para la fila de formatos (el completo sale al pasar el ratón).
String nombreCortoFormato(String ext) => switch (ext) {
  'xlsx' => tr('Excel'),
  'docx' => tr('Word'),
  'txt' => tr('Texto'),
  'csv' => 'CSV',
  'html' => tr('Web (HTML)'),
  'rtf' => 'RTF',
  'ods' => tr('Calc (.ods)'),
  'odt' => tr('Writer (.odt)'),
  _ => ext,
};

/// Los formatos de informe en una sola fila (pedido por el usuario): si no caben, se encogen. Se usa
/// en Informes, Estadísticas y Duplicados.
class FilaFormatos extends StatelessWidget {
  const FilaFormatos({super.key, required this.formato, required this.alCambiar});
  final String formato;
  final ValueChanged<String> alCambiar;

  @override
  Widget build(BuildContext context) {
    // Con el dedo: botones de tamaño normal (con FittedBox encogían mucho en el móvil) en las filas que hagan falta.
    if (esTactil(context)) {
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (k, _) in formatosInforme)
            ChoiceChip(
              label: Text(nombreCortoFormato(k)),
              selected: formato == k,
              // Sin la ✓: al marcar uno se ensanchaba y movía a los demás (P605, APK 14). Lo marcado se ve por el color.
              showCheckmark: false,
              materialTapTargetSize: MaterialTapTargetSize.padded,
              labelPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              onSelected: (_) => alCambiar(k),
            ),
        ],
      );
    }
    return _filaEscritorio();
  }

  Widget _filaEscritorio() => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Row(
      children: [
        for (final (k, nombre) in formatosInforme) ...[
          if (k != formatosInforme.first.$1) const SizedBox(width: 6),
          Tooltip(
            message: nombre,
            child: ChoiceChip(
              label: Text(nombreCortoFormato(k)),
              selected: formato == k,
              // Sin la ✓: al marcar uno se ensanchaba y movía a los demás. Lo marcado se ve por el color.
              showCheckmark: false,
              visualDensity: VisualDensity.compact,
              onSelected: (_) => alCambiar(k),
            ),
          ),
        ],
      ],
    ),
  );
}

/// Pide dónde guardar un informe (en la última carpeta usada) con el nombre [base] y la extensión
/// de [formato]. Devuelve la ruta (con la extensión puesta) o null si se cancela.
Future<String?> elegirDestinoInforme(EstadoApp e, String base, String formato) async {
  final ultima = e.ajustes.carpetaInformes;
  final destino = await dondeGuardar(
    initialDirectory: ultima != null && Directory(ultima).existsSync() ? ultima : carpetaDocumentos(),
    suggestedName: '${base.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')}.$formato',
    acceptedTypeGroups: [
      XTypeGroup(
        label:
            '${formatosInforme.firstWhere((f) => f.$1 == formato).$2.replaceAll(RegExp(r' \(.*\)$'), '')} (*.$formato)',
        extensions: [formato],
      ),
      tipoTodos,
    ],
    confirmButtonText: tr('Crear informe'),
  );
  if (destino == null) return null;
  var ruta = destino.path;
  if (p.extension(ruta).toLowerCase() != '.$formato') ruta = '$ruta.$formato';
  return ruta;
}

/// Tras crear un informe: recuerda la carpeta, lo abre (si [abrir]) y muestra «Informe creado».
Future<void> avisarInformeCreado(BuildContext context, EstadoApp e, String ruta, {required bool abrir}) async {
  // Android: el informe se escribió en una copia local; ahora va a su sitio (memoria, microSD o nube).
  try {
    await devolverAlOriginal(ruta);
  } catch (err) {
    if (context.mounted) await mostrarError(context, err);
    return;
  }
  e.ajustes.carpetaInformes = p.dirname(ruta);
  e.ajustes.guardar();
  if (!context.mounted) return;
  if (abrir) {
    try {
      await abrirConElSistema(ruta);
    } catch (_) {}
  }
  if (!context.mounted) return;
  // Se queda a la vista hasta que la cierres (antes era un aviso que se iba solo).
  await mostrarDialogo<void>(
    context: context,
    builder: (d) => AlertDialog(
      scrollable: true,
      icon: const Icono(Icons.check_circle_outline, color: Colors.green),
      title: Text(tr('Informe creado')),
      content: SelectableText(lugarVisible(ruta)),
      actions: [
        if (hayCarpetas)
          TextButton.icon(
            icon: const Icono(Icons.folder_open_outlined),
            onPressed: () => mostrarEnCarpeta(ruta),
            label: Text(tr('Abrir carpeta')),
          ),
        TextButton.icon(
          icon: const Icono(Icons.open_in_new),
          onPressed: () => abrirConElSistema(ruta),
          label: Text(tr('Abrir informe')),
        ),
        FilledButton(onPressed: () => Navigator.pop(d), child: Text(tr('Cerrar'))),
      ],
    ),
  );
}

class VistaInformes extends StatefulWidget {
  const VistaInformes({super.key, required this.estado});
  final EstadoApp estado;
  @override
  State<VistaInformes> createState() => _VistaInformesState();
}

class _VistaInformesState extends State<VistaInformes> {
  String _tipo = 'unidades';
  String _formato = 'xlsx';
  bool _recursivo = true;
  bool _arbol = true;

  /// «Qué archivos» de «Lista de archivos» y «Lo que elijas» (*.mp3, -*.tmp…; vacío = todos).
  final _archivos = TextEditingController();

  @override
  void dispose() {
    _archivos.dispose();
    super.dispose();
  }

  /// Otros catálogos que se añaden enteros al informe de lo seleccionado.
  final List<String> _otros = [];

  /// «Lista de archivos»: la unidad o carpeta elegida en el árbol («u5», «c12») y de qué catálogo.
  String? _listaDe;
  SesionCatalogo? _listaDeSesion;
  Set<String> _abiertasLista = {};

  EstadoApp get e => widget.estado;

  @override
  void initState() {
    super.initState();
    if (e.informeSeleccionPedido) {
      e.informeSeleccionPedido = false;
      _tipo = 'seleccion';
    }
  }

  /// La unidad o carpeta que se lista: la elegida en el árbol o, al empezar, la abierta en el catálogo.
  String? get _claveLista {
    if (!identical(_listaDeSesion, e.sesion)) {
      _listaDeSesion = e.sesion;
      _listaDe = null;
      _abiertasLista = {};
      final u = e.ubicacion;
      if (u != null) {
        _listaDe = u.carpeta == null ? 'u${u.unidad}' : 'c${u.carpeta!.id}';
        // Se despliega el camino hasta la carpeta para que se vea marcada.
        _abiertasLista.add('u${u.unidad}');
        try {
          var padre = u.carpeta?.padre;
          for (var i = 0; padre != null && i < 200; i++) {
            _abiertasLista.add('c$padre');
            padre = e.catalogo!.entrada(padre).padre;
          }
        } catch (_) {}
      }
    }
    return _listaDe;
  }

  /// Unidades que entran en «Por unidades» y «Espacio»: las marcadas y las de los grupos (con
  /// subgrupos) o el catálogo marcados. null = no hay nada marcado (entran todas).
  Set<int>? _unidadesElegidas() {
    final m = e.marcados;
    if (m.isEmpty) return null;
    if (m.contains('r')) return {for (final u in e.unidades) u.id};
    final ids = <int>{};
    for (final k in m) {
      final id = int.tryParse(k.substring(1));
      switch (k[0]) {
        case 's':
          ids.addAll(e.unidadesSinGrupo().map((u) => u.id));
        case 'g' when id != null:
          ids.addAll(e.unidadesDeGrupo(id, conSubgrupos: true).map((u) => u.id));
        case 'u' when id != null:
          ids.add(id);
      }
    }
    return ids;
  }

  Future<void> _anadirOtro() async {
    final f = await abrirUnArchivo(
      acceptedTypeGroups: [
        XTypeGroup(label: tr('Catálogos de TotalTeca (*.tteca)'), extensions: extensionesCatalogo),
        tipoTodos,
      ],
      confirmButtonText: tr('Añadir'),
    );
    if (f == null || !mounted) return;
    if (e.sesionDe(f.path) != null) {
      await mostrarError(context, tr('Ese catálogo ya está abierto: márcalo en la lista.'));
      return;
    }
    if (_otros.any((x) => p.equals(p.canonicalize(x), p.canonicalize(f.path)))) return;
    setState(() => _otros.add(f.path));
  }

  /// Un catálogo de CD Bank se convierte a TotalTeca (se guarda junto al .cba, o donde elijas)
  /// y se añade entero al informe.
  Future<void> _anadirCba() async {
    final cba = await abrirUnArchivo(
      acceptedTypeGroups: [
        XTypeGroup(label: tr('Catálogos de CD Bank (*.cba)'), extensions: ['cba']),
        tipoTodos,
      ],
      confirmButtonText: tr('Convertir y añadir'),
    );
    if (cba == null || !mounted) return;
    final ruta = await elegirDestinoCatalogo(
      cba.path,
      carpeta: p.dirname(cba.path),
      boton: tr('Guardar el catálogo convertido'),
    );
    if (ruta == null || !mounted) return;
    if (File(ruta).existsSync()) {
      await mostrarError(context, tr('«{ruta}» ya existe. Elige otro nombre.', {'ruta': p.basename(ruta)}));
      return;
    }
    try {
      await e.enTarea(tr('Convirtiendo {name}…', {'name': cba.name}), () async {
        final c = await Catalogo.abrir(ruta);
        try {
          await c.importarCdBank(cba.path);
          await c.guardar();
          c.cerrar();
        } catch (_) {
          c.cerrar();
          // No se deja a medias un catálogo vacío.
          try {
            File(ruta).deleteSync();
          } catch (_) {}
          rethrow;
        }
      });
    } catch (err) {
      if (mounted) await mostrarError(context, err);
      return;
    }
    if (mounted) setState(() => _otros.add(ruta));
  }

  Future<void> _crearSeleccion() async {
    final elementos = e.elementosMarcados();
    if (elementos.isEmpty && _otros.isEmpty) return;
    final ruta = await elegirDestinoInforme(e, tr('{nombre} - Seleccion', {'nombre': e.catalogo!.nombre}), _formato);
    if (ruta == null || !mounted) return;
    final abiertos = <Catalogo>[];
    try {
      await e.enTarea(tr('Creando el informe de lo seleccionado…'), () async {
        for (final o in _otros) {
          abiertos.add(await Catalogo.abrir(o));
        }
        await Catalogo.informeSeleccion(
          [for (final s in e.sesiones) s.catalogo!, ...abiertos],
          [...elementos, for (var i = 0; i < abiertos.length; i++) '${e.sesiones.length + i} catalog 0'],
          _formato,
          ruta,
          arbol: _arbol,
          archivos: _archivos.text.trim(),
        );
      });
    } catch (err) {
      if (mounted) await mostrarError(context, err);
      return;
    } finally {
      for (final c in abiertos) {
        c.cerrar();
      }
    }
    await _terminado(ruta);
  }

  Future<void> _crear() async {
    if (_tipo == 'seleccion') return _crearSeleccion();
    final c = e.catalogo!;
    final tipo = _tipos.firstWhere((t) => t.clave == _tipo);
    int? unidad, carpeta;
    var base = '${c.nombre} - ${tipo.archivo}';
    Set<int>? elegidas;
    if (_tipo == 'lista') {
      final k = _claveLista;
      if (k == null) return;
      final id = int.parse(k.substring(1));
      if (k.startsWith('u')) {
        unidad = id;
      } else {
        unidad = c.entrada(id).unidad;
        carpeta = id;
      }
      final u = e.unidad(unidad);
      base = tr('{x}{x2} - Lista', {
        'x': u?.nombre ?? tr('Unidad'),
        'x2': carpeta == null ? '' : ' - ${c.entrada(carpeta).nombre}',
      });
    } else {
      elegidas = _unidadesElegidas();
      if (elegidas != null && elegidas.isEmpty) return;
    }
    final ruta = await elegirDestinoInforme(e, base, _formato);
    if (ruta == null || !mounted) return;
    try {
      await e.enTarea(
        tr('Creando {x}…', {'x': tipo.titulo.toLowerCase()}),
        () => _tipo == 'lista'
            ? c.informe(
                _tipo,
                _formato,
                ruta,
                unidad: unidad,
                carpeta: carpeta,
                recursivo: _recursivo,
                arbol: _arbol,
                archivos: _archivos.text.trim(),
              )
            : c.informeUnidades(_tipo, _formato, ruta, elegidas ?? const {}),
      );
    } catch (err) {
      if (mounted) await mostrarError(context, err);
      return;
    }
    await _terminado(ruta);
  }

  Future<void> _terminado(String ruta) => avisarInformeCreado(context, e, ruta, abrir: e.ajustes.abrirInforme);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final claveLista = _tipo == 'lista' ? _claveLista : null;
    final elegidas = _tipo == 'unidades' || _tipo == 'espacio' ? _unidadesElegidas() : null;
    final faltaUnidad =
        (_tipo == 'lista' && claveLista == null) ||
        (_tipo == 'seleccion' && !e.hayMarcas && _otros.isEmpty) ||
        (elegidas != null && elegidas.isEmpty);
    String? listaDe;
    if (claveLista != null) {
      try {
        final id = int.parse(claveLista.substring(1));
        listaDe = claveLista.startsWith('u')
            ? tr('Unidad: {x}', {'x': e.unidad(id)?.nombre ?? ''})
            : tr('Carpeta: {x}', {'x': e.catalogo!.rutaDe(id)});
      } catch (_) {}
    }
    // Con varios catálogos abiertos, se elige cuál se ve en el árbol.
    Widget catalogos({required bool conMarcas}) => e.sesiones.length < 2
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final s in e.sesiones)
                  ChoiceChip(
                    avatar: const Icono(Icons.library_books_outlined, size: 18),
                    label: Text(
                      '${s.catalogo!.nombre}'
                      '${!conMarcas || s.marcados.isEmpty ? '' : ' (${cuenta(s.marcados.length, 'marcado', 'marcados')})'}',
                    ),
                    selected: identical(s, e.sesion),
                    showCheckmark: false,
                    onSelected: (_) => e.activar(s),
                  ),
              ],
            ),
          );
    // Móvil o tableta en horizontal (poco alto): el pie va al final del panel y todo se desplaza junto; si no, la
    // lista de unidades lo ocupaba todo, el dedo siempre caía en ella y no se llegaba a «Incluir subcarpetas».
    final corto = esTactil(context) && MediaQuery.sizeOf(context).height < 500;
    // En el móvil, explicaciones resumidas (las largas ocupaban demasiadas líneas).
    final movil = formaPantalla(context) == Forma.movil;
    final pie = Padding(
      padding: const EdgeInsets.all(12),
      child: BarraAdaptable(
        ocultable: true,
        // Con la casilla y los botones, todo en una línea solo con sitio de sobra; si no, los botones
        // bajan de línea (y el texto de explicación no se muestra).
        anchoMinimo: 1050,
        principal: Text(
          tr('Tamaños legibles y caracteres originales (tildes, ñ…) en todos los formatos.'),
          style: TextStyle(color: cs.onSurfaceVariant),
        ),
        acciones: [
          // Siempre a la vista, junto a «Crear informe» (antes había que bajar hasta el final del panel).
          InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: () => setState(
              () => e.ajustes
                ..abrirInforme = !e.ajustes.abrirInforme
                ..guardar(),
            ),
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Checkbox(
                    value: e.ajustes.abrirInforme,
                    onChanged: (v) => setState(
                      () => e.ajustes
                        ..abrirInforme = v ?? true
                        ..guardar(),
                    ),
                  ),
                  Flexible(child: Text(tr('Abrir el informe al terminar'))),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (_tipo == 'seleccion') ...[
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(120, 48)),
              onPressed: !e.hayMarcas && _otros.isEmpty
                  ? null
                  : () => setState(() {
                      e.quitarMarcas();
                      _otros.clear();
                    }),
              icon: const Icono(Icons.clear_all),
              label: Text(tr('Limpiar')),
            ),
            const SizedBox(width: 8),
          ],
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(120, 48)),
            onPressed: e.verCatalogo,
            icon: const Icono(Icons.close),
            label: Text(tr('Cerrar')),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size(200, 48)),
            onPressed: e.tarea == null && !faltaUnidad ? _crear : null,
            icon: const Icono(Icons.summarize_outlined),
            label: Text(tr('Crear informe')),
          ),
        ],
      ),
    );
    return DosPaneles(
      ajustes: e.ajustes,
      clave: 'informes_tipos',
      plegableEnMovil: '${tr('Tipo de informe')}: ${_tipos.firstWhere((t) => t.clave == _tipo).titulo}',
      tamano: 330,
      minimo: 220,
      minimoResto: 300,
      primero: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(tr('Tipo de informe'), style: t.titleSmall),
          const SizedBox(height: 8),
          for (final x in _tipos)
            Card(
              color: _tipo == x.clave ? cs.secondaryContainer : null,
              child: ListTile(
                selected: _tipo == x.clave,
                leading: Icono(x.icono),
                dense: corto,
                title: Text(x.titulo),
                // En horizontal en el móvil la columna es estrecha y la explicación se partía palabra a palabra:
                // solo el nombre (la explicación sigue en la ayuda y, en vertical, en la lista plegable).
                subtitle: corto ? null : Text(movil ? _textoCorto(x.clave) ?? x.texto : x.texto),
                onTap: () => setState(() => _tipo = x.clave),
              ),
            ),
          // Los duplicados se buscan y revisan en su propia pantalla; el informe se crea desde allí.
          Card(
            child: ListTile(
              leading: const Icono(Icons.file_copy_outlined),
              dense: corto,
              title: Text(tr('Duplicados')),
              subtitle: corto
                  ? null
                  : movil
                  ? Text(tr('Archivos repetidos: se abre la pantalla Duplicados.'))
                  : Text(
                      tr(
                        'Archivos y carpetas repetidos y el espacio que ocupan de más. '
                        'Se abre la pantalla Duplicados: busca y crea el informe desde allí.',
                      ),
                    ),
              // En la columna estrecha (móvil en horizontal) la flecha partía «Duplicados» en dos líneas.
              trailing: corto ? null : const Icono(Icons.chevron_right),
              onTap: () => e.verDuplicados(),
            ),
          ),
        ],
      ),
      segundo: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, caja) {
                // La lista de unidades o carpetas ocupa lo que deja libre el resto del panel (medido con la
                // ventana maximizada a 1536×800, texto al 125 %), entre 130 y 360 de alto: así, con la ventana
                // grande, el panel entero cabe sin barra de desplazamiento (pedido por el usuario).
                final resto = switch (_tipo) {
                  'lista' => 390.0 + 76.0,
                  'seleccion' => 345.0 + 76.0 + 56.0 * _otros.length,
                  _ => 232.0,
                };
                final altoLista = corto
                    ? (caja.maxHeight * 0.55).clamp(90.0, 360.0)
                    : (caja.maxHeight - resto).clamp(130.0, 360.0);
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(tr('Formato'), style: t.titleSmall),
                    const SizedBox(height: 8),
                    FilaFormatos(formato: _formato, alCambiar: (k) => setState(() => _formato = k)),
                    if (_tipo == 'seleccion' || _tipo == 'lista') ...[
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Text(tr('Qué archivos'), style: t.titleSmall),
                          const SizedBox(width: 12),
                          Expanded(
                            child: CampoArchivos(controlador: _archivos, compacto: true, ejemplo: tr('*.mkv *.mp4')),
                          ),
                        ],
                      ),
                    ],
                    if (_tipo == 'seleccion') ...[
                      const SizedBox(height: 24),
                      Text(tr('Qué incluir'), style: t.titleSmall),
                      const SizedBox(height: 4),
                      Text(
                        tr(
                          'Marca lo que quieras. También puedes marcar en el catálogo con el botón «Seleccionar», '
                          'con Ctrl+clic o con el botón derecho.',
                        ),
                        style: TextStyle(color: cs.onSurfaceVariant),
                      ),
                      const SizedBox(height: 8),
                      // Se marca en todos los catálogos abiertos; aquí se elige cuál se ve.
                      catalogos(conMarcas: true),
                      _ListaMarcas(
                        // Al cambiar de catálogo, la lista empieza de nuevo (sus claves son de cada catálogo).
                        key: ObjectKey(e.sesion),
                        estado: e,
                        alto: altoLista,
                        alAnadirCatalogo: _anadirOtro,
                        alAnadirCba: _anadirCba,
                      ),
                      const SizedBox(height: 8),
                      for (final o in _otros)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icono(Icons.library_books_outlined),
                          title: Text(tr('Catálogo: {x} (entero)', {'x': p.basenameWithoutExtension(o)})),
                          subtitle: Text(o, maxLines: 1, overflow: TextOverflow.ellipsis),
                          trailing: IconButton(
                            tooltip: tr('Quitar del informe'),
                            icon: const Icono(Icons.close),
                            onPressed: () => setState(() => _otros.remove(o)),
                          ),
                        ),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: e.tarea == null ? _anadirOtro : null,
                            icon: const Icono(Icons.library_add_outlined),
                            label: Text(tr('Añadir otro catálogo…')),
                          ),
                          const SizedBox(width: 8),
                          if (e.hayMarcas)
                            TextButton.icon(
                              onPressed: e.quitarMarcas,
                              icon: const Icono(Icons.deselect),
                              label: Text(tr('Desmarcar todo')),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(tr('Cómo mostrarlo'), style: t.titleSmall),
                      const SizedBox(height: 8),
                      SegmentedButton<bool>(
                        // Sin la ✓: así no cambia de ancho al elegir; lo elegido se ve por el color.
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(
                            value: true,
                            icon: Icono(Icons.account_tree_outlined),
                            label: Text(tr('En árbol')),
                          ),
                          ButtonSegment(
                            value: false,
                            icon: Icono(Icons.view_list_outlined),
                            label: Text(tr('Lista con columna «Ruta»')),
                          ),
                        ],
                        selected: {_arbol},
                        onSelectionChanged: (v) => setState(() => _arbol = v.first),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        tr(
                          'Cada catálogo, grupo, unidad y carpeta sale en negrita, con su tipo delante '
                          '(«Catálogo:», «Grupo:», «Unidad:», «Carpeta:») y, en árbol, con sangría por niveles.',
                        ),
                        style: TextStyle(color: cs.onSurfaceVariant),
                      ),
                    ],
                    if (_tipo == 'unidades' || _tipo == 'espacio') ...[
                      const SizedBox(height: 24),
                      Text(tr('Qué unidades'), style: t.titleSmall),
                      const SizedBox(height: 4),
                      Text(
                        tr(
                          'Marca el catálogo, grupos o unidades. Si no marcas nada, entran todas las unidades del '
                          'catálogo. Lo marcado es lo mismo que en el catálogo (botón «Seleccionar»).',
                        ),
                        style: TextStyle(color: cs.onSurfaceVariant),
                      ),
                      const SizedBox(height: 8),
                      catalogos(conMarcas: false),
                      _ListaMarcas(key: ValueKey(('u', e.sesion)), estado: e, modo: _Modo.unidades, alto: altoLista),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icono(
                            elegidas != null && elegidas.isEmpty ? Icons.info_outline : Icons.storage_outlined,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              elegidas == null
                                  ? tr(
                                      'Entran todas las unidades de «{x}» '
                                      '({length}).',
                                      {'x': e.catalogo?.nombre ?? '', 'length': e.unidades.length},
                                    )
                                  : elegidas.isEmpty
                                  ? tr('Lo marcado no tiene unidades: marca una unidad, un grupo o el catálogo.')
                                  : tr('Entran {x}.', {'x': cuenta(elegidas.length, 'unidad', 'unidades')}),
                            ),
                          ),
                          if (e.marcados.isNotEmpty)
                            TextButton.icon(
                              onPressed: e.quitarMarcas,
                              icon: const Icono(Icons.deselect),
                              label: Text(tr('Desmarcar todo')),
                            ),
                        ],
                      ),
                    ],
                    if (_tipo == 'lista') ...[
                      const SizedBox(height: 24),
                      Text(tr('Qué listar'), style: t.titleSmall),
                      const SizedBox(height: 4),
                      Text(
                        esTactil(context)
                            ? tr('Elige una unidad o una carpeta. La flecha despliega lo que tiene dentro.')
                            : tr(
                                'Elige una unidad o una carpeta. Doble clic, o la flecha, despliega lo que tiene dentro.',
                              ),
                        style: TextStyle(color: cs.onSurfaceVariant),
                      ),
                      const SizedBox(height: 8),
                      catalogos(conMarcas: false),
                      _ListaMarcas(
                        key: ValueKey(('l', e.sesion)),
                        estado: e,
                        modo: _Modo.una,
                        alto: altoLista,
                        elegida: claveLista,
                        abiertasAlEmpezar: _abiertasLista,
                        // Un clic en la ya elegida la quita (como desmarcar una casilla).
                        alElegir: (k) => setState(() => _listaDe = _listaDe == k ? null : k),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icono(
                            claveLista == null
                                ? Icons.info_outline
                                : claveLista.startsWith('u')
                                ? Icons.storage_outlined
                                : Icons.folder_outlined,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              listaDe ?? tr('Elige en el árbol la unidad o la carpeta que quieres listar.'),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (claveLista != null)
                            TextButton.icon(
                              onPressed: () => setState(() => _listaDe = null),
                              icon: const Icono(Icons.deselect),
                              label: Text(tr('Quitar la elección')),
                            ),
                        ],
                      ),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _recursivo,
                        onChanged: (v) => setState(() => _recursivo = v ?? true),
                        title: Text(tr('Incluir subcarpetas')),
                        subtitle: Text(tr('Sin marcar, solo el nivel de la carpeta, como hacía CD Bank.')),
                      ),
                      if (_recursivo) ...[
                        const SizedBox(height: 8),
                        Text(tr('Cómo mostrar las carpetas'), style: t.titleSmall),
                        const SizedBox(height: 8),
                        SegmentedButton<bool>(
                          // Sin la ✓: así no cambia de ancho al elegir; lo elegido se ve por el color.
                          showSelectedIcon: false,
                          segments: [
                            ButtonSegment(
                              value: true,
                              icon: Icono(Icons.account_tree_outlined),
                              label: Text(tr('En árbol')),
                            ),
                            ButtonSegment(
                              value: false,
                              icon: Icono(Icons.view_list_outlined),
                              label: Text(tr('Lista con columna «Carpeta»')),
                            ),
                          ],
                          selected: {_arbol},
                          onSelectionChanged: (v) => setState(() => _arbol = v.first),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _formato == 'csv'
                              ? tr('En CSV siempre va como lista, con la carpeta de cada archivo en su columna.')
                              : _arbol
                              ? tr(
                                  'Cada carpeta en negrita con el tamaño de todo su contenido y, debajo y con sangría, sus archivos y subcarpetas, por niveles.',
                                )
                              : tr(
                                  'Una fila por archivo, con la carpeta a la que pertenece en su propia columna (cómoda para ordenar y filtrar en Excel).',
                                ),
                          style: TextStyle(color: cs.onSurfaceVariant),
                        ),
                      ],
                    ],
                    const SizedBox(height: 24),
                    if (corto) ...[const Divider(), pie],
                  ],
                );
              },
            ),
          ),
          if (!corto) ...[const Divider(), pie],
        ],
      ),
    );
  }
}

/// Lista con casillas del catálogo abierto: el catálogo, sus grupos (con sangría),
/// «Sin grupo» y sus unidades. Está unida a lo marcado en el módulo Catálogo.
/// Marcar algo marca (o desmarca) también todo lo que lleva dentro; doble clic pliega o
/// despliega; el botón derecho en la lista ofrece añadir otros catálogos.
/// Para qué sirve el árbol: elegir de todo («Lo que elijas»), solo catálogo/grupos/unidades
/// («Por unidades» y «Espacio») o una sola unidad o carpeta («Lista de archivos»).
enum _Modo { todo, unidades, una }

class _ListaMarcas extends StatefulWidget {
  const _ListaMarcas({
    super.key,
    required this.estado,
    this.modo = _Modo.todo,
    this.alAnadirCatalogo,
    this.alAnadirCba,
    this.elegida,
    this.alElegir,
    this.abiertasAlEmpezar = const {},
    this.alto = 360,
  });

  /// Alto de la lista: el que deja libre la ventana (así el panel cabe sin barra de desplazamiento).
  final double alto;
  final EstadoApp estado;
  final _Modo modo;
  final VoidCallback? alAnadirCatalogo, alAnadirCba;

  /// Con [_Modo.una]: la unidad o carpeta elegida («u5», «c12») y qué hacer al elegir otra.
  final String? elegida;
  final ValueChanged<String>? alElegir;

  /// Unidades y carpetas que empiezan desplegadas (para que se vea la elegida).
  final Set<String> abiertasAlEmpezar;
  @override
  State<_ListaMarcas> createState() => _ListaMarcasState();
}

class _Marca {
  const _Marca(
    this.clave,
    this.nivel,
    this.icono,
    this.texto,
    this.color, {
    this.tamano,
    this.tipo = '',
    this.desplegable = false,
    this.suelta = false,
    this.negrita = true,
    this.unidades,
    this.archivos,
    this.creado = '',
    this.actualizado = '',
  });

  /// Para grupos y catálogos: cuántas unidades tienen (con las de sus subgrupos).
  final int? unidades;
  final int? archivos;

  /// Fechas ya escritas: añadido al catálogo y última actualización (en carpetas y archivos, su fecha).
  final String creado, actualizado;
  final String clave;
  final int nivel;
  final IconData icono;
  final String texto;
  final Color? color;
  final int? tamano;
  final String tipo;

  /// Unidad o carpeta: se despliega para ver (y marcar) lo que tiene dentro.
  final bool desplegable;

  /// Carpeta o archivo marcado en el catálogo que no está a la vista en el árbol.
  final bool suelta;
  final bool negrita;
}

class _ListaMarcasState extends State<_ListaMarcas> {
  /// Grupos plegados (empiezan desplegados) y unidades o carpetas desplegadas (empiezan plegadas).
  final _plegados = <String>{};
  final _abiertos = <String>{};
  final _lados = ScrollController();
  EstadoApp get e => widget.estado;
  _Modo get _modo => widget.modo;

  @override
  void initState() {
    super.initState();
    _abiertos.addAll(widget.abiertasAlEmpezar);
  }

  static const _alto = 30.0;

  @override
  void dispose() {
    _lados.dispose();
    super.dispose();
  }

  bool _desplegada(_Marca x) => x.desplegable ? _abiertos.contains(x.clave) : !_plegados.contains(x.clave);

  /// Totales de unas unidades para la fila de un grupo, de «Sin grupo» o del catálogo.
  _Marca _resumen(String clave, int nivel, IconData icono, String texto, List<Unidad> us, {String creado = ''}) {
    var ultima = '';
    for (final u in us) {
      final f = u.modificada.isNotEmpty ? u.modificada : u.catalogada;
      if (f.compareTo(ultima) > 0) ultima = f;
    }
    return _Marca(
      clave,
      nivel,
      icono,
      texto,
      null,
      tipo: clave == 'r' ? tr('Catálogo') : tr('Grupo'),
      tamano: us.fold<int>(0, (t, u) => t + u.usado),
      unidades: us.length,
      archivos: us.fold<int>(0, (t, u) => t + u.archivos),
      creado: creado.isEmpty ? '' : fechaIsoLegible(creado),
      actualizado: ultima.isEmpty ? '' : fechaIsoLegible(ultima),
    );
  }

  /// Unidades de un grupo y de sus subgrupos.
  List<Unidad> _deGrupo(Grupo g) => [...e.unidadesDeGrupo(g.id), for (final h in e.gruposHijos(g.id)) ..._deGrupo(h)];

  List<_Marca> _todas(BuildContext context) {
    final filas = <_Marca>[
      _resumen('r', 0, Icons.library_books_outlined, tr('Catálogo: {x}', {'x': e.catalogo?.nombre ?? ''}), e.unidades),
    ];
    final enArbol = <String>{};
    void entradas(int unidad, int? carpeta, int nivel) {
      for (final x in e.contenido(unidad, carpeta)) {
        // Para elegir qué listar solo hacen falta las carpetas.
        if (_modo == _Modo.una && !x.esCarpeta) continue;
        final m = _Marca(
          x.esCarpeta ? 'c${x.id}' : 'f${x.id}',
          nivel,
          iconoEntrada(x),
          x.nombre,
          colorIcono(context, x),
          tamano: x.esCarpeta && x.tamano == 0 ? null : x.tamano,
          tipo: x.esCarpeta ? tr('Carpeta') : (x.tipo.isEmpty ? tipoDe(x).nombre : x.tipo),
          desplegable: x.esCarpeta,
          negrita: x.esCarpeta,
          actualizado: fechaLegible(x.fecha),
        );
        filas.add(m);
        enArbol.add(m.clave);
        if (x.esCarpeta && _abiertos.contains(m.clave)) entradas(unidad, x.id, nivel + 1);
      }
    }

    void unidad(Unidad u, int nivel) {
      final m = _Marca(
        'u${u.id}',
        nivel,
        u.icono,
        tr('Unidad: {nombre}', {'nombre': u.nombre}),
        colorSoporte(context, u.soporteMostrado),
        tamano: u.usado,
        tipo: u.clase,
        desplegable: _modo != _Modo.unidades,
        archivos: u.archivos,
        creado: u.catalogada.isEmpty ? '' : fechaIsoLegible(u.catalogada),
        actualizado: (u.modificada.isNotEmpty ? u.modificada : u.catalogada).isEmpty
            ? ''
            : fechaIsoLegible(u.modificada.isNotEmpty ? u.modificada : u.catalogada),
      );
      filas.add(m);
      if (_modo != _Modo.unidades && _abiertos.contains(m.clave)) entradas(u.id, null, nivel + 1);
    }

    void grupo(Grupo g, int nivel) {
      filas.add(
        _resumen(
          'g${g.id}',
          nivel,
          Icons.folder_special_outlined,
          tr('Grupo: {nombre}', {'nombre': g.nombre}),
          _deGrupo(g),
          creado: g.creado,
        ),
      );
      if (_plegados.contains('g${g.id}')) return;
      for (final h in e.gruposHijos(g.id)) {
        grupo(h, nivel + 1);
      }
      for (final u in e.unidadesDeGrupo(g.id)) {
        unidad(u, nivel + 1);
      }
    }

    if (!_plegados.contains('r')) {
      for (final g in e.gruposHijos(null)) {
        grupo(g, 1);
      }
      final sueltas = e.unidadesSinGrupo();
      if (sueltas.isNotEmpty) {
        filas.add(_resumen('s', 1, Icons.inventory_2_outlined, tr('Sin grupo'), sueltas));
        if (!_plegados.contains('s')) {
          for (final u in sueltas) {
            unidad(u, 2);
          }
        }
      }
    }
    // Carpetas y archivos marcados en el catálogo que no están a la vista en el árbol.
    for (final k in _modo == _Modo.todo ? e.marcados : const <String>{}) {
      if ((!k.startsWith('c') && !k.startsWith('f')) || enArbol.contains(k)) continue;
      String ruta = '?';
      try {
        ruta = e.catalogo!.rutaDe(int.parse(k.substring(1)));
      } catch (_) {}
      filas.add(
        _Marca(
          k,
          0,
          k.startsWith('c') ? Icons.folder_outlined : Icons.insert_drive_file_outlined,
          '${k.startsWith('c') ? tr('Carpeta') : tr('Archivo')}: $ruta',
          null,
          suelta: true,
          negrita: k.startsWith('c'),
        ),
      );
    }
    return filas;
  }

  /// Índices de lo que hay dentro de la fila [i] y está a la vista (las filas siguientes con más sangría).
  Iterable<int> _dentro(List<_Marca> filas, int i) sync* {
    if (filas[i].suelta) return;
    for (var j = i + 1; j < filas.length && filas[j].nivel > filas[i].nivel && !filas[j].suelta; j++) {
      yield j;
    }
  }

  /// Índices de las filas que contienen a la [i], de la más cercana a la más lejana.
  List<int> _ancestros(List<_Marca> filas, int i) {
    final out = <int>[];
    if (filas[i].suelta) return out;
    var nivel = filas[i].nivel;
    for (var j = i - 1; j >= 0 && nivel > 0; j--) {
      if (filas[j].nivel < nivel) {
        out.add(j);
        nivel = filas[j].nivel;
      }
    }
    return out;
  }

  /// Marcada ella o algo que la contiene (entonces va incluida entera).
  int? _incluidaPor(List<_Marca> filas, int i) {
    if (e.marcados.contains(filas[i].clave)) return i;
    for (final j in _ancestros(filas, i)) {
      if (e.marcados.contains(filas[j].clave)) return j;
    }
    return null;
  }

  void _alternar(List<_Marca> filas, int i) {
    final dentro = [for (final j in _dentro(filas, i)) filas[j].clave];
    if (_incluidaPor(filas, i) == null) {
      // Marcar: basta con ella (lo de dentro va incluido); se quitan las marcas sueltas de dentro.
      e.ponerMarcas(dentro, false);
      e.ponerMarcas([filas[i].clave], true);
      return;
    }
    e.ponerMarcas([filas[i].clave, ...dentro], false);
    final por = _ancestros(filas, i).where((j) => e.marcados.contains(filas[j].clave)).firstOrNull;
    if (por == null) return;
    // Desmarcar algo que iba dentro de una marcada: esa deja de ir entera y se marca por
    // separado todo lo demás que tenía dentro (como con las casillas de Windows).
    final camino = [i, ..._ancestros(filas, i).takeWhile((j) => j != por), por].reversed.toList();
    final poner = <String>[];
    for (var k = 0; k < camino.length - 1; k++) {
      final padre = camino[k], siguiente = camino[k + 1];
      for (final j in _dentro(filas, padre)) {
        if (filas[j].nivel == filas[padre].nivel + 1 && j != siguiente) poner.add(filas[j].clave);
      }
    }
    e.ponerMarcas([filas[por].clave], false);
    e.ponerMarcas(poner, true);
  }

  Future<void> _menu(Offset pos, List<_Marca> filas) async {
    final caja = Overlay.of(context).context.findRenderObject() as RenderBox;
    PopupMenuItem<VoidCallback> item(IconData i, String t, VoidCallback f) => PopupMenuItem(
      value: f,
      child: Row(
        children: [
          Icono(i, size: 20),
          const SizedBox(width: 12),
          Flexible(child: Text(t)),
        ],
      ),
    );
    final f = await menuUnico<VoidCallback>(
      context: context,
      // Ancho suficiente para que ningún texto se salga del menú.
      constraints: const BoxConstraints(minWidth: 280, maxWidth: 440),
      position: RelativeRect.fromRect(pos & const Size(1, 1), Offset.zero & caja.size),
      items: [
        if (widget.alAnadirCatalogo != null)
          item(Icons.library_add_outlined, tr('Añadir otro catálogo…'), widget.alAnadirCatalogo!),
        if (widget.alAnadirCba != null)
          item(Icons.download_outlined, tr('Añadir un catálogo de CD Bank (.cba)…'), widget.alAnadirCba!),
        if (widget.alAnadirCatalogo != null || widget.alAnadirCba != null) const PopupMenuDivider(height: 7),
        if (_modo != _Modo.una) ...[
          item(Icons.select_all, tr('Marcar todo'), () => e.ponerMarcas(['r'], true)),
          item(Icons.deselect, tr('Desmarcar todo'), e.quitarMarcas),
        ],
        item(
          Icons.unfold_less,
          tr('Plegar todo'),
          () => setState(() {
            _abiertos.clear();
            for (final x in filas) {
              if (!x.desplegable && x.clave != 'r' && !x.suelta) _plegados.add(x.clave);
            }
          }),
        ),
        item(Icons.unfold_more, tr('Desplegar todos los grupos'), () => setState(_plegados.clear)),
      ],
    );
    f?.call();
  }

  /// Lo que se sabe de cada fila (lo mismo que en el catálogo).
  String _ayuda(_Marca x) {
    final id = int.tryParse(x.clave.substring(1));
    try {
      return switch (x.clave[0]) {
        'r' => ayudaNodo(e.sesion, NodoRaiz()),
        's' => ayudaNodo(e.sesion, NodoSinGrupo()),
        'g' => ayudaNodo(e.sesion, NodoGrupo(id!)),
        'u' => ayudaNodo(e.sesion, NodoUnidad(id!)),
        'c' || 'f' => ayudaEntrada(e.sesion, e.catalogo!.entrada(id!)),
        _ => '',
      };
    } catch (_) {
      return '';
    }
  }

  static final _columnasMarcaPorIdioma = PorIdioma<Map<String, (String, double)>>(
    () => {
      'tamano': (tr('Tamaño'), 100.0),
      'tipo': (tr('Tipo'), 150.0),
      'unidades': (tr('Unidades'), 90.0),
      'archivos': (tr('Archivos'), 100.0),
      'creado': (tr('Añadido'), 140.0),
      'actualizado': (tr('Actualizado'), 140.0),
    },
  );

  static Map<String, (String, double)> get _columnasMarca => _columnasMarcaPorIdioma.valor;

  static bool _derecha(String id) => id == 'tamano' || id == 'unidades' || id == 'archivos';

  static String _celda(_Marca x, String id) => switch (id) {
    'tamano' => x.tamano == null ? '' : tamanoLegible(x.tamano!),
    'tipo' => x.tipo,
    'unidades' => x.unidades == null ? '' : miles(x.unidades!),
    'archivos' => x.archivos == null ? '' : miles(x.archivos!),
    'creado' => x.creado,
    'actualizado' => x.actualizado,
    _ => '',
  };

  Future<void> _menuColumnas(Offset pos) async {
    final caja = Overlay.of(context).context.findRenderObject() as RenderBox;
    final cols = e.ajustes.columnasMarcas;
    final ayuda = {
      'unidades': tr('En grupos y en el catálogo: cuántas unidades tienen'),
      'archivos': tr('Archivos que contiene'),
      'creado': tr('Cuándo se añadió al catálogo (grupos y unidades)'),
      'actualizado': tr(
        'Última vez que se leyó la unidad (en grupos, la más reciente); en carpetas y archivos, su fecha',
      ),
    };
    await menuUnico<String>(
      context: context,
      position: RelativeRect.fromRect(pos & const Size(1, 1), Offset.zero & caja.size),
      items: [
        for (final c in columnasMarcasDisponibles)
          CasillaMenu(
            marcada: cols.contains(c),
            alCambiar: (v) {
              setState(() {
                final nuevas = [...e.ajustes.columnasMarcas];
                v ? nuevas.add(c) : nuevas.remove(c);
                // Las que ya estaban, en su orden (se puede cambiar arrastrando los títulos); la nueva, detrás.
                e.ajustes.columnasMarcas = nuevas;
              });
              e.ajustes.guardar();
              return true;
            },
            child: AyudaRaton(mensaje: ayuda[c] ?? '', child: Text(_columnasMarca[c]!.$1)),
          ),
        if (cols.length > 1) ...[
          const PopupMenuDivider(height: 7),
          PopupMenuItem(value: 'orden', child: Text(tr('Cambiar el orden de las columnas…'))),
        ],
      ],
    ).then((r) async {
      if (r != 'orden' || !mounted) return;
      final ids = await ordenarColumnas(
        context,
        columnas: [
          for (final id in e.ajustes.columnasMarcas)
            if (_columnasMarca[id] case final c?) (id, c.$1),
        ],
        inicial: [
          for (final x in columnasMarcasDisponibles)
            if (e.ajustes.columnasMarcas.contains(x)) x,
        ],
      );
      if (ids != null && mounted) _guardarOrden(ids);
    });
  }

  void _guardarOrden(List<String> ids) {
    setState(() => e.ajustes.columnasMarcas = ids);
    e.ajustes.guardar();
  }

  double _ancho(String id, double inicial) => e.ajustes.anchosColumnas['m.$id'] ?? inicial;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final filas = _todas(context);
    final columnas = [
      ('nombre', tr('Nombre'), 380.0),
      for (final id in e.ajustes.columnasMarcas)
        if (_columnasMarca[id] case final c?) (id, c.$1, c.$2),
    ];
    final anchoTotal = 8 + columnas.fold<double>(0, (s, c) => s + _ancho(c.$1, c.$3));

    void ajustar(String id) {
      final estilo = DefaultTextStyle.of(context).style.copyWith(fontWeight: FontWeight.w600);
      final escala = MediaQuery.textScalerOf(context);
      double medir(String t) => (TextPainter(
        text: TextSpan(text: t, style: estilo),
        textDirection: TextDirection.ltr,
        textScaler: escala,
        maxLines: 1,
      )..layout()).width;
      // Lo más largo entre el título de la columna y lo escrito en las filas.
      var w = medir(columnas.firstWhere((c) => c.$1 == id, orElse: () => (id, '', 0.0)).$2);
      for (final x in filas) {
        final m = id == 'nombre' ? medir(x.texto) + 4 + x.nivel * 20 + 22 + 40 + 24 : medir(_celda(x, id));
        if (m > w) w = m;
      }
      setState(() => e.ajustes.anchosColumnas['m.$id'] = (w + 16).clamp(50, 1200).toDouble());
      e.ajustes.guardar();
    }

    Widget borde(String id, double inicial, {bool conRaya = true}) => BordeColumna(
      conRaya: conRaya,
      ancho: _ancho(id, inicial),
      alCambiar: (w) => setState(() => e.ajustes.anchosColumnas['m.$id'] = w.clamp(50, 1200)),
      alSoltar: e.ajustes.guardar,
      alAjustar: () => ajustar(id),
    );

    // Arrastrar un título (no «Nombre») cambia la columna de sitio (pedido por el usuario el 28/12/2026).
    Widget titulo(String id, String texto, double ancho, Widget w) => id == 'nombre'
        ? w
        : MoverColumna(
            grupo: 'informe-marcas',
            id: id,
            titulo: texto,
            ancho: ancho,
            alMover: (m, j, antes) {
              final ids = [...e.ajustes.columnasMarcas];
              _guardarOrden(j == 'nombre' ? ([m, ...ids..remove(m)]) : moverEnLista(ids, m, j, antes: antes));
            },
            alMenu: _menuColumnas,
            child: w,
          );

    final encabezado = Material(
      color: cs.surfaceContainer,
      // Botón derecho en la cabecera: qué columnas se ven (como en la lista del catálogo).
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onSecondaryTapUp: (d) => _menuColumnas(d.globalPosition),
        onLongPressStart: esTactil(context) ? (d) => _menuColumnas(d.globalPosition) : null,
        child: SizedBox(
          height: 28,
          child: Row(
            children: [
              for (final (i, (id, tituloCol, inicial)) in columnas.indexed)
                SizedBox(
                  width: _ancho(id, inicial),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: titulo(
                          id,
                          tituloCol,
                          _ancho(id, inicial),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Align(
                              alignment: _derecha(id) ? Alignment.centerRight : Alignment.centerLeft,
                              child: Text(
                                tituloCol,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 0,
                        top: 0,
                        bottom: 0,
                        width: BordeColumna.zonaDerecha,
                        child: borde(id, inicial),
                      ),
                      // El principio de esta columna también sirve para la raya de la anterior.
                      if (i > 0)
                        Positioned(
                          left: 0,
                          top: 0,
                          bottom: 0,
                          width: BordeColumna.zonaIzquierda,
                          child: borde(columnas[i - 1].$1, columnas[i - 1].$3, conRaya: false),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    final lista = Column(
      children: [
        encabezado,
        Expanded(
          // El menú de marcar, desmarcar y plegar sale en las filas y en el hueco, no en la cabecera.
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onSecondaryTapUp: (d) => _menu(d.globalPosition, filas),
            onLongPressStart: esTactil(context) ? (d) => _menu(d.globalPosition, filas) : null,
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 2),
              itemExtent: _alto,
              itemCount: filas.length,
              itemBuilder: (context, i) {
                final x = filas[i];
                final por = _incluidaPor(filas, i);
                final heredada = por != null && por != i;
                // Plegada, no se ven sus filas, pero sigue teniendo dentro: se puede volver a desplegar
                // (y lo que estaba desplegado más abajo se recuerda).
                final tieneDentro =
                    !x.suelta && (x.desplegable || _plegados.contains(x.clave) || _dentro(filas, i).isNotEmpty);
                final abierta = _desplegada(x);
                void plegar() => setState(() {
                  if (x.desplegable) {
                    abierta ? _abiertos.remove(x.clave) : _abiertos.add(x.clave);
                  } else {
                    abierta ? _plegados.add(x.clave) : _plegados.remove(x.clave);
                  }
                });
                // Para elegir qué listar: solo unidades y carpetas, una cada vez (como un botón de opción).
                final elegible = _modo != _Modo.una || x.clave.startsWith('u') || x.clave.startsWith('c');
                final esLaElegida = _modo == _Modo.una && widget.elegida == x.clave;
                return AyudaRaton(
                  mensaje: _ayuda(x),
                  child: InkWell(
                    onTap: _modo == _Modo.una
                        ? (elegible ? () => widget.alElegir?.call(x.clave) : (tieneDentro ? plegar : null))
                        : () => _alternar(filas, i),
                    onDoubleTap: tieneDentro ? plegar : null,
                    child: Row(
                      children: [
                        SizedBox(
                          width: _ancho('nombre', 380),
                          child: Padding(
                            padding: EdgeInsets.only(left: 4.0 + x.nivel * 20),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 22,
                                  child: tieneDentro
                                      ? InkResponse(
                                          radius: 14,
                                          onTap: plegar,
                                          child: Icono(abierta ? Icons.expand_more : Icons.chevron_right, size: 18),
                                        )
                                      : null,
                                ),
                                if (_modo == _Modo.una)
                                  SizedBox(
                                    width: 40,
                                    child: elegible
                                        ? Icon(
                                            esLaElegida ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                                            size: 18,
                                            color: esLaElegida ? cs.primary : cs.onSurfaceVariant,
                                          )
                                        : null,
                                  )
                                else
                                  Tooltip(
                                    message: heredada
                                        ? tr('Incluido con «{x}». Quita la marca para dejarlo fuera.', {
                                            'x': filas[por].texto,
                                          })
                                        : '',
                                    child: Checkbox(
                                      visualDensity: VisualDensity.compact,
                                      tristate: true,
                                      // A medias si no va entera pero hay algo marcado dentro.
                                      value: por != null
                                          ? true
                                          : _dentro(filas, i).any((j) => e.marcados.contains(filas[j].clave))
                                          ? null
                                          : false,
                                      onChanged: (_) => _alternar(filas, i),
                                    ),
                                  ),
                                Icono(x.icono, size: 18, color: x.color ?? cs.primary),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    x.texto,
                                    maxLines: 1,
                                    softWrap: false,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontWeight: x.negrita ? FontWeight.w600 : null),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        for (final (id, _, inicial) in columnas.skip(1))
                          SizedBox(
                            width: _ancho(id, inicial),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              child: Text(
                                _celda(x, id),
                                textAlign: _derecha(id) ? TextAlign.right : TextAlign.left,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );

    // Alto fijo, como en cualquier lista de Windows: si hay pocas filas, queda espacio en blanco.
    return Container(
      height: widget.alto,
      decoration: BoxDecoration(
        border: Border.all(color: cs.outlineVariant),
        borderRadius: BorderRadius.circular(6),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, caja) {
          if (anchoTotal <= caja.maxWidth) return lista;
          return Scrollbar(
            controller: _lados,
            thumbVisibility: true,
            child: SingleChildScrollView(
              controller: _lados,
              scrollDirection: Axis.horizontal,
              child: SizedBox(width: anchoTotal, child: lista),
            ),
          );
        },
      ),
    );
  }
}
