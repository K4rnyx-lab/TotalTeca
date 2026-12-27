// TotalTeca 2026 – pantalla de inicio (con o sin catálogo abierto).
import 'dart:io';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:flutter/rendering.dart';

import '../idioma/idioma.dart';
import '../estado.dart';
import 'rapida.dart' show colorRapida, iconoRapida;
import '../util/tactil.dart';
import '../util/formato.dart';
import '../util/ayuda_raton.dart';
import 'acciones.dart';
import 'colecciones.dart';
import 'divisor.dart';
import 'logo.dart';
import 'panel_unidades.dart';
import 'emoji.dart';
import 'exportar_cdbank.dart';
import 'tutorial.dart';
import 'elegir_idioma.dart';

class Inicio extends StatelessWidget {
  const Inicio({
    super.key,
    required this.estado,
    required this.nuevo,
    required this.abrir,
    required this.importar,
    this.rapida,
    required this.abrirReciente,
    this.abrirColeccion,
    this.abrirColeccionReciente,
    this.verTutorial,
  });
  final EstadoApp estado;
  final VoidCallback? nuevo, abrir, importar, abrirColeccion, verTutorial;

  /// «Consulta rápida»: consultar sin guardar nada (acciones rápidas).
  final VoidCallback? rapida;
  final void Function(String ruta)? abrirReciente, abrirColeccionReciente;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final recientes = estado.ajustes.recientes;
    // Texto de las tarjetas algo menor que en la 1.0, para que quepa la «Consulta rápida» a su derecha con el
    // mismo alto. Con [como10], la tarjeta exactamente como en la 1.0 (solo para la copia invisible que fija el alto).
    final estiloTexto = t.bodySmall?.copyWith(fontSize: (t.bodySmall?.fontSize ?? 12) - 0.5);
    Widget grande(
      IconData i,
      String titulo,
      String texto,
      VoidCallback? f, {
      Color? color,
      bool como10 = false,
    }) => Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: f,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: como10 ? 14 : 12, vertical: como10 ? 10 : 6),
          // Icono al lado del texto: la tarjeta es más baja y cabe todo Inicio sin desplazar.
          child: Row(
            children: [
              Icono(i, size: como10 ? 30 : 28, color: color ?? Theme.of(context).colorScheme.primary),
              SizedBox(width: como10 ? 12 : 10),
              Expanded(
                child: como10
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(titulo, style: t.titleMedium),
                          const SizedBox(height: 2),
                          Text(texto, style: t.bodySmall),
                        ],
                      )
                    // El alto lo fija la 1.0: la descripción usa las líneas que quepan (y acaba en «…»).
                    : LayoutBuilder(
                        builder: (context, c) {
                          final escala = MediaQuery.textScalerOf(context);
                          TextPainter medir(String s, TextStyle? st, int? lineas) => TextPainter(
                            text: TextSpan(text: s, style: st),
                            textDirection: TextDirection.ltr,
                            textScaler: escala,
                            maxLines: lineas,
                            ellipsis: '…',
                          )..layout(maxWidth: c.maxWidth);
                          final alto = medir(titulo, t.titleSmall, 2).height;
                          final hueco = c.maxHeight.isFinite ? c.maxHeight - alto - 2 : double.infinity;
                          // Si la descripción no cabe entera, la letra baja un poco (hasta 10 puntos);
                          // si ni así, se corta con «…».
                          var estilo = estiloTexto;
                          var caben = 3;
                          for (var tam = estiloTexto?.fontSize ?? 11.5; tam >= 10; tam -= 0.5) {
                            estilo = estiloTexto?.copyWith(fontSize: tam);
                            final linea = medir('Ag', estilo, 1).height;
                            // Sin alto fijo (ventana estrecha y alta, p. ej. un móvil en vertical) caben las 3 líneas.
                            caben = hueco.isFinite ? (hueco / linea).floor().clamp(0, 3) : 3;
                            if (medir(texto, estilo, null).height <= hueco) break;
                          }
                          return Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(titulo, style: t.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                              if (caben > 0) ...[
                                const SizedBox(height: 2),
                                Text(texto, style: estilo, maxLines: caben, overflow: TextOverflow.ellipsis),
                              ],
                            ],
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
    // El desplazamiento ocupa toda la ventana (la barra sale en el borde derecho y solo si hace
    // falta) y el contenido va centrado dentro.
    return LayoutBuilder(
      builder: (context, ventana) {
        // Todos los apartados con el mismo ancho (hasta 1300 px), con los bordes en línea.
        final ancho = (ventana.maxWidth - 48).clamp(0.0, 1300.0);
        final alta = ventana.maxHeight >= 850;
        final media = !alta && ventana.maxHeight >= 600;
        final datos = [
          (Icons.note_add_outlined, tr('Nuevo catálogo'), tr('Empieza un catálogo vacío y añade tus unidades.'), nuevo),
          (Icons.folder_open_outlined, tr('Abrir catálogo'), tr('Abre un catálogo de TotalTeca (.tteca).'), abrir),
          (
            Icons.download_outlined,
            tr('Importar de CD Bank'),
            tr('Trae tu catálogo .cba con sus grupos, unidades y archivos.'),
            importar,
          ),
          (
            Icons.collections_bookmark_outlined,
            tr('Abrir colección'),
            tr('Abre de una vez varios catálogos guardados juntos (.ttcol).'),
            abrirColeccion,
          ),
        ];
        final tarjetas = [for (final (i, ti, tx, f) in datos) grande(i, ti, tx, f)];
        // «Consulta rápida», más estrecha, a la derecha de las otras cuatro (opción A, elegida por el usuario el
        // 13/12/2026, como «Continuar sin código» en Visual Studio): Inicio conserva la distribución de la 1.0.
        final tarjetaRapida = grande(
          iconoRapida,
          tr('Consulta rápida'),
          tr('Sin guardar nada.'),
          rapida,
          color: colorRapida,
        );
        // En el móvil en horizontal se quedaba en 130 px y partía «Consulta rápida» a media palabra (APK 36 en el A55).
        // Con la letra grande (130 %) se parte también en Windows a 800 px: el mínimo crece con la letra.
        final escalaLetra = MediaQuery.textScalerOf(context).scale(10) / 10;
        final minimoRapida = (formaPantalla(context) == Forma.escritorio ? 130.0 : 175.0) * escalaLetra;
        final anchoRapida = (ancho * 0.16).clamp(minimoRapida, math.max(210.0, minimoRapida)).toDouble();
        // Como en la 1.0: 4 por fila; en ventanas estrechas, 2 (o 1).
        final porFila = ancho >= 860 ? 4 : (ancho >= 420 ? 2 : 1);
        final filas = [for (var k = 0; k < datos.length; k += porFila) k];
        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: (ventana.maxWidth - 48).clamp(0, double.infinity),
              minHeight: (ventana.maxHeight - 48).clamp(0, double.infinity),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Logo y nombre más grandes si la ventana es alta (pantalla completa en un monitor grande).
                  LogoTotalTeca(tamano: alta ? 112 : (media ? 84 : 64)),
                  SizedBox(height: alta ? 12 : 8),
                  Text(
                    tr('TotalTeca 2026'),
                    style: alta ? t.displaySmall : (media ? t.headlineMedium : t.headlineSmall),
                  ),
                  Text(
                    tr('Catalogador Y Gestor Multimedia'),
                    style: alta ? t.titleLarge : (media ? t.titleMedium : t.titleSmall),
                  ),
                  SizedBox(height: alta ? 28 : (media ? 20 : 16)),
                  zonaVisita(
                    'inicio_tarjetas',
                    SizedBox(
                      width: ancho,
                      child: () {
                        // Las cuatro tarjetas tal como eran en la 1.0, invisibles: dan el alto exacto de la zona,
                        // así lo demás de Inicio queda en el mismo sitio que en la 1.0 (prueba: inicio_como_10_test).
                        final como10 = Column(
                          children: [
                            for (final k in filas)
                              IntrinsicHeight(
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    for (var m = k; m < k + porFila && m < datos.length; m++) ...[
                                      if (m > k) const SizedBox(width: 8),
                                      Expanded(
                                        child: grande(datos[m].$1, datos[m].$2, datos[m].$3, null, como10: true),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                          ],
                        );
                        // Lo que se ve: las cuatro (más estrechas) y la rápida a la derecha, en ese mismo alto.
                        final visibles = Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: Column(
                                children: [
                                  for (final k in filas)
                                    Expanded(
                                      child: Row(
                                        crossAxisAlignment: CrossAxisAlignment.stretch,
                                        children: [
                                          for (var m = k; m < k + porFila && m < tarjetas.length; m++) ...[
                                            if (m > k) const SizedBox(width: 8),
                                            Expanded(child: tarjetas[m]),
                                          ],
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(width: anchoRapida, child: tarjetaRapida),
                          ],
                        );
                        // Muy estrecha (una por fila): la rápida debajo.
                        if (porFila == 1) return Column(children: [...tarjetas, tarjetaRapida]);
                        return Stack(
                          children: [
                            ExcludeSemantics(
                              child: IgnorePointer(child: Opacity(opacity: 0, child: como10)),
                            ),
                            Positioned.fill(child: visibles),
                          ],
                        );
                      }(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Recientes y unidades conectadas: uno al lado del otro si cabe (así se ve todo sin
                  // desplazar); si no, uno debajo del otro.
                  LayoutBuilder(
                    builder: (context, caja) {
                      // Las listas son tan altas como quepa en la ventana sin barra general (lo demás de
                      // Inicio ocupa unos 410 px), entre 120 y 280 px.
                      // Uno debajo del otro (ventana estrecha): más bajas, para que quepan las dos.
                      final altoLista = (ventana.maxHeight - 410 - (alta ? 90 : (media ? 30 : 0))).clamp(
                        120.0,
                        ancho >= 900 ? altoListaInicio : 120.0,
                      );
                      final hayColecciones = estado.ajustes.coleccionesRecientes.isNotEmpty;
                      // Sin nada reciente el cuadro sigue en su sitio (vacío, con una explicación) para que
                      // las unidades conectadas no cambien de tamaño ni de posición (pedido por el usuario).
                      final vacio = recientes.isEmpty && !hayColecciones && estado.sesiones.isEmpty;
                      final Widget recientesW = _CuadroRecientes(
                        pestanas: [
                          if (estado.sesiones.isNotEmpty)
                            (
                              tr('Abiertos ({length})', {'length': estado.sesiones.length}),
                              _filasAbiertos(context),
                              null,
                            ),
                          if (recientes.isNotEmpty || vacio)
                            (
                              // En el móvil la pestaña se cortaba («Catálogos recien…»).
                              formaPantalla(context) == Forma.movil ? tr('Recientes') : tr('Catálogos recientes'),
                              vacio ? [_sinRecientes(context)] : _filasRecientes(context),
                              vacio ? null : _menuRecientes(context),
                            ),
                          if (hayColecciones) (tr('Colecciones recientes'), _filasColecciones(context), null),
                        ],
                        alto: altoLista,
                      );
                      final panel = zonaVisita(
                        'inicio_unidades',
                        Card(
                          clipBehavior: Clip.antiAlias,
                          child: PanelUnidades(estado: estado, altoMaximo: altoLista, altoFijo: true),
                        ),
                      );
                      if (ancho >= 900) {
                        return SizedBox(
                          width: ancho,
                          child: _FilaInicio(ajustes: estado.ajustes, izquierda: recientesW, derecha: panel),
                        );
                      }
                      return SizedBox(
                        width: ancho,
                        child: Column(children: [recientesW, const SizedBox(height: 16), panel]),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    children: [
                      Text(tr('Creado por KnX & Claude (Anthropic).'), style: t.bodySmall),
                      // La visita guiada del primer arranque, otra vez.
                      TextButton.icon(
                        style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                        onPressed: verTutorial,
                        icon: const Icono(Icons.tour_outlined, size: 18),
                        label: Text(tr('Ver el tutorial')),
                      ),
                      // Idioma del programa (decidido por el usuario: se cambia en Inicio).
                      TextButton.icon(
                        key: const ValueKey('boton-idioma'),
                        style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                        onPressed: () => elegirIdioma(context, estado),
                        icon: const Icono(Icons.language, size: 18),
                        label: Text('${tr('Idioma')}: ${idiomaActual.nombre}'),
                      ),
                      // Cada catálogo elegido, a su propio archivo de CD Bank (solo desde Inicio, pedido por el usuario).
                      TextButton.icon(
                        style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                        onPressed: estado.tarea != null ? null : () => exportarACdBank(context, estado),
                        icon: const Icono(Icons.upload_outlined, size: 18),
                        label: Text(tr('Exportar a CD Bank…')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Filas de la pestaña «Abiertos»: cada catálogo abierto, con Continuar y cerrar.
  List<Widget> _filasAbiertos(BuildContext context) => [
    for (final ses in estado.sesiones)
      ListTile(
        dense: true,
        visualDensity: VisualDensity.compact,
        leading: ses.rapida
            ? Icono(iconoRapida, size: 26, color: colorRapida)
            : const Icono(Icons.library_books_outlined, size: 26),
        title: Text(
          ses.catalogo!.nombre,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(fontStyle: ses.rapida ? FontStyle.italic : null),
        ),
        subtitle: Text(
          ses.esConsulta
              ? tr('Consulta de {consultaDe}: no se guarda y el archivo no cambia', {
                  'consultaDe': ses.catalogo!.consultaDe,
                })
              : ses.rapida
              ? tr('No se guarda: al cerrarla no queda nada')
              : '${ses.catalogo!.cambiosSinGuardar ? tr('Cambios sin guardar · ') : ''}${carpetaVisible(ses.catalogo!.ruta)}',
          overflow: TextOverflow.ellipsis,
        ),
        onTap: () => _continuar(ses),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // En el móvil, solo la flecha: con el texto, el nombre del catálogo quedaba partido en cuatro líneas.
            if (formaPantalla(context) == Forma.movil)
              // Del mismo verde claro que lo elegido (pestañas, barra de módulos) y más pequeño: el círculo verde
              // oscuro desentonaba. El color de la flecha va a mano: con Flutter 3.32 (APK) la fila le daba el
              // suyo y casi no se veía (A55, APK 15).
              IconButton.filledTonal(
                tooltip: tr('Continuar'),
                visualDensity: VisualDensity.compact,
                icon: Icono(Icons.arrow_forward, size: 20, color: Theme.of(context).colorScheme.onSecondaryContainer),
                onPressed: () => _continuar(ses),
              )
            else
              FilledButton.icon(
                icon: const Icono(Icons.arrow_forward, size: 18),
                onPressed: () => _continuar(ses),
                label: Text(tr('Continuar')),
              ),
            IconButton(
              tooltip: ses.esConsulta
                  ? tr('Cerrar la consulta')
                  : ses.rapida
                  ? tr('Cerrar la sesión rápida')
                  : tr('Cerrar catálogo'),
              icon: const Icono(Icons.close, size: 18),
              onPressed: estado.tarea != null ? null : () => _cerrar(context, ses),
            ),
          ],
        ),
      ),
  ];

  void _cerrar(BuildContext context, SesionCatalogo ses) {
    estado.activar(ses);
    cerrarCatalogo(context, estado);
  }

  void _continuar(SesionCatalogo s) {
    estado.activar(s);
    estado.verCatalogo();
  }

  /// «Colecciones recientes»: cada una abre de una vez todos sus catálogos.
  List<Widget> _filasColecciones(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return [
      for (final r in estado.ajustes.coleccionesRecientes)
        Builder(
          builder: (context) {
            final existe = File(r).existsSync();
            var n = 0;
            if (existe) {
              try {
                n = leerColeccion(r).length;
              } catch (_) {}
            }
            return AyudaRaton(
              mensaje: r,
              child: ListTile(
                dense: true,
                visualDensity: VisualDensity.compact,
                leading: Icono(
                  existe ? Icons.collections_bookmark_outlined : Icons.link_off,
                  color: existe ? null : cs.error,
                ),
                title: Text(nombreColeccion(r)),
                subtitle: Text(
                  existe
                      ? '$n ${n == 1 ? tr('catálogo') : tr('catálogos')} · ${carpetaVisible(r)}'
                      : tr('{r} · no se encuentra (¿disco desconectado?)', {'r': carpetaVisible(r)}),
                  overflow: TextOverflow.ellipsis,
                  style: existe ? null : TextStyle(color: cs.error),
                ),
                onTap: abrirColeccionReciente == null ? null : () => abrirColeccionReciente!(r),
                trailing: IconButton(
                  tooltip: tr('Quitar de la lista (el archivo no se borra)'),
                  icon: const Icono(Icons.close, size: 18),
                  onPressed: () async {
                    final ok = await confirmar(
                      context,
                      tr('Quitar de la lista de colecciones'),
                      tr(
                        '¿Quitar «{r}» de la lista?\n\nEl archivo no se borra: puedes volver '
                        'a abrirla con «Abrir colección».',
                        {'r': nombreColeccion(r)},
                      ),
                      si: tr('Quitar'),
                    );
                    if (ok) {
                      estado.ajustes.quitarColeccionReciente(r);
                      estado.avisar();
                    }
                  },
                ),
              ),
            );
          },
        ),
    ];
  }

  /// Lo que se ve en «Catálogos recientes» cuando todavía no hay ninguno.
  Widget _sinRecientes(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    // En el móvil el cuadro es bajo (120 px): con el texto largo salía la barra de desplazamiento sin haber nada que
    // ver (APK 36 en el A55). Allí va un texto corto que cabe entero.
    final movil = formaPantalla(context) == Forma.movil;
    return Padding(
      padding: EdgeInsets.all(movil ? 12 : 16),
      child: Row(
        children: [
          Icono(Icons.history, size: movil ? 24 : 28, color: cs.outline),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              movil
                  ? tr('Aún no hay catálogos recientes: aquí saldrán los últimos que uses.')
                  : tr(
                      'Aún no hay catálogos recientes. Crea uno con «Nuevo catálogo», abre uno que ya tengas o trae '
                      'el tuyo con «Importar de CD Bank»: aquí aparecerán los últimos que uses.',
                    ),
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }

  /// Menú «⋮» de los catálogos recientes (limpiar la lista).
  Widget _menuRecientes(BuildContext context) {
    final recientes = estado.ajustes.recientes;
    return MenuAnchor(
      menuChildren: [
        MenuItemButton(
          leadingIcon: const Icono(Icons.cleaning_services_outlined),
          onPressed: recientes.any((r) => !File(r).existsSync())
              ? () => quitarRecientesQueFaltan(context, estado)
              : null,
          child: Text(tr('Quitar los que ya no se encuentran')),
        ),
        MenuItemButton(
          leadingIcon: const Icono(Icons.delete_sweep_outlined),
          onPressed: () => vaciarRecientes(context, estado),
          child: Text(tr('Vaciar la lista…')),
        ),
      ],
      builder: (context, ctl, _) => IconButton(
        tooltip: tr('Limpiar la lista de recientes'),
        icon: const Icono(Icons.more_vert),
        onPressed: () => ctl.isOpen ? ctl.close() : ctl.open(),
      ),
    );
  }

  /// Filas de «Catálogos recientes».
  List<Widget> _filasRecientes(BuildContext context) {
    final recientes = estado.ajustes.recientes;
    return [
      for (final r in recientes)
        Builder(
          builder: (context) {
            final existe = File(r).existsSync();
            final cs = Theme.of(context).colorScheme;
            final esElAbierto = estado.sesionDe(r) != null;
            var info = '';
            if (existe) {
              try {
                final st = File(r).statSync();
                info = [
                  rutaVisible(r),
                  tr('Tamaño: {size}', {'size': tamanoLegible(st.size)}),
                  tr('Guardado: {x}', {'x': fechaLegible(st.modified.millisecondsSinceEpoch ~/ 1000)}),
                ].join('\n');
              } catch (_) {}
            }
            return AyudaRaton(
              mensaje: info.isEmpty ? r : info,
              child: ListTile(
                dense: true,
                visualDensity: VisualDensity.compact,
                leading: Icono(existe ? Icons.history : Icons.link_off, color: existe ? null : cs.error),
                title: Text(esElAbierto ? '${p.basename(r)}  (abierto)' : p.basename(r)),
                subtitle: Text(
                  existe
                      ? carpetaVisible(r)
                      : tr('{r} · no se encuentra (¿disco desconectado?)', {'r': carpetaVisible(r)}),
                  overflow: TextOverflow.ellipsis,
                  style: existe ? null : TextStyle(color: cs.error),
                ),
                onTap: esElAbierto
                    ? estado.verCatalogo
                    : abrirReciente == null
                    ? null
                    : () => abrirReciente!(r),
                trailing: IconButton(
                  tooltip: tr('Quitar de la lista (el archivo no se borra)'),
                  icon: const Icono(Icons.close, size: 18),
                  onPressed: () => quitarReciente(context, estado, r),
                ),
              ),
            );
          },
        ),
    ];
  }
}

/// Catálogos y colecciones recientes en un solo cuadro (con pestañas si hay de varias clases). La
/// lista es bajita si hay pocos y, a partir de unos cinco, se desplaza por dentro: así Inicio no
/// necesita barra general y siempre se ven las tarjetas, los recientes y las unidades conectadas.
class _CuadroRecientes extends StatefulWidget {
  const _CuadroRecientes({required this.pestanas, required this.alto});

  /// Cada pestaña: título, filas y menú «⋮» (si tiene).
  final List<(String, List<Widget>, Widget?)> pestanas;
  final double alto;

  @override
  State<_CuadroRecientes> createState() => _CuadroRecientesState();
}

class _CuadroRecientesState extends State<_CuadroRecientes> {
  /// Pestaña elegida por su nombre (sin «(N)»): no cambia al aparecer o desaparecer «Abiertos».
  String? _elegida;
  final _desplazar = ScrollController();

  @override
  void dispose() {
    _desplazar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final n = widget.pestanas.length;
    String clave(int k) => widget.pestanas[k].$1.split(' (').first;
    final i = [for (var k = 0; k < n; k++) clave(k)].indexOf(_elegida ?? '').clamp(0, n - 1);
    final (_, filas, menu) = widget.pestanas[i];
    Widget pestana(int k) {
      final si = k == i;
      return InkWell(
        onTap: si ? null : () => setState(() => _elegida = clave(k)),
        child: Container(
          height: 40,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: si ? cs.primary : Colors.transparent, width: 3)),
          ),
          child: Text(
            widget.pestanas[k].$1,
            style: t.titleSmall?.copyWith(color: si ? cs.primary : cs.onSurfaceVariant),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Título o pestañas dentro del cuadro, como «Unidades conectadas» (así los dos empiezan a la misma altura).
          Row(
            children: [
              const SizedBox(width: 48),
              if (n > 1)
                for (var k = 0; k < n; k++) Expanded(child: pestana(k))
              else
                Expanded(
                  child: SizedBox(
                    height: 40,
                    child: Center(child: Text(widget.pestanas.first.$1, style: t.titleSmall)),
                  ),
                ),
              menu ?? const SizedBox(width: 48),
            ],
          ),
          const Divider(height: 1),
          // Siempre el mismo alto, con pocos elementos o muchos (lo que no cabe se desplaza): regla del usuario
          // (portable n278), para que Inicio no cambie de tamaño ni se mueva.
          SizedBox(
            height: widget.alto,
            child: Scrollbar(
              controller: _desplazar,
              thumbVisibility: true,
              child: ListView(controller: _desplazar, shrinkWrap: true, padding: EdgeInsets.zero, children: filas),
            ),
          ),
        ],
      ),
    );
  }
}

/// Alto de las listas de Inicio (unas cuatro filas, pedido por el usuario en la portable n278); con más, se
/// desplazan por dentro.
const altoListaInicio = 190.0;

/// Dos recuadros uno al lado del otro con el mismo alto: el del más alto de los dos.
/// «Recientes» y «Unidades conectadas» uno al lado del otro, con un separador que se arrastra (↔).
class _FilaInicio extends StatefulWidget {
  const _FilaInicio({required this.ajustes, required this.izquierda, required this.derecha});
  final Ajustes ajustes;
  final Widget izquierda, derecha;
  @override
  State<_FilaInicio> createState() => _FilaInicioState();
}

class _FilaInicioState extends State<_FilaInicio> {
  static const _clave = 'inicio_recientes'; // parte del ancho para «Recientes» (0,3 a 0,7)
  double? _arrastrando;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, caja) {
      final f = (_arrastrando ?? widget.ajustes.paneles[_clave] ?? 0.5).clamp(0.3, 0.7);
      final util = caja.maxWidth - 9;
      return FilaMismoAlto(
        izquierda: widget.izquierda,
        derecha: widget.derecha,
        separacion: 9,
        fraccion: f,
        centro: Divisor(
          horizontal: true,
          grosor: 9,
          alEmpezar: () => _arrastrando = f,
          alArrastrar: (d) => setState(() => _arrastrando = ((_arrastrando ?? f) + d / util).clamp(0.3, 0.7)),
          alSoltar: () {
            final v = _arrastrando;
            if (v == null) return;
            widget.ajustes.paneles[_clave] = v;
            widget.ajustes.guardar();
            setState(() => _arrastrando = null);
          },
        ),
      );
    },
  );
}

class FilaMismoAlto extends MultiChildRenderObjectWidget {
  FilaMismoAlto({
    super.key,
    required Widget izquierda,
    required Widget derecha,
    this.separacion = 8,
    this.fraccion = 0.5,
    Widget? centro,
  }) : super(children: [izquierda, derecha, ?centro]);
  final double separacion;

  /// Parte del ancho (sin la separación) para el de la izquierda.
  final double fraccion;

  @override
  RenderObject createRenderObject(BuildContext context) => RenderFilaMismoAlto(separacion, fraccion);

  @override
  void updateRenderObject(BuildContext context, RenderFilaMismoAlto renderObject) => renderObject
    ..separacion = separacion
    ..fraccion = fraccion;
}

class _DatosFila extends ContainerBoxParentData<RenderBox> {}

/// Dos hijos uno al lado del otro con el alto del más alto; un tercero (si lo hay) ocupa la
/// separación (el separador que se arrastra).
class RenderFilaMismoAlto extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _DatosFila>, RenderBoxContainerDefaultsMixin<RenderBox, _DatosFila> {
  RenderFilaMismoAlto(this._separacion, this._fraccion);
  double _separacion, _fraccion;
  set separacion(double v) {
    if (v != _separacion) {
      _separacion = v;
      markNeedsLayout();
    }
  }

  set fraccion(double v) {
    if (v != _fraccion) {
      _fraccion = v;
      markNeedsLayout();
    }
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _DatosFila) child.parentData = _DatosFila();
  }

  @override
  void performLayout() {
    final ancho = constraints.maxWidth;
    final util = (ancho - _separacion).clamp(0.0, double.infinity);
    final izq = (util * _fraccion).roundToDouble();
    final anchos = [izq, util - izq];
    final hijos = <RenderBox>[];
    for (var c = firstChild; c != null; c = childAfter(c)) {
      hijos.add(c);
    }
    final lados = hijos.take(2).toList();
    // Primero cada uno con su alto natural; luego los dos con el del más alto.
    var alto = 0.0;
    for (final (i, c) in lados.indexed) {
      c.layout(BoxConstraints(maxWidth: anchos[i], maxHeight: constraints.maxHeight), parentUsesSize: true);
      if (c.size.height > alto) alto = c.size.height;
    }
    alto = constraints.constrainHeight(alto);
    var x = 0.0;
    for (final (i, c) in lados.indexed) {
      // Alto mínimo (no fijo): así, si cambia el contenido de uno, se vuelve a medir la fila entera.
      c.layout(
        BoxConstraints(minWidth: anchos[i], maxWidth: anchos[i], minHeight: alto, maxHeight: constraints.maxHeight),
        parentUsesSize: true,
      );
      (c.parentData! as _DatosFila).offset = Offset(x, 0);
      x += anchos[i] + _separacion;
    }
    if (hijos.length > 2) {
      hijos[2].layout(BoxConstraints.tight(Size(_separacion, alto)));
      (hijos[2].parentData! as _DatosFila).offset = Offset(izq, 0);
    }
    size = constraints.constrain(Size(ancho, alto));
  }

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
